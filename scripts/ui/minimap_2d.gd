class_name Minimap2D
extends CanvasLayer
## Minimap2D — Live pixel-art top-right minimap showing biomes, walls, water, player, NPCs, Bosses & Mine Ladder (v4.1.0).

const MAP_RES: int = 56
const DISPLAY_PX: int = 124

var _player: Node2D = null
var _chunk_mgr: ChunkManager2D = null
var _img: Image = null
var _tex: ImageTexture = null
var _tex_rect: TextureRect = null
var _refresh_accum: float = 0.0


func setup(p_player: Node2D, p_chunks: ChunkManager2D) -> void:
	_player = p_player
	_chunk_mgr = p_chunks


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
	if is_inside_tree() and _player != null and _chunk_mgr != null:
		_redraw_map()


func _process(delta: float) -> void:
	if _player == null or _chunk_mgr == null:
		return
	_refresh_accum -= delta
	if _refresh_accum <= 0.0:
		_refresh_accum = 0.35
		_redraw_map()


func _redraw_map() -> void:
	var pcell: Vector2i = _chunk_mgr.world_to_cell(_player.global_position)
	var half: int = int(MAP_RES / 2)
	for my: int in range(MAP_RES):
		for mx: int in range(MAP_RES):
			var cell: Vector2i = pcell + Vector2i(mx - half, my - half)
			var c: Dictionary = _chunk_mgr.get_cell_data(cell)
			_img.set_pixel(mx, my, _color_for_cell(int(c.get("ground", 0)), int(c.get("wall", -1)), int(c.get("object", -1))))
	# Draw NPCs (cyan) and Bosses (red)
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if n is Node2D and (n as Node2D).visible:
			_plot_marker(_chunk_mgr.world_to_cell((n as Node2D).global_position) - pcell + Vector2i(half, half), Color(0.45, 0.94, 1.0))
	for b: Node in get_tree().get_nodes_in_group("bosses"):
		if b is Node2D:
			_plot_marker(_chunk_mgr.world_to_cell((b as Node2D).global_position) - pcell + Vector2i(half, half), Color(1.0, 0.25, 0.30))
	# Player center dot (bright white)
	_plot_marker(Vector2i(half, half), Color(1.0, 1.0, 1.0))
	_tex.update(_img)


func _plot_marker(pt: Vector2i, col: Color) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var x: int = pt.x + dx
			var y: int = pt.y + dy
			if x >= 0 and x < MAP_RES and y >= 0 and y < MAP_RES:
				_img.set_pixel(x, y, col)


func _color_for_cell(gid: int, wid: int, oid: int) -> Color:
	if wid == 14 or wid == 15: return Color(1.0, 0.86, 0.28) # Mine Ladder
	if wid >= 0:
		if wid in [4, 5, 6, 7, 8, 9]: return Color(0.76, 0.62, 0.44) # Ore wall
		return Color(0.24, 0.22, 0.30) # Solid wall
	if oid == 0 or oid == 1: return Color(0.20, 0.42, 0.26) if oid == 0 else Color(0.46, 0.68, 0.84)
	if oid in [2, 3, 4, 5, 6, 7]: return Color(0.84, 0.64, 0.38)
	if oid == 10: return Color(0.68, 0.44, 0.96) # Boss Altar
	if oid == 15: return Color(0.32, 0.92, 0.96) # Powered Automaton Drill
	if gid in [5, 6]: return Color(0.22, 0.48, 0.68)
	if gid == 13: return Color(0.88, 0.34, 0.18)
	if gid == 11: return Color(0.56, 0.76, 0.90)
	if gid == 12 or gid == 14: return Color(0.28, 0.26, 0.35)
	if gid == 7: return Color(0.76, 0.64, 0.44)
	if gid == 3 or gid == 4: return Color(0.36, 0.24, 0.18)
	return Color(0.34, 0.56, 0.36)


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -12
	panel.offset_top = 64
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.12, 0.92)
	sb.border_color = Color(0.82, 0.70, 0.44, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(4)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	_tex_rect = TextureRect.new()
	_tex_rect.texture = _tex
	_tex_rect.custom_minimum_size = Vector2(DISPLAY_PX, DISPLAY_PX)
	_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	panel.add_child(_tex_rect)
