class_name PauseMenuV4
extends CanvasLayer
## PauseMenuV4 — [Esc] Pause & Quick Settings overlay styled with UIThemeV4 (v4.7.0).

signal resume_requested()
signal save_requested()
signal guide_requested()
signal journal_requested()
signal housing_check_requested()
signal dye_cycle_requested()
signal main_menu_requested()

var _btn_mute: Button = null


func _ready() -> void:
	layer = 40; process_mode = Node.PROCESS_MODE_ALWAYS; _build_ui(); visible = false


func open_menu() -> void:
	visible = true; _sync_mute_label()


func close_menu() -> void:
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled(); resume_requested.emit()


func _sync_mute_label() -> void:
	var ad: Node = get_node_or_null("/root/AudioDirector")
	var is_muted: bool = bool(ad.get("muted")) if ad != null else false
	if _btn_mute != null:
		_btn_mute.text = "Audio: MUTED [M]" if is_muted else "Audio: ON [M]"


func _build_ui() -> void:
	var root: Control = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.color = UIThemeV4.BG_SCRIM; root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER); panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.custom_minimum_size = Vector2(350, 355)
	panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel(UIThemeV4.BG_PANEL, UIThemeV4.BORDER_BRASS, 2, 7, 16, 14, 6)); root.add_child(panel)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); panel.add_child(vb)
	var title: Label = Label.new(); title.text = "GNOL Legacy v4.11.0 — Paused"; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18); title.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); vb.add_child(title)
	_add_btn(vb, "Resume Adventure [Esc]", func() -> void: resume_requested.emit(), true)
	_add_btn(vb, "Save World [F5]", func() -> void: save_requested.emit())
	_add_btn(vb, "Adventurer's Guide [F1]", func() -> void: guide_requested.emit())
	_add_btn(vb, "Progression Journal [J]", func() -> void: journal_requested.emit())
	_add_btn(vb, "Check Room Housing [H]", func() -> void: housing_check_requested.emit())
	_add_btn(vb, "Cycle Dye Palette [F2]", func() -> void: dye_cycle_requested.emit())
	_btn_mute = _add_btn(vb, "Audio: ON [M]", func() -> void:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("toggle_mute")
		_sync_mute_label()
	)
	_add_btn(vb, "Save & Return to Main Menu", func() -> void: main_menu_requested.emit())


func _add_btn(parent: VBoxContainer, txt: String, cb: Callable, primary: bool = false) -> Button:
	var b: Button = Button.new(); b.text = txt; b.custom_minimum_size = Vector2(0, 34)
	UIThemeV4.style_button(b, primary); b.pressed.connect(cb); parent.add_child(b); return b
