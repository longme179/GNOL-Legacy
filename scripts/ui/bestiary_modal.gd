class_name BestiaryModal
extends CanvasLayer
## BestiaryModal — 100% keyboard-only Guild Bestiary, % Drop Table, Conditional Hint & Pity Tracker (v2.0).

var _registry: ResourceRegistry = null
var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _list_box: VBoxContainer = null
var _portrait: TextureRect = null
var _lbl_header: Label = null
var _lbl_stats: Label = null
var _lbl_drops: Label = null
var _lbl_footer: Label = null

var _entries: Array[Dictionary] = []
var _filtered: Array[Dictionary] = []
var _filter_mode: int = 0 # 0=ALL, 1=BOSSES, 2=ENEMIES
var _selected_idx: int = 0
var _special_drops: Dictionary = {}
var is_open: bool = false


func setup(registry: ResourceRegistry) -> void:
	_registry = registry
	_special_drops = LootDropTables.load_special_drops_dict()
	_rebuild_catalog()


func _ready() -> void:
	layer = 25; process_mode = Node.PROCESS_MODE_ALWAYS; add_to_group("gnol_modals")
	_build_ui()
	if _registry == null:
		_registry = ResourceRegistry.new()
		_registry.load_all()
	setup(_registry)


func open_modal() -> void:
	_build_ui()
	_special_drops = LootDropTables.load_special_drops_dict()
	_rebuild_catalog()
	is_open = true
	if _backdrop != null: _backdrop.visible = true
	_panel.visible = true
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("push_modal"):
		gs.call("push_modal", &"bestiary")
	_refresh_view()


func close_modal() -> void:
	if not is_open:
		return
	is_open = false
	if _backdrop != null: _backdrop.visible = false
	if _panel != null:
		_panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("pop_modal"):
		gs.call("pop_modal", &"bestiary")


func get_entry_count() -> int:
	return _entries.size()


func get_selected_entry() -> Dictionary:
	if _filtered.is_empty():
		return {}
	return _filtered[clampi(_selected_idx, 0, _filtered.size() - 1)]


func step_selection(delta: int) -> void:
	if _filtered.is_empty():
		return
	_selected_idx = posmod(_selected_idx + delta, _filtered.size())
	_refresh_view()


func cycle_filter() -> void:
	_filter_mode = (_filter_mode + 1) % 3
	_apply_filter()
	_refresh_view()


func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey): return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo: return
	if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_N:
		close_modal(); get_viewport().set_input_as_handled()
	elif kev.keycode == KEY_TAB:
		cycle_filter(); get_viewport().set_input_as_handled()
	elif kev.keycode == KEY_UP or kev.keycode == KEY_W:
		step_selection(-1); get_viewport().set_input_as_handled()
	elif kev.keycode == KEY_DOWN or kev.keycode == KEY_S:
		step_selection(1); get_viewport().set_input_as_handled()


func _rebuild_catalog() -> void:
	_entries.clear()
	if _registry == null:
		return
	var boss_list: Array[Dictionary] = []
	var reg_list: Array[Dictionary] = []
	for eid: Variant in _registry.enemies_by_id.keys():
		var ed: Dictionary = (_registry.enemies_by_id[eid] as Dictionary).duplicate(true)
		ed["id"] = str(ed.get("id", eid))
		if BossEncounterRules.is_boss_dict(ed):
			boss_list.append(ed)
		else:
			reg_list.append(ed)
	boss_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	reg_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	_entries.append_array(boss_list)
	_entries.append_array(reg_list)
	_apply_filter()


func _apply_filter() -> void:
	_filtered.clear()
	for e: Dictionary in _entries:
		var is_b: bool = BossEncounterRules.is_boss_dict(e)
		if _filter_mode == 1 and not is_b:
			continue
		if _filter_mode == 2 and is_b:
			continue
		_filtered.append(e)
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _filtered.size() - 1))


func _build_ui() -> void:
	if _panel != null:
		return
	_backdrop = UiTextFormatter.make_modal_backdrop(self, "BestiaryBackdrop")
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(780.0, 480.0)
	_panel.visible = false

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.11, 0.96)
	style.border_color = Color(0.84, 0.66, 0.36, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16.0)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	_panel.add_child(root_v)

	_lbl_header = Label.new()
	_lbl_header.add_theme_font_size_override("font_size", 18)
	_lbl_header.add_theme_color_override("font_color", Color(0.98, 0.87, 0.58))
	root_v.add_child(_lbl_header)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 16)
	root_v.add_child(hbox)

	_list_box = VBoxContainer.new()
	_list_box.custom_minimum_size = Vector2(270.0, 0.0)
	_list_box.add_theme_constant_override("separation", 4)
	hbox.add_child(_list_box)

	var detail_v: VBoxContainer = VBoxContainer.new()
	detail_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_v.add_theme_constant_override("separation", 8)
	hbox.add_child(detail_v)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	detail_v.add_child(top_row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(96.0, 96.0)
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_row.add_child(_portrait)

	_lbl_stats = Label.new()
	_lbl_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_stats.add_theme_font_size_override("font_size", 13)
	_lbl_stats.add_theme_color_override("font_color", Color(0.90, 0.93, 0.96))
	top_row.add_child(_lbl_stats)

	_lbl_drops = Label.new()
	_lbl_drops.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_drops.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lbl_drops.add_theme_font_size_override("font_size", 13)
	_lbl_drops.add_theme_color_override("font_color", Color(0.84, 0.92, 0.78))
	detail_v.add_child(_lbl_drops)

	_lbl_footer = Label.new()
	_lbl_footer.add_theme_font_size_override("font_size", 12)
	_lbl_footer.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	_lbl_footer.text = "[W/S or Up/Down] Browse   |   [Tab] Filter (All / Bosses / Enemies)   |   [N / Esc] Close"
	root_v.add_child(_lbl_footer)


func _refresh_view() -> void:
	if _list_box == null:
		return
	var filter_labels: Array[String] = ["ALL", "BOSSES", "ENEMIES"]
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta != null:
		MetaProgressionState.ensure_defaults(meta)
	var seen: Array = meta.get("bestiary_seen_ids", []) as Array if meta != null else []
	var clears: Dictionary = meta.get("boss_clear_counts", {}) as Dictionary if meta != null else {}
	var pity_map: Dictionary = meta.get("drop_pity_counters", {}) as Dictionary if meta != null else {}

	_lbl_header.text = "GUILD ARCHIVE BESTIARY  [%s]  —  Discovered: %d / %d" % [filter_labels[_filter_mode], seen.size(), _entries.size()]

	for c: Node in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()

	var window_start: int = maxi(0, _selected_idx - 5)
	var window_end: int = mini(_filtered.size(), window_start + 12)
	for idx: int in range(window_start, window_end):
		var e: Dictionary = _filtered[idx]
		var eid: String = str(e["id"])
		var is_b: bool = BossEncounterRules.is_boss_dict(e)
		var disp: String = BestiaryModalView.tr_name(e)
		var prefix: String = "> " if idx == _selected_idx else "  "
		var tag: String = "[BOSS] " if is_b else ""
		var mark: String = " *" if seen.has(eid) else ""
		var row: Label = Label.new()
		row.text = "%s%s%s%s" % [prefix, tag, disp, mark]
		row.add_theme_font_size_override("font_size", 13)
		row.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42) if idx == _selected_idx else (Color(0.95, 0.72, 0.60) if is_b else Color(0.84, 0.88, 0.92)))
		_list_box.add_child(row)

	var sel: Dictionary = get_selected_entry()
	if sel.is_empty():
		_lbl_stats.text = "No entries in this filter."
		_lbl_drops.text = ""
		return
	var sel_id: String = str(sel["id"])
	var spath: String = BestiaryModalView.resolve_sprite_path(sel)
	_portrait.texture = load(spath) as Texture2D if not spath.is_empty() else null
	_lbl_stats.text = BestiaryModalView.format_stats(sel, seen, clears)
	_lbl_drops.text = BestiaryModalView.format_drops(sel_id, _special_drops, pity_map)
