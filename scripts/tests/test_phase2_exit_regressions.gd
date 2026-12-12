extends SceneTree
## Phase 2 Exit Gate Iteration 3 regression suite (real root.push_input + cold-reboot):
## 1. RiftRunHud Waypoint modal keyboard focus/selection sync (KEY_S/KEY_DOWN + KEY_ENTER -> Floor 4).
## 2. Post-Waypoint extraction single salvage/donate across inventory_items, rift_pending_loot, banked_loot_stash.
## 3. GameState.drop_inventory_item() (I -> X) clears rift_pending_loot & syncs autosave without erasing stash.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_reset_all_state("GNOL-P2E-INIT")

	_test_waypoint_real_push_input_navigation()
	_test_post_waypoint_double_salvage_and_donate_blocked()
	_test_drop_inventory_item_clears_pending_and_syncs_autosave()

	_assert(_assertions_passed >= 25, "Expected >= 25 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_phase2_exit_regressions.gd: %d assertions passed." % _assertions_passed)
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


func _test_waypoint_real_push_input_navigation() -> void:
	_reset_all_state("GNOL-P2E-WP")
	var tm: Node = root.get_node("TurnManager")
	var rift1: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift1)
	rift1.start_rift_run("GNOL-P2E-WP", 3)
	_clear_all_enemies_and_commit(rift1.get_pipeline(), tm)
	_assert(rift1.is_waypoint_prompt_open() and rift1.get_selected_waypoint_option() == 0, "Waypoint F3 opens with option 0 selected")

	_push_key(KEY_S)
	_assert(rift1.get_selected_waypoint_option() == 1, "root.push_input KEY_S syncs selected option to 1 (Descend)")
	var foc_desc: Control = root.gui_get_focus_owner()
	_assert(foc_desc is Button and (foc_desc as Button).text.contains("Descend"), "GUI focus moved to Descend button on KEY_S")

	_push_key(KEY_W)
	_assert(rift1.get_selected_waypoint_option() == 0, "root.push_input KEY_W syncs selected option back to 0 (Extract)")

	_dispose_node(rift1)
	var rift2: ArchiveRiftRun = _simulate_cold_reboot_into_rift()
	_assert(rift2.get_current_floor() == 3 and rift2.is_waypoint_prompt_open(), "Cold reboot restores Waypoint prompt on F3")
	_push_key(KEY_DOWN)
	_assert(rift2.get_selected_waypoint_option() == 1, "Cold-booted Waypoint KEY_DOWN syncs selected option to 1")
	_push_key(KEY_ENTER)
	_assert(not rift2.is_waypoint_prompt_open(), "KEY_ENTER closes cold-booted Waypoint modal")
	_assert(rift2.get_current_floor() == 4 and not rift2.is_run_extracted(), "KEY_DOWN + KEY_ENTER on F3 descends to Floor 4 without extracting")
	_dispose_node(rift2)

	# Also verify VIM_HJKL KEY_J + KEY_ENTER descends to Floor 4
	_reset_all_state("GNOL-P2E-VIM")
	root.get_node("InputManager").call("set_preset", &"VIM_HJKL")
	var rift_vim: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift_vim)
	rift_vim.start_rift_run("GNOL-P2E-VIM", 3)
	_clear_all_enemies_and_commit(rift_vim.get_pipeline(), tm)
	_push_key(KEY_J)
	_assert(rift_vim.get_selected_waypoint_option() == 1, "VIM_HJKL KEY_J syncs selected option to 1")
	_push_key(KEY_ENTER)
	_assert(rift_vim.get_current_floor() == 4 and not rift_vim.is_run_extracted(), "VIM_HJKL KEY_J + KEY_ENTER descends to Floor 4")
	_dispose_node(rift_vim)
	root.get_node("InputManager").call("set_preset", &"STANDARD_WASD")
	tm.call("end_tactical_combat")


func _test_post_waypoint_double_salvage_and_donate_blocked() -> void:
	_reset_all_state("GNOL-P2E-SALV")
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var bus: Node = root.get_node("EventBus")
	var th: Node = root.get_node("TranslationHelper")

	var rift: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift)
	rift.start_rift_run("GNOL-P2E-SALV", 3)
	_clear_all_enemies_and_commit(rift.get_pipeline(), tm)
	_push_key(KEY_ENTER)
	_assert(rift.is_run_extracted() and not rift.is_waypoint_prompt_open(), "Extract at F3 Waypoint succeeds")
	_assert((gs.get("inventory_items") as Array).size() == 1 and WaypointExtractor.get_banked_count(gs) == 1, "Post-extract has 1 item in inventory and 1 in banked stash")

	var modal: RunesmithModal = (load("res://scenes/ui/runesmith_modal.tscn") as PackedScene).instantiate() as RunesmithModal
	root.add_child(modal)
	var mgr: GuildHallManager = sm.call("get_guild_hall_manager") as GuildHallManager
	_push_key(KEY_G)
	_assert(modal.is_modal_open(), "KEY_G opens RunesmithModal")
	_push_key(KEY_X)
	var shards_once: int = mgr.get_archive_shards()
	var gold_once: int = mgr.get_guild_gold()
	_assert(shards_once > 0 and gold_once > 0, "First X salvage grants Archive Shards and Guild Gold")
	_assert((gs.get("inventory_items") as Array).is_empty() and WaypointExtractor.get_banked_count(gs) == 0, "First X salvage clears BOTH inventory_items and banked_loot_stash")
	_assert(mgr.collect_craftable_items().is_empty(), "No duplicate craftable entry remains after post-Waypoint salvage")
	_push_key(KEY_X)
	_assert(mgr.get_archive_shards() == shards_once and mgr.get_guild_gold() == gold_once, "Second X cannot double-salvage extracted item")
	_push_key(KEY_ESCAPE)
	_dispose_node(modal)

	var eq_test: ItemInstance = LootGenerator.new(true).generate_item(DeterministicRNG.new("GNOL-P2E-EQ"), 3, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	eq_test.instance_id = "inst_p2e_eq_block"
	gs.call("add_inventory_item", eq_test)
	gs.call("add_rift_pending_loot", eq_test)
	gs.call("equip_inventory_item", "inst_p2e_eq_block")
	WaypointExtractor.extract_and_bank(gs, sm, 3)
	_assert(not bool(mgr.salvage_item(eq_test).get("ok", true)), "Equipped item cannot be salvaged even if also in banked_loot_stash")
	_assert(gs.call("get_equipped_item", &"weapon") == eq_test and WaypointExtractor.get_banked_count(gs) == 1, "Rejected salvage preserves equipped item and stash")
	gs.call("unequip_slot", &"weapon")
	_assert(bool(mgr.salvage_item(eq_test).get("ok", false)) and (gs.get("inventory_items") as Array).is_empty() and WaypointExtractor.get_banked_count(gs) == 0, "Unequipped post-Waypoint item salvages cleanly from both inventory and stash")

	# Post-cold-reboot relic donation removes distinct ItemInstance objects across inventory & stash
	var hook: ItemInstance = LootGenerator.new(true).generate_item(DeterministicRNG.new("GNOL-P2E-HOOK"), 7, &"RELIC", &"weapon", &"item_chronicle_hookblade")
	hook.instance_id = "inst_p2e_wp_relic"
	gs.call("add_inventory_item", hook)
	gs.call("add_rift_pending_loot", hook)
	WaypointExtractor.extract_and_bank(gs, sm, 3)
	_dispose_node(rift)
	var rift_reb: ArchiveRiftRun = _simulate_cold_reboot_into_rift()
	var archive_mgr: RelicArchiveManager = sm.call("get_relic_archive_manager") as RelicArchiveManager
	var don_res: Dictionary = archive_mgr.donate_relic("relic_chronicle_hookblade", gs, sm, bus, th)
	_assert(bool(don_res.get("ok", false)), "Post-reboot relic donation succeeds")
	_assert((gs.get("inventory_items") as Array).is_empty() and WaypointExtractor.get_banked_count(gs) == 0, "Donating post-Waypoint relic clears both inventory_items and banked_loot_stash")
	_dispose_node(rift_reb)
	var rift_reb2: ArchiveRiftRun = _simulate_cold_reboot_into_rift()
	_assert((gs.get("inventory_items") as Array).is_empty() and WaypointExtractor.get_banked_count(gs) == 0, "Second cold reboot keeps donated relic cleared from autosave and profile_meta")
	_dispose_node(rift_reb2)
	tm.call("end_tactical_combat")


func _test_drop_inventory_item_clears_pending_and_syncs_autosave() -> void:
	_reset_all_state("GNOL-P2E-DROP")
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")

	var rift: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	root.add_child(rift)
	rift.start_rift_run("GNOL-P2E-DROP", 1)
	_clear_all_enemies_and_commit(rift.get_pipeline(), tm)
	_assert((gs.get("inventory_items") as Array).size() == 1 and (gs.get("rift_pending_loot") as Array).size() == 1, "F1 clear grants 1 inventory and 1 pending item")

	var inv_modal: InventoryModal = (load("res://scenes/ui/inventory_modal.tscn") as PackedScene).instantiate() as InventoryModal
	root.add_child(inv_modal)
	_push_key(KEY_I)
	_assert(inv_modal.is_modal_open(), "KEY_I opens InventoryModal")
	_push_key(KEY_X)
	_assert((gs.get("inventory_items") as Array).is_empty() and (gs.get("rift_pending_loot") as Array).is_empty(), "I -> X clears both inventory_items and rift_pending_loot")
	_push_key(KEY_ESCAPE)
	_dispose_node(inv_modal)
	_dispose_node(rift)

	var rift_reb: ArchiveRiftRun = _simulate_cold_reboot_into_rift()
	_assert((gs.get("inventory_items") as Array).is_empty() and (gs.get("rift_pending_loot") as Array).is_empty(), "Cold reboot does NOT resurrect dropped item from autosave.json")
	_dispose_node(rift_reb)

	# Dropping an already-banked item from run inventory preserves banked_loot_stash
	var extra: ItemInstance = LootGenerator.new(true).generate_item(DeterministicRNG.new("GNOL-P2E-BANK"), 3, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	extra.instance_id = "inst_p2e_banked_keep"
	gs.call("add_inventory_item", extra)
	gs.call("add_rift_pending_loot", extra)
	WaypointExtractor.extract_and_bank(gs, sm, 3)
	_assert(bool(gs.call("drop_inventory_item", "inst_p2e_banked_keep")), "Dropping already-banked item from run inventory succeeds")
	_assert((gs.get("inventory_items") as Array).is_empty() and WaypointExtractor.get_banked_count(gs) == 1, "Dropping from run inventory preserves already-banked stash item")
	tm.call("end_tactical_combat")
	sm.set("restored_from_disk", false)


func _reset_all_state(seed_text: String) -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	tm.call("set_paused", false)
	tm.call("end_tactical_combat")
	im.call("set_preset", &"STANDARD_WASD")
	sm.call("clear_active_run_autosave")
	sm.call("delete_meta_progression")
	gs.call("clear_banked_loot_stash")
	gs.call("reset_run", seed_text)


func _clear_all_enemies_and_commit(pipe: CombatTurnPipeline, tm: Node) -> void:
	for aid: StringName in pipe.actors.keys():
		var actor: CombatActorState = pipe.actors[aid] as CombatActorState
		if actor != null and actor.team == &"enemy" and actor.alive:
			actor.hp = 0
			actor.alive = false
			pipe.grid.clear_occupant(actor.cell)
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})


func _simulate_cold_reboot_into_rift() -> ArchiveRiftRun:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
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


func _push_key(keycode: Key) -> void:
	for is_pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.pressed = is_pressed
		ev.keycode = keycode
		ev.physical_keycode = keycode
		root.push_input(ev)


func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
