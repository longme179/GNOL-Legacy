class_name MainMenuV4
extends Control
## MainMenuV4 — Title screen for GNOL Legacy v4.0 (Terraria x Stardew Valley 2D Sandbox RPG).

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
	bg.color = Color(0.06, 0.08, 0.12, 1.0)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 390)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.09, 0.16, 0.96)
	sb.border_color = Color(0.88, 0.76, 0.44, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "GNOL LEGACY v4.6"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.52))
	vb.add_child(title)

	var sub: Label = Label.new()
	sub.text = "2D Top-Down Action-Sandbox RPG\nTerraria Progression x Stardew Valley Exploration"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96))
	vb.add_child(sub)

	var seed_row: HBoxContainer = HBoxContainer.new()
	vb.add_child(seed_row)
	var slbl: Label = Label.new()
	slbl.text = "World Seed:"
	seed_row.add_child(slbl)
	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.placeholder_text = "Random (or enter integer)"
	seed_row.add_child(_seed_input)

	var ws: Node = get_node_or_null("/root/WorldSave")
	var has_save: bool = bool(ws.call("has_save_file")) if ws != null else false

	var btn_cont: Button = Button.new()
	btn_cont.text = "Continue Saved World"
	btn_cont.custom_minimum_size = Vector2(0, 40)
	btn_cont.disabled = not has_save
	btn_cont.pressed.connect(_on_continue)
	vb.add_child(btn_cont)

	var btn_new: Button = Button.new()
	btn_new.text = "Create New Sandbox World"
	btn_new.custom_minimum_size = Vector2(0, 40)
	btn_new.pressed.connect(_on_new_world)
	vb.add_child(btn_new)

	var btn_guide: Button = Button.new()
	btn_guide.text = "Adventurer's Guide Book [F1]"
	btn_guide.custom_minimum_size = Vector2(0, 36)
	btn_guide.pressed.connect(func() -> void: _guide_ui.open_ui())
	vb.add_child(btn_guide)

	var btn_quit: Button = Button.new()
	btn_quit.text = "Quit to Desktop"
	btn_quit.custom_minimum_size = Vector2(0, 34)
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
