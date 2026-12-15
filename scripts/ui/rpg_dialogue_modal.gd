class_name RpgDialogueModal
extends CanvasLayer
## RpgDialogueModal — Classic RPG Maker-style bottom dialogue box with portrait & choices (v3.0).

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _portrait: TextureRect = null
var _lbl_speaker: Label = null
var _lbl_line: Label = null
var _choices_box: VBoxContainer = null
var _runner: DialogueGraphRunner = null
var _choices: Array[Dictionary] = []
var _sel_idx: int = 0
var is_open: bool = false


func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("gnol_modals")
	_runner = DialogueGraphRunner.new()
	_build_ui()


func open_dialogue(graph: Dictionary, portrait_path: String = "", npc_id: String = "") -> void:
	_build_ui()
	if _runner == null:
		_runner = DialogueGraphRunner.new()
	_runner.start_graph(graph, portrait_path, npc_id)
	_sel_idx = 0
	is_open = true
	if _backdrop != null: _backdrop.visible = true
	_panel.visible = true
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("push_modal"):
		gs.call("push_modal", &"rpg_dialogue")
	_refresh_node()


func close_dialogue() -> void:
	if not is_open: return
	is_open = false
	if _backdrop != null: _backdrop.visible = false
	if _panel != null: _panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("pop_modal"):
		gs.call("pop_modal", &"rpg_dialogue")


func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey): return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo: return
	if kev.keycode == KEY_ESCAPE:
		close_dialogue(); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_UP or kev.keycode == KEY_W:
		if not _choices.is_empty(): _sel_idx = posmod(_sel_idx - 1, _choices.size())
		_refresh_node(); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_DOWN or kev.keycode == KEY_S:
		if not _choices.is_empty(): _sel_idx = posmod(_sel_idx + 1, _choices.size())
		_refresh_node(); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_SPACE:
		_confirm(); get_viewport().set_input_as_handled(); return


func _confirm() -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if not _choices.is_empty():
		_runner.pick_choice(meta, _choices[clampi(_sel_idx, 0, _choices.size() - 1)])
		_sel_idx = 0
	else:
		_runner.advance_linear()
	_refresh_node()


func _refresh_node() -> void:
	var node: Dictionary = _runner.get_current_node()
	if bool(node.get("end", false)):
		close_dialogue()
		return
	if not _runner.portrait_path.is_empty() and ResourceLoader.exists(_runner.portrait_path):
		_portrait.texture = load(_runner.portrait_path) as Texture2D
	_lbl_speaker.text = str(node.get("speaker", "Guild Chronicle"))
	_lbl_line.text = str(node.get("line", ""))
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	_choices = _runner.get_available_choices(meta)
	for c: Node in _choices_box.get_children(): _choices_box.remove_child(c); c.queue_free()
	if _choices.is_empty():
		var cont: Label = Label.new(); cont.text = "> [Enter / Space] Continue..."
		cont.add_theme_font_size_override("font_size", 13); cont.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		_choices_box.add_child(cont)
	else:
		for i: int in range(_choices.size()):
			var lbl: Label = Label.new()
			lbl.text = "%s%s" % ["> " if i == _sel_idx else "  ", str(_choices[i].get("text", ""))]
			lbl.add_theme_font_size_override("font_size", 13)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if i == _sel_idx else Color(0.84, 0.88, 0.92))
			_choices_box.add_child(lbl)


func _build_ui() -> void:
	if _panel != null: return
	_backdrop = UiTextFormatter.make_modal_backdrop(self, "DialogueBackdrop")
	_backdrop.color = Color(0.03, 0.03, 0.06, 0.48)
	_panel = PanelContainer.new(); _panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 40.0; _panel.offset_right = -40.0; _panel.offset_top = -224.0; _panel.offset_bottom = -10.0
	_panel.visible = false
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.06, 0.11, 0.96); st.border_color = Color(0.88, 0.72, 0.42, 0.95)
	st.set_border_width_all(2); st.set_corner_radius_all(8); st.set_content_margin_all(14.0)
	_panel.add_theme_stylebox_override("panel", st); add_child(_panel)
	var h: HBoxContainer = HBoxContainer.new(); h.add_theme_constant_override("separation", 16); _panel.add_child(h)
	_portrait = TextureRect.new(); _portrait.custom_minimum_size = Vector2(96.0, 96.0); _portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; _portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; h.add_child(_portrait)
	var v: VBoxContainer = VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 6); h.add_child(v)
	_lbl_speaker = Label.new(); _lbl_speaker.add_theme_font_size_override("font_size", 16); _lbl_speaker.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56)); v.add_child(_lbl_speaker)
	_lbl_line = Label.new(); _lbl_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_line.add_theme_font_size_override("font_size", 14); _lbl_line.add_theme_color_override("font_color", Color(0.94, 0.94, 0.96)); v.add_child(_lbl_line)
	_choices_box = VBoxContainer.new(); _choices_box.add_theme_constant_override("separation", 3); v.add_child(_choices_box)
