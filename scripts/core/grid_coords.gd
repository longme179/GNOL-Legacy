class_name GridCoords
extends RefCounted
## GridCoords — deterministic conversions between 2D tactical cells and 3D HD-2D world space.
##
## Coordinate Contract (see docs/03_GODOT4_ARCHITECTURE.md & docs/04_SPRITE_SHADER_CONTRACT.md):
## - 1 tactical cell = 1.0m x 1.0m on the XZ plane (Y is vertical height).
## - 32 px tile = 1.0m -> PIXEL_SIZE = 1.0 / 32.0 = 0.03125.
## - Cell (x, z) center sits at Vector3(x * 1.0, y, z * 1.0).
## - Cardinal vectors: North (0, -1), South (0, 1), West (-1, 0), East (1, 0).

const TILE_SIZE: float = 1.0
const PIXEL_SIZE: float = 0.03125

const DIR_NORTH: Vector2i = Vector2i(0, -1)
const DIR_SOUTH: Vector2i = Vector2i(0, 1)
const DIR_WEST: Vector2i = Vector2i(-1, 0)
const DIR_EAST: Vector2i = Vector2i(1, 0)
const CARDINAL_DIRS: Array[Vector2i] = [DIR_NORTH, DIR_EAST, DIR_SOUTH, DIR_WEST]


static func cell_to_world(cell: Vector2i, y: float = 0.0) -> Vector3:
	return Vector3(float(cell.x) * TILE_SIZE, y, float(cell.y) * TILE_SIZE)


static func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(roundi(pos.x / TILE_SIZE), roundi(pos.z / TILE_SIZE))


static func facing_to_label(dir: Vector2i) -> String:
	if dir == DIR_NORTH:
		return "N"
	if dir == DIR_SOUTH:
		return "S"
	if dir == DIR_WEST:
		return "W"
	if dir == DIR_EAST:
		return "E"
	return "S"


static func rotate_clockwise(dir: Vector2i) -> Vector2i:
	return Vector2i(-dir.y, dir.x)


static func rotate_counter_clockwise(dir: Vector2i) -> Vector2i:
	return Vector2i(dir.y, -dir.x)


static func manhattan_distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func is_within_bounds(cell: Vector2i, grid_size: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size.x and cell.y < grid_size.y


static func clamp_to_bounds(cell: Vector2i, grid_size: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(cell.x, 0, maxi(0, grid_size.x - 1)),
		clampi(cell.y, 0, maxi(0, grid_size.y - 1))
	)


static func step_in_direction(cell: Vector2i, dir: Vector2i, steps: int = 1) -> Vector2i:
	return cell + (dir * steps)
