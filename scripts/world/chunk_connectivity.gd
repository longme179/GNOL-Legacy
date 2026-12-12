class_name ChunkConnectivity
extends RefCounted
## ChunkConnectivity — deterministic BFS flood-fill validator & soft-lock corridor repair (P2-T3).


static func flood_fill_reachable(grid: TacticalGrid, start_cell: Vector2i) -> PackedByteArray:
	var total: int = grid.width * grid.height
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(total)
	visited.fill(0)
	if not grid.in_bounds(start_cell):
		return visited
	var start_tile: TileState = grid.get_tile(start_cell)
	if start_tile == null or not start_tile.is_walkable(false):
		return visited

	var queue: Array[Vector2i] = [start_cell]
	visited[start_cell.y * grid.width + start_cell.x] = 1
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nxt: Vector2i = cur + dir
			if not grid.in_bounds(nxt):
				continue
			var idx: int = nxt.y * grid.width + nxt.x
			if visited[idx] != 0:
				continue
			var tile: TileState = grid.cells[idx]
			if tile != null and tile.is_walkable(false):
				visited[idx] = 1
				queue.append(nxt)
	return visited


static func inspect_connectivity(
	grid: TacticalGrid,
	start_cell: Vector2i,
	required_cells: Array[Vector2i]
) -> Dictionary:
	var visited: PackedByteArray = flood_fill_reachable(grid, start_cell)
	var reachable_count: int = 0
	var sealed_cells: Array[Vector2i] = []
	for z: int in range(grid.height):
		for x: int in range(grid.width):
			var idx: int = z * grid.width + x
			if visited[idx] != 0:
				reachable_count += 1
			else:
				var tile: TileState = grid.cells[idx]
				if tile != null and tile.is_walkable(false):
					sealed_cells.append(Vector2i(x, z))

	var unreachable_targets: Array[Vector2i] = []
	for req: Vector2i in required_cells:
		if not grid.in_bounds(req):
			unreachable_targets.append(req)
			continue
		if visited[req.y * grid.width + req.x] == 0:
			unreachable_targets.append(req)

	var all_targets_ok: bool = unreachable_targets.is_empty()
	var zero_sealed: bool = sealed_cells.is_empty()
	return {
		"connected": all_targets_ok and zero_sealed,
		"all_targets_connected": all_targets_ok,
		"reachable_count": reachable_count,
		"unreachable_targets": unreachable_targets,
		"sealed_walkable_count": sealed_cells.size(),
		"sealed_walkable_cells": sealed_cells,
		"visited": visited,
	}


static func validate_and_repair(
	grid: TacticalGrid,
	start_cell: Vector2i,
	required_cells: Array[Vector2i]
) -> Dictionary:
	var repaired_tiles: int = 0
	var breach_pillars: int = 0
	var pockets_fixed: int = 0

	if _degrade_to_stone_floor(grid, start_cell):
		repaired_tiles += 1
	for req: Vector2i in required_cells:
		if _degrade_to_stone_floor(grid, req):
			repaired_tiles += 1

	var status: Dictionary = inspect_connectivity(grid, start_cell, required_cells)
	var max_iters: int = grid.width * grid.height
	var iter_count: int = 0
	while not bool(status.get("connected", false)) and iter_count < max_iters:
		iter_count += 1
		var visited: PackedByteArray = status["visited"] as PackedByteArray
		var unreach: Array[Vector2i] = status["unreachable_targets"] as Array[Vector2i]
		if not unreach.is_empty():
			var target: Vector2i = unreach[0]
			var anchor: Vector2i = _find_nearest_visited(grid, visited, target, start_cell)
			var res: Vector2i = _carve_corridor(grid, anchor, target)
			repaired_tiles += res.x
			breach_pillars += res.y
		else:
			var sealed: Array[Vector2i] = status["sealed_walkable_cells"] as Array[Vector2i]
			if sealed.is_empty():
				break
			var pocket_cell: Vector2i = sealed[0]
			var anchor_p: Vector2i = _find_nearest_visited(grid, visited, pocket_cell, start_cell)
			var res_p: Vector2i = _carve_corridor(grid, anchor_p, pocket_cell)
			repaired_tiles += res_p.x
			breach_pillars += res_p.y
			pockets_fixed += 1
		status = inspect_connectivity(grid, start_cell, required_cells)

	status.erase("visited")
	status["repaired_tiles"] = repaired_tiles
	status["breach_pillars"] = breach_pillars
	status["sealed_pockets_fixed"] = pockets_fixed
	return status


static func _find_nearest_visited(
	grid: TacticalGrid,
	visited: PackedByteArray,
	target: Vector2i,
	fallback: Vector2i
) -> Vector2i:
	var best: Vector2i = fallback
	var best_dist: int = 1000000
	for z: int in range(grid.height):
		for x: int in range(grid.width):
			if visited[z * grid.width + x] == 0:
				continue
			var d: int = absi(x - target.x) + absi(z - target.y)
			if d < best_dist:
				best_dist = d
				best = Vector2i(x, z)
	return best


static func _carve_corridor(grid: TacticalGrid, from_cell: Vector2i, to_cell: Vector2i) -> Vector2i:
	var repaired: int = 0
	var pillars: int = 0
	var cur: Vector2i = from_cell
	while cur.x != to_cell.x:
		cur.x += 1 if to_cell.x > cur.x else -1
		if _degrade_to_stone_floor(grid, cur):
			repaired += 1
			pillars += _soften_flanking_wall(grid, cur, Vector2i(0, 1))
	while cur.y != to_cell.y:
		cur.y += 1 if to_cell.y > cur.y else -1
		if _degrade_to_stone_floor(grid, cur):
			repaired += 1
			pillars += _soften_flanking_wall(grid, cur, Vector2i(1, 0))
	return Vector2i(repaired, pillars)


static func _degrade_to_stone_floor(grid: TacticalGrid, cell: Vector2i) -> bool:
	var tile: TileState = grid.get_tile(cell)
	if tile == null or tile.is_walkable(false):
		return false
	tile.base_terrain = &"stone_floor"
	tile.structural_hp = 0
	return true


static func _soften_flanking_wall(grid: TacticalGrid, cell: Vector2i, side_dir: Vector2i) -> int:
	var flank: Vector2i = cell + side_dir
	var tile: TileState = grid.get_tile(flank)
	if tile != null and tile.base_terrain == &"solid_wall":
		tile.base_terrain = &"ruin_pillar"
		tile.structural_hp = 2
		return 1
	return 0
