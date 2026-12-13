extends SceneTree
## Headless deterministic verification suite for P4-T5:
## Main Menu keyboard entry flow, Settings, Continue resume, Offline Photo Mode (F12 + PauseModal), Web IDBFS & Export Presets.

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


func _clean_test_artifacts() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
		sm.call("delete_meta_progression")
	var dir: DirAccess = DirAccess.open("user://photos")
	if dir != null:
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir() and fname.ends_with(".png"):
				dir.remove(fname)
			fname = dir.get_next()
		dir.list_dir_end()


func _make_key(kc: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = kc
	ev.physical_keycode = kc
	return ev


func _run_suite() -> void:
	_clean_test_artifacts()
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	var ad: Node = root.get_node("AudioDirector")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P4T5-TEST")

	_test_project_web_and_save_sync(gs, sm)
	await _test_main_menu_and_settings(gs, sm, im, ad)
	await _test_continue_and_overworld_resume(gs, sm, tm)
	await _test_offline_photo_mode(gs, sm, tm, im)

	ad.call("set_muted", false, false)
	GameSettings.set_bgm_volume(gs, 1.0, null, root.get_node("EventBus"))
	GameSettings.set_sfx_volume(gs, 1.0, null, root.get_node("EventBus"))
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	_clean_test_artifacts()
	_assert(_assertions >= 45, "Expected >= 45 assertions, got %d" % _assertions)
	if _failures.is_empty():
		print("[PASS] test_p4_t5_release_menu_photo.gd: %d assertions passed." % _assertions)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _test_project_web_and_save_sync(gs: Node, sm: Node) -> void:
	_assert(str(ProjectSettings.get_setting("application/run/main_scene")) == RunFlowHelper.SCENE_MAIN_MENU, "main_scene points to main_menu.tscn")
	_assert(ResourceLoader.exists("res://scenes/main/phase0_sandbox.tscn"), "phase0_sandbox.tscn stays intact")

	var html: String = FileAccess.get_file_as_string("res://web/cozy_shell_template.html")
	for token: String in ["$GODOT_HEAD_INCLUDE", "$GODOT_URL", "$GODOT_CONFIG", "id=\"canvas\"", ".focus("]:
		_assert(html.contains(token), "cozy_shell_template.html contains " + token)
	_assert(not html.contains("SharedArrayBuffer"), "cozy_shell_template.html avoids SharedArrayBuffer")

	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg.example")
	for token: String in ["name=\"Web\"", "name=\"Linux/X11\"", "name=\"Windows Desktop\"", "name=\"macOS\"", "binary_format/architecture=\"x86_64\"", "threads/enabled=false", "cozy_shell_template.html"]:
		_assert(presets.contains(token), "export_presets.cfg.example contains " + token)

	_assert(SaveWebSync.build_sync_js().contains("syncfs(false"), "SaveWebSync JS invokes FS.syncfs(false)")
	_assert(not SaveWebSync.sync_to_idbfs(), "SaveWebSync.sync_to_idbfs() returns false cleanly on non-Web")
	gs.set("current_turn", 3)
	_assert(bool(sm.call("autosave_turn_snapshot")) and bool(sm.call("has_snapshot")), "SaveManager autosave works via SaveWebSync")
	_assert(bool(sm.call("save_meta_progression")), "SaveManager meta save works via SaveWebSync")


func _test_main_menu_and_settings(gs: Node, sm: Node, im: Node, ad: Node) -> void:
	sm.call("delete_run_snapshot")
	for sz: Vector2i in SIZES:
		var vp: SubViewport = SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var menu: Control = (load(RunFlowHelper.SCENE_MAIN_MENU) as PackedScene).instantiate() as Control
		vp.add_child(menu)
		await process_frame
		await process_frame
		var btns: Dictionary = menu.call("get_buttons_dict") as Dictionary
		_assert((btns["continue"] as Button).disabled, "Continue disabled without snapshot at %s" % str(sz))
		_assert(vp.gui_get_focus_owner() == btns["new_expedition"], "Initial focus lands on New Expedition at %s" % str(sz))
		var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(sz))
		for node: Node in menu.find_children("*", "Control", true, false):
			var c: Control = node as Control
			if c.is_visible_in_tree():
				_assert(screen.encloses(c.get_global_rect()), "MainMenu Control %s fits inside %s" % [c.name, str(sz)])
		vp.free()

	var vp2: SubViewport = SubViewport.new()
	vp2.size = Vector2i(1280, 720)
	root.add_child(vp2)
	var menu2: Control = (load(RunFlowHelper.SCENE_MAIN_MENU) as PackedScene).instantiate() as Control
	vp2.add_child(menu2)
	await process_frame
	await process_frame
	var b2: Dictionary = menu2.call("get_buttons_dict") as Dictionary
	(b2["settings"] as Button).emit_signal("pressed")
	await process_frame
	_assert(bool(menu2.call("is_settings_open")) and vp2.gui_get_focus_owner() == b2["set_mute"], "Settings opens with FocusGuard on Mute button")
	(b2["set_bgm"] as Button).grab_focus()
	menu2.call("_unhandled_input", _make_key(KEY_LEFT))
	_assert(is_equal_approx(GameSettings.get_bgm_volume(gs), 0.75), "Left key steps BGM volume down to 0.75")
	_assert(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"BGM")) < -8.0, "BGM bus volume drops below -8.0 dB at 75%")
	menu2.call("_unhandled_input", _make_key(KEY_RIGHT))
	_assert(is_equal_approx(GameSettings.get_bgm_volume(gs), 1.0), "Right key restores BGM volume to 1.0")
	(b2["set_sfx"] as Button).emit_signal("pressed")
	_assert(is_equal_approx(GameSettings.get_sfx_volume(gs), 0.0), "Enter cycles SFX volume from 100% -> 0%")
	(b2["set_sfx"] as Button).grab_focus()
	menu2.call("_unhandled_input", _make_key(KEY_RIGHT))
	_assert(is_equal_approx(GameSettings.get_sfx_volume(gs), 0.25), "Right key steps SFX volume to 0.25")
	(b2["set_sfx"] as Button).emit_signal("pressed")
	GameSettings.set_sfx_volume(gs, 1.0, sm, root.get_node("EventBus"))
	(b2["set_preset"] as Button).emit_signal("pressed")
	_assert(im.get("current_preset") == &"VIM_HJKL", "Settings toggles input preset to VIM_HJKL")
	(b2["set_mute"] as Button).emit_signal("pressed")
	_assert(bool(ad.call("is_muted")), "Settings toggles AudioDirector mute ON")
	(b2["set_mute"] as Button).emit_signal("pressed")
	menu2.call("_unhandled_input", _make_key(KEY_ESCAPE))
	await process_frame
	_assert(not bool(menu2.call("is_settings_open")) and vp2.gui_get_focus_owner() == b2["settings"], "Esc closes Settings and restores focus to Settings button")
	vp2.free()


func _test_continue_and_overworld_resume(gs: Node, sm: Node, tm: Node) -> void:
	im_reset_standard()
	_assert(RunFlowHelper.resolve_continue_scene({"scene_path": RunFlowHelper.SCENE_HIDEOUT}, gs) == RunFlowHelper.SCENE_HIDEOUT, "resolve_continue_scene honors explicit scene_path")
	_assert(RunFlowHelper.resolve_continue_scene({"combat_snapshot": {"origin_scene": "phase1_combat_arena"}}, gs) == RunFlowHelper.SCENE_ARENA, "resolve_continue_scene infers arena")
	_assert(RunFlowHelper.resolve_continue_scene({"rift_floor": 4}, gs) == RunFlowHelper.SCENE_RIFT, "resolve_continue_scene infers rift")
	_assert(RunFlowHelper.resolve_continue_scene({}, gs) == RunFlowHelper.SCENE_OVERWORLD, "resolve_continue_scene defaults to overworld")

	gs.call("reset_run", "GNOL-RESUME-OW")
	gs.set("current_turn", 5)
	gs.set("player_cell", Vector2i(18, 14))
	gs.set("player_facing", GridCoords.DIR_EAST)
	sm.call("autosave_turn_snapshot")
	var snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	sm.call("apply_snapshot", snap)
	sm.set("restored_from_disk", true)
	var ow: OverworldExpedition = (load(RunFlowHelper.SCENE_OVERWORLD) as PackedScene).instantiate() as OverworldExpedition
	root.add_child(ow)
	await process_frame
	_assert(ow.get_player_world_cell() == Vector2i(18, 14) and int(gs.get("current_turn")) == 5, "OverworldExpedition preserves resumed player_cell and turn")
	ow.queue_free()
	await process_frame
	tm.call("end_tactical_combat")


func _test_offline_photo_mode(gs: Node, sm: Node, tm: Node, im: Node) -> void:
	for preset: StringName in [&"STANDARD_WASD", &"VIM_HJKL"]:
		var b: Dictionary = im.call("get_bindings", preset) as Dictionary
		_assert(b.get(&"action_photo_mode", []) == [KEY_F12], "InputManager %s binds KEY_F12 to action_photo_mode" % String(preset))
	im.call("set_preset", &"STANDARD_WASD")

	var hideout: Node3D = (load(RunFlowHelper.SCENE_HIDEOUT) as PackedScene).instantiate() as Node3D
	root.add_child(hideout)
	await process_frame
	var hud: CanvasLayer = hideout.get_node("HUDOverlay") as CanvasLayer
	var rig: HD2DCameraRig = hideout.get_node("HD2DCameraRig") as HD2DCameraRig
	var photo: PhotoModeOverlay = hideout.get_node("PhotoModeOverlay") as PhotoModeOverlay
	var pause_modal: CanvasLayer = hideout.get_node("PauseModal") as CanvasLayer
	_assert(photo != null and photo.layer == 32 and hud.visible, "PersonalHideout mounts PhotoModeOverlay at layer 32")

	photo.call("_unhandled_input", _make_key(KEY_F12))
	_assert(photo.visible and gs.call("get_top_modal") == &"photo_mode" and not hud.visible, "KEY_F12 opens Photo Mode and hides HUDOverlay")
	photo.call("_unhandled_input", _make_key(KEY_D)); photo.call("_unhandled_input", _make_key(KEY_Q)); photo.call("_unhandled_input", _make_key(KEY_2))
	var pst: Dictionary = rig.get_photo_state()
	_assert(bool(pst["active"]) and (pst["pan"] as Vector3).x > 0.1 and float(pst["zoom"]) < 1.0 and is_equal_approx(float(pst["pitch"]), -20.0), "Photo Mode pan, zoom and angle preset update HD2DCameraRig")
	photo.call("_unhandled_input", _make_key(KEY_R)); pst = rig.get_photo_state()
	_assert((pst["pan"] as Vector3) == Vector3.ZERO and is_equal_approx(float(pst["zoom"]), 1.0), "R resets Photo Mode framing")
	photo.call("_unhandled_input", _make_key(KEY_TAB))
	_assert(not photo.are_hints_visible(), "Tab hides Photo Mode hint bar")
	photo.call("_unhandled_input", _make_key(KEY_TAB))
	_assert(photo.are_hints_visible(), "Second Tab restores Photo Mode hint bar")
	photo.call("_unhandled_input", _make_key(KEY_ENTER)); await process_frame; await process_frame
	var saved_path: String = photo.get_last_saved_path()
	_assert(saved_path.begins_with("user://photos/") and saved_path.ends_with(".png") and FileAccess.file_exists(saved_path), "Photo Mode saves PNG screenshot to user://photos/")
	var hdr: PackedByteArray = FileAccess.get_file_as_bytes(saved_path).slice(0, 8)
	_assert(hdr == PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "Captured screenshot has valid PNG IHDR signature")
	photo.call("_unhandled_input", _make_key(KEY_ESCAPE))
	_assert(not photo.visible and hud.visible and not bool(gs.call("has_open_modals")) and not rig.is_photo_mode_active(), "Esc exits Photo Mode cleanly and restores HUD + camera")

	tm.call("set_paused", true)
	(pause_modal.call("get_photo_mode_button") as Button).emit_signal("pressed")
	_assert(not bool(gs.call("is_paused")) and photo.visible, "PauseModal Photo Mode button unpauses and opens Photo Mode")
	photo.call("_unhandled_input", _make_key(KEY_F12))
	_assert(not photo.visible and hud.visible, "Second KEY_F12 exits Photo Mode cleanly")

	hideout.call("enter_build_mode")
	tm.call("set_paused", true)
	photo.call("_unhandled_input", _make_key(KEY_F12)); pause_modal.call("_unhandled_input", _make_key(KEY_F12))
	_assert(not photo.visible and bool(gs.call("is_paused")) and pause_modal.visible, "F12 while paused from build mode blocks Photo Mode and stays paused")
	(pause_modal.call("get_photo_mode_button") as Button).emit_signal("pressed")
	_assert(not photo.visible and bool(gs.call("is_paused")) and pause_modal.visible, "PauseModal Photo button while paused from build mode stays paused")
	tm.call("set_paused", false); hideout.call("exit_build_mode")

	var menu_root: Control = (load(RunFlowHelper.SCENE_MAIN_MENU) as PackedScene).instantiate() as Control
	root.add_child(menu_root); current_scene = menu_root; sm.call("delete_run_snapshot")
	sm.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert(not bool(sm.call("has_snapshot")), "MainMenu focus-out does not create phantom autosave")
	current_scene = hideout; gs.set("current_turn", 4)
	sm.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert(bool(sm.call("has_snapshot")), "Playable Hideout focus-out still writes autosave")
	current_scene = menu_root
	sm.call("_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert(RunFlowHelper.resolve_continue_scene(sm.call("load_latest_snapshot") as Dictionary, gs) == RunFlowHelper.SCENE_HIDEOUT, "MainMenu focus-out preserves PersonalHideout scene_path")
	current_scene = null; menu_root.queue_free(); hideout.queue_free(); await process_frame


func im_reset_standard() -> void:
	var im: Node = root.get_node_or_null("InputManager")
	if im != null:
		im.call("set_preset", &"STANDARD_WASD")
