class_name MainMenu
extends Control
## MainMenu — 100% keyboard-only Guild Archive Title / Main Menu & Settings subpanel (P4-T5).

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _menu_box: VBoxContainer = null
var _settings_box: VBoxContainer = null
var _btn_continue: Button = null
var _btn_new_expedition: Button = null
var _btn_hideout: Button = null
var _btn_archive_rift: Button = null
var _btn_settings: Button = null
var _btn_quit: Button = null
var _set_btn_mute: Button = null
var _set_btn_bgm: Button = null
var _set_btn_sfx: Button = null
var _set_btn_shake: Button = null
var _set_btn_preset: Button = null
var _set_btn_back: Button = null
var _in_settings: bool = false
var _registry: ResourceRegistry = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ArenaSessionBridge.reset_scene_input_state(self)
	_focus_guard = get_node_or_null("FocusGuard") as FocusGuard
	if _focus_guard == null:
		_focus_guard = FocusGuard.new()
		_focus_guard.name = "FocusGuard"
		add_child(_focus_guard)
	_ui = MainMenuView.build_ui(self, _focus_guard)
	_menu_box = _ui["menu_box"] as VBoxContainer
	_settings_box = _ui["settings_box"] as VBoxContainer
	_build_buttons()
	_registry = MainMenuView.sync_preview(_ui, self, _registry)
	_connect_signals()
	refresh_ui()
	_activate_main_focus()


func _build_buttons() -> void:
	_btn_continue = MainMenuView.make_menu_button(_menu_box, &"MENU_BTN_CONTINUE", _on_continue_pressed)
	_btn_new_expedition = MainMenuView.make_menu_button(_menu_box, &"MENU_BTN_NEW_EXPEDITION", _on_new_expedition_pressed)
	_btn_hideout = MainMenuView.make_menu_button(_menu_box, &"MENU_BTN_HIDEOUT", _on_hideout_pressed)
	_btn_archive_rift = MainMenuView.make_menu_button(_menu_box, &"MENU_BTN_ARCHIVE_RIFT", _on_archive_rift_pressed)
	_btn_settings = MainMenuView.make_menu_button(_menu_box, &"MENU_BTN_SETTINGS", _on_settings_pressed)
	_btn_quit = MainMenuView.make_menu_button(_menu_box, &"MENU_BTN_QUIT", _on_quit_pressed)

	_set_btn_mute = MainMenuView.make_menu_button(_settings_box, &"MENU_SET_MUTE_OFF", _on_toggle_mute)
	_set_btn_bgm = MainMenuView.make_menu_button(_settings_box, &"MENU_SET_BGM_FMT", _on_cycle_bgm)
	_set_btn_sfx = MainMenuView.make_menu_button(_settings_box, &"MENU_SET_SFX_FMT", _on_cycle_sfx)
	_set_btn_shake = MainMenuView.make_menu_button(_settings_box, &"MENU_SET_SHAKE_ON", _on_toggle_shake)
	_set_btn_preset = MainMenuView.make_menu_button(_settings_box, &"MENU_SET_PRESET_FMT", _on_toggle_preset)
	_set_btn_back = MainMenuView.make_menu_button(_settings_box, &"MENU_SET_BACK", _on_settings_back)

	var settings_btns: Array[Button] = [_set_btn_mute, _set_btn_bgm, _set_btn_sfx, _set_btn_shake, _set_btn_preset, _set_btn_back]
	FocusGuard.wire_vertical_focus_loop(settings_btns)


func _connect_signals() -> void:
	var bus: Node = ArenaSessionBridge.al(self, "EventBus")
	if bus == null:
		return
	for sname: StringName in [&"mute_toggled", &"settings_changed", &"input_preset_changed"]:
		var cb: Callable = Callable(self, "_on_live_refresh")
		if bus.has_signal(sname) and not bus.is_connected(sname, cb):
			bus.connect(sname, cb)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_toggle_preset", false):
		_on_toggle_preset()
		get_viewport().set_input_as_handled()
		return
	if not _in_settings:
		return
	if event.is_action_pressed(&"action_pause", false):
		_on_settings_back()
		get_viewport().set_input_as_handled()
		return
	var step: int = 1 if event.is_action_pressed(&"ui_right", false) else (-1 if event.is_action_pressed(&"ui_left", false) else 0)
	if step != 0:
		_handle_settings_horizontal_step(step)
		get_viewport().set_input_as_handled()


func _handle_settings_horizontal_step(step: int) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var sm: Node = ArenaSessionBridge.al(self, "SaveManager")
	var bus: Node = ArenaSessionBridge.al(self, "EventBus")
	if focused == _set_btn_mute:
		_on_toggle_mute()
	elif focused == _set_btn_bgm:
		GameSettings.step_bgm_volume(gs, step, false, sm, bus)
	elif focused == _set_btn_sfx:
		GameSettings.step_sfx_volume(gs, step, false, sm, bus)
	elif focused == _set_btn_shake:
		_on_toggle_shake()
	elif focused == _set_btn_preset:
		_on_toggle_preset()
	refresh_ui()


func refresh_ui() -> void:
	MainMenuView.refresh_texts(self, _ui, get_buttons_dict())


func _activate_main_focus() -> void:
	_in_settings = false
	_menu_box.visible = true
	_settings_box.visible = false
	var preferred: Button = _btn_continue if not _btn_continue.disabled else _btn_new_expedition
	_focus_guard.set_active_focus_root(_menu_box, preferred)


func get_buttons_dict() -> Dictionary:
	return {
		"continue": _btn_continue, "new_expedition": _btn_new_expedition, "hideout": _btn_hideout,
		"archive_rift": _btn_archive_rift, "settings": _btn_settings, "quit": _btn_quit,
		"set_mute": _set_btn_mute, "set_bgm": _set_btn_bgm, "set_sfx": _set_btn_sfx,
		"set_shake": _set_btn_shake, "set_preset": _set_btn_preset, "set_back": _set_btn_back,
	}


func is_settings_open() -> bool: return _in_settings
func _on_continue_pressed() -> void: RunFlowHelper.continue_saved_run(self)
func _on_new_expedition_pressed() -> void: RunFlowHelper.prepare_new_expedition(self)
func _on_hideout_pressed() -> void: RunFlowHelper.open_hideout(self)
func _on_archive_rift_pressed() -> void: RunFlowHelper.prepare_new_rift(self)


func _on_settings_pressed() -> void:
	_in_settings = true
	_menu_box.visible = false
	_settings_box.visible = true
	refresh_ui()
	_focus_guard.set_active_focus_root(_settings_box, _set_btn_mute)


func _on_settings_back() -> void:
	_in_settings = false
	_settings_box.visible = false
	_menu_box.visible = true
	refresh_ui()
	_focus_guard.set_active_focus_root(_menu_box, _btn_settings)


func _on_quit_pressed() -> void:
	if not OS.has_feature("web") and is_inside_tree() and get_tree() != null:
		get_tree().quit()


func _on_toggle_mute() -> void:
	var ad: Node = ArenaSessionBridge.al(self, "AudioDirector")
	if ad != null and ad.has_method("toggle_mute"):
		ad.call("toggle_mute")
	else:
		GameSettings.toggle_muted(ArenaSessionBridge.al(self, "GameState"), ArenaSessionBridge.al(self, "SaveManager"), ArenaSessionBridge.al(self, "EventBus"))
	refresh_ui()


func _on_cycle_bgm() -> void:
	GameSettings.step_bgm_volume(ArenaSessionBridge.al(self, "GameState"), 1, true, ArenaSessionBridge.al(self, "SaveManager"), ArenaSessionBridge.al(self, "EventBus"))
	refresh_ui()


func _on_cycle_sfx() -> void:
	GameSettings.step_sfx_volume(ArenaSessionBridge.al(self, "GameState"), 1, true, ArenaSessionBridge.al(self, "SaveManager"), ArenaSessionBridge.al(self, "EventBus"))
	refresh_ui()


func _on_toggle_shake() -> void:
	GameSettings.toggle_screen_shake(ArenaSessionBridge.al(self, "GameState"), ArenaSessionBridge.al(self, "SaveManager"), ArenaSessionBridge.al(self, "EventBus"))
	refresh_ui()


func _on_toggle_preset() -> void:
	var im: Node = ArenaSessionBridge.al(self, "InputManager")
	if im != null:
		im.call("toggle_preset")
	refresh_ui()


func _on_live_refresh(_arg: Variant = null) -> void:
	if is_inside_tree():
		refresh_ui()
