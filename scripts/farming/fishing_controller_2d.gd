class_name FishingController2D
extends CanvasLayer
## FishingController2D — Stardew x Terraria timing-bar fishing overlay usable on any water tile (v4.0).

signal fishing_finished(caught_item_id: String)

var _panel: PanelContainer = null
var _bar_bg: ColorRect = null
var _zone: ColorRect = null
var _cursor: ColorRect = null
var _lbl_info: Label = null
var _active: bool = false
var _biome_id: StringName = &"mossy_guildlands"
var _cursor_x: float = 0.0
var _cursor_dir: float = 1.0
var _zone_start: float = 95.0
var _zone_w: float = 64.0


func _ready() -> void:
	layer = 35
	_build_ui()
	_panel.visible = false


func start_fishing(biome_id: StringName, extra_zone_px: float = 0.0) -> void:
	_biome_id = biome_id
	_active = true
	_cursor_x = 0.0
	_cursor_dir = 1.0
	_zone_w = clampf(64.0 + extra_zone_px, 64.0, 140.0)
	_zone.size.x = _zone_w
	_zone_start = randf_range(24.0, maxf(28.0, 254.0 - _zone_w))
	_zone.position.x = _zone_start
	_panel.visible = true
	_lbl_info.text = "Fishing in %s — Press [Space] or [Click] inside the gold zone!" % String(biome_id).replace("_", " ").capitalize()


func is_active() -> bool:
	return _active


func _process(delta: float) -> void:
	if not _active:
		return
	_cursor_x += _cursor_dir * 230.0 * delta
	if _cursor_x >= 254.0:
		_cursor_x = 254.0; _cursor_dir = -1.0
	elif _cursor_x <= 0.0:
		_cursor_x = 0.0; _cursor_dir = 1.0
	_cursor.position.x = _cursor_x


func _input(event: InputEvent) -> void:
	if not _active:
		return
	var triggered: bool = false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			_close("")
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_SPACE or kc == KEY_ENTER:
			triggered = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		triggered = true
	if triggered:
		get_viewport().set_input_as_handled()
		var hit: bool = _cursor_x >= _zone_start - 4.0 and _cursor_x <= _zone_start + _zone_w + 4.0
		_close(_roll_catch() if hit else "")


func _roll_catch() -> String:
	var gd: Node = get_node_or_null("/root/GameData")
	var pool_map: Dictionary = gd.get("fish_by_biome") as Dictionary if gd != null else {}
	var pool: Array = pool_map.get(String(_biome_id), []) as Array
	if pool.is_empty():
		return "fish_guild_carp"
	var total: int = 0
	for p: Variant in pool:
		total += int((p as Dictionary).get("weight", 10))
	var r: int = randi_range(1, maxi(1, total))
	for p2: Variant in pool:
		var d: Dictionary = p2 as Dictionary
		r -= int(d.get("weight", 10))
		if r <= 0:
			return str(d.get("id", "fish_guild_carp"))
	return "fish_guild_carp"


func _close(caught_id: String) -> void:
	_active = false
	_panel.visible = false
	fishing_finished.emit(caught_id)


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -96.0
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.16, 0.94); sb.border_color = Color(0.45, 0.82, 0.95, 0.9); sb.set_border_width_all(2); sb.set_corner_radius_all(6)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); _panel.add_child(vb)
	_lbl_info = Label.new(); _lbl_info.add_theme_font_size_override("font_size", 12); _lbl_info.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0)); vb.add_child(_lbl_info)
	_bar_bg = ColorRect.new(); _bar_bg.custom_minimum_size = Vector2(260, 18); _bar_bg.color = Color(0.14, 0.22, 0.34, 1.0); vb.add_child(_bar_bg)
	_zone = ColorRect.new(); _zone.size = Vector2(_zone_w, 18); _zone.color = Color(0.95, 0.78, 0.28, 0.88); _bar_bg.add_child(_zone)
	_cursor = ColorRect.new(); _cursor.size = Vector2(6, 18); _cursor.color = Color(1.0, 1.0, 1.0, 1.0); _bar_bg.add_child(_cursor)
