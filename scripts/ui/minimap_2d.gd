class_name Minimap2D
extends CanvasLayer
## Minimap2D — 1:1 Persistent Fog-of-War Minimap + [N] Full-Map Toggle + Tombstone/Boss/Conduit Beacons (v4.7.0).

const MAP_RES: int = 64
const DISPLAY_PX: int = 128
const FULL_PX: int = 384

var _player: Node2D = null
var _chunk_mgr: ChunkManager2D = null
var _fog_grid: FogLightGrid2D = null
var _conveyors: ConveyorLogisticsSystem = null
var _tombstone_ref: Callable = Callable()
var _img: Image = null
var _tex: ImageTexture = null
var _tex_rect: TextureRect = null
var _full_tex_rect: TextureRect = null
var _mini_panel: PanelContainer = null
var _full_overlay: Control = null
var _expanded: bool = false
var _refresh_accum: float = 0.0


func setup(p_player: Node2D, p_chunks: ChunkManager2D, p_fog: FogLightGrid2D = null, p_conv: ConveyorLogisticsSystem = null, tomb_cb: Callable = Callable()) -> void:
	_player = p_player; _chunk_mgr = p_chunks; _fog_grid = p_fog; _conveyors = p_conv; _tombstone_ref = tomb_cb


func is_expanded() -> bool:
	return _expanded


func close_expanded() -> void:
	if _expanded: toggle_expanded()


func toggle_expanded() -> void:
	_expanded = not _expanded
	if _mini_panel != null: _mini_panel.visible = not _expanded
	if _full_overlay != null: _full_overlay.visible = _expanded


func _ready() -> void:
	layer = 19
	_img = Image.create(MAP_RES, MAP_RES, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(_img)
	_build_ui()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.connect(&"mine_floor_changed", _on_floor_changed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected(&"mine_floor_changed", _on_floor_changed):
		eb.disconnect(&"mine_floor_changed", _on_floor_changed)


func _on_floor_changed(_fidx: int) -> void:
	_refresh_accum = 0.0
	if is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(_player) and is_instance_valid(_chunk_mgr): _redraw_map()


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_chunk_mgr): return
	_refresh_accum -= delta
	if _refresh_accum <= 0.0:
		_refresh_accum = 0.32
		_redraw_map()


func _redraw_map() -> void:
	var pcell: Vector2i = _chunk_mgr.world_to_cell(_player.global_position)
	var half: int = int(MAP_RES / 2)
	var use_fog: bool = (_fog_grid != null and _chunk_mgr.active_floor > 0)
	for my: int in range(MAP_RES):
		for mx: int in range(MAP_RES):
			var cell: Vector2i = pcell + Vector2i(mx - half, my - half)
			if use_fog and not _fog_grid.is_cell_explored(_chunk_mgr.active_floor, cell):
				_img.set_pixel(mx, my, Color(0.05, 0.04, 0.04, 1.0))
				continue
			var c: Dictionary = _chunk_mgr.get_cell_data(cell)
			_img.set_pixel(mx, my, _color_for_cell(int(c.get("ground", 0)), int(c.get("wall", -1)), int(c.get("object", -1))))
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if n is Node2D and (n as Node2D).visible:
			_plot_marker(_chunk_mgr.world_to_cell((n as Node2D).global_position) - pcell + Vector2i(half, half), Color(0.45, 0.94, 1.0))
	for b: Node in get_tree().get_nodes_in_group("bosses"):
		if b is Node2D:
			_plot_marker(_chunk_mgr.world_to_cell((b as Node2D).global_position) - pcell + Vector2i(half, half), Color(1.0, 0.25, 0.30))
	if _conveyors != null:
		for cc: Vector2i in _conveyors.get_conduit_cells(_chunk_mgr.active_floor):
			_plot_marker(cc - pcell + Vector2i(half, half), Color(0.98, 0.84, 0.32))
	if _tombstone_ref.is_valid():
		var td: Dictionary = _tombstone_ref.call() as Dictionary
		if not td.is_empty() and int(td.get("floor", -1)) == _chunk_mgr.active_floor:
			var tcell: Vector2i = Vector2i(int(td.get("x", 0)), int(td.get("y", 0)))
			_plot_marker(tcell - pcell + Vector2i(half, half), Color(0.32, 0.98, 0.92))
	_plot_marker(Vector2i(half, half), Color(1.0, 1.0, 1.0))
	_tex.update(_img)


func _plot_marker(pt: Vector2i, col: Color) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var x: int = pt.x + dx; var y: int = pt.y + dy
			if x >= 0 and x < MAP_RES and y >= 0 and y < MAP_RES: _img.set_pixel(x, y, col)


func _color_for_cell(gid: int, wid: int, oid: int) -> Color:
	if wid == 14 or wid == 15: return Color(0.98, 0.84, 0.30)
	if wid >= 0:
		if wid in [4, 5, 6, 7, 8, 9]: return Color(0.76, 0.58, 0.38)
		return Color(0.24, 0.22, 0.26)
	if oid == 0 or oid == 1: return Color(0.20, 0.42, 0.24) if oid == 0 else Color(0.46, 0.68, 0.84)
	if oid in [2, 3, 4, 5, 6, 7]: return Color(0.84, 0.64, 0.38)
	if oid == 10: return Color(0.72, 0.46, 0.94)
	if oid == 15: return Color(0.32, 0.92, 0.96)
	if gid in [5, 6]: return Color(0.20, 0.46, 0.66)
	if gid == 13: return Color(0.88, 0.34, 0.18)
	if gid == 11: return Color(0.56, 0.76, 0.90)
	if gid == 12 or gid == 14: return Color(0.28, 0.26, 0.32)
	if gid == 7: return Color(0.76, 0.64, 0.44)
	if gid == 3 or gid == 4: return Color(0.36, 0.24, 0.18)
	return Color(0.32, 0.52, 0.32)


func _build_ui() -> void:
	var root: Control = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	_mini_panel = PanelContainer.new(); _mini_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT); _mini_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN; _mini_panel.offset_right = -12; _mini_panel.offset_top = 66
	_mini_panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel(UIThemeV4.BG_PANEL, UIThemeV4.BORDER_BRASS, 2, 5, 4, 4, 3)); root.add_child(_mini_panel)
	_tex_rect = TextureRect.new(); _tex_rect.texture = _tex; _tex_rect.custom_minimum_size = Vector2(DISPLAY_PX, DISPLAY_PX)
	_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; _tex_rect.stretch_mode = TextureRect.STRETCH_SCALE; _mini_panel.add_child(_tex_rect)

	_full_overlay = Control.new(); _full_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _full_overlay.visible = false; _full_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_full_overlay)
	var scrim: ColorRect = ColorRect.new(); scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scrim.color = Color(0.04, 0.03, 0.025, 0.62); scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE; _full_overlay.add_child(scrim)
	var cc: CenterContainer = CenterContainer.new(); cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); cc.mouse_filter = Control.MOUSE_FILTER_IGNORE; _full_overlay.add_child(cc)
	var fpanel: PanelContainer = PanelContainer.new(); fpanel.add_theme_stylebox_override("panel", UIThemeV4.make_panel(UIThemeV4.BG_PANEL, UIThemeV4.BORDER_BRASS, 2, 7, 12, 10, 6)); cc.add_child(fpanel)
	var fvb: VBoxContainer = VBoxContainer.new(); fvb.add_theme_constant_override("separation", 6); fpanel.add_child(fvb)
	var hdr: Label = Label.new(); hdr.text = "Persistent Exploration Map  [N / Esc to Close]"; hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 14); hdr.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); fvb.add_child(hdr)
	_full_tex_rect = TextureRect.new(); _full_tex_rect.texture = _tex; _full_tex_rect.custom_minimum_size = Vector2(FULL_PX, FULL_PX)
	_full_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; _full_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE; fvb.add_child(_full_tex_rect)
	var leg: Label = Label.new(); leg.text = "White: You  ·  Cyan: NPC / Tombstone  ·  Gold: Conduit / Ladder  ·  Red: Boss"
	leg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; leg.add_theme_font_size_override("font_size", 11); leg.add_theme_color_override("font_color", UIThemeV4.TEXT_MUTED); fvb.add_child(leg)
