extends SceneTree
## Headless E2E test for P3-T5: Local Worker + D1 Harness, AsyncClient, DailyRunSession & DailyRunTerminalModal.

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
	tm.call("set_paused", false); im.call("set_preset", &"STANDARD_WASD"); _clear_async_files(ac, sm)
	var url: String = _boot_local_worker()
	_assert(not url.is_empty(), "Local Worker + D1 harness booted on ephemeral port: " + url)
	if not url.is_empty():
		ac.call("configure_endpoint", url)
		await _test_auth_and_daily_fetch(ac, gs)
		await _test_cross_floor_and_submission(ac, gs, sm, tm)
		await _test_queue_and_recovery(ac, gs)
		var pc1_pid: String = str(ac.get("player_id")); var pc1_rec: String = str(ac.get("recovery_code"))
		await DailyWorkerTestHelper.run_modal_push_input_tests(self, ac, gs, sm, pc1_pid, pc1_rec)
		await DailyWorkerTestHelper.run_archive_rift_daily_tests(self, ac, gs, sm, tm, (ac.get("last_daily_payload") as Dictionary).duplicate(true))
		await DailyWorkerTestHelper.run_post_end_transition_tests(self, gs, sm, tm, (ac.get("last_daily_payload") as Dictionary).duplicate(true))
		await DailyWorkerTestHelper.run_midrun_isolation_tests(self, gs, sm, tm, (ac.get("last_daily_payload") as Dictionary).duplicate(true))
		await DailyWorkerTestHelper.run_bidirectional_combat_isolation_tests(self, gs, sm, tm)
		await _test_scene_and_modal_hardening(gs, sm, tm)
		await _test_flush_eviction_and_corrupt_queue(ac, gs)
	_stop_local_worker(); _clear_async_files(ac, sm)
	_assert(_assertions >= 20, "Expected >= 20 assertions, got %d" % _assertions)
	if _failures.is_empty(): print("[PASS] test_daily_worker_e2e.gd: %d assertions passed." % _assertions); quit(0)
	else:
		for f: String in _failures: push_error("[FAIL] " + f)
		quit(1)

func _test_auth_and_daily_fetch(ac: Node, gs: Node) -> void:
	var pid: String = str(ac.get("player_id")); var tok: String = str(ac.get("device_token"))
	_assert(pid.begins_with("plr_") and tok.length() == 64, "AsyncClient generated plr_ ID + 64-hex token")
	var reg: ResourceRegistry = ResourceRegistry.new(); reg.load_all()
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, reg); showcase["player_id"] = pid
	ac.call("register_player", "DailyTester", "TITLE_NOVICE_ARCHIVIST", showcase, "")
	var reg_res: Array = await _await_signal(ac, &"player_registered", 2)
	_assert(reg_res.size() >= 2 and bool(reg_res[0]), "register_player succeeded live")
	var rec_code: String = str(ac.get("recovery_code"))
	_assert(rec_code.begins_with("REC-"), "recovery_code received and stored: " + rec_code)
	var id_disk: Dictionary = AsyncClientHelper.parse_json_object(FileAccess.get_file_as_string(AsyncClientHelper.IDENTITY_PATH))
	_assert(str(id_disk.get("recovery_code", "")) == rec_code and str(id_disk.get("device_token", "")) == tok, "player_identity.json persisted atomically")
	ac.call("fetch_daily_seed")
	var d_res: Array = await _await_signal(ac, &"daily_challenge_received", 2)
	var d_info: Dictionary = d_res[0] as Dictionary if d_res.size() >= 1 and d_res[0] is Dictionary else {}
	_assert(d_res.size() >= 2 and not bool(d_res[1]), "fetch_daily_seed live returned is_offline_fallback == false")
	_assert(int(d_info.get("target_floors", 0)) == 5 and not (d_info.get("modifier_tags", []) as Array).is_empty(), "Daily payload has target_floors=5 & modifiers")
	var saved_url: String = str(ac.get("base_url")); ac.call("configure_endpoint", "")
	var off_seen: Array = []
	var off_cb: Callable = func(s: String, is_off: bool) -> void: off_seen.append(s); off_seen.append(is_off)
	ac.connect(&"daily_seed_received", off_cb, CONNECT_ONE_SHOT)
	ac.call("fetch_daily_seed")
	_assert(off_seen.size() >= 2 and bool(off_seen[1]) and str(off_seen[0]) == ac.call("get_offline_daily_seed"), "Offline fallback emits deterministic UTC seed")
	ac.call("configure_endpoint", saved_url)
	ac.call("fetch_daily_seed")
	await _await_signal(ac, &"daily_challenge_received", 2)
func _test_cross_floor_and_submission(ac: Node, gs: Node, sm: Node, tm: Node) -> void:
	var reg: ResourceRegistry = ResourceRegistry.new(); reg.load_all(); var gen: RiftFloorGenerator = RiftFloorGenerator.new(reg)
	var daily_info: Dictionary = (ac.get("last_daily_payload") as Dictionary).duplicate(true)
	var run_a: Dictionary = _simulate_5_floor_run(gs, sm, tm, gen, reg, daily_info, false)
	var run_b: Dictionary = _simulate_5_floor_run(gs, sm, tm, gen, reg, daily_info, true)
	_assert(bool(run_a.get("chained_differs", false)), "Floor 2 Turn 1 sha256_hex chains from Floor 1")
	_assert(str(run_a.get("checksum", "")) == str(run_b.get("checksum", "")) and str(run_a.get("checksum", "")).length() == 64, "Cold autosave resume produces bit-identical 64-hex checksum")
	_assert(JSON.stringify(run_a.get("digest", [])) == JSON.stringify(run_b.get("digest", [])), "Cold autosave resume produces bit-identical turn_digest")
	var p_ok: Dictionary = run_b.get("payload", {}) as Dictionary
	var ceiling: int = int(p_ok.get("floors_cleared", 0)) * 2500 + int(p_ok.get("environmental_kills", 0)) * 450 + 5000
	_assert(int(p_ok.get("score", 0)) <= ceiling and JSON.stringify({"checkpoints": p_ok.get("turn_digest", [])}).to_utf8_buffer().size() < 2048, "Score within ceiling and turn_digest < 2048 B")
	ac.call("submit_run", p_ok)
	var sub1: Array = await _await_signal(ac, &"run_submitted", 2)
	_assert(sub1.size() >= 2 and bool(sub1[0]) and str((sub1[1] as Dictionary).get("verification_status", "")) == "VERIFIED", "Live Daily submit returned 201 VERIFIED (got: %s)" % [str(sub1)])
	ac.call("submit_run", p_ok)
	var dup: Array = await _await_signal(ac, &"run_submitted", 2)
	_assert(dup.size() >= 2 and not bool(dup[0]) and int((dup[1] as Dictionary).get("http_status", 0)) == 409, "Duplicate Daily submit rejected with 409")

	var bad_score: Dictionary = p_ok.duplicate(true); bad_score["category"] = "ENDLESS_RIFT"; bad_score["score"] = 999999
	ac.call("submit_run", bad_score)
	var r_score: Array = await _await_signal(ac, &"run_submitted", 2)
	_assert(r_score.size() >= 2 and not bool(r_score[0]) and int((r_score[1] as Dictionary).get("http_status", 0)) == 422, "Tampered score rejected with 422")

	var bad_neg: Dictionary = bad_score.duplicate(true); bad_neg["total_turns"] = -1; bad_neg["score"] = 500
	ac.call("submit_run", bad_neg)
	var r_neg: Array = await _await_signal(ac, &"run_submitted", 2)
	_assert(r_neg.size() >= 2 and not bool(r_neg[0]) and int((r_neg[1] as Dictionary).get("http_status", 0)) == 400, "Negative turns rejected with 400")

	var bad_seed: Dictionary = p_ok.duplicate(true); bad_seed["category"] = "ENDLESS_RIFT"; bad_seed["seed_string"] = "abc"
	ac.call("submit_run", bad_seed)
	var r_seed: Array = await _await_signal(ac, &"run_submitted", 2)
	_assert(r_seed.size() >= 2 and not bool(r_seed[0]) and int((r_seed[1] as Dictionary).get("http_status", 0)) == 400, "Invalid seed_string rejected with 400")
	_assert(not AsyncClientHelper.should_requeue_failure(HTTPRequest.RESULT_CANT_CONNECT, 400, HTTPClient.Method.METHOD_POST), "400 never requeued even if result != SUCCESS")

	var old_tok: String = str(ac.get("device_token")); ac.set("device_token", "f".repeat(64))
	var valid_endless: Dictionary = p_ok.duplicate(true); valid_endless["category"] = "ENDLESS_RIFT"
	ac.call("submit_run", valid_endless)
	var r_auth: Array = await _await_signal(ac, &"run_submitted", 2)
	_assert(r_auth.size() >= 2 and not bool(r_auth[0]) and int((r_auth[1] as Dictionary).get("http_status", 0)) == 403, "Bad device_token rejected with 403")
	ac.set("device_token", old_tok)
	_assert((ac.get("offline_queue") as Array).is_empty(), "Permanent 4xx rejections never enter offline_queue")
	DailyWorkerTestHelper.run_env_kill_regression_tests(self)

	DailyRunSession.start_daily_run(gs, daily_info, sm)
	var short_pipe: CombatTurnPipeline = gen.build_combat_pipeline(gen.generate_floor(str(daily_info["seed_string"]), 1))
	DailyRunSession.attach_to_floor_pipeline(gs, short_pipe, 1)
	DailyRunSession.record_turn(gs, short_pipe, short_pipe.execute_turn(1, {"type": &"wait"}), 10)
	var def_sum: Dictionary = DailyRunSession.finish_and_submit(gs, "DEFEATED", reg)
	_assert(not bool(def_sum.get("submitted_to_worker", true)) and (ac.get("offline_queue") as Array).is_empty(), "Early DEFEATED (<18 turns) recorded locally without poisoning offline_queue")
func _test_queue_and_recovery(ac: Node, gs: Node) -> void:
	var reg: ResourceRegistry = ResourceRegistry.new(); reg.load_all()
	var saved_url: String = str(ac.get("base_url")); var old_tok: String = str(ac.get("device_token")); var rec_code: String = str(ac.get("recovery_code"))
	var endless_p: Dictionary = {
		"player_id": str(ac.get("player_id")), "category": "ENDLESS_RIFT", "seed_string": "GNOL-ENDLESS-Q1", "ruleset_version": "v1.0.0",
		"score": 4500, "floors_cleared": 3, "total_turns": 15, "damage_taken": 2, "environmental_kills": 1, "outcome": "RETIRED",
		"turn_log_checksum": "c3".repeat(32), "turn_digest": [{"floor": 3, "turns": 15, "score": 4500, "hash8": "c3c3c3c3"}],
		"showcase": TransmogProfile.build_showcase_payload(gs, reg),
	}
	ac.call("configure_endpoint", ""); ac.call("submit_run", endless_p)
	_assert((ac.get("offline_queue") as Array).size() == 1, "Offline submit queued 1 entry")
	ac.call("configure_endpoint", saved_url); ac.call("flush_offline_queue")
	var flush_res: Array = await _await_signal(ac, &"offline_queue_flushed", 2)
	_assert(flush_res.size() >= 2 and int(flush_res[0]) == 1 and int(flush_res[1]) == 0 and (ac.get("offline_queue") as Array).is_empty(), "flush_offline_queue replayed queued run cleanly")

	ac.set("device_token", "0".repeat(64))
	ac.call("configure_endpoint", "http://127.0.0.1:1")
	ac.call("register_player", "DailyTester", "TITLE_NOVICE_ARCHIVIST", endless_p["showcase"], rec_code)
	var rec_fail: Array = await _await_signal(ac, &"player_registered", 2)
	_assert(rec_fail.size() >= 2 and not bool(rec_fail[0]) and not bool((rec_fail[1] as Dictionary).get("queued_offline", true)) and (ac.get("offline_queue") as Array).is_empty(), "claim_recovery_code on unreachable server never enters offline_queue")

	ac.call("configure_endpoint", saved_url)
	ac.call("register_player", "DailyTester", "TITLE_NOVICE_ARCHIVIST", endless_p["showcase"], rec_code)
	var rec_res: Array = await _await_signal(ac, &"player_registered", 2)
	_assert(rec_res.size() >= 2 and bool(rec_res[0]) and bool((rec_res[1] as Dictionary).get("recovered", false)), "claim_recovery_code succeeded with recovered=true")
	_assert(str(ac.get("device_token")) != old_tok and str(ac.get("device_token")).length() == 64, "Recovery rotated device_token cleanly")

func _test_scene_and_modal_hardening(gs: Node, sm: Node, tm: Node) -> void:
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); sm.set("restored_from_disk", false)
	change_scene_to_file("res://scenes/main/archive_rift_run.tscn"); await process_frame; await process_frame
	var rift: ArchiveRiftRun = current_scene as ArchiveRiftRun
	if rift != null and rift.get_pipeline() != null:
		var p: CombatActorState = rift.get_pipeline().get_player(); p.hp = 0; p.alive = false
		tm.call("commit_player_turn", &"wait", {"facing": GridCoords.DIR_EAST})
		DailyWorkerTestHelper.push_key(root, KEY_ESCAPE); await process_frame; gs.call("push_modal", &"stale_arena_modal")
	_assert(paused and bool(tm.get("run_ended")), "Defeated+paused ArchiveRiftRun active before Phase1CombatArena transition")
	change_scene_to_file("res://scenes/main/phase1_combat_arena.tscn"); await process_frame; await process_frame
	var arena: Phase1CombatArena = current_scene as Phase1CombatArena
	var ap: CombatActorState = arena.get_pipeline().get_player() if arena != null and arena.get_pipeline() != null else null
	_assert(arena != null and not paused and not bool(gs.call("is_paused")) and (gs.get("modal_stack") as Array).is_empty() and not bool(tm.get("run_ended")) and arena.get_battle_outcome() == &"" and arena.get_turn_count() == 0 and ap != null and ap.alive, "Paused/defeated ArchiveRiftRun -> Phase1CombatArena boots fresh arena")
	var inv: InventoryModal = (load("res://scenes/ui/inventory_modal.tscn") as PackedScene).instantiate() as InventoryModal
	arena.add_child(inv); await process_frame; inv.open_modal(); await process_frame
	_assert(inv.is_modal_open() and inv.is_in_group(&"gnol_modals") and root.gui_get_focus_owner() != null, "InventoryModal open with FocusGuard before in-scene reset")
	ArenaSessionBridge.reset_scene_input_state(arena); await process_frame
	_assert(not inv.is_modal_open() and not bool(gs.call("has_open_modals")) and root.gui_get_focus_owner() == null, "In-scene reset_scene_input_state closes InventoryModal and clears FocusGuard")
	var gen_rp: LootGenerator = LootGenerator.new(true)
	var t4_wep: ItemInstance = gen_rp.generate_item(DeterministicRNG.new("GNOL-RP-E2E"), 4, &"RARE", &"weapon", &"item_chronicle_hookblade")
	t4_wep.instance_id = "inst_rp_e2e"; gs.call("add_inventory_item", t4_wep); gs.call("add_rune", &"rune_gale", 1)
	inv.open_modal(); await process_frame
	_assert(inv.try_open_rune_picker() and inv.is_rune_picker_open() and inv.get_focus_guard().get("_active_root") != null, "RunePicker open sets FocusGuard _active_root")
	ArenaSessionBridge.reset_scene_input_state(arena); await process_frame
	_assert(not inv.is_modal_open() and not inv.is_rune_picker_open() and inv.get_focus_guard().get("_active_root") == null and root.gui_get_focus_owner() == null, "reset_scene_input_state with open RunePicker closes modal and clears FocusGuard._active_root")
	if current_scene != null: current_scene.queue_free(); current_scene = null; await process_frame
	sm.call("clear_active_run_autosave"); tm.call("end_tactical_combat"); DailyRunSession.clear_active_run()

func _test_flush_eviction_and_corrupt_queue(ac: Node, gs: Node) -> void:
	AsyncClientHelper.atomic_write_json(AsyncClientHelper.OFFLINE_QUEUE_PATH, AsyncClientHelper.OFFLINE_QUEUE_TMP_PATH, {"items": [{"method": "POST", "path": "/api/v1/runs/submit", "payload": null}, {"method": "POST", "path": 123, "payload": {}}]})
	_assert(AsyncClientHelper.load_offline_queue().is_empty(), "load_offline_queue rejects corrupt non-Dictionary payload / non-String path entries")
	var saved_url: String = str(ac.get("base_url")); var pid: String = str(ac.get("player_id"))
	var reg: ResourceRegistry = ResourceRegistry.new(); reg.load_all()
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, reg); showcase["player_id"] = pid
	var run_base: Dictionary = {"player_id": pid, "category": "ENDLESS_RIFT", "seed_string": "GNOL-ENDLESS-HEAD0", "ruleset_version": "v1.0.0", "score": 1000, "floors_cleared": 1, "total_turns": 5, "damage_taken": 0, "environmental_kills": 0, "outcome": "RETIRED", "turn_log_checksum": "d4".repeat(32), "turn_digest": [], "showcase": showcase}
	var hide_base: Dictionary = {"player_id": pid, "hideout_name": "Cozy Nook", "theme_id": "COZY_GUILD_OAK", "grid_width": 12, "grid_height": 12, "layout": {}, "owner_showcase": showcase}
	ac.call("configure_endpoint", ""); (ac.get("offline_queue") as Array).clear()
	ac.call("submit_run", run_base)
	var h1: Dictionary = hide_base.duplicate(true); h1["hideout_name"] = "EvictedHead1"; ac.call("publish_hideout", h1)
	for _i: int in range(8): ac.call("publish_hideout", hide_base)
	for _j: int in range(5): ac.call("register_player", "DailyTester", "TITLE_NOVICE_ARCHIVIST", showcase, "")
	var r_mid: Dictionary = run_base.duplicate(true); r_mid["seed_string"] = "GNOL-ENDLESS-MID15"; ac.call("submit_run", r_mid)
	var q: Array = ac.get("offline_queue") as Array
	_assert(q.size() == AsyncClientHelper.MAX_QUEUE_ENTRIES, "Offline queue filled to MAX_QUEUE_ENTRIES (%d)" % AsyncClientHelper.MAX_QUEUE_ENTRIES)
	ac.call("configure_endpoint", saved_url); ac.call("flush_offline_queue")
	var h_tail: Dictionary = hide_base.duplicate(true); h_tail["hideout_name"] = "TailHideout"
	ac.call("_handle_failure", HTTPRequest.RESULT_CANT_CONNECT, 0, "", &"publish_hideout", "/api/v1/hideout", HTTPClient.Method.METHOD_PUT, h_tail, {"from_flush": false})
	_assert(q.size() == AsyncClientHelper.MAX_QUEUE_ENTRIES and str(((q[0] as Dictionary).get("payload", {}) as Dictionary).get("seed_string", "")) == "GNOL-ENDLESS-HEAD0" and str(((q[1] as Dictionary).get("payload", {}) as Dictionary).get("hideout_name", "")) != "EvictedHead1", "Flush-time enqueue preserves queue[0] and evicts queue[1]")
	var flush_res: Array = await _await_signal(ac, &"offline_queue_flushed", 2)
	_assert(flush_res.size() >= 2 and int(flush_res[0]) == AsyncClientHelper.MAX_QUEUE_ENTRIES and int(flush_res[1]) == 0 and (ac.get("offline_queue") as Array).is_empty(), "All %d preserved items flushed cleanly" % AsyncClientHelper.MAX_QUEUE_ENTRIES)

func _simulate_5_floor_run(gs: Node, sm: Node, tm: Node, gen: RiftFloorGenerator, reg: ResourceRegistry, daily_info: Dictionary, with_cold_reboot: bool) -> Dictionary:
	DailyRunSession.start_daily_run(gs, daily_info, sm)
	var seed_str: String = str(daily_info.get("seed_string", "")); var chained_differs: bool = false
	for f: int in range(1, 6):
		if with_cold_reboot and f == 4:
			sm.call("autosave_turn_snapshot"); var snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
			DailyRunSession.clear_active_run(); gs.call("reset_run", "OTHER-SEED"); tm.call("end_tactical_combat"); sm.call("apply_snapshot", snap)
		var fdata: Dictionary = gen.generate_floor(seed_str, f); var pipe: CombatTurnPipeline = gen.build_combat_pipeline(fdata)
		DailyRunSession.attach_to_floor_pipeline(gs, pipe, f); tm.call("start_tactical_combat", pipe)
		for t: int in range(4):
			var prev_hp: int = pipe.get_player().hp; var idx: int = int(gs.get("current_turn")) + 1; gs.set("current_turn", idx)
			var rep: Dictionary = pipe.execute_turn(idx, {"type": &"wait"})
			if f == 2 and t == 0:
				chained_differs = str(rep.get("checksum_hex", "")) != str(gen.build_combat_pipeline(fdata).execute_turn(idx, {"type": &"wait"}).get("checksum_hex", ""))
			DailyRunSession.record_turn(gs, pipe, rep, prev_hp)
		DailyRunSession.record_floor_cleared(gs, pipe, f)
	var payload: Dictionary = DailyRunSession.build_submit_payload(gs, root.get_node("AsyncClient"), reg, "VICTORY")
	DailyRunSession.clear_active_run()
	return {"chained_differs": chained_differs, "checksum": str(payload["turn_log_checksum"]), "digest": payload["turn_digest"], "payload": payload}

func _await_signal(obj: Object, sig_name: StringName, min_args: int) -> Array:
	_sig_done = false; _sig_args = []
	var cb: Callable = func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null) -> void:
		_sig_args = [a, b, c, d].slice(0, min_args); _sig_done = true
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
func _clear_async_files(ac: Node, sm: Node) -> void:
	for p: String in [AsyncClientHelper.IDENTITY_PATH, AsyncClientHelper.IDENTITY_TMP_PATH, AsyncClientHelper.OFFLINE_QUEUE_PATH, AsyncClientHelper.OFFLINE_QUEUE_TMP_PATH]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	if ac != null: ac.call("configure_endpoint", ""); (ac.get("offline_queue") as Array).clear(); ac.call("_reload_identity_from_disk")
	if sm != null: sm.call("delete_run_snapshot"); sm.call("delete_meta_progression")
func _make_key(kc: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new(); ev.keycode = kc; ev.physical_keycode = kc; ev.pressed = true; return ev
