class_name TileCursor2D
extends Node2D
## TileCursor2D — Pixel-art tile hover highlight (in/out of reach) and mining crack indicator (v4.1.0).

var player: PlayerController2D = null
var chunk_mgr: ChunkManager2D = null
var _hover_cell: Vector2i = Vector2i.ZERO
var _in_reach: bool = true
var _crack_cell: Vector2i = Vector2i(999999, 999999)
var _crack_ratio: float = 0.0
var _crack_decay: float = 0.0


func setup(p_player: PlayerController2D, p_chunks: ChunkManager2D) -> void:
	player = p_player
	chunk_mgr = p_chunks
	z_index = 10


func show_crack(cell: Vector2i, ratio: float) -> void:
	_crack_cell = cell
	_crack_ratio = clampf(ratio, 0.0, 1.0)
	_crack_decay = 1.6
	queue_redraw()


func clear_crack() -> void:
	_crack_ratio = 0.0
	_crack_decay = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if player == null or chunk_mgr == null:
		return
	if _crack_decay > 0.0:
		_crack_decay -= delta
		if _crack_decay <= 0.0:
			_crack_ratio = 0.0
	if player.ui_blocks_world:
		visible = false
		return
	visible = true
	var mpos: Vector2 = get_global_mouse_position()
	_hover_cell = chunk_mgr.world_to_cell(mpos)
	var dist_tiles: float = player.global_position.distance_to(chunk_mgr.cell_to_world_center(_hover_cell)) / 16.0
	_in_reach = dist_tiles <= PlayerController2D.REACH_TILES
	queue_redraw()


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2(_hover_cell) * 16.0, Vector2(16.0, 16.0))
	var col: Color = Color(0.66, 0.96, 0.62, 0.72) if _in_reach else Color(0.95, 0.42, 0.40, 0.45)
	draw_rect(r, col, false, 1.0)
	if _crack_ratio > 0.05:
		var o: Vector2 = Vector2(_crack_cell) * 16.0
		var ccol: Color = Color(0.10, 0.08, 0.13, 0.85)
		draw_line(o + Vector2(3, 3), o + Vector2(8, 8), ccol, 1.5)
		if _crack_ratio > 0.35:
			draw_line(o + Vector2(8, 8), o + Vector2(13, 5), ccol, 1.5)
			draw_line(o + Vector2(8, 8), o + Vector2(5, 13), ccol, 1.5)
		if _crack_ratio > 0.68:
			draw_line(o + Vector2(8, 8), o + Vector2(13, 13), ccol, 1.5)
			draw_line(o + Vector2(12, 3), o + Vector2(9, 7), ccol, 1.0)
