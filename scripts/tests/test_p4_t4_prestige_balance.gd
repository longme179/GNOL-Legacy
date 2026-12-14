extends SceneTree
## Headless deterministic verification suite for P4-T4:
## Archive Resonance Prestige Heat 0..10, floor/turn mutations, Mythic scaling, rewards, persistence & keyboard modal.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1536, 648)]

var _failures: PackedStringArray = PackedStringArray()
var _assertions: int = 0
var _started: bool = false


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_run_suite()
	return false


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions += 1
	else:
		_failures.append(msg)


func _clean_meta() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
		sm.call("delete_meta_progression")


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)


func _run_suite() -> void:
	_clean_meta()
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	var bus: Node = root.get_node("EventBus")
	var th: Node = root.get_node("TranslationHelper")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P4T4-TEST")

	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all(), "ResourceRegistry loads all catalogs including prestige_tiers.json")
	_test_catalog_i18n_and_rewards(reg)
	_test_floor_mutations_and_turn_hazards(reg)
	_test_loot_mythic_scaling()
	_test_persistence_and_reward_unlocks(gs, sm, bus, th, reg)
	await _test_modal_keyboard_and_layout(gs, tm, im, bus, th, reg)

	_clean_meta()
	tm.call("set_paused", false)
	_assert(_assertions >= 45, "Expected >= 45 assertions, got %d" % _assertions)
	if _failures.is_empty():
		print("[PASS] test_p4_t4_prestige_balance.gd: %d assertions passed." % _assertions)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _test_catalog_i18n_and_rewards(reg: ResourceRegistry) -> void:
	var tiers: Array[Dictionary] = reg.get_all_prestige_tiers()
	_assert(tiers.size() == 11, "prestige_tiers.json defines 11 contiguous tiers (Heat 0..10)")
	for h: int in range(11):
		var td: Dictionary = reg.get_prestige_tier(h)
		_assert(int(td.get("heat_level", -1)) == h, "Tier %d matches heat_level=%d" % [h, h])
		var nk: String = str(td.get("name_key", ""))
		var dk: String = str(td.get("desc_key", ""))
		_assert(TranslationServer.translate(nk) != nk, "i18n resolves %s" % nk)
		_assert(TranslationServer.translate(dk) != dk, "i18n resolves %s" % dk)
		_assert(not LootGenerator.has_percentage_bloat(td), "Heat %d tier has zero %% bloat" % h)
		for rew_v: Variant in td.get("rewards", []) as Array:
			var rew: Dictionary = rew_v as Dictionary
			var rtype: String = str(rew.get("reward_type", ""))
			var rid: String = str(rew.get("reward_id", ""))
			if rtype == "DYE_PALETTE":
				var pal: Dictionary = reg.get_dye_palette(rid)
				_assert(not pal.is_empty() and str(pal.get("material_finish", "")) == "celestial", "Heat %d dye %s is celestial" % [h, rid])
			elif rtype == "COSMETIC":
				var cos: Dictionary = reg.get_cosmetic(rid)
				_assert(not cos.is_empty() and str(cos.get("slot", "")) == "title_frame", "Heat %d cosmetic %s is title_frame" % [h, rid])
			elif rtype == "TITLE_KEY":
				_assert(TranslationServer.translate(rid) != rid, "Heat %d TITLE_KEY %s translates" % [h, rid])


func _test_floor_mutations_and_turn_hazards(reg: ResourceRegistry) -> void:
	var gen: RiftFloorGenerator = RiftFloorGenerator.new(reg)
	for heat: int in [0, 3, 5, 6, 7, 9, 10]:
		var fa: Dictionary = gen.generate_floor("GNOL-HEAT-DET", 12, heat)
		var fb: Dictionary = gen.generate_floor("GNOL-HEAT-DET", 12, heat)
		_assert(str(fa["checksum"]) == str(fb["checksum"]), "Heat %d floor checksum is 100%% deterministic" % heat)
		var conn: Dictionary = fa["connectivity"] as Dictionary
		_assert(bool(conn.get("connected", false)), "Heat %d floor preserves ChunkConnectivity" % heat)
		var enemies: Array = fa["enemies"] as Array
		_assert(enemies.size() >= 2 and enemies.size() <= 6, "Heat %d enemy count %d in 2..6" % [heat, enemies.size()])
		for e_v: Variant in enemies:
			var ed: Dictionary = e_v as Dictionary
			var hp: int = int(ed.get("max_hp", 0))
			if BossEncounterRules.is_boss_dict(ed):
				_assert(hp >= 12 and hp <= 40, "Heat %d BOSS HP %d in 12..40" % [heat, hp])
			else:
				_assert(hp >= 2 and hp <= 10, "Heat %d enemy HP %d strictly <= 10 (no sponges)" % [heat, hp])

	var f10: Dictionary = gen.generate_floor("GNOL-HAZARD-PIPE", 8, 10)
	var p1: CombatTurnPipeline = gen.build_combat_pipeline(f10)
	var p2: CombatTurnPipeline = gen.build_combat_pipeline(f10)
	_assert(p1.prestige_heat == 10, "Pipeline inherits prestige_heat=10 from floor_data")
	var found_seismic: bool = false
	var found_ember: bool = false
	for turn: int in range(1, 5):
		var r1: Dictionary = p1.execute_turn(turn, {"type": "wait"})
		var r2: Dictionary = p2.execute_turn(turn, {"type": "wait"})
		_assert(str(r1["board_digest"]) == str(r2["board_digest"]), "Turn %d Heat 10 board_digest deterministic" % turn)
		for ev_v: Variant in r1.get("events", []) as Array:
			var etype: String = str((ev_v as Dictionary).get("type", ""))
			if turn % 3 == 0 and etype == "prestige_seismic_pillar":
				found_seismic = true
			if turn % 4 == 0 and etype == "prestige_ember_vent":
				found_ember = true
			if turn == 1:
				_assert(etype != "prestige_seismic_pillar" and etype != "prestige_ember_vent", "Turn 1 triggers no interval hazards")
	_assert(found_seismic, "Heat >= 2 spawns Seismic Instability pillar at turn %% 3 == 0")
	_assert(found_ember, "Heat >= 8 spawns Ember Venting at turn %% 4 == 0")


func _test_loot_mythic_scaling() -> void:
	var r0: DeterministicRNG = DeterministicRNG.new("GNOL-MYTHIC-SCALE")
	var r10: DeterministicRNG = DeterministicRNG.new("GNOL-MYTHIC-SCALE")
	var m0: int = 0
	var m10: int = 0
	for _i: int in range(2000):
		if LootGenerator.roll_rarity_for_tier(r0, 6, 0) == &"MYTHIC":
			m0 += 1
		if LootGenerator.roll_rarity_for_tier(r10, 6, 10) == &"MYTHIC":
			m10 += 1
	_assert(m10 > m0, "Heat 10 increases Mythic drops on T6 (%d > %d)" % [m10, m0])


func _test_persistence_and_reward_unlocks(gs: Node, sm: Node, bus: Node, th: Node, reg: ResourceRegistry) -> void:
	var changed_events: Array[int] = []
	var cb: Callable = func(h: int, _td: Dictionary) -> void: changed_events.append(h)
	bus.connect("prestige_heat_changed", cb)
	var applied: int = ResonancePrestigeModifier.set_active_heat(gs, 1, sm, bus, reg)
	_assert(applied == 1 and changed_events == [1], "set_active_heat arms Heat 1 and emits prestige_heat_changed")
	_assert(ResonancePrestigeModifier.set_active_heat(gs, 5, sm, bus, reg) == 1, "Cannot arm locked Heat 5 before clearing")
	bus.disconnect("prestige_heat_changed", cb)

	gs.set("meta_progression", {})
	sm.call("load_meta_progression")
	_assert(ResonancePrestigeModifier.get_active_heat(gs) == 1, "active_heat=1 persists across profile_meta.json reload")

	var bad_meta: Dictionary = MetaProgressionState.deserialize_meta({"schema_version": 1, "prestige": {"active_heat": "bad", "claimed_heats": null}})
	_assert(ResonancePrestigeModifier.get_active_heat(bad_meta) == 0 and ResonancePrestigeModifier.get_highest_unlocked_heat(bad_meta) == 1, "Corrupt prestige block falls back safely")
	var null_meta: Dictionary = MetaProgressionState.deserialize_meta({"schema_version": 1, "prestige": {"active_heat": null, "highest_unlocked_heat": {}, "cleared_max_heat": [], "claimed_heats": [null, {}, []]}})
	_assert(ResonancePrestigeModifier.get_active_heat(null_meta) == 0 and ResonancePrestigeModifier.get_highest_unlocked_heat(null_meta) == 1 and ResonancePrestigeModifier.get_cleared_max_heat(null_meta) == 0 and ResonancePrestigeModifier.get_claimed_heats(null_meta).is_empty(), "Null/dict/array corrupt prestige fields sanitize safely")
	var mixed_meta: Dictionary = MetaProgressionState.deserialize_meta({"schema_version": 1, "prestige": {"claimed_heats": [0, -1, 15, "bad", 2, 2, null, {}, []]}})
	_assert(ResonancePrestigeModifier.get_claimed_heats(mixed_meta) == [2], "Mixed corrupt claimed_heats sanitizes to valid unique heats")
	var pipe_null: CombatTurnPipeline = CombatTurnPipeline.from_dict({"prestige_heat": null})
	var pipe_high: CombatTurnPipeline = CombatTurnPipeline.from_dict({"prestige_heat": 99})
	var pipe_neg: CombatTurnPipeline = CombatTurnPipeline.from_dict({"prestige_heat": -5})
	_assert(pipe_null.prestige_heat == 0 and pipe_high.prestige_heat == ResonancePrestigeModifier.MAX_HEAT and pipe_neg.prestige_heat == 0, "CombatTurnPipeline.from_dict clamps null/out-of-range prestige_heat safely")

	var granted: Array[Dictionary] = ResonancePrestigeModifier.on_rift_floor_cleared(gs, sm, bus, th, 10, 1, reg)
	_assert(granted.size() >= 10, "Clearing Heat 10 grants all 1..10 prestige rewards (%d)" % granted.size())
	_assert(ResonancePrestigeModifier.on_rift_floor_cleared(gs, sm, bus, th, 10, 2, reg).is_empty(), "Repeat clear is idempotent")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	var dyes: Array = meta.get("unlocked_dye_ids", []) as Array
	var cos_ids: Array = meta.get("unlocked_cosmetic_ids", []) as Array
	var titles: Array = meta.get("unlocked_title_keys", []) as Array
	_assert(dyes.has("dye_resonance_ember") and dyes.has("dye_resonance_eclipse") and dyes.has("dye_resonance_sovereign"), "New celestial palettes unlocked")
	_assert(cos_ids.has("cosmetic_frame_twilight_crown") and titles.has("PRESTIGE_TITLE_APEX_ARCHIVIST"), "Title frame & title key unlocked")


func _test_modal_keyboard_and_layout(gs: Node, tm: Node, im: Node, _bus: Node, _th: Node, _reg: ResourceRegistry) -> void:
	_assert((im.call("get_bindings", &"STANDARD_WASD") as Dictionary).get(&"action_prestige", []) == [KEY_P], "InputManager binds KEY_P to action_prestige")
	var modal_scene: PackedScene = load("res://scenes/ui/prestige_selector_modal.tscn") as PackedScene
	var modal: PrestigeSelectorModal = modal_scene.instantiate() as PrestigeSelectorModal
	root.add_child(modal)
	await process_frame
	_assert(not modal.is_modal_open(), "PrestigeSelectorModal starts closed")
	_send_key(modal, KEY_P)
	_assert(modal.is_modal_open(), "KEY_P opens PrestigeSelectorModal")
	_assert(modal.get_focus_guard().get_viewport().gui_get_focus_owner() != null, "FocusGuard gives non-null keyboard focus on open")
	_send_key(modal, KEY_S)
	_assert(modal.get_selected_heat() == 2, "S steps selection down from Heat 1 to Heat 2")
	_send_key(modal, KEY_BRACKETRIGHT)
	_assert(modal.get_selected_heat() == 3, "] steps selection to Heat 3")
	_send_key(modal, KEY_ENTER)
	_assert(modal.get_active_heat() == 3 and ResonancePrestigeModifier.get_active_heat(gs) == 3, "Enter confirms & persists Heat 3")
	_send_key(modal, KEY_ESCAPE)
	_assert(not modal.is_modal_open(), "Esc closes PrestigeSelectorModal cleanly")
	modal.queue_free()
	await process_frame

	for sz: Vector2i in SIZES:
		var vp: SubViewport = SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var m_vp: PrestigeSelectorModal = modal_scene.instantiate() as PrestigeSelectorModal
		vp.add_child(m_vp)
		m_vp.open_modal()
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(sz))
		for node: Node in m_vp.find_children("*", "Control", true, false):
			var ctrl: Control = node as Control
			if ctrl.is_visible_in_tree():
				_assert(screen.encloses(ctrl.get_global_rect()), "Control %s (%s) fits inside %s" % [ctrl.name, str(ctrl.get_global_rect()), str(sz)])
		_assert(vp.gui_get_focus_owner() != null, "PrestigeSelectorModal retains focus at %s" % str(sz))
		m_vp.close_modal()
		vp.free()
	tm.call("set_paused", false)
