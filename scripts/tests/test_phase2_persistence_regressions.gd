extends SceneTree
## Phase 2 persistence & cold-reboot regression test suite:
## 1. Mid-run salvage_item / donate_relic from inventory_items syncs autosave.json (no duplication).
## 2. ArchiveRiftRun cleared-floor cold-reboot preserves _floor_cleared, blocks loot farming,
##    restores Waypoint prompt on floor % 3 == 0, and descends cleanly on Enter/Space.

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
		gs.call("reset_run", "GNOL-P2P-INIT")

	_test_midrun_salvage_and_donate_no_resurrection()
	_test_cleared_floor_cold_reboot_resume()

	_assert(_assertions_passed >= 20, "Expected >= 20 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_phase2_persistence_regressions.gd: %d assertions passed." % _assertions_passed)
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


func _test_midrun_salvage_and_donate_no_resurrection() -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var bus: Node = root.get_node("EventBus")
	var th: Node = root.get_node("TranslationHelper")
	var im: Node = root.get_node("InputManager")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	sm.call("clear_active_run_autosave")
	sm.call("delete_meta_progression")
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "GNOL-P2P-SALVAGE")

	var rift: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift)
	rift.start_rift_run("GNOL-P2P-SALVAGE", 1)

	var gen: LootGenerator = LootGenerator.new(true)
	var junk: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-P2P-JUNK"), 2, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	junk.instance_id = "inst_p2p_salvage_inv"
	var hook: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-P2P-HOOK"), 7, &"RELIC", &"weapon", &"item_chronicle_hookblade")
	hook.instance_id = "inst_p2p_relic_inv"
	gs.call("add_inventory_item", junk)
	gs.call("add_rift_pending_loot", junk)
	gs.call("add_inventory_item", hook)
	gs.call("add_rift_pending_loot", hook)
	sm.call("autosave_turn_snapshot")
	_assert(bool(sm.call("has_snapshot")), "Active run has autosave snapshot before salvage/donate")

	var guild_mgr: GuildHallManager = sm.call("get_guild_hall_manager") as GuildHallManager
	var archive_mgr: RelicArchiveManager = sm.call("get_relic_archive_manager") as RelicArchiveManager
	var s_res: Dictionary = guild_mgr.salvage_item(junk)
	var d_res: Dictionary = archive_mgr.donate_relic("relic_chronicle_hookblade", gs, sm, bus, th)
	_assert(bool(s_res.get("ok", false)) and guild_mgr.get_archive_shards() > 0, "salvage_item succeeds and grants Archive Shards")
	_assert(bool(d_res.get("ok", false)) and archive_mgr.is_relic_donated("relic_chronicle_hookblade", gs), "donate_relic succeeds and records donation")
	_assert(gs.call("find_inventory_item", "inst_p2p_salvage_inv") == null and gs.call("find_inventory_item", "inst_p2p_relic_inv") == null, "Salvaged and donated items removed from inventory_items")

	# Simulate cold reboot without any extra turn/autosave call
	_dispose_node(rift)
	tm.call("end_tactical_combat")
	gs.set("meta_progression", {})
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "WIPE-SALVAGE-REBOOT")
	sm.call("load_meta_progression")
	sm.call("apply_snapshot", sm.call("load_latest_snapshot") as Dictionary)

	_assert(guild_mgr.get_archive_shards() > 0 and archive_mgr.is_relic_donated("relic_chronicle_hookblade", gs), "Cold reboot retains shards and donated relic in profile_meta.json")
	_assert(gs.call("find_inventory_item", "inst_p2p_salvage_inv") == null, "Cold reboot does NOT resurrect salvaged inventory item from autosave.json")
	_assert(gs.call("find_inventory_item", "inst_p2p_relic_inv") == null, "Cold reboot does NOT resurrect donated inventory relic from autosave.json")
	_assert((gs.get("rift_pending_loot") as Array).is_empty(), "Cold reboot does NOT resurrect salvaged/donated items in rift_pending_loot")


func _test_cleared_floor_cold_reboot_resume() -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	sm.call("clear_active_run_autosave")
	sm.call("delete_meta_progression")
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "GNOL-P2P-FLOOR")

	# Floor 1 clear -> cold reboot -> Space & Enter behavior
	var rift1: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift1)
	rift1.start_rift_run("GNOL-P2P-FLOOR", 1)
	_clear_all_enemies_and_commit(rift1.get_pipeline(), tm)
	_assert(rift1.is_floor_cleared() and (gs.get("rift_pending_loot") as Array).size() == 1, "Clearing Floor 1 grants 1 pending loot and marks floor cleared")

	_dispose_node(rift1)
	var rift2: ArchiveRiftRun = _simulate_cold_reboot_into_rift(gs, sm, tm)
	_assert(rift2.get_current_floor() == 1 and rift2.is_floor_cleared(), "Cold reboot preserves _floor_cleared == true on Floor 1")
	_assert(ArenaWaveBuilder.count_living_enemies(rift2.get_pipeline().actors) == 0, "Cold reboot Floor 1 pipeline has 0 living enemies")
	_assert((gs.get("rift_pending_loot") as Array).size() == 1, "Cold reboot does NOT grant duplicate Floor 1 reward")
	rift2.complete_current_floor(true)
	_assert((gs.get("rift_pending_loot") as Array).size() == 1, "Direct complete_current_floor() is guarded when _floor_cleared is restored")

	_send_key(rift2, KEY_SPACE)
	_assert((gs.get("rift_pending_loot") as Array).size() == 1 and rift2.get_current_floor() == 2, "Space on cleared Floor 1 descends to Floor 2 without duplicate loot")
	_assert(not rift2.is_floor_cleared() and ArenaWaveBuilder.count_living_enemies(rift2.get_pipeline().actors) > 0, "Floor 2 spawns fresh living enemies")

	# Verify Enter on cleared Floor 1 cold reboot as well
	_dispose_node(rift2)
	sm.call("clear_active_run_autosave")
	gs.call("reset_run", "GNOL-P2P-ENTER")
	var rift_e1: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift_e1)
	rift_e1.start_rift_run("GNOL-P2P-ENTER", 1)
	_clear_all_enemies_and_commit(rift_e1.get_pipeline(), tm)
	_dispose_node(rift_e1)
	var rift_e2: ArchiveRiftRun = _simulate_cold_reboot_into_rift(gs, sm, tm)
	_send_key(rift_e2, KEY_ENTER)
	_assert(rift_e2.get_current_floor() == 2 and (gs.get("rift_pending_loot") as Array).size() == 1, "Enter on cleared Floor 1 cold reboot descends cleanly to Floor 2")

	# Waypoint Floor 3 clear -> cold reboot restores Waypoint prompt without duplicate loot
	rift_e2.load_floor(3)
	_clear_all_enemies_and_commit(rift_e2.get_pipeline(), tm)
	var pending_at_f3: int = (gs.get("rift_pending_loot") as Array).size()
	_assert(rift_e2.is_floor_cleared() and rift_e2.is_waypoint_prompt_open(), "Clearing Floor 3 opens Waypoint prompt")
	_dispose_node(rift_e2)

	var rift_wp: ArchiveRiftRun = _simulate_cold_reboot_into_rift(gs, sm, tm)
	_assert(rift_wp.get_current_floor() == 3 and rift_wp.is_floor_cleared(), "Cold reboot preserves Floor 3 cleared state")
	_assert(rift_wp.is_waypoint_prompt_open() and gs.call("get_top_modal") == &"waypoint_choice", "Cold reboot restores Waypoint prompt on Floor 3")
	_assert((gs.get("rift_pending_loot") as Array).size() == pending_at_f3, "Cold reboot on Floor 3 does not duplicate floor reward")
	_send_key(rift_wp, KEY_DOWN)
	_send_key(rift_wp, KEY_ENTER)
	_assert(not rift_wp.is_waypoint_prompt_open() and rift_wp.get_current_floor() == 4, "Restored Waypoint prompt descends cleanly to Floor 4")
	_dispose_node(rift_wp)
	tm.call("end_tactical_combat")
	sm.set("restored_from_disk", false)


func _clear_all_enemies_and_commit(pipe: CombatTurnPipeline, tm: Node) -> void:
	for aid: StringName in pipe.actors.keys():
		var actor: CombatActorState = pipe.actors[aid] as CombatActorState
		if actor != null and actor.team == &"enemy" and actor.alive:
			actor.hp = 0
			actor.alive = false
			pipe.grid.clear_occupant(actor.cell)
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})


func _simulate_cold_reboot_into_rift(gs: Node, sm: Node, tm: Node) -> ArchiveRiftRun:
	tm.call("end_tactical_combat")
	gs.set("meta_progression", {})
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", "WIPE-REBOOT")
	sm.call("load_meta_progression")
	sm.call("apply_snapshot", sm.call("load_latest_snapshot") as Dictionary)
	sm.set("restored_from_disk", true)
	var rift: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift)
	return rift


func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
