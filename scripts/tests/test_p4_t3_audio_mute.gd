extends SceneTree
## Headless deterministic verification suite for P4-T3:
## AudioDirector, AudioSynth, Master/BGM/SFX buses, <1 frame M mute, persistence, HUD/PauseModal UI & SubViewport bounds.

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


func _push_key(keycode: Key, echo: bool = false) -> void:
	var ev_down: InputEventKey = InputEventKey.new()
	ev_down.pressed = true
	ev_down.echo = echo
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	root.push_input(ev_down)
	if not echo:
		var ev_up: InputEventKey = InputEventKey.new()
		ev_up.pressed = false
		ev_up.keycode = keycode
		ev_up.physical_keycode = keycode
		root.push_input(ev_up)


func _run_suite() -> void:
	_clean_meta()
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	var bus: Node = root.get_node("EventBus")
	var ad: Node = root.get_node_or_null("AudioDirector")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P4T3-TEST")

	_test_buses_and_synth(ad)
	_test_input_bindings(im)
	await _test_instant_mute_echo_and_lineedit(ad, bus)
	_test_persistence_and_corrupt_data(ad, gs, sm, bus)
	await _test_ui_pause_hud_and_focus_loop(ad, tm)
	await _test_bgm_ducking_and_sfx_triggers(ad, tm, gs, bus)
	await _test_subviewport_layout_bounds(ad, tm)

	if ad != null:
		ad.call("set_muted", false, false)
	tm.call("set_paused", false)
	_clean_meta()
	_assert(_assertions >= 45, "Expected >= 45 assertions, got %d" % _assertions)
	if _failures.is_empty():
		print("[PASS] test_p4_t3_audio_mute.gd: %d assertions passed." % _assertions)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _test_buses_and_synth(ad: Node) -> void:
	_assert(ad != null, "AudioDirector autoload is registered at /root/AudioDirector")
	if ad != null:
		_assert(ad.process_mode == Node.PROCESS_MODE_ALWAYS, "AudioDirector uses PROCESS_MODE_ALWAYS")
		_assert(not bool(ad.call("is_unlocked")), "BGM stays locked before first keypress (Web autoplay safe)")
		_assert(not bool(ad.call("is_bgm_playing")), "BGM is not playing before first keypress")
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	_assert(master_idx == 0 and bgm_idx >= 1 and sfx_idx >= 1, "AudioServer defines Master, BGM, and SFX buses")
	_assert(AudioServer.get_bus_send(bgm_idx) == &"Master" and AudioServer.get_bus_send(sfx_idx) == &"Master", "BGM and SFX send to Master")
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(bgm_idx), -8.0), "BGM default volume is -8.0 dB")

	var bank_a: Dictionary = AudioSynth.build_sfx_bank()
	var bank_b: Dictionary = AudioSynth.build_sfx_bank()
	for key: StringName in [&"step_stone", &"step_water", &"pillar_collapse", &"page_flip", &"combat_hit", &"ui_confirm", &"ui_chime"]:
		var sa: AudioStreamWAV = bank_a.get(key, null) as AudioStreamWAV
		var sb: AudioStreamWAV = bank_b.get(key, null) as AudioStreamWAV
		_assert(sa != null and sa.format == AudioStreamWAV.FORMAT_16_BITS and not sa.stereo, "AudioSynth %s is mono PCM16 WAV" % String(key))
		_assert(sa != null and sb != null and sa.data.size() > 0 and sa.data == sb.data, "AudioSynth %s is 100%% deterministic" % String(key))
	var bgm: AudioStreamWAV = AudioSynth.build_lofi_bgm()
	_assert(bgm != null and bgm.loop_mode == AudioStreamWAV.LOOP_FORWARD and bgm.loop_begin == 0 and bgm.loop_end > 0, "AudioSynth BGM uses seamless LOOP_FORWARD")


func _test_input_bindings(im: Node) -> void:
	for preset: StringName in [&"STANDARD_WASD", &"VIM_HJKL"]:
		var b: Dictionary = im.call("get_bindings", preset) as Dictionary
		_assert(b.get(&"action_toggle_mute", []) == [KEY_M], "InputManager %s binds action_toggle_mute to [KEY_M]" % String(preset))
		var dup: bool = false
		for k: Variant in b.keys():
			if k != &"action_toggle_mute" and (b[k] as Array).has(KEY_M):
				dup = true
		_assert(not dup, "No other action claims KEY_M in %s" % String(preset))
	ArenaSessionBridge.register_fallback_input_map(&"STANDARD_WASD")
	_assert(InputMap.has_action(&"action_toggle_mute"), "ArenaSessionBridge fallback registers action_toggle_mute")
	im.call("set_preset", &"STANDARD_WASD")


func _test_instant_mute_echo_and_lineedit(ad: Node, bus: Node) -> void:
	var events: Array[bool] = []
	var cb: Callable = func(v: bool) -> void: events.append(v)
	bus.connect("mute_toggled", cb)
	_push_key(KEY_M, false)
	_assert(bool(ad.call("is_muted")) and AudioServer.is_bus_mute(0), "KEY_M mutes Master bus in < 1 frame")
	_assert(events == [true], "mute_toggled emitted once with true")
	_push_key(KEY_M, true)
	_assert(bool(ad.call("is_muted")) and events.size() == 1, "Key echo does not toggle mute")
	_push_key(KEY_M, false)
	_assert(not bool(ad.call("is_muted")) and not AudioServer.is_bus_mute(0), "Second KEY_M unmutes Master bus in < 1 frame")
	_assert(bool(ad.call("is_unlocked")) and bool(ad.call("is_bgm_playing")), "Keypress unlocks WebAudio and starts BGM when unmuted")
	bus.disconnect("mute_toggled", cb)

	var term_scene: PackedScene = load("res://scenes/ui/daily_run_terminal_modal.tscn") as PackedScene
	var modal: CanvasLayer = term_scene.instantiate() as CanvasLayer
	modal.set("launch_on_start", false)
	root.add_child(modal)
	modal.call("open_modal")
	modal.call("begin_recovery_edit")
	await process_frame
	_push_key(KEY_M, false)
	_assert(not bool(ad.call("is_muted")), "LineEdit focus blocks KEY_M from toggling mute")
	modal.call("close_modal")
	modal.queue_free()
	await process_frame


func _test_persistence_and_corrupt_data(ad: Node, gs: Node, sm: Node, bus: Node) -> void:
	ad.call("set_muted", true, true)
	gs.set("meta_progression", {})
	sm.call("load_meta_progression")
	ad.call("sync_from_settings")
	_assert(GameSettings.is_muted(gs) and bool(ad.call("is_muted")) and AudioServer.is_bus_mute(0), "Muted=true persists in profile_meta.json and restores at startup")
	for bad_val: Variant in [null, [], {}]:
		var parsed: Dictionary = MetaProgressionState.deserialize_meta({"schema_version": 1, "settings": {"muted": bad_val}})
		_assert(not GameSettings.is_muted(parsed), "Corrupt settings.muted falls back cleanly to false")
	ad.call("set_muted", false, true)
	_assert(not GameSettings.is_muted(gs) and not bool(ad.call("is_muted")), "Unmuting persists muted=false")
	GameSettings.set_muted(gs, true, sm, bus)
	_assert(bool(ad.call("is_muted")) and AudioServer.is_bus_mute(0), "GameSettings.set_muted syncs AudioDirector via settings_changed")
	ad.call("set_muted", false, true)


func _test_ui_pause_hud_and_focus_loop(ad: Node, tm: Node) -> void:
	var hud_script: GDScript = load("res://scripts/ui/hud_overlay.gd") as GDScript
	var pm_script: GDScript = load("res://scripts/ui/pause_modal.gd") as GDScript
	var hud: CanvasLayer = hud_script.new() as CanvasLayer
	var pm: CanvasLayer = pm_script.new() as CanvasLayer
	root.add_child(hud)
	root.add_child(pm)
	_assert(not bool(hud.call("is_mute_badge_visible")), "HUDOverlay hides [Muted] badge when unmuted")
	tm.call("set_paused", true)
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"BGM")), -14.0), "BGM ducks to -14.0 dB when paused")
	_push_key(KEY_M, false)
	var mute_btn: Button = pm.call("get_mute_toggle_button") as Button
	_assert(bool(hud.call("is_mute_badge_visible")) and str(hud.call("get_mute_badge_text")).contains("[Muted]"), "HUDOverlay shows [Muted] badge while paused")
	_assert(mute_btn != null and mute_btn.text.contains("[Muted]"), "PauseModal mute button updates to [Muted] while paused")
	mute_btn.emit_signal("pressed")
	_assert(not bool(ad.call("is_muted")) and not bool(hud.call("is_mute_badge_visible")), "PauseModal mute button unmutes and hides HUD badge")
	_assert(mute_btn.text.contains("ON"), "PauseModal mute button updates back to ON")

	var cur: Button = mute_btn
	var visited: Array[Button] = []
	for _i: int in range(16):
		visited.append(cur)
		cur = cur.get_node(cur.focus_neighbor_bottom) as Button
		if cur == mute_btn:
			break
	_assert(visited.size() >= 7 and cur == mute_btn, "FocusGuard loops cleanly across all %d PauseModal buttons" % visited.size())
	tm.call("set_paused", false)
	_assert(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"BGM")), -8.0), "BGM restores to -8.0 dB on resume")
	hud.queue_free()
	pm.queue_free()
	await process_frame


func _test_bgm_ducking_and_sfx_triggers(ad: Node, tm: Node, gs: Node, bus: Node) -> void:
	ad.call("set_muted", false, false)
	var grid: TacticalGrid = ArenaWaveBuilder.build_arena_grid()
	grid.set_base_terrain(Vector2i(2, 2), &"shallow_water")
	var actors: Dictionary = {&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 2), 10, &"normal", PackedStringArray(["PLAYER"]))}
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-AUDIO-SFX"), {})
	tm.set("active_pipeline", pipe)
	bus.emit_signal("actor_moved", &"player", Vector2i(1, 2), Vector2i(1, 2), GridCoords.DIR_EAST)
	bus.emit_signal("actor_moved", &"player", Vector2i(1, 2), Vector2i(1, 3), GridCoords.DIR_SOUTH)
	_assert(ad.call("get_last_sfx_id") == &"step_stone", "Stone movement triggers step_stone SFX")
	bus.emit_signal("actor_moved", &"player", Vector2i(1, 2), Vector2i(2, 2), GridCoords.DIR_EAST)
	_assert(ad.call("get_last_sfx_id") == &"step_water", "Shallow water movement triggers step_water SFX")
	tm.set("active_pipeline", null)
	bus.emit_signal("combat_turn_resolved", {"events": [{"type": "displacement_pillar_toppled"}]})
	_assert(ad.call("get_last_sfx_id") == &"pillar_collapse", "Pillar topple event triggers pillar_collapse SFX")

	var codex: CanvasLayer = (load("res://scenes/ui/archive_codex_modal.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(codex)
	codex.call("open_modal")
	codex.call("cycle_tab", 1)
	_assert(ad.call("get_last_sfx_id") == &"page_flip", "ArchiveCodexModal.cycle_tab triggers page_flip SFX")
	codex.call("close_modal")
	codex.queue_free()
	gs.call("clear_modal_stack")
	await process_frame


func _test_subviewport_layout_bounds(ad: Node, tm: Node) -> void:
	ad.call("set_muted", true, false)
	tm.call("set_paused", true)
	var hud_script: GDScript = load("res://scripts/ui/hud_overlay.gd") as GDScript
	var pm_script: GDScript = load("res://scripts/ui/pause_modal.gd") as GDScript
	for sz: Vector2i in SIZES:
		var vp: SubViewport = SubViewport.new()
		vp.size = sz
		root.add_child(vp)
		var hud: CanvasLayer = hud_script.new() as CanvasLayer
		var pm: CanvasLayer = pm_script.new() as CanvasLayer
		vp.add_child(hud)
		vp.add_child(pm)
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(sz))
		for parent_layer: Node in [hud, pm]:
			for node: Node in parent_layer.find_children("*", "Control", true, false):
				var ctrl: Control = node as Control
				if ctrl.is_visible_in_tree():
					_assert(screen.encloses(ctrl.get_global_rect()), "Control %s (%s) fits inside %s" % [ctrl.name, str(ctrl.get_global_rect()), str(sz)])
		_assert(vp.gui_get_focus_owner() != null, "PauseModal retains non-null focus at %s" % str(sz))
		vp.free()
	tm.call("set_paused", false)
	ad.call("set_muted", false, false)
