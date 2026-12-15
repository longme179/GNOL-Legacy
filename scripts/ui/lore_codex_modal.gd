class_name LoreCodexModal
extends CanvasLayer
## LoreCodexModal — 100% keyboard-only Guild Lore Codex reader ([L] in Hideout & Overworld, v3.1).

const MODAL_ID: StringName = &"lore_codex_modal"

var _root: ColorRect = null
var _list_box: VBoxContainer = null
var _lbl_progress: Label = null
var _lbl_chapter: Label = null
var _lbl_title: Label = null
var _lbl_body: Label = null
var _lbl_hint: Label = null
var _chronicles: Array = []
var _selected_idx: int = 0
var _is_open: bool = false


func _ready() -> void:
	layer = 42
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("gnol_modals")
	_build_ui()
	_root.visible = false


func is_open() -> bool:
	return _is_open


func open_modal() -> void:
	if _root == null:
		_build_ui()
	_chronicles = GuildLoreCodex.load_chronicles()
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _chronicles.size() - 1))
	_is_open = true
	_root.visible = true
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null:
		gs.call("push_modal", MODAL_ID)
	_refresh_view()


func close_modal() -> void:
	if not _is_open:
		return
	_is_open = false
	if _root != null:
		_root.visible = false
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null:
		gs.call("pop_modal", MODAL_ID)


func _input(event: InputEvent) -> void:
	if not _is_open or not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	match kev.keycode:
		KEY_ESCAPE, KEY_Q, KEY_L:
			close_modal()
			get_viewport().set_input_as_handled()
		KEY_UP, KEY_W, KEY_K:
			if not _chronicles.is_empty():
				_selected_idx = posmod(_selected_idx - 1, _chronicles.size())
				_refresh_view()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S, KEY_J:
			if not _chronicles.is_empty():
				_selected_idx = posmod(_selected_idx + 1, _chronicles.size())
				_refresh_view()
			get_viewport().set_input_as_handled()


func _refresh_view() -> void:
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	var unlocked: Array = GuildLoreCodex.ensure_defaults(meta)
	_lbl_progress.text = "GUILD LORE CODEX  —  %d / %d Chronicles Discovered" % [unlocked.size(), _chronicles.size()]

	for child: Node in _list_box.get_children():
		child.queue_free()

	for i: int in range(_chronicles.size()):
		var cd: Dictionary = _chronicles[i] as Dictionary
		var is_u: bool = unlocked.has(str(cd.get("id", "")))
		var active: bool = (i == _selected_idx)
		var lbl: Label = Label.new()
		var prefix: String = "> " if active else "  "
		var title_txt: String = str(cd.get("title", "???")) if is_u else "??? [Undiscovered Chronicle]"
		lbl.text = "%s%s — %s" % [prefix, str(cd.get("chapter", "")), title_txt]
		lbl.add_theme_font_size_override("font_size", 12)
		var col: Color = Color(1.0, 0.90, 0.56) if active else (Color(0.86, 0.90, 0.94) if is_u else Color(0.50, 0.52, 0.60))
		lbl.add_theme_color_override("font_color", col)
		_list_box.add_child(lbl)

	if _chronicles.is_empty():
		return
	var cur: Dictionary = _chronicles[_selected_idx] as Dictionary
	var cur_unlocked: bool = unlocked.has(str(cur.get("id", "")))
	_lbl_chapter.text = str(cur.get("chapter", ""))
	if cur_unlocked:
		_lbl_title.text = str(cur.get("title", ""))
		_lbl_body.text = str(cur.get("body", ""))
		_lbl_hint.text = "Recorded in the Lantern Guild Archives."
	else:
		_lbl_title.text = "Undiscovered Chronicle"
		_lbl_body.text = "This page remains sealed. Explore Lore Stones in the Overworld or clear Rift floors to transcribe its history."
		_lbl_hint.text = "Hint: " + str(cur.get("discovery_hint", "Explore the Overworld."))


func _build_ui() -> void:
	_root = ColorRect.new()
	_root.name = "LoreCodexBackdrop"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.color = Color(0.04, 0.04, 0.08, 0.80)
	add_child(_root)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(780.0, 440.0)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.09, 0.15, 0.97)
	st.border_color = Color(0.84, 0.68, 0.38, 0.95)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(16.0)
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var main_v: VBoxContainer = VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 10)
	card.add_child(main_v)

	_lbl_progress = Label.new()
	_lbl_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_progress.add_theme_font_size_override("font_size", 16)
	_lbl_progress.add_theme_color_override("font_color", Color(0.99, 0.88, 0.58))
	main_v.add_child(_lbl_progress)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 18)
	main_v.add_child(hbox)

	_list_box = VBoxContainer.new()
	_list_box.custom_minimum_size = Vector2(310.0, 0.0)
	_list_box.add_theme_constant_override("separation", 5)
	hbox.add_child(_list_box)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 8)
	hbox.add_child(right_v)

	_lbl_chapter = _mk_lbl(right_v, 12, Color(0.72, 0.84, 0.94))
	_lbl_title = _mk_lbl(right_v, 18, Color(0.99, 0.91, 0.66))
	_lbl_body = _mk_lbl(right_v, 14, Color(0.92, 0.92, 0.95))
	_lbl_hint = _mk_lbl(right_v, 12, Color(0.74, 0.88, 0.76))

	var footer: Label = Label.new()
	footer.text = "[W/S or Up/Down] Browse Chronicles   |   [Q / Esc] Close Codex"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.72, 0.74, 0.82))
	main_v.add_child(footer)


func _mk_lbl(parent: Container, fsize: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
