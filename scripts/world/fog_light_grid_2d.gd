class_name FogLightGrid2D
extends Node2D
## FogLightGrid2D — Bridge #3: 1-Tile Wall-Face Light Penetration Cap & Persistent Fog-of-War Tracker (v4.7.0).
## Light propagates freely through open floor tiles, illuminates the FIRST solid wall face it hits
## (so embedded ore veins sparkle!), and strictly caps penetration at depth 1 behind solid walls.

const TILE_SIZE: int = 16
const MAX_PENETRATION_SOLID: int = 1

var _chunk_mgr: ChunkManager2D = null
var _player: PlayerController2D = null
var _explored_by_floor: Dictionary = {} # "f0" -> Dictionary of "x,y": true
var _visible_cells: Dictionary = {} # Vector2i -> float brightness (0..1)
var _update_accum: float = 0.0
var _last_player_cell: Vector2i = Vector2i(999999, 999999)
var _last_floor: int = -1


func setup(p_chunks: ChunkManager2D, p_player: PlayerController2D) -> void:
	_chunk_mgr = p_chunks
	_player = p_player
	z_index = 22
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat


func _process(delta: float) -> void:
	if _chunk_mgr == null or _player == null:
		return
	_update_accum += delta
	var pcell: Vector2i = _chunk_mgr.world_to_cell(_player.global_position)
	if _update_accum >= 0.18 or pcell != _last_player_cell or _chunk_mgr.active_floor != _last_floor:
		_update_accum = 0.0
		_last_player_cell = pcell
		_last_floor = _chunk_mgr.active_floor
		_recompute_visibility(pcell)
		queue_redraw()


func is_cell_explored(floor_idx: int, cell: Vector2i) -> bool:
	var fk: String = "f%d" % floor_idx
	if not _explored_by_floor.has(fk):
		return false
	return (_explored_by_floor[fk] as Dictionary).has("%d,%d" % [cell.x, cell.y])


func get_explored_count(floor_idx: int) -> int:
	var fk: String = "f%d" % floor_idx
	return (_explored_by_floor.get(fk, {}) as Dictionary).size()


func get_cell_light(cell: Vector2i) -> float:
	return float(_visible_cells.get(cell, 0.0))


func export_dict() -> Dictionary:
	return _explored_by_floor.duplicate(true)


func load_dict(d: Dictionary) -> void:
	_explored_by_floor = d.duplicate(true)


func _recompute_visibility(origin: Vector2i) -> void:
	_visible_cells.clear()
	var fk: String = "f%d" % _chunk_mgr.active_floor
	if not _explored_by_floor.has(fk):
		_explored_by_floor[fk] = {}
	var exp_map: Dictionary = _explored_by_floor[fk] as Dictionary

	var base_rad: int = 9 if _chunk_mgr.active_floor > 0 else 12
	if _player != null and _player.inventory != null and str(_player.inventory.equip.get("offhand", "")) == "off_flare_lantern":
		base_rad += 3
	if _chunk_mgr.generator != null and str(_chunk_mgr.generator.get_stratum_mutator(_chunk_mgr.active_floor).get("id", "")) == "dim_light":
		base_rad = maxi(5, int(roundf(float(base_rad) * 0.72)))

	# BFS flood-fill with strict 1-tile solid wall penetration cap
	var queue: Array[Array] = [[origin, 0, 0]] # [cell, dist, solid_depth]
	var visited_depth: Dictionary = {origin: 0}
	var head: int = 0
	while head < queue.size():
		var cur: Array = queue[head]
		head += 1
		var c: Vector2i = cur[0] as Vector2i
		var dist: int = int(cur[1])
		var sdepth: int = int(cur[2])
		var euc: float = Vector2(c - origin).length()
		var lum: float = clampf(1.0 - (euc / float(base_rad + 1)), 0.12, 1.0)
		if lum > float(_visible_cells.get(c, 0.0)):
			_visible_cells[c] = lum
		exp_map["%d,%d" % [c.x, c.y]] = true
		if euc >= float(base_rad) or sdepth >= MAX_PENETRATION_SOLID:
			continue
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = c + off
			var ndist: int = dist + 1
			if Vector2(nxt - origin).length() > float(base_rad):
				continue
			var cd: Dictionary = _chunk_mgr.get_cell_data(nxt)
			var wid: int = int(cd.get("wall", -1))
			var is_solid_wall: bool = (wid >= 0 and wid <= 9)
			var nsdepth: int = (sdepth + 1) if is_solid_wall else 0
			if nsdepth > MAX_PENETRATION_SOLID:
				continue
			if not visited_depth.has(nxt) or int(visited_depth[nxt]) > nsdepth:
				visited_depth[nxt] = nsdepth
				queue.append([nxt, ndist, nsdepth])


func _draw() -> void:
	# Underground only: draw crisp dark shroud over solid-wall interiors beyond the 1-tile lit face!
	if _chunk_mgr == null or _player == null or _chunk_mgr.active_floor == 0:
		return
	var pcell: Vector2i = _chunk_mgr.world_to_cell(_player.global_position)
	for dy: int in range(-18, 19):
		for dx: int in range(-24, 25):
			var c: Vector2i = pcell + Vector2i(dx, dy)
			var pos: Vector2 = Vector2(float(c.x * TILE_SIZE), float(c.y * TILE_SIZE))
			if _chunk_mgr.is_cell_lit(c, 5.5):
				continue
			if _visible_cells.has(c):
				var lum: float = float(_visible_cells[c])
				if lum < 0.85:
					draw_rect(Rect2(pos, Vector2(TILE_SIZE, TILE_SIZE)), Color(0.02, 0.02, 0.03, clampf((0.85 - lum) * 0.82, 0.0, 0.68)))
				continue
			var alpha: float = 0.58 if is_cell_explored(_chunk_mgr.active_floor, c) else 1.0
			draw_rect(Rect2(pos, Vector2(TILE_SIZE, TILE_SIZE)), Color(0.02, 0.02, 0.03, alpha))
