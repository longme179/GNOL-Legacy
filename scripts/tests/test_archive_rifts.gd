extends SceneTree
## Headless deterministic test suite for P2-T4: Endless Archive Rifts, Waypoint Extraction & Horizontal Threat Scaling.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("clear_banked_loot_stash")
		gs.call("reset_run", "GNOL-RIFT-TEST")

	var registry: ResourceRegistry = ResourceRegistry.new()
	_assert(registry.load_all(), "ResourceRegistry loads all catalogs including rift_modifiers.json")
	_test_catalog_and_i18n(registry)

	var gen: RiftFloorGenerator = RiftFloorGenerator.new(registry)
	var loot_gen: LootGenerator = LootGenerator.new(true)
	_test_floor_1_to_60_benchmark_and_scaling(gen, loot_gen)
	_test_deep_floors_100_plus_and_determinism(gen)
	_test_waypoint_extraction_and_autosave(gen, loot_gen)
	_test_archive_rift_scene_keyboard_flow()

	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_archive_rifts.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)
	return true


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions_passed += 1
	else:
		_failures.append(msg)


func _test_catalog_and_i18n(registry: ResourceRegistry) -> void:
	var rm: Dictionary = registry.get_rift_modifiers()
	_assert(int(rm.get("schema_version", 0)) == 1, "rift_modifiers.json has schema_version == 1")
	_assert(int(rm.get("waypoint_interval", 0)) == 3, "rift_modifiers.json waypoint_interval == 3")
	_assert((rm.get("threat_budget_tiers", []) as Array).size() >= 5, "rift_modifiers.json defines >= 5 threat budget tiers")
	_assert((rm.get("hazard_combos", []) as Array).size() >= 8, "rift_modifiers.json defines >= 8 hazard combos")
	_assert((rm.get("squad_synergies", []) as Array).size() >= 6, "rift_modifiers.json defines >= 6 squad synergies")
	for section: String in ["threat_budget_tiers", "hazard_combos", "squad_synergies"]:
		for item_v: Variant in rm.get(section, []) as Array:
			var item_d: Dictionary = item_v as Dictionary
			var nk: String = str(item_d.get("i18n_name_key", ""))
			var dk: String = str(item_d.get("i18n_desc_key", ""))
			_assert(TranslationServer.translate(nk) != nk, "i18n translates " + nk)
			_assert(TranslationServer.translate(dk) != dk, "i18n translates " + dk)


func _test_floor_1_to_60_benchmark_and_scaling(gen: RiftFloorGenerator, loot_gen: LootGenerator) -> void:
	var t0_usec: int = Time.get_ticks_usec()
	var floors: Array[Dictionary] = []
	for f: int in range(1, 61):
		floors.append(gen.generate_floor("GNOL-BENCH-60", f))
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0_usec) / 1000.0
	_assert(elapsed_ms < 200.0, "Floor 1..60 generated in %.2f ms (< 200ms budget)" % elapsed_ms)

	var prev_tier: int = 1
	var monotonic_ok: bool = true
	var hp_bounds_ok: bool = true
	var conn_ok: bool = true
	var early_density_sum: float = 0.0
	var late_density_sum: float = 0.0
	var early_elite_sum: int = 0
	var late_elite_sum: int = 0

	for idx: int in range(floors.size()):
		var fd: Dictionary = floors[idx]
		var floor_num: int = idx + 1
		var tier: int = int(fd["loot_tier"])
		if tier < prev_tier:
			monotonic_ok = false
		prev_tier = tier

		var conn: Dictionary = fd["connectivity"] as Dictionary
		if not bool(conn.get("connected", false)):
			conn_ok = false

		for e_dict: Dictionary in fd["enemies"] as Array[Dictionary]:
			var hp: int = int(e_dict.get("max_hp", 0))
			if BossEncounterRules.is_boss_dict(e_dict):
				if hp < 12 or hp > 40:
					hp_bounds_ok = false
			elif hp < 2 or hp > 10:
				hp_bounds_ok = false

		var dens: float = float(fd["interactive_density"])
		var elites: int = int(fd["elite_count"])
		if floor_num <= 5:
			early_density_sum += dens
			early_elite_sum += elites
		elif floor_num >= 41:
			late_density_sum += dens
			late_elite_sum += elites

	_assert(monotonic_ok, "Loot tier scales monotonically across Floors 1..60")
	_assert(int(floors[0]["loot_tier"]) == 1 and int(floors[59]["loot_tier"]) == 10, "Loot tier scales from T1 (F1) to T10 (F60)")
	_assert(hp_bounds_ok, "ALL enemies on Floors 1..60 strictly obey small-integer 2..10 HP")
	_assert(conn_ok, "100%% of Floors 1..60 pass flood-fill connectivity")
	_assert((late_density_sum / 20.0) > (early_density_sum / 5.0), "Interactive tile density scales horizontally from early to deep floors")
	_assert(late_elite_sum > early_elite_sum, "Elite squad combos scale horizontally from early to deep floors")

	var f1_drop: ItemInstance = gen.generate_floor_reward(floors[0], loot_gen)
	var f60_drop: ItemInstance = gen.generate_floor_reward(floors[59], loot_gen)
	_assert(f1_drop.tier == 1 and f60_drop.tier == 10, "Floor reward items match T1 on F1 and T10 on F60")
	_assert(f60_drop.base_damage <= 3 and f60_drop.affixes.size() <= 3, "T10 rift reward obeys Anti-Stat-Bloat damage <= 3 & affixes <= 3")


func _test_deep_floors_100_plus_and_determinism(gen: RiftFloorGenerator) -> void:
	for deep_f: int in [75, 100, 105]:
		var fd: Dictionary = gen.generate_floor("GNOL-DEEP-100", deep_f)
		_assert(int(fd["loot_tier"]) == 10, "Floor %d retains capped T10 loot tier" % deep_f)
		_assert(bool((fd["connectivity"] as Dictionary).get("connected", false)), "Floor %d is connected" % deep_f)
		for e_dict: Dictionary in fd["enemies"] as Array[Dictionary]:
			var hp: int = int(e_dict.get("max_hp", 0))
			if BossEncounterRules.is_boss_dict(e_dict):
				_assert(hp >= 12 and hp <= 40, "Floor %d BOSS HP %d in 12..40" % [deep_f, hp])
			else:
				_assert(hp >= 2 and hp <= 10, "Floor %d enemy HP %d in 2..10" % [deep_f, hp])

	var a1: Dictionary = gen.generate_floor("GNOL-DET-SEED", 18)
	var _skip: Dictionary = gen.generate_floor("GNOL-DET-SEED", 42)
	var a2: Dictionary = gen.generate_floor("GNOL-DET-SEED", 18)
	var b1: Dictionary = gen.generate_floor("GNOL-OTHER-SEED", 18)
	_assert(str(a1["checksum"]) == str(a2["checksum"]), "Same run_seed + floor produces identical checksum regardless of order")
	_assert(str(a1["checksum"]) != str(b1["checksum"]), "Different run_seed produces distinct floor checksum")


func _test_waypoint_extraction_and_autosave(gen: RiftFloorGenerator, loot_gen: LootGenerator) -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "GNOL-WP-TEST")

	_assert(not WaypointExtractor.is_waypoint_floor(1) and not WaypointExtractor.is_waypoint_floor(2), "Floors 1 & 2 are not Waypoint floors")
	_assert(WaypointExtractor.is_waypoint_floor(3) and WaypointExtractor.is_waypoint_floor(6), "Floors 3 & 6 are Archive Waypoint floors")

	var f2: Dictionary = gen.generate_floor("GNOL-WP-TEST", 2)
	gs.call("add_rift_pending_loot", gen.generate_floor_reward(f2, loot_gen))
	var blocked: Dictionary = WaypointExtractor.extract_and_bank(gs, sm, 2)
	_assert(not bool(blocked["ok"]), "Waypoint extraction blocked on non-waypoint floor 2")

	var f3: Dictionary = gen.generate_floor("GNOL-WP-TEST", 3)
	gs.call("add_rift_pending_loot", gen.generate_floor_reward(f3, loot_gen))
	var ext_res: Dictionary = WaypointExtractor.extract_and_bank(gs, sm, 3)
	_assert(bool(ext_res["ok"]) and int(ext_res["banked_count"]) == 2 and int(ext_res["total_banked"]) == 2, "Floor 3 Waypoint banks 2 pending items into stash")
	_assert(bool(ext_res["autosaved"]) and bool(sm.call("has_snapshot")), "Waypoint extraction triggers SaveManager.autosave_turn_snapshot()")
	_assert((gs.get("rift_pending_loot") as Array).is_empty(), "Pending loot cleared after banking")

	var snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	_assert(not snap.has("banked_loot_stash"), "autosave.json does not serialize banked_loot_stash")
	var desc_res: Dictionary = WaypointExtractor.descend_deeper(gs, sm, 3)
	_assert(int(desc_res["floor_index"]) == 4 and int(gs.get("rift_floor")) == 4, "Descending from Floor 3 advances to Floor 4")
	var f4: Dictionary = gen.generate_floor("GNOL-WP-TEST", 4)
	gs.call("add_rift_pending_loot", gen.generate_floor_reward(f4, loot_gen))
	sm.call("autosave_turn_snapshot")
	snap = sm.call("load_latest_snapshot") as Dictionary
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "WIPED-RUN")
	sm.call("load_meta_progression")
	sm.call("apply_snapshot", snap)
	_assert(WaypointExtractor.get_banked_count(gs) == 2, "profile_meta.json preserves banked_loot_stash across autosave restore")
	_assert(int(gs.get("rift_floor")) == 4 and (gs.get("rift_pending_loot") as Array).size() == 1, "autosave.json restores rift_floor and rift_pending_loot cleanly")


func _test_archive_rift_scene_keyboard_flow() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var tm: Node = root.get_node("TurnManager")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "GNOL-RIFT-SCENE")

	var scene_res: PackedScene = load("res://scenes/main/archive_rift_run.tscn") as PackedScene
	var rift_scene: ArchiveRiftRun = scene_res.instantiate() as ArchiveRiftRun
	root.add_child(rift_scene)
	rift_scene.start_rift_run("GNOL-RIFT-SCENE", 1)

	_assert(rift_scene.get_current_floor() == 1 and rift_scene.get_pipeline() != null, "archive_rift_run.tscn boots on Floor 1 with CombatTurnPipeline")

	# Keyboard WASD + F3 VIM_HJKL toggle
	var pipe: CombatTurnPipeline = rift_scene.get_pipeline()
	var start_cell: Vector2i = pipe.get_player().cell
	_send_key(rift_scene, KEY_D)
	_assert(pipe.get_player().cell == start_cell + GridCoords.DIR_EAST, "STANDARD_WASD D moves player East")
	_send_key(rift_scene, KEY_F3)
	_assert(im.get("current_preset") == &"VIM_HJKL", "F3 toggles VIM_HJKL inside ArchiveRiftRun")

	# Keyboard I opens/closes InventoryModal, Esc opens/closes PauseModal
	var inv_modal: InventoryModal = rift_scene.get_node("InventoryModal") as InventoryModal
	_send_key(inv_modal, KEY_I)
	_assert(inv_modal.is_modal_open(), "Key I opens InventoryModal inside ArchiveRiftRun")
	_send_key(inv_modal, KEY_ESCAPE)
	_assert(not inv_modal.is_modal_open(), "Esc closes InventoryModal inside ArchiveRiftRun")

	var pause_modal: Node = rift_scene.get_node("PauseModal")
	_send_key(pause_modal, KEY_ESCAPE)
	_assert(bool(gs.call("is_paused")), "Esc opens PauseModal inside ArchiveRiftRun")
	_send_key(pause_modal, KEY_ESCAPE)
	_assert(not bool(gs.call("is_paused")), "Esc closes PauseModal inside ArchiveRiftRun")

	# Advance to Floor 3 (Waypoint), complete floor, verify Waypoint prompt + Enter extracts & banks loot
	rift_scene.load_floor(3)
	_assert(rift_scene.get_current_floor() == 3, "Loaded Waypoint Floor 3")
	rift_scene.complete_current_floor(true)
	_assert(rift_scene.is_waypoint_prompt_open(), "Completing Floor 3 opens Archive Waypoint choice modal")
	_send_key(rift_scene, KEY_ENTER)
	_assert(not rift_scene.is_waypoint_prompt_open() and rift_scene.is_run_extracted(), "Enter confirms Extract & Bank Loot at Waypoint")
	_assert(WaypointExtractor.get_banked_count(gs) >= 1, "Waypoint keyboard extraction banked loot into stash")

	rift_scene.queue_free()


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
