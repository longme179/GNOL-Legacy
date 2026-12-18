class_name MainMenuV4
extends Control
## MainMenuV4 — Title screen for GNOL Legacy v4.8.0 (Warm Aged Walnut & Tarnished Brass UI).

var _seed_input: LineEdit = null
var _guide_ui: GuideBookV4UI = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_guide_ui = GuideBookV4UI.new()
	add_child(_guide_ui)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).keycode == KEY_F1 and _guide_ui != null:
			get_viewport().set_input_as_handled()
			_guide_ui.toggle_open()


func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.065, 0.055, 1.0)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 410)
	panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel(UIThemeV4.BG_PANEL, UIThemeV4.BORDER_BRASS, 2, 8, 24, 22, 8))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "GNOL LEGACY v4.11.0"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE)
	vb.add_child(title)

	var sub: Label = Label.new()
	sub.text = "2D Top-Down Action-Sandbox RPG\nTerraria x Core Keeper x Stardew Valley"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", UIThemeV4.TEXT_MUTED)
	vb.add_child(sub)

	var seed_row: HBoxContainer = HBoxContainer.new()
	vb.add_child(seed_row)
	var slbl: Label = Label.new()
	slbl.text = "World Seed:"
	slbl.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT)
	seed_row.add_child(slbl)
	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.placeholder_text = "Random (or enter integer)"
	_seed_input.add_theme_stylebox_override("normal", UIThemeV4.make_panel(UIThemeV4.BG_SLOT, UIThemeV4.BORDER_SUBTLE, 1, 4, 8, 5, 0))
	_seed_input.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT)
	seed_row.add_child(_seed_input)

	var ws: Node = get_node_or_null("/root/WorldSave")
	var has_save: bool = bool(ws.call("has_save_file")) if ws != null else false

	var btn_cont: Button = Button.new()
	btn_cont.text = "Continue Saved World"
	btn_cont.custom_minimum_size = Vector2(0, 40)
	btn_cont.disabled = not has_save
	UIThemeV4.style_button(btn_cont, has_save)
	btn_cont.pressed.connect(_on_continue)
	vb.add_child(btn_cont)

	var btn_new: Button = Button.new()
	btn_new.text = "Create New Sandbox World"
	btn_new.custom_minimum_size = Vector2(0, 40)
	UIThemeV4.style_button(btn_new, not has_save)
	btn_new.pressed.connect(_on_new_world)
	vb.add_child(btn_new)

	var btn_guide: Button = Button.new()
	btn_guide.text = "Adventurer's Guide Book [F1]"
	btn_guide.custom_minimum_size = Vector2(0, 36)
	UIThemeV4.style_button(btn_guide, false)
	btn_guide.pressed.connect(func() -> void: _guide_ui.open_ui())
	vb.add_child(btn_guide)

	var btn_quit: Button = Button.new()
	btn_quit.text = "Quit to Desktop"
	btn_quit.custom_minimum_size = Vector2(0, 34)
	UIThemeV4.style_button(btn_quit, false)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	vb.add_child(btn_quit)


func _on_continue() -> void:
	var ws: Node = get_node_or_null("/root/WorldSave")
	if ws != null and bool(ws.call("request_continue_world")):
		get_tree().change_scene_to_file("res://scenes/main/sandbox_world.tscn")


func _on_new_world() -> void:
	var ws: Node = get_node_or_null("/root/WorldSave")
	var txt: String = _seed_input.text.strip_edges() if _seed_input != null else ""
	var seed_val: int = int(txt) if txt.is_valid_int() else 0
	if ws != null:
		ws.call("start_new_world", seed_val)
	get_tree().change_scene_to_file("res://scenes/main/sandbox_world.tscn")
