class_name LosRaycaster
extends RefCounted
## LosRaycaster — deterministic integer Bresenham line-of-sight raycaster (P1-T3).
##
## Intermediate cells block LoS whenever tile.blocks_los() is true
## (solid_wall, ruin_pillar, closed_gate, smoke_cloud, steam_mist).
## Destination cell blocks LoS if it is a blocking terrain wall/pillar/gate.


static func trace_ray(grid: TacticalGrid, from_cell: Vector2i, to_cell: Vector2i) -> Dictionary:
	var visited: Array[Vector2i] = []
	if grid == null or not grid.in_bounds(from_cell) or not grid.in_bounds(to_cell):
		return {
			"has_los": false,
			"blocked_cell": to_cell,
			"blocker_reason": &"out_of_bounds",
			"visited_cells": visited,
		}

	if from_cell == to_cell:
		visited.append(from_cell)
		return {
			"has_los": true,
			"blocked_cell": Vector2i(-1, -1),
			"blocker_reason": &"",
			"visited_cells": visited,
		}

	var x0: int = from_cell.x
	var y0: int = from_cell.y
	var x1: int = to_cell.x
	var y1: int = to_cell.y
	var dx: int = absi(x1 - x0)
	var dy: int = absi(y1 - y0)
	var sx: int = 1 if x0 < x1 else -1
	var sy: int = 1 if y0 < y1 else -1
	var err: int = dx - dy

	while true:
		var curr: Vector2i = Vector2i(x0, y0)
		visited.append(curr)
		if curr != from_cell:
			var tile: TileState = grid.get_tile(curr)
			if tile == null:
				return {
					"has_los": false,
					"blocked_cell": curr,
					"blocker_reason": &"out_of_bounds",
					"visited_cells": visited,
				}
			var is_intermediate: bool = curr != to_cell
			var is_blocker_wall: bool = TileState.BLOCKING_TERRAINS.has(tile.base_terrain)
			if (is_intermediate and tile.blocks_los()) or (not is_intermediate and is_blocker_wall):
				var reason: StringName = &"terrain" if is_blocker_wall else &"gas"
				return {
					"has_los": false,
					"blocked_cell": curr,
					"blocker_reason": reason,
					"visited_cells": visited,
				}
		if x0 == x1 and y0 == y1:
			break
		var e2: int = 2 * err
		if e2 > -dy:
			err -= dy
			x0 += sx
		if e2 < dx:
			err += dx
			y0 += sy

	return {
		"has_los": true,
		"blocked_cell": Vector2i(-1, -1),
		"blocker_reason": &"",
		"visited_cells": visited,
	}


static func has_los(grid: TacticalGrid, from_cell: Vector2i, to_cell: Vector2i) -> bool:
	var result: Dictionary = trace_ray(grid, from_cell, to_cell)
	return bool(result.get("has_los", false))
