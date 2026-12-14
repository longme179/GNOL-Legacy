class_name HideoutCatalogBar
extends CanvasLayer
## HideoutCatalogBar — passive keyboard-only furniture catalog bar for HIDEOUT_BUILD (P3-T3).

const MODE_HIDEOUT_BUILD: int = 2
const LAYER_KEYS: Dictionary = {
	"FLOOR_RUG": &"HIDEOUT_LAYER_FLOOR_RUG",
	"SOLID_FURNITURE": &"HIDEOUT_LAYER_SOLID_FURNITURE",
	"WALL_DECOR": &"HIDEOUT_LAYER_WALL_DECOR",
	"WARM_LIGHT": &"HIDEOUT_LAYER_WARM_LIGHT",
}

var _panel: PanelContainer = null
var _tab_labels: Array[Label] = []
var _lbl_item: Label = null
var _lbl_footprint: Label = null
var _lbl_status: Label = null
var _lbl_hint: Label = null
var _inspect_panel: PanelContainer = null
var _lbl_inspect_body: Label = null
var _lbl_inspect_hint: Label = null


func _ready() -> void:
	layer = 20
	_build_ui()
	visible = false


func refresh_from_cursor(cursor: HideoutBuildCursor) -> void:
	if _panel == null:
		_build_ui()
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if cursor == null or gs == null or int(gs.get("current_mode")) != MODE_HIDEOUT_BUILD:
		visible = false
		return
	visible = true
	_panel.visible = true
	if _inspect_panel != null:
		_inspect_panel.visible = false
	for i: int in range(HideoutGridManager.LAYERS.size()):
		var layer_id: String = HideoutGridManager.LAYERS[i]
		var lbl: Label = _tab_labels[i]
		var text: String = HideoutPropBuilder.t(self, LAYER_KEYS[layer_id] as StringName)
		var active: bool = i == cursor.active_layer_idx
		lbl.text = "[%s]" % text if active else text
		lbl.add_theme_color_override("font_color", Color(0.99, 0.88, 0.48) if active else Color(0.75, 0.78, 0.84))

	var items: Array[Dictionary] = cursor.get_layer_items()
	var sel: Dictionary = cursor.get_selected_item()
	if not sel.is_empty():
		var item_name: String = HideoutPropBuilder.t(self, StringName(str(sel.get("name_key", ""))))
		var item_desc: String = HideoutPropBuilder.t(self, StringName(str(sel.get("desc_key", ""))))
		_lbl_item.text = HideoutPropBuilder.t(self, &"HIDEOUT_CATALOG_ITEM_LINE", {
			"index": clampi(cursor.active_item_idx, 0, maxi(0, items.size() - 1)) + 1,
			"total": maxi(1, items.size()),
			"name": item_name,
			"desc": item_desc,
		})
		var base_fp: Vector2i = HideoutGridIO.read_vec2i(sel.get("footprint", [1, 1]), Vector2i(1, 1))
		var eff: Vector2i = HideoutGridManager.get_effective_footprint(base_fp, cursor.cursor_rot)
		_lbl_footprint.text = HideoutPropBuilder.t(self, &"HIDEOUT_CATALOG_FOOTPRINT_LINE", {
			"layer": HideoutPropBuilder.t(self, LAYER_KEYS[cursor.get_active_layer()] as StringName),
			"w": eff.x,
			"d": eff.y,
			"rot": cursor.cursor_rot,
		})
	_lbl_status.text = HideoutPropBuilder.t(self, cursor.status_key, cursor.status_params)
	_lbl_status.add_theme_color_override("font_color", Color(0.45, 0.94, 0.86) if cursor.is_valid else Color(0.98, 0.72, 0.36))
	_lbl_hint.text = HideoutPropBuilder.t(self, &"HIDEOUT_BUILD_HINT")


func get_status_text() -> String:
	return _lbl_status.text if _lbl_status != null else ""


func show_inspection(text: String) -> void:
	if _panel == null:
		_build_ui()
	_panel.visible = false
	_lbl_inspect_body.text = text
	_lbl_inspect_hint.text = HideoutPropBuilder.t(self, &"HIDEOUT_INSPECT_CLOSE_HINT")
	_inspect_panel.visible = true
	visible = true


func hide_inspection() -> void:
	if _inspect_panel != null:
		_inspect_panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or int(gs.get("current_mode")) != MODE_HIDEOUT_BUILD:
		visible = false


func is_inspection_visible() -> bool:
	return _inspect_panel != null and _inspect_panel.visible


func get_inspection_text() -> String:
	return _lbl_inspect_body.text if _lbl_inspect_body != null else ""


func _build_ui() -> void:
	if _panel != null:
		return
	var root: Control = Control.new()
	root.name = "CatalogRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.09, 0.14, 0.92)
	style.border_color = Color(0.32, 0.84, 0.78, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -14.0
	_panel.offset_bottom = -14.0

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_panel.add_child(vbox)

	var tabs_hbox: HBoxContainer = HBoxContainer.new()
	tabs_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tabs_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_hbox.add_theme_constant_override("separation", 18)
	vbox.add_child(tabs_hbox)
	for _i: int in range(HideoutGridManager.LAYERS.size()):
		var tlbl: Label = _make_label(tabs_hbox, 14, Color(0.85, 0.85, 0.90))
		_tab_labels.append(tlbl)

	_lbl_item = _make_label(vbox, 14, Color(0.96, 0.94, 0.88))
	_lbl_item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_footprint = _make_label(vbox, 13, Color(0.80, 0.88, 0.96))
	_lbl_footprint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_status = _make_label(vbox, 13, Color(0.45, 0.94, 0.86))
	_lbl_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hint = _make_label(vbox, 12, Color(0.86, 0.84, 0.78))
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_inspect_panel = PanelContainer.new()
	_inspect_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_panel.add_theme_stylebox_override("panel", style.duplicate())
	_inspect_panel.visible = false
	root.add_child(_inspect_panel)
	_inspect_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_inspect_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_inspect_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_inspect_panel.offset_top = -14.0
	_inspect_panel.offset_bottom = -14.0
	var ivbox: VBoxContainer = VBoxContainer.new()
	ivbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ivbox.add_theme_constant_override("separation", 6)
	_inspect_panel.add_child(ivbox)
	_lbl_inspect_body = _make_label(ivbox, 14, Color(0.96, 0.94, 0.88))
	_lbl_inspect_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_inspect_hint = _make_label(ivbox, 12, Color(0.56, 0.90, 0.84))
	_lbl_inspect_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _make_label(parent: Container, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl
