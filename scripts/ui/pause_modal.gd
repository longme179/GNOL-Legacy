class_name PauseModal
extends CanvasLayer
## PauseModal — Instant Esc office-safe pause overlay with 100% keyboard focus navigation.
##
## Contract:
## - process_mode = Node.PROCESS_MODE_ALWAYS so it stays responsive while SceneTree.paused == true.
## - Opens and closes exclusively from EventBus.pause_toggled(is_paused).
## - Esc calls TurnManager.toggle_pause(); 4 keyboard-navigable buttons (Arrows / WASD / HJKL + Enter).
## - Zero mouse dependencies; FocusGuard guarantees focus stays locked inside the modal while open.

var _backdrop: ColorRect = null
var _focus_guard: FocusGuard = null
var _lbl_title: Label = null
var _lbl_subtitle: Label = null
var _lbl_live_dye: Label = null
var _lbl_live_preset: Label = null
var _btn_resume: Button = null
var _btn_cycle_dye: Button = null
var _btn_toggle_keys: Button = null
var _btn_toggle_shake: Button = null
var _btn_force_save: Button = null
var _btn_hall_of_fame: Button = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	_build_modal_ui()
	EventBus.pause_toggled.connect(_on_pause_toggled)
	EventBus.dye_palette_changed.connect(_on_live_setting_changed_dye)
	EventBus.input_preset_changed.connect(_on_live_setting_changed_preset)
	EventBus.settings_changed.connect(_on_live_setting_changed_settings)
	_apply_open_state(GameState.is_paused())


func _unhandled_input(event: InputEvent) -> void:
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
		_on_cycle_dye_pressed()
		_btn_cycle_dye.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_toggle_preset", false):
		_on_toggle_keys_pressed()
		_btn_toggle_keys.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_quick_save", false):
		_on_force_save_pressed()
		_btn_force_save.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"action_hall_of_fame", false):
		_on_hall_of_fame_pressed()
		get_viewport().set_input_as_handled()


func _build_modal_ui() -> void:
	_focus_guard = get_node_or_null("FocusGuard") as FocusGuard
	if _focus_guard == null:
		_focus_guard = FocusGuard.new()
		_focus_guard.name = "FocusGuard"
		add_child(_focus_guard)

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.05, 0.04, 0.08, 0.78)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(460.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_modal_style())
	center.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	_lbl_title = _make_header_label(vbox, 22, Color(0.99, 0.90, 0.65))
	_lbl_subtitle = _make_header_label(vbox, 14, Color(0.82, 0.84, 0.90))
	_lbl_live_dye = _make_header_label(vbox, 14, Color(0.95, 0.85, 0.62))
	_lbl_live_preset = _make_header_label(vbox, 14, Color(0.78, 0.88, 0.96))

	_btn_resume = _make_action_button(vbox, &"PAUSE_BTN_RESUME", _on_resume_pressed)
	_btn_cycle_dye = _make_action_button(vbox, &"PAUSE_BTN_CYCLE_DYE", _on_cycle_dye_pressed)
	_btn_toggle_keys = _make_action_button(vbox, &"PAUSE_BTN_TOGGLE_KEYS", _on_toggle_keys_pressed)
	_btn_toggle_shake = _make_action_button(vbox, &"PAUSE_BTN_SHAKE_ON", _on_toggle_shake_pressed)
	_btn_force_save = _make_action_button(vbox, &"PAUSE_BTN_FORCE_SAVE", _on_force_save_pressed)
	_btn_hall_of_fame = _make_action_button(vbox, &"PAUSE_BTN_HALL_OF_FAME", _on_hall_of_fame_pressed)

	var buttons: Array[Button] = [_btn_resume, _btn_cycle_dye, _btn_toggle_keys, _btn_toggle_shake, _btn_force_save, _btn_hall_of_fame]
	FocusGuard.wire_vertical_focus_loop(buttons)
	_refresh_texts()


func _refresh_texts() -> void:
	_lbl_title.text = TranslationHelper.t(&"PAUSE_TITLE")
	_lbl_subtitle.text = TranslationHelper.t(&"PAUSE_SUBTITLE")
	var palette_name: String = TranslationHelper.t(GameState.get_active_dye_id())
	_lbl_live_dye.text = TranslationHelper.t(&"HUD_DYE_LABEL", {"palette": palette_name})
	var preset_name: String = TranslationHelper.t(InputManager.get_preset_title_key())
	_lbl_live_preset.text = TranslationHelper.t(&"HUD_PRESET_LABEL", {"preset": preset_name})
	_btn_resume.text = TranslationHelper.t(&"PAUSE_BTN_RESUME")
	_btn_cycle_dye.text = TranslationHelper.t(&"PAUSE_BTN_CYCLE_DYE")
	_btn_toggle_keys.text = TranslationHelper.t(&"PAUSE_BTN_TOGGLE_KEYS")
	var shake_on: bool = GameSettings.is_screen_shake_enabled(GameState)
	_btn_toggle_shake.text = TranslationHelper.t(&"PAUSE_BTN_SHAKE_ON" if shake_on else &"PAUSE_BTN_SHAKE_OFF")
	_btn_force_save.text = TranslationHelper.t(&"PAUSE_BTN_FORCE_SAVE")
	_btn_hall_of_fame.text = TranslationHelper.t(&"PAUSE_BTN_HALL_OF_FAME")


func _make_modal_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.10, 0.16, 0.96)
	style.border_color = Color(0.85, 0.70, 0.42, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 20.0
	return style


func _make_header_label(parent: Container, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


func _make_action_button(parent: Container, label_key: StringName, callback: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 40.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.text = TranslationHelper.t(label_key)
	btn.add_theme_font_size_override("font_size", 15)

	var normal_box: StyleBoxFlat = StyleBoxFlat.new()
	normal_box.bg_color = Color(0.18, 0.17, 0.25, 1.0)
	normal_box.border_color = Color(0.42, 0.38, 0.52, 1.0)
	normal_box.set_border_width_all(1)
	normal_box.set_corner_radius_all(5)

	var focus_box: StyleBoxFlat = StyleBoxFlat.new()
	focus_box.bg_color = Color(0.28, 0.24, 0.38, 1.0)
	focus_box.border_color = Color(0.98, 0.84, 0.46, 1.0)
	focus_box.set_border_width_all(2)
	focus_box.set_corner_radius_all(5)

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", normal_box)
	btn.add_theme_stylebox_override("focus", focus_box)
	btn.add_theme_stylebox_override("pressed", focus_box)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn


func _apply_open_state(is_paused: bool) -> void:
	visible = is_paused
	_backdrop.visible = is_paused
	if is_paused:
		_refresh_texts()
		_focus_guard.set_active_focus_root(_backdrop, _btn_resume)
	else:
		_focus_guard.clear_active_focus_root(_backdrop)


func _on_pause_toggled(is_paused: bool) -> void:
	_apply_open_state(is_paused)


func _on_live_setting_changed_dye(_idx: int, _palette_id: StringName) -> void:
	if visible:
		_refresh_texts()


func _on_live_setting_changed_preset(_preset_id: StringName) -> void:
	if visible:
		_refresh_texts()


func _on_live_setting_changed_settings(_settings: Dictionary) -> void:
	if visible:
		_refresh_texts()


func get_shake_toggle_button() -> Button:
	return _btn_toggle_shake


func _on_resume_pressed() -> void:
	TurnManager.set_paused(false)


func _on_cycle_dye_pressed() -> void:
	GameState.cycle_dye_palette()


func _on_toggle_keys_pressed() -> void:
	InputManager.toggle_preset()


func _on_toggle_shake_pressed() -> void:
	GameSettings.toggle_screen_shake(GameState, SaveManager, EventBus)
	_refresh_texts()


func _on_force_save_pressed() -> void:
	SaveManager.autosave_turn_snapshot()


func _on_hall_of_fame_pressed() -> void:
	TurnManager.set_paused(false)
	var hof: Node = get_parent().get_node_or_null("HallOfFameModal") if get_parent() != null else null
	if hof != null and hof.has_method("open_modal"):
		hof.call("open_modal")
		return
	ArenaSessionBridge.reset_scene_input_state(self)
	if is_inside_tree() and get_tree() != null:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main/hall_of_fame_gallery.tscn")
