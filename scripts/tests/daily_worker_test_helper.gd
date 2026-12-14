class_name DailyWorkerTestHelper
extends RefCounted
## Helper test routines for test_daily_worker_e2e.gd (keeps every .gd <= 250 lines).

static func push_key(tree_root: Window, kc: Key, unicode_cp: int = 0) -> void:
	for is_pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.pressed = is_pressed; ev.keycode = kc; ev.physical_keycode = kc
		if is_pressed and unicode_cp > 0: ev.unicode = unicode_cp
		tree_root.push_input(ev)

static func push_text(tree_root: Window, text_str: String) -> void:
	for i: int in range(text_str.length()):
		var ch: String = text_str.substr(i, 1)
		var kc: Key = KEY_MINUS if ch == "-" else OS.find_keycode_from_string(ch.to_upper())
		push_key(tree_root, kc, ch.unicode_at(0))

static func clear_enemies(pipe: CombatTurnPipeline) -> void:
	for aid: StringName in pipe.actors.keys():
		var actor: CombatActorState = pipe.actors[aid] as CombatActorState
		if actor != null and actor.team == &"enemy" and actor.alive:
			actor.hp = 0; actor.alive = false; pipe.grid.clear_occupant(actor.cell)

static func run_modal_push_input_tests(suite: SceneTree, ac: Node, gs: Node, sm: Node, pc1_pid: String, pc1_rec: String) -> void:
	var tree_root: Window = suite.root
	for p: String in [AsyncClientHelper.IDENTITY_PATH, AsyncClientHelper.IDENTITY_TMP_PATH]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	ac.call("_reload_identity_from_disk")
	suite.call("_assert", str(ac.get("recovery_code")).is_empty() and str(ac.get("player_id")) != pc1_pid, "Fresh PC #2 starts unregistered with new player_id")
	var modal: DailyRunTerminalModal = (load("res://scenes/ui/daily_run_terminal_modal.tscn") as PackedScene).instantiate() as DailyRunTerminalModal
	modal.launch_on_start = false; tree_root.add_child(modal); await suite.process_frame
	gs.set("current_mode", 2)
	push_key(tree_root, KEY_T); await suite.process_frame
	suite.call("_assert", not modal.is_modal_open(), "T key blocked in HIDEOUT_BUILD mode")
	gs.set("current_mode", 0)
	push_key(tree_root, KEY_T)
	var auto_reg: Array = await suite.call("_await_signal", ac, &"player_registered", 2) as Array
	suite.call("_assert", modal.is_modal_open() and gs.call("get_top_modal") == DailyRunTerminalModal.MODAL_ID, "T key opens DailyRunTerminalModal via push_input")
	suite.call("_assert", auto_reg.size() >= 2 and bool(auto_reg[0]) and not str(ac.get("recovery_code")).is_empty(), "open_modal auto-registers unregistered player")
	modal.begin_recovery_edit(); await suite.process_frame
	suite.call("_assert", modal.is_editing_recovery() and tree_root.gui_get_focus_owner() == modal.get_recovery_input(), "Recovery edit mode focuses LineEdit")
	push_key(tree_root, KEY_TAB); await suite.process_frame
	suite.call("_assert", modal.is_editing_recovery() and tree_root.gui_get_focus_owner() == modal.get_recovery_input(), "Tab in recovery edit stays inside LineEdit")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not modal.is_editing_recovery() and modal.is_modal_open(), "1st Esc exits recovery edit without closing modal")
	suite.call("_assert", tree_root.gui_get_focus_owner() == modal.get_action_buttons()[2], "1st Esc restores focus to Claim Recovery button")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not modal.is_modal_open() and not bool(gs.call("is_paused")) and (gs.get("modal_stack") as Array).is_empty(), "2nd Esc closes modal cleanly")

	push_key(tree_root, KEY_T); await suite.process_frame
	modal.begin_recovery_edit(); await suite.process_frame
	push_text(tree_root, pc1_rec); await suite.process_frame
	suite.call("_assert", modal.get_recovery_input().text == pc1_rec, "Typed recovery code via push_input")
	push_key(tree_root, KEY_ENTER)
	var claim_res: Array = await suite.call("_await_signal", ac, &"player_registered", 2) as Array
	suite.call("_assert", not modal.is_editing_recovery() and modal.is_modal_open(), "1st Enter in LineEdit submits recovery claim")
	suite.call("_assert", claim_res.size() >= 2 and bool(claim_res[0]) and str(ac.get("player_id")) == pc1_pid, "Cross-PC claim via Enter adopted PC #1 player_id")
	var id_disk: Dictionary = AsyncClientHelper.parse_json_object(FileAccess.get_file_as_string(AsyncClientHelper.IDENTITY_PATH))
	suite.call("_assert", str(id_disk.get("player_id", "")) == pc1_pid and str(id_disk.get("device_token", "")) == str(ac.get("device_token")), "Cross-PC recovery persisted recovered player_id to player_identity.json")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	modal.queue_free(); await suite.process_frame
	sm.call("clear_active_run_autosave")
static func run_archive_rift_daily_tests(suite: SceneTree, ac: Node, gs: Node, sm: Node, tm: Node, daily_info: Dictionary) -> void:
	var tree_root: Window = suite.root
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); sm.set("restored_from_disk", false)
	DailyRunSession.start_daily_run(gs, daily_info, sm)
	var rift1: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	tree_root.add_child(rift1); await suite.process_frame
	clear_enemies(rift1.get_pipeline()); tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
	suite.call("_assert", rift1.is_floor_cleared(), "Floor 1 cleared in ArchiveRiftRun Daily Run")
	push_key(tree_root, KEY_SPACE); await suite.process_frame
	suite.call("_assert", rift1.get_current_floor() == 2 and not rift1.is_floor_cleared(), "Descend to Floor 2 resets _floor_cleared")
	var snap_f2: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	rift1.queue_free(); await suite.process_frame

	tm.call("end_tactical_combat"); DailyRunSession.clear_active_run(); gs.call("reset_run", "WIPE-F2")
	sm.call("apply_snapshot", snap_f2); sm.set("restored_from_disk", true)
	var rift2: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	tree_root.add_child(rift2); await suite.process_frame
	var f2_living: int = ArenaWaveBuilder.count_living_enemies(rift2.get_pipeline().actors) if rift2.get_pipeline() != null else 0
	suite.call("_assert", rift2.get_current_floor() == 2 and not rift2.is_floor_cleared() and f2_living > 0, "Cold reboot after Floor 2 descend preserves living Floor 2 combat")

	rift2.load_floor(3); clear_enemies(rift2.get_pipeline())
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
	suite.call("_assert", rift2.is_waypoint_prompt_open(), "Floor 3 clear opens Waypoint prompt")
	push_key(tree_root, KEY_ENTER); await suite.process_frame
	var wp_state: Dictionary = DailyRunSession.export_snapshot_state()
	suite.call("_assert", rift2.is_run_extracted() and str(wp_state.get("outcome", "")) == "RETIRED" and bool(wp_state.get("submitted", false)), "Floor 3 Waypoint Extract finalizes Daily Run as RETIRED")
	suite.call("_assert", not bool(sm.call("has_snapshot")), "Floor 3 Daily RETIRED clears autosave.json")
	var post_ext_wp: Dictionary = rift2.choose_waypoint_option(1)
	suite.call("_assert", post_ext_wp.is_empty() and rift2.get_current_floor() == 3, "choose_waypoint_option ignored after _run_extracted")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not bool(sm.call("has_snapshot")), "Esc pause after Daily RETIRED does not recreate autosave.json")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	sm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	suite.call("_assert", not bool(sm.call("has_snapshot")), "WM_CLOSE_REQUEST after Daily RETIRED does not recreate autosave.json")
	rift2.queue_free(); await suite.process_frame

	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); sm.set("restored_from_disk", false)
	DailyRunSession.start_daily_run(gs, daily_info, sm)
	suite.call("_assert", not bool(tm.get("run_ended")), "start_daily_run clears TurnManager.run_ended")
	var rift3: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	tree_root.add_child(rift3); await suite.process_frame
	var player: CombatActorState = rift3.get_pipeline().get_player()
	player.hp = 0; player.alive = false
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
	var def_state: Dictionary = DailyRunSession.export_snapshot_state()
	var turn_at_defeat: int = int(gs.get("current_turn"))
	suite.call("_assert", str(def_state.get("outcome", "")) == "DEFEATED" and not bool(sm.call("has_snapshot")), "DEFEATED clears autosave.json immediately")
	sm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	sm.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	suite.call("_assert", not bool(sm.call("has_snapshot")), "WM_CLOSE_REQUEST / FOCUS_OUT after DEFEATED does not recreate autosave.json")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not bool(sm.call("has_snapshot")), "Esc pause after DEFEATED does not recreate autosave.json")
	tm.call("set_paused", false)
	push_key(tree_root, KEY_SPACE); await suite.process_frame
	suite.call("_assert", int(gs.get("current_turn")) == turn_at_defeat, "Post-DEFEATED Space does not advance turns")
	rift3.queue_free(); await suite.process_frame

	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); sm.set("restored_from_disk", false)
	DailyRunSession.start_daily_run(gs, daily_info, sm)
	var rift4: ArchiveRiftRun = (load("res://scenes/main/archive_rift_run.tscn") as PackedScene).instantiate() as ArchiveRiftRun
	tree_root.add_child(rift4); await suite.process_frame
	rift4.load_floor(5); clear_enemies(rift4.get_pipeline())
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
	var vic_state: Dictionary = DailyRunSession.export_snapshot_state()
	suite.call("_assert", str(vic_state.get("outcome", "")) == "VICTORY" and not bool(sm.call("has_snapshot")), "VICTORY clears autosave.json immediately")
	push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	push_key(tree_root, KEY_F5); await suite.process_frame
	sm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	suite.call("_assert", not bool(sm.call("has_snapshot")), "Esc pause, F5, and WM_CLOSE_REQUEST after VICTORY do not recreate autosave.json")
	tm.call("set_paused", false)
	rift4.queue_free(); await suite.process_frame
	DailyRunSession.clear_active_run(); tm.call("end_tactical_combat"); ac.get("offline_queue").clear()
static func run_post_end_transition_tests(suite: SceneTree, gs: Node, sm: Node, tm: Node, daily_info: Dictionary) -> void:
	var tree_root: Window = suite.root
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); sm.set("restored_from_disk", false)
	DailyRunSession.start_daily_run(gs, daily_info, sm)
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn")
	await suite.process_frame; await suite.process_frame
	var rift_v: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	suite.call("_assert", rift_v != null, "Post-end test 1 booted ArchiveRiftRun via change_scene_to_file")
	if rift_v != null:
		rift_v.load_floor(5); clear_enemies(rift_v.get_pipeline())
		tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
		suite.call("_assert", bool(tm.get("run_ended")) and not bool(sm.call("has_snapshot")) and not (gs.get("rift_pending_loot") as Array).is_empty(), "Daily VICTORY sets run_ended=true, clears autosave, and holds Floor 5 pending loot")
	suite.change_scene_to_file("res://scenes/main/personal_hideout.tscn")
	await suite.process_frame; await suite.process_frame
	var hideout_v: PersonalHideout = suite.current_scene as PersonalHideout
	suite.call("_assert", hideout_v != null and not bool(tm.get("run_ended")) and tm.get("active_pipeline") == null, "Post-VICTORY -> PersonalHideout resets run_ended=false and clears active_pipeline")
	push_key(tree_root, KEY_F5); await suite.process_frame
	var f5_snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	suite.call("_assert", bool(sm.call("has_snapshot")) and str(f5_snap.get("mode", "")) == "EXPLORATION" and not f5_snap.has("combat_snapshot"), "PersonalHideout F5 writes clean EXPLORATION autosave after VICTORY")
	sm.call("clear_active_run_autosave")
	var pcell: Vector2i = gs.get("player_cell") as Vector2i
	var move_kc: Key = KEY_W if hideout_v != null and hideout_v.grid_manager.is_cell_walkable(pcell + GridCoords.DIR_NORTH) else KEY_SPACE
	push_key(tree_root, move_kc); await suite.process_frame
	var move_snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	suite.call("_assert", bool(sm.call("has_snapshot")) and str(move_snap.get("mode", "")) == "EXPLORATION" and not move_snap.has("combat_snapshot"), "PersonalHideout movement writes clean EXPLORATION autosave after VICTORY")
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn")
	await suite.process_frame; await suite.process_frame
	var rift_after_vic: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	var p_after_vic: CombatActorState = rift_after_vic.get_pipeline().get_player() if rift_after_vic != null and rift_after_vic.get_pipeline() != null else null
	suite.call("_assert", rift_after_vic != null and rift_after_vic.get_current_floor() == 1 and (gs.get("rift_pending_loot") as Array).is_empty() and (gs.get("inventory_items") as Array).is_empty() and p_after_vic != null and p_after_vic.alive and not bool(tm.get("run_ended")), "ArchiveRiftRun after Daily VICTORY -> PersonalHideout boots Floor 1 with empty loot")

	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run(); gs.call("reset_run", "NON-DAILY-DEF")
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn")
	await suite.process_frame; await suite.process_frame
	var rift_d: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	if rift_d != null and rift_d.get_pipeline() != null:
		clear_enemies(rift_d.get_pipeline()); tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
		push_key(tree_root, KEY_SPACE); await suite.process_frame
		suite.call("_assert", rift_d.get_current_floor() == 2 and not (gs.get("rift_pending_loot") as Array).is_empty() and not (gs.get("inventory_items") as Array).is_empty(), "Non-Daily cleared F1 and descended to F2 with pending & inventory loot")
		var p_dead: CombatActorState = rift_d.get_pipeline().get_player()
		p_dead.hp = 0; p_dead.alive = false
		tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
		suite.call("_assert", bool(tm.get("run_ended")) and tm.get("active_pipeline") != null, "Non-Daily F2 DEFEATED leaves run_ended=true and active_pipeline before transition")
		push_key(tree_root, KEY_ESCAPE); await suite.process_frame; gs.call("push_modal", &"test_stale_modal")
		suite.call("_assert", suite.paused and bool(gs.call("is_paused")) and not (gs.get("modal_stack") as Array).is_empty(), "PauseModal + modal_stack active before PersonalHideout transition")
	suite.change_scene_to_file("res://scenes/main/personal_hideout.tscn")
	await suite.process_frame; await suite.process_frame
	suite.call("_assert", suite.current_scene is PersonalHideout and not suite.paused and not bool(gs.call("is_paused")) and (gs.get("modal_stack") as Array).is_empty(), "Paused -> PersonalHideout clears tree.paused, GameState.is_paused(), and modal_stack")
	suite.call("_assert", not bool(tm.get("run_ended")) and tm.get("active_pipeline") == null and (gs.get("combat_snapshot") as Dictionary).is_empty(), "Post-DEFEATED -> PersonalHideout clears run_ended, active_pipeline, and combat_snapshot")
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn")
	await suite.process_frame; await suite.process_frame
	var rift_fresh: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	var fresh_p: CombatActorState = rift_fresh.get_pipeline().get_player() if rift_fresh != null and rift_fresh.get_pipeline() != null else null
	suite.call("_assert", rift_fresh != null and rift_fresh.get_current_floor() == 1 and (gs.get("rift_pending_loot") as Array).is_empty() and (gs.get("inventory_items") as Array).is_empty() and fresh_p != null and fresh_p.alive and fresh_p.hp > 0 and not bool(tm.get("run_ended")), "ArchiveRiftRun after F2 DEFEATED -> PersonalHideout boots Floor 1 with empty loot & alive player")

	if fresh_p != null:
		fresh_p.hp = 0; fresh_p.alive = false
		tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
		push_key(tree_root, KEY_ESCAPE); await suite.process_frame; gs.call("push_modal", &"test_ow_modal")
	suite.change_scene_to_file("res://scenes/main/overworld_expedition.tscn")
	await suite.process_frame; await suite.process_frame
	suite.call("_assert", suite.current_scene is OverworldExpedition and not suite.paused and not bool(gs.call("is_paused")) and (gs.get("modal_stack") as Array).is_empty() and not bool(tm.get("run_ended")) and tm.get("active_pipeline") == null, "Paused Post-DEFEATED -> OverworldExpedition clears pause, modal_stack, run_ended, and active_pipeline")
	push_key(tree_root, KEY_F5); await suite.process_frame
	var ow_snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	suite.call("_assert", bool(sm.call("has_snapshot")) and str(ow_snap.get("mode", "")) == "EXPLORATION" and not ow_snap.has("combat_snapshot"), "OverworldExpedition F5 writes clean EXPLORATION autosave after DEFEATED")
	if suite.current_scene != null: suite.current_scene.queue_free(); suite.current_scene = null; await suite.process_frame
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run()

static func run_midrun_isolation_tests(suite: SceneTree, gs: Node, sm: Node, tm: Node, daily_info: Dictionary) -> void:
	var tree_root: Window = suite.root
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run()
	DailyRunSession.start_daily_run(gs, daily_info, sm)
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn")
	await suite.process_frame; await suite.process_frame
	var r1: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	if r1 != null and r1.get_pipeline() != null:
		clear_enemies(r1.get_pipeline()); tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
		push_key(tree_root, KEY_SPACE); await suite.process_frame
	suite.call("_assert", not bool(tm.get("run_ended")) and DailyRunSession.is_active_for_run(gs) and int(gs.get("rift_floor")) == 2, "Mid-run Daily F2 active before PersonalHideout transition")
	suite.change_scene_to_file("res://scenes/main/personal_hideout.tscn")
	await suite.process_frame; await suite.process_frame
	suite.call("_assert", suite.current_scene is PersonalHideout and tm.get("active_pipeline") == null and not DailyRunSession.is_active_for_run(gs) and DailyRunSession.export_snapshot_state().is_empty() and not bool(sm.get("restored_from_disk")) and int(gs.get("rift_floor")) == 1 and (gs.get("rift_pending_loot") as Array).is_empty(), "Mid-run -> PersonalHideout clears DailyRunSession, restored_from_disk, active_pipeline, and rift state")
	tm.call("set_paused", true); gs.call("push_modal", &"stale_rift_modal")
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn")
	await suite.process_frame; await suite.process_frame
	var r2: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	suite.call("_assert", r2 != null and not suite.paused and not bool(gs.call("is_paused")) and (gs.get("modal_stack") as Array).is_empty() and r2.get_current_floor() == 1 and not DailyRunSession.is_active_for_run(gs), "Paused+modal -> ArchiveRiftRun clears pause & modal_stack and boots clean Floor 1")
	DailyRunSession.start_daily_run(gs, daily_info, sm); sm.set("restored_from_disk", true)
	suite.change_scene_to_file("res://scenes/main/overworld_expedition.tscn")
	await suite.process_frame; await suite.process_frame
	suite.call("_assert", suite.current_scene is OverworldExpedition and DailyRunSession.export_snapshot_state().is_empty() and not bool(sm.get("restored_from_disk")) and tm.get("active_pipeline") == null, "Mid-run -> OverworldExpedition clears DailyRunSession, restored_from_disk, and active_pipeline")
	if suite.current_scene != null: suite.current_scene.queue_free(); suite.current_scene = null; await suite.process_frame
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run()

static func run_bidirectional_combat_isolation_tests(suite: SceneTree, gs: Node, sm: Node, tm: Node) -> void:
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run(); gs.call("reset_run", "NON-DAILY-F1-BLEED")
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn"); await suite.process_frame; await suite.process_frame
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
	suite.call("_assert", int(gs.get("rift_floor")) == 1 and (gs.get("rift_pending_loot") as Array).is_empty() and not bool(tm.get("run_ended")) and int(gs.get("current_turn")) == 1, "Non-Daily ArchiveRiftRun F1 live at turn 1")
	suite.change_scene_to_file("res://scenes/main/phase1_combat_arena.tscn"); await suite.process_frame; await suite.process_frame
	var arena: Phase1CombatArena = suite.current_scene as Phase1CombatArena
	suite.call("_assert", arena != null and int(gs.get("current_turn")) == 0 and arena.get_turn_count() == 0 and arena.get_pipeline() != null and arena.get_pipeline().origin_scene == &"phase1_combat_arena", "Non-Daily ArchiveRiftRun F1 -> Phase1CombatArena boots fresh at turn 0")
	tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST}); tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
	suite.call("_assert", int(gs.get("current_turn")) == 2 and not bool(tm.get("run_ended")), "Live Phase1CombatArena at turn 2 before ArchiveRiftRun transition")
	suite.change_scene_to_file("res://scenes/main/archive_rift_run.tscn"); await suite.process_frame; await suite.process_frame
	var rift: ArchiveRiftRun = suite.current_scene as ArchiveRiftRun
	suite.call("_assert", rift != null and int(gs.get("current_turn")) == 0 and rift.get_current_floor() == 1 and rift.get_pipeline() != null and rift.get_pipeline().origin_scene == &"archive_rift_run", "Live Phase1CombatArena -> ArchiveRiftRun boots fresh Floor 1 at turn 0")
	if suite.current_scene != null: suite.current_scene.queue_free(); suite.current_scene = null; await suite.process_frame
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run()
static func run_env_kill_regression_tests(suite: SceneTree) -> void:
	var rep_dict: Dictionary = {"killed_enemies": [{"actor_id": "enemy_1", "def_id": "enemy_briar_charger"}, {"actor_id": "enemy_2", "def_id": "enemy_peat_sludge"}, {"actor_id": "enemy_3", "def_id": "enemy_ash_wisp"}], "events": [{"type": "lightning_hit", "actor_id": "enemy_1", "damage": 1}, {"type": "oil_ignited", "actor_id": "enemy_2", "damage": 2}, {"type": "env_fire_damage", "actor_id": "enemy_3", "amount": 1}, {"type": "lightning_hit", "actor_id": "enemy_alive", "damage": 1}, {"type": "lightning_hit", "actor_id": "player", "damage": 1}]}
	suite.call("_assert", DailyRunSession._count_env_kills(rep_dict) == 3, "_count_env_kills counts Dictionary actor_id across lightning_hit, oil_ignited, env_fire_damage")
	var rep_str: Dictionary = {"killed_enemies": ["enemy_s1", &"enemy_s2"], "events": [{"type": "actor_element_hit", "actor_id": "enemy_s1"}, {"type": "oil_ignited", "actor_id": "enemy_s2"}]}
	suite.call("_assert", DailyRunSession._count_env_kills(rep_str) == 2, "_count_env_kills tolerates String/StringName entries in killed_enemies")
