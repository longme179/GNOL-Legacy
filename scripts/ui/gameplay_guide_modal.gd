class_name GameplayGuideModal
extends CanvasLayer
## GameplayGuideModal — 100% keyboard-only, icon-enhanced Guide & Tutorials Book inside Settings/Pause (v3.3.0).

const GUIDE_PATH: String = "res://data/world/gameplay_guide.json"

signal guide_closed

var _root: ColorRect = null
var _chapter_list: VBoxContainer = null
var _header_icon: TextureRect = null
var _lbl_title: Label = null
var _lbl_sub: Label = null
var _body_box: VBoxContainer = null
var _lbl_page: Label = null
var _chapters: Array = []
var _selected_idx: int = 0
var _is_open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 48
	add_to_group("gnol_modals")
	_load_chapters()
	_build_ui()
	_root.visible = false


func is_open() -> bool:
	return _is_open


func get_chapter_count() -> int:
	if _chapters.is_empty():
		_load_chapters()
	return _chapters.size()


func open_modal(start_index: int = 0) -> void:
	open_guide(start_index)

func close_modal() -> void:
	close_guide()

func open_guide(start_index: int = 0) -> void:
	if _chapters.is_empty():
		_load_chapters()
	if _root == null:
		_build_ui()
	_selected_idx = clampi(start_index, 0, maxi(0, _chapters.size() - 1))
	_is_open = true
	_root.visible = true
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("push_modal"): gs.call("push_modal", &"gameplay_guide")
	_refresh_view()


func close_guide() -> void:
	if not _is_open:
		return
	_is_open = false
	if _root != null:
		_root.visible = false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("pop_modal"): gs.call("pop_modal", &"gameplay_guide")
	guide_closed.emit()


func _input(event: InputEvent) -> void:
	if not _is_open or not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	match kev.keycode:
		KEY_ESCAPE, KEY_BACKSPACE, KEY_F1:
			close_guide()
			get_viewport().set_input_as_handled()
		KEY_UP, KEY_W, KEY_K, KEY_LEFT, KEY_A, KEY_H:
			if not _chapters.is_empty():
				_selected_idx = posmod(_selected_idx - 1, _chapters.size())
				_refresh_view()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S, KEY_J, KEY_RIGHT, KEY_D, KEY_L:
			if not _chapters.is_empty():
				_selected_idx = posmod(_selected_idx + 1, _chapters.size())
				_refresh_view()
			get_viewport().set_input_as_handled()


func _load_chapters() -> void:
	if not FileAccess.file_exists(GUIDE_PATH):
		return
	var f: FileAccess = FileAccess.open(GUIDE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_chapters = (parsed as Dictionary).get("chapters", []) as Array


func _refresh_view() -> void:
	for child: Node in _chapter_list.get_children():
		child.queue_free()
	for i: int in range(_chapters.size()):
		var ch: Dictionary = _chapters[i] as Dictionary
		var active: bool = (i == _selected_idx)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var ico: TextureRect = UiIconHelper.make_icon_rect(StringName(str(ch.get("icon", "guide"))), 18.0)
		if ico.texture != null:
			row.add_child(ico)
		var lbl: Label = Label.new()
		lbl.text = ("> " if active else "  ") + str(ch.get("title", "Chapter"))
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56) if active else Color(0.80, 0.84, 0.90))
		row.add_child(lbl)
		_chapter_list.add_child(row)

	if _chapters.is_empty():
		return
	var cur: Dictionary = _chapters[_selected_idx] as Dictionary
	_header_icon.texture = UiIconHelper.get_tex(StringName(str(cur.get("icon", "guide"))))
	_lbl_title.text = str(cur.get("title", ""))
	_lbl_sub.text = str(cur.get("subtitle", ""))
	_lbl_page.text = "Chapter %d / %d" % [_selected_idx + 1, _chapters.size()]

	for child: Node in _body_box.get_children():
		child.queue_free()
	for sec_v: Variant in cur.get("sections", []) as Array:
		var card: PanelContainer = PanelContainer.new()
		var st: StyleBoxFlat = StyleBoxFlat.new()
		st.bg_color = Color(0.14, 0.13, 0.21, 0.92)
		st.border_color = Color(0.46, 0.40, 0.56, 0.72)
		st.set_border_width_all(1)
		st.set_corner_radius_all(5)
		st.set_content_margin_all(8.0)
		card.add_theme_stylebox_override("panel", st)
		var l: Label = Label.new()
		if sec_v is Dictionary:
			var sec_d: Dictionary = sec_v as Dictionary
			var lines: Array[String] = [str(sec_d.get("heading", ""))]
			for b_v: Variant in sec_d.get("bullets", []) as Array:
				lines.append("  • " + str(b_v))
			l.text = "\n".join(lines)
		else:
			l.text = str(sec_v)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color(0.93, 0.94, 0.97))
		card.add_child(l)
		_body_box.add_child(card)


func _build_ui() -> void:
	_root = ColorRect.new()
	_root.name = "GameplayGuideBackdrop"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.color = Color(0.04, 0.04, 0.08, 0.86)
	add_child(_root)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(880.0, 500.0)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.08, 0.14, 0.98)
	st.border_color = Color(0.88, 0.72, 0.40, 0.96)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(16.0)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 10)
	card.add_child(main_v)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 8)
	top_bar.add_child(UiIconHelper.make_icon_rect(&"guide", 24.0))
	var hdr: Label = Label.new()
	hdr.text = "GNOL LEGACY — ADVENTURER'S GUIDE & TUTORIAL BOOK"
	hdr.add_theme_font_size_override("font_size", 17)
	hdr.add_theme_color_override("font_color", Color(0.99, 0.89, 0.56))
	top_bar.add_child(hdr)
	_lbl_page = Label.new()
	_lbl_page.add_theme_font_size_override("font_size", 12)
	_lbl_page.add_theme_color_override("font_color", Color(0.74, 0.86, 0.94))
	top_bar.add_child(_lbl_page)
	main_v.add_child(top_bar)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 16)
	main_v.add_child(hbox)

	_chapter_list = VBoxContainer.new()
	_chapter_list.custom_minimum_size = Vector2(290.0, 0.0)
	_chapter_list.add_theme_constant_override("separation", 8)
	hbox.add_child(_chapter_list)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	hbox.add_child(right_v)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	_header_icon = UiIconHelper.make_icon_rect(&"guide", 24.0)
	title_row.add_child(_header_icon)
	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 18)
	_lbl_title.add_theme_color_override("font_color", Color(0.99, 0.90, 0.64))
	title_row.add_child(_lbl_title)
	right_v.add_child(title_row)

	_lbl_sub = Label.new()
	_lbl_sub.add_theme_font_size_override("font_size", 13)
	_lbl_sub.add_theme_color_override("font_color", Color(0.74, 0.90, 0.80))
	right_v.add_child(_lbl_sub)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(sc)
	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 6)
	sc.add_child(_body_box)

	var footer: Label = Label.new()
	footer.text = "[W/S or Arrow Keys] Switch Chapter   |   [Esc / Backspace] Back to Settings"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.74, 0.78, 0.86))
	main_v.add_child(footer)
