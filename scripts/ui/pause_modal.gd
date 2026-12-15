class_name PauseModal
extends CanvasLayer
## PauseModal — Instant Esc office-safe pause & Settings overlay with Guide Book & 100% keyboard nav (v3.3).

var _backdrop: ColorRect = null
var _focus_guard: FocusGuard = null
var _guide_modal: GameplayGuideModal = null
var _lbl_title: Label = null
var _lbl_subtitle: Label = null
var _lbl_live_dye: Label = null
var _lbl_live_preset: Label = null
var _btn_resume: Button = null
var _btn_guide: Button = null
var _btn_photo_mode: Button = null
var _btn_cycle_dye: Button = null
var _btn_toggle_keys: Button = null
var _btn_toggle_shake: Button = null
var _btn_toggle_mute: Button = null
var _btn_force_save: Button = null
var _btn_hall_of_fame: Button = null
var _btn_main_menu: Button = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_modal_ui()
	_guide_modal = GameplayGuideModal.new()
	_guide_modal.name = "GameplayGuideModal"
	add_child(_guide_modal)
	EventBus.pause_toggled.connect(_on_pause_toggled)
	EventBus.dye_palette_changed.connect(_on_live_setting_changed_dye)
	EventBus.input_preset_changed.connect(_on_live_setting_changed_preset)
	EventBus.settings_changed.connect(_on_live_setting_changed_settings)
	EventBus.mute_toggled.connect(_on_mute_toggled)
	_apply_open_state(GameState.is_paused())


func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null: return
	for pair: Array in [
		[&"pause_toggled", _on_pause_toggled],
		[&"dye_palette_changed", _on_live_setting_changed_dye],
		[&"input_preset_changed", _on_live_setting_changed_preset],
		[&"settings_changed", _on_live_setting_changed_settings],
		[&"mute_toggled", _on_mute_toggled],
	]:
		if bus.is_connected(pair[0], pair[1]): bus.disconnect(pair[0], pair[1])


func _unhandled_input(event: InputEvent) -> void:
	if _guide_modal != null and _guide_modal.is_open():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_F1:
		open_guide_book()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_pause", false):
		var aim_val: Variant = get_parent().get("_aim_skill") if get_parent() != null else null
		if not visible and ((aim_val is StringName and (aim_val as StringName) != &"") or GameState.has_open_modals()):
			return
		TurnManager.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed(&"action_cycle_dye", false):
		_on_cycle_dye_pressed(); _btn_cycle_dye.grab_focus(); get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_toggle_preset", false):
		_on_toggle_keys_pressed(); _btn_toggle_keys.grab_focus(); get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_quick_save", false):
		_on_force_save_pressed(); _btn_force_save.grab_focus(); get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_hall_of_fame", false):
		_on_hall_of_fame_pressed(); get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_photo_mode", false):
		_on_photo_mode_pressed(); get_viewport().set_input_as_handled()


func _build_modal_ui() -> void:
	_focus_guard = get_node_or_null("FocusGuard") as FocusGuard
	if _focus_guard == null:
		_focus_guard = FocusGuard.new(); _focus_guard.name = "FocusGuard"; add_child(_focus_guard)
	_backdrop = ColorRect.new(); _backdrop.name = "Backdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.05, 0.04, 0.08, 0.78); _backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT); center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(470.0, 0.0)
	card.add_theme_stylebox_override("panel", PauseModalView.make_modal_style())
	center.add_child(card)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	_lbl_title = PauseModalView.make_icon_header(vbox, "settings", 21, Color(0.99, 0.90, 0.65))
	_lbl_subtitle = PauseModalView.make_header_label(vbox, 13, Color(0.82, 0.84, 0.90))
	_lbl_live_dye = PauseModalView.make_header_label(vbox, 13, Color(0.95, 0.85, 0.62))
	_lbl_live_preset = PauseModalView.make_header_label(vbox, 13, Color(0.78, 0.88, 0.96))

	_btn_resume = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_RESUME", _on_resume_pressed)
	_btn_guide = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_GUIDE", _on_guide_pressed, "guide")
	_btn_photo_mode = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_PHOTO_MODE", _on_photo_mode_pressed, "world")
	_btn_cycle_dye = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_CYCLE_DYE", _on_cycle_dye_pressed, "shard")
	_btn_toggle_keys = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_TOGGLE_KEYS", _on_toggle_keys_pressed, "settings")
	_btn_toggle_shake = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_SHAKE_ON", _on_toggle_shake_pressed)
	_btn_toggle_mute = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_MUTE_OFF", _on_toggle_mute_pressed)
	_btn_force_save = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_FORCE_SAVE", _on_force_save_pressed, "gold")
	_btn_hall_of_fame = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_HALL_OF_FAME", _on_hall_of_fame_pressed, "bundles")
	_btn_main_menu = PauseModalView.make_action_button(vbox, &"PAUSE_BTN_MAIN_MENU", _on_main_menu_pressed)

	var buttons: Array[Button] = [_btn_resume, _btn_guide, _btn_photo_mode, _btn_cycle_dye, _btn_toggle_keys, _btn_toggle_shake, _btn_toggle_mute, _btn_force_save, _btn_hall_of_fame, _btn_main_menu]
	FocusGuard.wire_vertical_focus_loop(buttons)
	_refresh_texts()


func _refresh_texts() -> void:
	_lbl_title.text = TranslationHelper.t(&"PAUSE_TITLE")
	_lbl_subtitle.text = TranslationHelper.t(&"PAUSE_SUBTITLE")
	_lbl_live_dye.text = TranslationHelper.t(&"HUD_DYE_LABEL", {"palette": TranslationHelper.t(GameState.get_active_dye_id())})
	_lbl_live_preset.text = TranslationHelper.t(&"HUD_PRESET_LABEL", {"preset": TranslationHelper.t(InputManager.get_preset_title_key())})
	_btn_resume.text = TranslationHelper.t(&"PAUSE_BTN_RESUME")
	_btn_guide.text = "Adventurer's Guide & Tutorials [F1]"
	_btn_photo_mode.text = TranslationHelper.t(&"PAUSE_BTN_PHOTO_MODE")
	_btn_cycle_dye.text = TranslationHelper.t(&"PAUSE_BTN_CYCLE_DYE")
	_btn_toggle_keys.text = TranslationHelper.t(&"PAUSE_BTN_TOGGLE_KEYS")
	_btn_toggle_shake.text = TranslationHelper.t(&"PAUSE_BTN_SHAKE_ON" if GameSettings.is_screen_shake_enabled(GameState) else &"PAUSE_BTN_SHAKE_OFF")
	var ad: Node = get_node_or_null("/root/AudioDirector")
	var muted: bool = bool(ad.call("is_muted")) if ad != null else GameSettings.is_muted(GameState)
	_btn_toggle_mute.text = TranslationHelper.t(&"PAUSE_BTN_MUTE_ON" if muted else &"PAUSE_BTN_MUTE_OFF")
	_btn_force_save.text = TranslationHelper.t(&"PAUSE_BTN_FORCE_SAVE")
	_btn_hall_of_fame.text = TranslationHelper.t(&"PAUSE_BTN_HALL_OF_FAME")
	_btn_main_menu.text = TranslationHelper.t(&"PAUSE_BTN_MAIN_MENU")


func _apply_open_state(is_paused: bool) -> void:
	if not is_inside_tree(): return
	visible = is_paused
	_backdrop.visible = is_paused
	if is_paused:
		_refresh_texts()
		_focus_guard.set_active_focus_root(_backdrop, _btn_resume)
	else:
		_focus_guard.clear_active_focus_root(_backdrop)


func open_guide_book(start_chapter: int = 0) -> void:
	if _guide_modal != null:
		_guide_modal.open_modal(start_chapter)


func get_guide_modal() -> GameplayGuideModal: return _guide_modal
func get_guide_button() -> Button: return _btn_guide
func get_shake_toggle_button() -> Button: return _btn_toggle_shake
func get_mute_toggle_button() -> Button: return _btn_toggle_mute
func get_photo_mode_button() -> Button: return _btn_photo_mode
func get_main_menu_button() -> Button: return _btn_main_menu

func _on_pause_toggled(is_paused: bool) -> void: _apply_open_state(is_paused)
func _on_live_setting_changed_dye(_idx: int, _palette_id: StringName) -> void:
	if is_inside_tree() and visible: _refresh_texts()
func _on_live_setting_changed_preset(_preset_id: StringName) -> void:
	if is_inside_tree() and visible: _refresh_texts()
func _on_live_setting_changed_settings(_settings: Dictionary) -> void:
	if is_inside_tree() and visible: _refresh_texts()
func _on_mute_toggled(_is_muted: bool) -> void:
	if is_inside_tree() and visible: _refresh_texts()

func _on_resume_pressed() -> void: TurnManager.set_paused(false)
func _on_guide_pressed() -> void: open_guide_book(0)
func _on_cycle_dye_pressed() -> void: GameState.cycle_dye_palette()
func _on_toggle_keys_pressed() -> void: InputManager.toggle_preset()
func _on_force_save_pressed() -> void: SaveManager.autosave_turn_snapshot()

func _on_photo_mode_pressed() -> void:
	var photo_overlay: Node = get_parent().get_node_or_null("PhotoModeOverlay") if get_parent() != null else null
	if photo_overlay == null or not photo_overlay.has_method("can_open_photo_mode") or not bool(photo_overlay.call("can_open_photo_mode")):
		return
	TurnManager.set_paused(false)
	if photo_overlay.has_method("open_photo_mode"): photo_overlay.call("open_photo_mode")

func _on_toggle_shake_pressed() -> void:
	GameSettings.toggle_screen_shake(GameState, SaveManager, EventBus); _refresh_texts()

func _on_toggle_mute_pressed() -> void:
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null and ad.has_method("toggle_mute"): ad.call("toggle_mute")
	else: GameSettings.toggle_muted(GameState, SaveManager, EventBus)
	_refresh_texts()

func _on_hall_of_fame_pressed() -> void:
	TurnManager.set_paused(false)
	var hof: Node = get_parent().get_node_or_null("HallOfFameModal") if get_parent() != null else null
	if hof != null and hof.has_method("open_modal"): hof.call("open_modal"); return
	ArenaSessionBridge.reset_scene_input_state(self)
	if is_inside_tree() and get_tree() != null:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main/hall_of_fame_gallery.tscn")

func _on_main_menu_pressed() -> void:
	TurnManager.set_paused(false); RunFlowHelper.return_to_main_menu(self)
