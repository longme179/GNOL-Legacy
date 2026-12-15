class_name HousingValidator2D
extends RefCounted
## HousingValidator2D — Terraria-style enclosed room flood-fill validator for Guild NPC move-in (v4.0).

const MIN_ROOM_TILES: int = 12
const MAX_ROOM_TILES: int = 120


static func validate_room_at(chunk_mgr: ChunkManager2D, start_cell: Vector2i) -> Dictionary:
	if chunk_mgr == null:
		return {"valid": false, "reason": "No world loaded."}
	var start_c: Dictionary = chunk_mgr.get_cell_data(start_cell)
	if _is_boundary_wall(int(start_c.get("wall", -1))):
		return {"valid": false, "reason": "Start cell is inside a wall."}

	var visited: Dictionary = {start_cell: true}
	var queue: Array[Vector2i] = [start_cell]
	var has_door: bool = false
	var has_light: bool = false
	var has_furniture: bool = false

	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front() as Vector2i
		if visited.size() > MAX_ROOM_TILES:
			return {"valid": false, "reason": "Room is not enclosed (too large or missing wall)."}
		var cd: Dictionary = chunk_mgr.get_cell_data(cur)
		var oid: int = int(cd.get("object", -1))
		var wid: int = int(cd.get("wall", -1))
		if oid in [3, 8, 9] or wid == 13: has_light = true
		if oid in [2, 6, 7]: has_furniture = true

		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var nxt: Vector2i = cur + dir
			if visited.has(nxt):
				continue
			var nd: Dictionary = chunk_mgr.get_cell_data(nxt)
			var nwid: int = int(nd.get("wall", -1))
			if nwid == 10 or nwid == 11:
				has_door = true
				continue
			if _is_boundary_wall(nwid):
				continue
			visited[nxt] = true
			queue.append(nxt)

	if visited.size() < MIN_ROOM_TILES:
		return {"valid": false, "reason": "Room too small (need >= 12 interior tiles)."}
	if not has_door:
		return {"valid": false, "reason": "Missing Wooden Door."}
	if not has_light:
		return {"valid": false, "reason": "Missing Light Source (Torch, Lantern, or Furnace)."}
	if not has_furniture:
		return {"valid": false, "reason": "Missing Furniture (Bed, Workbench, or Chest)."}
	return {"valid": true, "area": visited.size(), "center": start_cell}


static func _is_boundary_wall(wid: int) -> bool:
	return wid >= 0 and wid != 13 and wid != 14 and wid != 15
