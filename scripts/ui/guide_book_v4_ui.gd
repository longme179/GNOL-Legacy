class_name GuideBookV4UI
extends CanvasLayer
## GuideBookV4UI — Complete [F1] Adventurer's Guide Book covering all v4.0 mechanics.

signal closed()

const GUIDE_PATH: String = "res://data/v4/guide_v4.json"

var _chapters: Array[Dictionary] = []
var _nav_box: VBoxContainer = null
var _lbl_title: Label = null
var _lbl_body: RichTextLabel = null


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_chapters()
	_build_ui()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE or kc == KEY_F1:
			get_viewport().set_input_as_handled()
			close_ui()


func toggle_open() -> void:
	if visible:
		close_ui()
	else:
		open_ui()


func open_ui() -> void:
	visible = true
	if not _chapters.is_empty():
		_show_chapter(0)


func close_ui() -> void:
	visible = false
	closed.emit()


func _load_chapters() -> void:
	_chapters.clear()
	if not FileAccess.file_exists(GUIDE_PATH):
		return
	var f: FileAccess = FileAccess.open(GUIDE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for ch_v: Variant in (parsed as Dictionary).get("chapters", []) as Array:
			if ch_v is Dictionary:
				_chapters.append(ch_v as Dictionary)


func _show_chapter(idx: int) -> void:
	if idx < 0 or idx >= _chapters.size():
		return
	var ch: Dictionary = _chapters[idx]
	_lbl_title.text = str(ch.get("title", "Guide"))
	_lbl_body.text = str(ch.get("body", ""))


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.94)
	root.add_child(dim)

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(860, 500)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.13, 1.0)
	sb.border_color = Color(0.86, 0.74, 0.46, 0.96)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var main_vb: VBoxContainer = VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	panel.add_child(main_vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	main_vb.add_child(hdr)
	var top_t: Label = Label.new()
	top_t.text = "GNOL Legacy v4.2 — Adventurer's Guide Book [F1]"
	top_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_t.add_theme_font_size_override("font_size", 16)
	top_t.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	hdr.add_child(top_t)
	var btn_c: Button = Button.new()
	btn_c.text = "Close [Esc]"
	btn_c.pressed.connect(close_ui)
	hdr.add_child(btn_c)

	var split: HBoxContainer = HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	main_vb.add_child(split)

	_nav_box = VBoxContainer.new()
	_nav_box.custom_minimum_size = Vector2(230, 0)
	_nav_box.add_theme_constant_override("separation", 4)
	split.add_child(_nav_box)
	for i: int in range(_chapters.size()):
		var b: Button = Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = str(_chapters[i].get("title", "Chapter %d" % (i + 1)))
		var idx: int = i
		b.pressed.connect(func() -> void: _show_chapter(idx))
		_nav_box.add_child(b)

	var right_vb: VBoxContainer = VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right_vb)
	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 16)
	_lbl_title.add_theme_color_override("font_color", Color(0.75, 0.94, 1.0))
	right_vb.add_child(_lbl_title)
	_lbl_body = RichTextLabel.new()
	_lbl_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_body.fit_content = false
	_lbl_body.add_theme_color_override("default_color", Color(0.92, 0.92, 0.96))
	right_vb.add_child(_lbl_body)
