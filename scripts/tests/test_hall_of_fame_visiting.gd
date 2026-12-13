extends SceneTree
## Headless E2E test for P3-T6: HallOfFameGallery, HallOfFameModal, share_code Hideout Visiting & 1/day Commendation.

var _failures: PackedStringArray = PackedStringArray()
var _assertions: int = 0
var _started: bool = false
var _server_pid: int = -1
var _sig_done: bool = false
var _sig_args: Array = []


func _process(_delta: float) -> bool:
	if _started: return false
	_started = true; _run_suite(); return false


func _assert(cond: bool, msg: String) -> void:
	if cond: _assertions += 1
	else: _failures.append(msg)


func _run_suite() -> void:
	var sm: Node = root.get_node("SaveManager"); var gs: Node = root.get_node("GameState")
	var tm: Node = root.get_node("TurnManager"); var im: Node = root.get_node("InputManager")
	var ac: Node = root.get_node("AsyncClient")
	tm.call("set_paused", false); im.call("set_preset", &"STANDARD_WASD"); _clear_files(ac, sm)
	var url: String = _boot_local_worker()
	_assert(not url.is_empty(), "Local Worker + D1 harness booted on ephemeral port: " + url)
	if not url.is_empty():
		ac.call("configure_endpoint", url)
		var fixtures: Dictionary = await _seed_live_fixtures(ac, gs)
		var host_code: String = str(fixtures.get("host_code", ""))
		var host_pid: String = str(fixtures.get("host_pid", ""))
		_assert(host_code.begins_with("GNOL-") and host_code != "GNOL-ARCH-0001", "Host A published live hideout share_code: " + host_code)
		await HallOfFameTestHelper.run_gallery_tests(self, host_code)
		await HallOfFameTestHelper.run_modal_tests(self, ac, gs, host_code)

		AsyncVisitorController.queue_visit_and_enter(root, host_code, {}, "res://scenes/main/hall_of_fame_gallery.tscn")
		await process_frame; await process_frame
		var hideout: PersonalHideout = current_scene as PersonalHideout
		_assert(hideout != null, "queue_visit_and_enter transitioned cleanly to PersonalHideout")
		if hideout != null:
			if not hideout.is_visiting():
				await _await_signal(hideout.get_visitor_controller(), &"visit_state_changed", 2)
			await HallOfFameTestHelper.run_visit_readonly_and_offline_tests(self, ac, gs, hideout, host_code)
			await _test_challenger_regressions(ac, gs, hideout, host_code, url)
			await _test_self_commend_and_pause_hof(ac, gs, hideout, host_code, host_pid)
	if current_scene != null: current_scene.queue_free(); current_scene = null; await process_frame; await process_frame
	_stop_local_worker(); _clear_files(ac, sm)
	_assert(_assertions >= 40, "Expected >= 40 assertions, got %d" % _assertions)
	if _failures.is_empty(): print("[PASS] test_hall_of_fame_visiting.gd: %d assertions passed." % _assertions); quit(0)
	else:
		for f: String in _failures: push_error("[FAIL] " + f)
		quit(1)


func _seed_live_fixtures(ac: Node, gs: Node) -> Dictionary:
	var reg: ResourceRegistry = ResourceRegistry.new(); reg.load_all()
	ac.call("fetch_daily_seed")
	var d_res: Array = await _await_signal(ac, &"daily_challenge_received", 2)
	var d_info: Dictionary = d_res[0] as Dictionary if not d_res.is_empty() and d_res[0] is Dictionary else {}
	var seed_date: String = str(d_info.get("seed_date", Time.get_date_string_from_system(true)))
	var seed_str: String = str(d_info.get("seed_string", "GNOL-DAILY-%s" % seed_date))
	var host_put: Dictionary = HallOfFameTestHelper.build_host_hideout_put("plr_hof_host_a", reg)

	# Host A: Register, submit all 3 categories & publish hideout
	var tok_a: String = "a".repeat(64)
	_set_identity(ac, "plr_hof_host_a", tok_a)
	ac.call("register_player", "ArchivistLyra", "QUEST_TITLE_STORM_ARCHIVIST", host_put["owner_showcase"], "")
	await _await_signal(ac, &"player_registered", 2)
	await _submit_all_cats(ac, "plr_hof_host_a", seed_date, seed_str, host_put["owner_showcase"] as Dictionary, 11800, 5, 26)
	ac.call("publish_hideout", host_put)
	var pub_res: Array = await _await_signal(ac, &"hideout_published", 2)
	var host_code: String = str(pub_res[1]) if pub_res.size() >= 2 and bool(pub_res[0]) else ""

	# Host B & Host C
	var sc_b: Dictionary = {"player_id": "plr_hof_host_b", "display_name": "ScholarMira", "active_dye_palette_id": "dye_celestial_mint", "equipped_cosmetics": {"body": "cosmetic_body_scholar_robe", "hat": "cosmetic_hat_laurel_circlet"}}
	_set_identity(ac, "plr_hof_host_b", "b".repeat(64))
	ac.call("register_player", "ScholarMira", "TITLE_NOVICE_ARCHIVIST", sc_b, "")
	await _await_signal(ac, &"player_registered", 2)
	await _submit_all_cats(ac, "plr_hof_host_b", seed_date, seed_str, sc_b, 9900, 5, 31)

	var sc_c: Dictionary = {"player_id": "plr_hof_host_c", "display_name": "WardenKael", "active_dye_palette_id": "dye_guild_classic", "equipped_cosmetics": {"body": "cosmetic_body_ranger_garb", "hat": "cosmetic_hat_brass_goggles"}}
	_set_identity(ac, "plr_hof_host_c", "c".repeat(64))
	ac.call("register_player", "WardenKael", "TITLE_NOVICE_ARCHIVIST", sc_c, "")
	await _await_signal(ac, &"player_registered", 2)
	await _submit_all_cats(ac, "plr_hof_host_c", seed_date, seed_str, sc_c, 8500, 5, 34)

	# Visitor V
	var sc_v: Dictionary = TransmogProfile.build_showcase_payload(gs, reg); sc_v["player_id"] = "plr_hof_visitor"
	_set_identity(ac, "plr_hof_visitor", "d".repeat(64))
	ac.call("register_player", "VisitorFen", "TITLE_NOVICE_ARCHIVIST", sc_v, "")
	await _await_signal(ac, &"player_registered", 2)
	return {"host_code": host_code, "host_pid": "plr_hof_host_a"}


func _submit_all_cats(ac: Node, pid: String, sdate: String, sstr: String, sc: Dictionary, score: int, floors: int, turns: int) -> void:
	for cat: String in ["DAILY_SEED", "ENDLESS_RIFT", "RELIC_MASTERY"]:
		var body: Dictionary = {
			"player_id": pid, "category": cat, "seed_string": sstr if cat == "DAILY_SEED" else "GNOL-%s-%s" % [cat, pid],
			"ruleset_version": "v1.0.0", "score": score, "floors_cleared": floors, "total_turns": turns,
			"damage_taken": 1, "environmental_kills": 3, "outcome": "VICTORY",
			"turn_log_checksum": "e5".repeat(32), "turn_digest": [{"floor": 1, "turns": turns, "score": score, "hash8": "e5e5e5e5"}],
			"showcase": sc,
		}
		if cat == "DAILY_SEED": body["seed_date"] = sdate
		ac.call("submit_run", body)
		await _await_signal(ac, &"run_submitted", 2)


func _test_self_commend_and_pause_hof(ac: Node, gs: Node, hideout: PersonalHideout, host_code: String, host_pid: String) -> void:
	var vis_pid: String = str(ac.get("player_id")); var vis_tok: String = str(ac.get("device_token"))
	hideout.enter_visit_mode(host_code)
	await _await_signal(hideout.get_visitor_controller(), &"visit_state_changed", 2)
	if FileAccess.file_exists(AsyncClientHelper.COMMEND_PATH): DirAccess.remove_absolute(AsyncClientHelper.COMMEND_PATH)
	_set_identity(ac, host_pid, "a".repeat(64)); ac.set("share_code", host_code)
	var self_ok: bool = hideout.get_visitor_controller().send_commendation("COZY_TEA")
	_assert(not self_ok and "own Hideout" in hideout.get_visitor_controller().get_last_status(), "Self-commendation blocked cleanly")
	_set_identity(ac, vis_pid, vis_tok); ac.set("share_code", "")
	hideout.exit_visit_mode(false); await process_frame

	DailyWorkerTestHelper.push_key(root, KEY_ESCAPE); await process_frame
	var pm: CanvasLayer = hideout.get_node_or_null("PauseModal") as CanvasLayer
	_assert(pm != null and pm.visible, "PauseModal opens on Esc in PersonalHideout")
	if pm != null:
		pm.call("_on_hall_of_fame_pressed"); await process_frame
		var hm: HallOfFameModal = hideout.get_node_or_null("HallOfFameModal") as HallOfFameModal
		_assert(hm != null and hm.is_modal_open() and not bool(gs.call("is_paused")), "PauseModal Hall of Fame button unpauses and opens HallOfFameModal")
		if hm != null: hm.close_modal()


func _test_challenger_regressions(ac: Node, gs: Node, hideout: PersonalHideout, host_code: String, live_url: String) -> void:
	# Bug 1: Unreachable live endpoint repeated commend_hideout must not flood offline_queue and must report OFFLINE_QUEUED
	if FileAccess.file_exists(AsyncClientHelper.COMMEND_PATH): DirAccess.remove_absolute(AsyncClientHelper.COMMEND_PATH)
	(ac.get("offline_queue") as Array).clear()
	ac.call("configure_endpoint", "http://127.0.0.1:59997")
	var first_err: String = ""
	for attempt: int in range(3):
		ac.call("commend_hideout", host_code, "COZY_TEA")
		await _await_signal(ac, &"hideout_commended", 4)
		if attempt == 0: first_err = str(ac.get("last_commend_error"))
	_assert((ac.get("offline_queue") as Array).size() <= 1 and first_err == "OFFLINE_QUEUED", "Bug 1 regression: unreachable commend 3x keeps offline_queue <= 1 & sets OFFLINE_QUEUED")
	(ac.get("offline_queue") as Array).clear()
	if FileAccess.file_exists(AsyncClientHelper.COMMEND_PATH): DirAccess.remove_absolute(AsyncClientHelper.COMMEND_PATH)
	ac.call("configure_endpoint", live_url)

	# Bug 2: PersonalHideout Visit Mode active pedestal inspection must not steal Esc/Enter from Commend Picker or HallOfFameModal
	hideout.enter_visit_mode(host_code)
	await _await_signal(hideout.get_visitor_controller(), &"visit_state_changed", 2)
	var vhud: HideoutVisitHud = hideout.get_visit_hud()
	var hm: HallOfFameModal = hideout.get_node_or_null("HallOfFameModal") as HallOfFameModal
	gs.set("player_cell", Vector2i(4, 5)); gs.set("player_facing", GridCoords.DIR_NORTH)
	DailyWorkerTestHelper.push_key(root, KEY_ENTER); await process_frame
	_assert(hideout.is_inspecting(), "Bug 2 setup: RelicPedestal3D inspection opened in Visit Mode")
	DailyWorkerTestHelper.push_key(root, KEY_C); await process_frame
	_assert(vhud != null and vhud.is_picker_open() and hideout.is_inspecting(), "Bug 2a setup: Commend Picker opened over inspection")
	DailyWorkerTestHelper.push_key(root, KEY_ESCAPE); await process_frame
	_assert(vhud != null and not vhud.is_picker_open() and hideout.is_inspecting() and not bool(gs.call("is_paused")), "Bug 2a regression: Esc closes Commend Picker first keeping inspection intact")
	if hm != null:
		hm.launch_on_visit = false
		DailyWorkerTestHelper.push_key(root, KEY_V)
		await _await_signal(ac, &"leaderboard_received", 2); await process_frame
		_assert(hm.is_modal_open() and hideout.is_inspecting(), "Bug 2b setup: HallOfFameModal opened over inspection")
		DailyWorkerTestHelper.push_key(root, KEY_ESCAPE); await process_frame
		_assert(not hm.is_modal_open() and hideout.is_inspecting(), "Bug 2b regression: Esc closes HallOfFameModal first keeping inspection intact")
		DailyWorkerTestHelper.push_key(root, KEY_V)
		await _await_signal(ac, &"leaderboard_received", 2); await process_frame
		var visits: Array = []
		var on_vis: Callable = func(sc: String, _en: Dictionary) -> void: visits.append(sc)
		hm.visit_requested.connect(on_vis)
		DailyWorkerTestHelper.push_key(root, KEY_ENTER); await process_frame
		if hm.visit_requested.is_connected(on_vis): hm.visit_requested.disconnect(on_vis)
		_assert(visits.size() == 1 and not hm.is_modal_open() and hideout.is_inspecting(), "Bug 2c regression: Enter inside HallOfFameModal triggers modal visit without dismissing background inspection")
		hm.launch_on_visit = true
	DailyWorkerTestHelper.push_key(root, KEY_ESCAPE); await process_frame
	_assert(not hideout.is_inspecting(), "Esc dismisses background inspection once all foreground modals are closed")
	hideout.exit_visit_mode(false); await process_frame


func _set_identity(ac: Node, pid: String, tok: String) -> void:
	ac.set("player_id", pid); ac.set("device_token", tok); ac.set("recovery_code", ""); ac.set("share_code", "")


func _await_signal(obj: Object, sig_name: StringName, min_args: int) -> Array:
	_sig_done = false; _sig_args = []
	var cb: Callable = func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null, e: Variant = null) -> void:
		_sig_args = [a, b, c, d, e].slice(0, min_args); _sig_done = true
	obj.connect(sig_name, cb, CONNECT_ONE_SHOT)
	for _i: int in range(300):
		if _sig_done: return _sig_args
		await process_frame
	if obj.is_connected(sig_name, cb): obj.disconnect(sig_name, cb)
	return []


func _boot_local_worker() -> String:
	var proc: Dictionary = OS.execute_with_pipe("node", ["--experimental-strip-types", ProjectSettings.globalize_path("res://tools/local_worker_d1_harness.mjs"), "--serve", "--port", "0"], false)
	if proc.is_empty(): return ""
	_server_pid = int(proc.get("pid", -1))
	var stdio: FileAccess = proc.get("stdio", null) as FileAccess
	if stdio == null: return ""
	for _i: int in range(120):
		var line: String = stdio.get_line().strip_edges()
		if line.begins_with("LISTENING "): return line.substr(10).strip_edges()
		OS.delay_msec(25)
	return ""


func _stop_local_worker() -> void:
	if _server_pid > 0: OS.kill(_server_pid); _server_pid = -1


func _clear_files(ac: Node, sm: Node) -> void:
	for p: String in [AsyncClientHelper.IDENTITY_PATH, AsyncClientHelper.IDENTITY_TMP_PATH, AsyncClientHelper.OFFLINE_QUEUE_PATH, AsyncClientHelper.OFFLINE_QUEUE_TMP_PATH, AsyncClientHelper.COMMEND_PATH, AsyncClientHelper.COMMEND_TMP_PATH, HideoutGridManager.SAVE_PATH, HideoutGridManager.SAVE_TMP]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	if ac != null: ac.call("configure_endpoint", ""); (ac.get("offline_queue") as Array).clear(); ac.call("_reload_identity_from_disk")
	if sm != null: sm.call("delete_run_snapshot"); sm.call("delete_meta_progression")
