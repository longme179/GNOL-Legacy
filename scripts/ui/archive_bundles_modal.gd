class_name ArchiveBundlesModal
extends CanvasLayer
## ArchiveBundlesModal — 100% keyboard-only Stardew-style Guild Archive Bundles Board (v3.0).

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _lbl_head: Label = null
var _list_box: VBoxContainer = null
var _lbl_info: Label = null
var _lbl_status: Label = null
var _bundles: Array[Dictionary] = []
var _bundle_idx: int = 0
var _slot_idx: int = 0
var is_open: bool = false


func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("gnol_modals")
	_bundles = ArchiveBundleSystem.get_bundles()
	_build_ui()


func open_modal() -> void:
	_build_ui()
	_bundles = ArchiveBundleSystem.get_bundles()
	_slot_idx = 0
	is_open = true
	if _backdrop != null: _backdrop.visible = true
	_panel.visible = true
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("push_modal"):
		gs.call("push_modal", &"archive_bundles")
	_refresh("")


func close_modal() -> void:
	if not is_open:
		return
	is_open = false
	if _backdrop != null: _backdrop.visible = false
	if _panel != null:
		_panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("pop_modal"):
		gs.call("pop_modal", &"archive_bundles")


func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_O:
		close_modal(); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_TAB or kev.keycode == KEY_LEFT or kev.keycode == KEY_RIGHT or kev.keycode == KEY_A or kev.keycode == KEY_D:
		var step: int = -1 if (kev.keycode == KEY_LEFT or kev.keycode == KEY_A) else 1
		if not _bundles.is_empty(): _bundle_idx = posmod(_bundle_idx + step, _bundles.size())
		_slot_idx = 0; _refresh(""); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_UP or kev.keycode == KEY_W:
		_step_slot(-1); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_DOWN or kev.keycode == KEY_S:
		_step_slot(1); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_SPACE:
		_donate_selected(); get_viewport().set_input_as_handled(); return


func _step_slot(delta: int) -> void:
	if _bundles.is_empty(): return
	var reqs: Array = (_bundles[_bundle_idx].get("required_items", []) as Array)
	if not reqs.is_empty(): _slot_idx = posmod(_slot_idx + delta, reqs.size())
	_refresh("")


func _donate_selected() -> void:
	if _bundles.is_empty(): return
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta == null: return
	var b: Dictionary = _bundles[_bundle_idx]
	var reqs: Array = b.get("required_items", []) as Array
	if reqs.is_empty(): return
	var res: Dictionary = ArchiveBundleSystem.donate_item(meta, b, str(reqs[clampi(_slot_idx, 0, reqs.size() - 1)]))
	_refresh(str(res.get("message", "")))


func _build_ui() -> void:
	if _panel != null: return
	_backdrop = UiTextFormatter.make_modal_backdrop(self, "BundlesBackdrop")
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(720.0, 0.0); _panel.visible = false
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.07, 0.10, 0.96); st.border_color = Color(0.72, 0.88, 0.56, 0.92)
	st.set_border_width_all(2); st.set_corner_radius_all(8); st.set_content_margin_all(20.0)
	_panel.add_theme_stylebox_override("panel", st); center.add_child(_panel)
	var v: VBoxContainer = VBoxContainer.new(); v.add_theme_constant_override("separation", 12); _panel.add_child(v)
	_lbl_head = Label.new(); _lbl_head.add_theme_font_size_override("font_size", 17); _lbl_head.add_theme_color_override("font_color", Color(0.96, 0.88, 0.58)); v.add_child(_lbl_head)
	_lbl_info = Label.new(); _lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_info.add_theme_font_size_override("font_size", 13); v.add_child(_lbl_info)
	_list_box = VBoxContainer.new(); _list_box.custom_minimum_size = Vector2(0.0, 180.0); _list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL; _list_box.add_theme_constant_override("separation", 6); v.add_child(_list_box)
	_lbl_status = Label.new(); _lbl_status.custom_minimum_size = Vector2(0.0, 26.0); _lbl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_status.add_theme_font_size_override("font_size", 12); _lbl_status.add_theme_color_override("font_color", Color(0.78, 0.92, 0.74)); v.add_child(_lbl_status)


func _refresh(msg: String) -> void:
	if _bundles.is_empty(): return
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta != null: GuildBagState.ensure_v3_defaults(meta)
	var b: Dictionary = _bundles[_bundle_idx]
	var donated: Array = ArchiveBundleSystem.get_donated_for_bundle(meta, str(b["id"]))
	var done_cnt: int = ArchiveBundleSystem.count_completed_bundles(meta)
	_lbl_head.text = "ARCHIVE BUNDLES (%d/%d Complete)  —  [%d/%d] %s" % [done_cnt, _bundles.size(), _bundle_idx + 1, _bundles.size(), str(b.get("name", ""))]
	_lbl_info.text = "%s\nReward: %s" % [str(b.get("desc", "")), str(b.get("reward_label", ""))]
	for c: Node in _list_box.get_children(): _list_box.remove_child(c); c.queue_free()
	var reqs: Array = b.get("required_items", []) as Array
	for i: int in range(reqs.size()):
		var iid: String = str(reqs[i])
		var is_done: bool = donated.has(iid)
		var have: int = GuildBagState.get_material_count(meta, iid) + GuildBagState.get_potion_count(meta, iid)
		var lbl: Label = Label.new()
		lbl.text = "%s[%s] %s   (In Satchel: %d)" % ["> " if i == _slot_idx else "  ", "DONE" if is_done else "NEED", UiTextFormatter.humanize_id(iid), have]
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.56, 0.95, 0.62) if is_done else (Color(1.0, 0.86, 0.42) if i == _slot_idx else Color(0.86, 0.88, 0.92)))
		_list_box.add_child(lbl)
	_lbl_status.text = msg if not msg.is_empty() else "[A/D or Tab] Switch Bundle   |   [W/S] Select Slot   |   [Enter] Donate   |   [O / Esc] Close"
