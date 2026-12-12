extends SceneTree
## Phase 2 Exit Gate regression test suite covering:
## 1. Cross-modal guard, LIFO Esc, & FocusGuard multi-root safety in archive_rift_run.tscn
## 2. GameState equipped item affixes wired into TurnManager / CombatTurnPipeline & autosave resume
## 3. Profile vs run save split (mid-run stash donation/salvage not resurrected by autosave.json)
## 4. ArchiveCodexView.build_mastery_rows target_count == 1 sentinel

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("clear_active_run_autosave")
		sm.call("delete_meta_progression")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("clear_banked_loot_stash")
		gs.call("reset_run", "GNOL-REG-INIT")

	_test_cross_modal_lifo_and_focus_guard()
	_test_equipped_affix_wiring_and_resume()
	_test_stash_split_no_resurrection_on_reboot()
	_test_codex_mastery_target_one_sentinel()

	_assert(_assertions_passed >= 20, "Expected >= 20 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_phase2_regressions.gd: %d assertions passed." % _assertions_passed)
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


func _test_cross_modal_lifo_and_focus_guard() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var tm: Node = root.get_node("TurnManager")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-REG-MODALS")

	var rift_scene: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift_scene)
	rift_scene.start_rift_run("GNOL-REG-MODALS", 1)

	var inv_modal: InventoryModal = rift_scene.get_node("InventoryModal") as InventoryModal
	var codex_modal: ArchiveCodexModal = rift_scene.get_node("ArchiveCodexModal") as ArchiveCodexModal
	var pause_modal: CanvasLayer = rift_scene.get_node("PauseModal") as CanvasLayer

	# C -> I -> Esc: InventoryModal stays closed, modal_stack == [&"archive_codex"], Esc closes Codex
	_send_key(codex_modal, KEY_C)
	_assert(codex_modal.is_modal_open() and gs.get("modal_stack") == [&"archive_codex"], "C opens ArchiveCodexModal cleanly")
	_send_key(inv_modal, KEY_I)
	_assert(not inv_modal.is_modal_open() and codex_modal.is_modal_open(), "Pressing I while Codex is open keeps InventoryModal closed")
	_assert(gs.get("modal_stack") == [&"archive_codex"], "modal_stack remains [&\"archive_codex\"] after blocked I")
	_send_key(inv_modal, KEY_ESCAPE)
	_assert(codex_modal.is_modal_open(), "Hidden InventoryModal ignores Esc")
	_send_key(codex_modal, KEY_ESCAPE)
	_assert(not codex_modal.is_modal_open() and (gs.get("modal_stack") as Array).is_empty() and not pause_modal.visible, "Esc closes Codex via LIFO without triggering PauseModal")
	# Reverse I -> C -> Esc
	_send_key(inv_modal, KEY_I)
	_send_key(codex_modal, KEY_C)
	_assert(inv_modal.is_modal_open() and not codex_modal.is_modal_open() and gs.get("modal_stack") == [&"inventory"], "Pressing C while Inventory is open keeps Codex closed")
	_send_key(codex_modal, KEY_ESCAPE)
	_assert(inv_modal.is_modal_open(), "Hidden Codex ignores Esc")
	_send_key(inv_modal, KEY_ESCAPE)
	_assert(not inv_modal.is_modal_open() and not bool(gs.call("has_open_modals")), "Esc closes InventoryModal cleanly")
	# Waypoint modal blocks I and C
	rift_scene.load_floor(3)
	rift_scene.complete_current_floor(true)
	_assert(rift_scene.is_waypoint_prompt_open() and gs.call("get_top_modal") == &"waypoint_choice", "Floor 3 waypoint_choice opens on modal_stack")
	_send_key(inv_modal, KEY_I)
	_send_key(codex_modal, KEY_C)
	_assert(not inv_modal.is_modal_open() and not codex_modal.is_modal_open(), "I and C are blocked while waypoint_choice is open")
	_send_key(rift_scene, KEY_ENTER)
	# RunesmithModal cross-guard and LIFO Esc check
	var runesmith: RunesmithModal = (load("res://scenes/ui/runesmith_modal.tscn") as PackedScene).instantiate() as RunesmithModal
	root.add_child(runesmith)
	_send_key(runesmith, KEY_G)
	_send_key(inv_modal, KEY_I)
	_assert(runesmith.is_modal_open() and not inv_modal.is_modal_open(), "RunesmithModal blocks InventoryModal from opening")
	_send_key(runesmith, KEY_ESCAPE)
	_assert(not runesmith.is_modal_open() and not bool(gs.call("has_open_modals")), "Esc closes RunesmithModal via LIFO stack")
	# FocusGuard dual-open ping-pong safety: force both visible and stress _process + focus changes
	inv_modal.open_modal()
	codex_modal.open_modal()
	for _i: int in range(12):
		inv_modal.get_focus_guard()._process(0.016)
		codex_modal.get_focus_guard()._process(0.016)
	var owner_ctrl: Control = root.gui_get_focus_owner()
	_assert(owner_ctrl != null and codex_modal.is_ancestor_of(owner_ctrl), "Higher-layer FocusGuard retains focus without infinite ping-pong")
	codex_modal.close_modal()
	inv_modal.close_modal()
	runesmith.queue_free()
	rift_scene.queue_free()

func _test_equipped_affix_wiring_and_resume() -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	tm.call("end_tactical_combat")
	sm.call("clear_active_run_autosave")
	gs.call("reset_run", "GNOL-REG-EQUIP")
	var gen: LootGenerator = LootGenerator.new(true)
	var kb_item: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-REG-KB"), 2, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	kb_item.instance_id = "inst_reg_kb_staff"
	kb_item.affixes = [(gen.affixes_by_id["affix_knockback_boost"] as Dictionary).duplicate(true)]
	kb_item.affix_ids = [&"affix_knockback_boost"]
	gs.call("add_inventory_item", kb_item)
	gs.call("equip_inventory_item", kb_item.instance_id)
	var grid: TacticalGrid = TacticalGrid.new(7, 3, &"stone_floor")
	grid.set_base_terrain(Vector2i(5, 1), &"ruin_pillar", 2)
	var actors: Dictionary = {&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 12), &"e_kb": CombatActorState.new(&"e_kb", &"enemy", Vector2i(2, 1), 6)}
	grid.set_occupant(Vector2i(1, 1), &"player")
	grid.set_occupant(Vector2i(2, 1), &"e_kb")
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-REG-PIPE"))
	tm.call("start_tactical_combat", pipe)
	tm.call("commit_player_turn", &"skill", PlayerSkillKit.build_pipeline_action(&"skill_1", Vector2i(2, 1), GridCoords.DIR_EAST))
	var rep: Dictionary = tm.get("last_turn_report") as Dictionary
	var e_kb: CombatActorState = actors[&"e_kb"] as CombatActorState
	_assert(_has_affix_event(rep.get("events", []) as Array, "affix_knockback_boost"), "affix_knockback_boost triggers in TurnManager without manual set_equipped_items")
	_assert(e_kb.cell == Vector2i(4, 1) and e_kb.hp == 2, "Equipped knockback_boost pushed enemy (2,1)->(4,1) into pillar at (5,1) for 4 DMG (hp=2, got %d)" % e_kb.hp)
	# Mid-combat equip swap propagates immediately via EventBus.item_equipped
	var reb_item: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-REG-REB"), 3, &"RARE", &"weapon", &"item_ashwood_gale_staff")
	reb_item.instance_id = "inst_reg_reb_staff"
	reb_item.affixes = [(gen.affixes_by_id["affix_wall_rebound"] as Dictionary).duplicate(true)]
	reb_item.affix_ids = [&"affix_wall_rebound"]
	gs.call("add_inventory_item", reb_item)
	gs.call("equip_inventory_item", reb_item.instance_id)
	_assert(pipe.equipped_affixes.size() == 1 and str(pipe.equipped_affixes[0].get("id", "")) == "affix_wall_rebound", "Mid-combat equip swap syncs active_pipeline.equipped_affixes immediately")
	# Autosave + ArchiveRiftRun boot resume preserves floor & equipped gear
	gs.set("rift_floor", 4)
	sm.call("autosave_turn_snapshot")
	tm.call("end_tactical_combat")
	gs.call("reset_run", "WIPED-FOR-RESUME")
	sm.call("apply_snapshot", sm.call("load_latest_snapshot") as Dictionary)
	sm.set("restored_from_disk", true)
	var rift_resumed: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift_resumed)
	_assert(rift_resumed.get_current_floor() == 4, "ArchiveRiftRun resume preserves restored rift_floor == 4")
	var resumed_wep: ItemInstance = gs.call("get_equipped_item", &"weapon") as ItemInstance
	_assert(resumed_wep != null and resumed_wep.instance_id == "inst_reg_reb_staff", "ArchiveRiftRun resume does not clobber restored equipped gear")
	_assert(rift_resumed.get_pipeline() != null and rift_resumed.get_pipeline().equipped_affixes.size() == 1, "Resumed ArchiveRiftRun pipeline carries restored equipped_affixes")
	rift_resumed.queue_free()
	tm.call("end_tactical_combat")
	sm.set("restored_from_disk", false)

func _test_stash_split_no_resurrection_on_reboot() -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var bus: Node = root.get_node("EventBus")
	var th: Node = root.get_node("TranslationHelper")
	sm.call("clear_active_run_autosave")
	sm.call("delete_meta_progression")
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "GNOL-REG-STASH")

	var gen: LootGenerator = LootGenerator.new(true)
	var hook: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-STASH-HOOK"), 7, &"RELIC", &"weapon", &"item_chronicle_hookblade")
	hook.instance_id = "inst_stash_hook"
	var junk: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-STASH-JUNK"), 3, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	junk.instance_id = "inst_stash_junk"
	_assert(bool(WaypointExtractor.extract_and_bank(gs, sm, 3, [hook, junk])["ok"]), "Waypoint Floor 3 banks 2 items into profile_meta")

	WaypointExtractor.descend_deeper(gs, sm, 3)
	var pend: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-STASH-PEND"), 4, &"RARE", &"cloak")
	pend.instance_id = "inst_f4_pending"
	gs.call("add_rift_pending_loot", pend)
	sm.call("autosave_turn_snapshot")
	_assert(not (sm.call("load_latest_snapshot") as Dictionary).has("banked_loot_stash"), "autosave.json omits banked_loot_stash")

	var archive_mgr: RelicArchiveManager = sm.call("get_relic_archive_manager") as RelicArchiveManager
	var guild_mgr: GuildHallManager = sm.call("get_guild_hall_manager") as GuildHallManager
	_assert(bool(archive_mgr.donate_relic("relic_chronicle_hookblade", gs, sm, bus, th)["ok"]), "Mid-run donate_relic removes hook from banked_loot_stash")
	_assert(bool(guild_mgr.salvage_item(junk)["ok"]), "Mid-run salvage_item removes junk from banked_loot_stash")
	_assert(WaypointExtractor.get_banked_count(gs) == 0, "banked_loot_stash is empty after mid-run donate + salvage")

	# Simulate cold reboot: wipe in-memory state, load profile_meta.json then apply autosave.json
	gs.set("meta_progression", {})
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "BOOT-WIPE")
	sm.call("load_meta_progression")
	sm.call("apply_snapshot", sm.call("load_latest_snapshot") as Dictionary)
	_assert(WaypointExtractor.get_banked_count(gs) == 0, "Reboot does NOT resurrect donated/salvaged stash items from autosave.json")
	_assert(int(gs.get("rift_floor")) == 4 and (gs.get("rift_pending_loot") as Array).size() == 1, "Reboot still restores rift_floor and rift_pending_loot from autosave.json")


func _test_codex_mastery_target_one_sentinel() -> void:
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	var tracker: MasteryTracker = MasteryTracker.new(reg)
	var dummy: Node = Node.new()
	root.add_child(dummy)
	var q: Dictionary = {
		"id": "quest_sentinel_test",
		"stat_counter_key": "sentinel_counter",
		"i18n_name_key": "QUEST_PILLAR_BREAKER_NAME",
		"milestones": [
			{"tier_index": 1, "target_count": 1},
			{"tier_index": 2, "target_count": 5},
		],
	}
	var rows: Array[String] = ArchiveCodexView.build_mastery_rows(dummy, tracker, [q])
	_assert(rows.size() == 1 and rows[0].contains("/1)"), "build_mastery_rows displays next_target=1 instead of skipping to 5 (got: %s)" % (rows[0] if not rows.is_empty() else ""))
	dummy.queue_free()


func _has_affix_event(events: Array, affix_id: String) -> bool:
	for ev_v: Variant in events:
		if ev_v is Dictionary:
			var ev: Dictionary = ev_v as Dictionary
			if str(ev.get("type", "")) == "affix_triggered" and str(ev.get("affix_id", "")) == affix_id:
				return true
	return false


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
