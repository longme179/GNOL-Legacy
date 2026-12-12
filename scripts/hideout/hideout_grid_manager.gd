class_name HideoutGridManager
extends RefCounted
## HideoutGridManager — 12x12..24x24 grid sizing, layered placement, & 4-dir BFS doorway check (P3-T3).

const SAVE_TMP: String = "user://saves/hideout.tmp"
const SAVE_PATH: String = "user://saves/hideout.json"
const DEFAULT_HIDEOUT_PATH: String = "res://data/hideout/default_hideout.json"
const LAYERS: Array[String] = ["FLOOR_RUG", "SOLID_FURNITURE", "WALL_DECOR", "WARM_LIGHT"]
const STOW_PRIORITY: Array[String] = ["WARM_LIGHT", "WALL_DECOR", "SOLID_FURNITURE", "FLOOR_RUG"]

var grid_size: Vector2i = Vector2i(12, 12)
var spawn_cell: Vector2i = Vector2i(5, 5)
var room_id: String = "guild_corner_tier1"
var room_name_key: String = "FURNITURE_ROOM_CORNER_T1_NAME"
var share_code: String = "GNOL-ARCH-0001"
var floor_tile_key: String = "TILE_STONE_FLOOR"
var updated_at_iso: String = ""
var placed_furniture: Array[Dictionary] = []
var relic_pedestals: Array[Dictionary] = []
var mannequins: Array[Dictionary] = []
var owner_showcase: Dictionary = {}
var _next_instance_seq: int = 1
var _registry: ResourceRegistry = null


func _init(registry: ResourceRegistry = null) -> void:
	_registry = registry if registry != null else ResourceRegistry.new()
	if _registry.furniture_by_id.is_empty():
		_registry.load_all()


static func compute_grid_size(meta: Dictionary) -> Vector2i:
	var fame: int = maxi(0, int(meta.get("hideout_fame", 0)))
	var unlocked: Variant = meta.get("unlocked_hideout_expansions", [])
	var exp_list: Array = unlocked as Array if unlocked is Array else []
	if exp_list.has("hideout_tier_4_24x24") or fame >= 300: return Vector2i(24, 24)
	if exp_list.has("hideout_tier_3_20x20") or fame >= 150: return Vector2i(20, 20)
	if exp_list.has("hideout_tier_2_16x16") or fame >= 50: return Vector2i(16, 16)
	return Vector2i(12, 12)


static func normalize_rot(rot: int) -> int:
	return posmod(int(round(float(rot) / 90.0)), 4) * 90


static func get_effective_footprint(base_fp: Vector2i, rot: int) -> Vector2i:
	var r: int = normalize_rot(rot)
	return Vector2i(maxi(1, base_fp.y), maxi(1, base_fp.x)) if (r == 90 or r == 270) else Vector2i(maxi(1, base_fp.x), maxi(1, base_fp.y))


static func get_footprint_cells(origin: Vector2i, base_fp: Vector2i, rot: int) -> Array[Vector2i]:
	var eff: Vector2i = get_effective_footprint(base_fp, rot)
	var cells: Array[Vector2i] = []
	for dz: int in range(eff.y):
		for dx: int in range(eff.x):
			cells.append(Vector2i(origin.x + dx, origin.y + dz))
	return cells


func get_doorway_cell() -> Vector2i: return Vector2i(int(floor(float(grid_size.x) / 2.0)), grid_size.y - 1)
func get_spawn_cell() -> Vector2i: return GridCoords.clamp_to_bounds(spawn_cell, grid_size)
func get_registry() -> ResourceRegistry: return _registry
func reset_instance_seq() -> void: _next_instance_seq = 1
func observe_instance_seq(num: int) -> void:
	if num >= _next_instance_seq: _next_instance_seq = num + 1
func alloc_instance_id() -> String:
	var out: String = "furn_%03d" % _next_instance_seq
	_next_instance_seq += 1
	return out


func sync_grid_tier(meta: Dictionary) -> void:
	var tier_size: Vector2i = compute_grid_size(meta)
	grid_size = Vector2i(maxi(grid_size.x, tier_size.x), maxi(grid_size.y, tier_size.y))
	spawn_cell = GridCoords.clamp_to_bounds(spawn_cell, grid_size)


func can_place_furniture(furniture_id: String, cell: Vector2i, rot: int, ignore_instance_id: String = "") -> Dictionary:
	var fdef: Dictionary = _registry.get_furniture(furniture_id)
	if fdef.is_empty(): return _res(false, &"HIDEOUT_ERR_UNKNOWN_ITEM", [] as Array[Vector2i], "")
	var fp: Vector2i = HideoutGridIO.read_vec2i(fdef.get("footprint", [1, 1]), Vector2i(1, 1))
	var cells: Array[Vector2i] = get_footprint_cells(cell, fp, rot)
	var layer: String = str(fdef.get("layer", "SOLID_FURNITURE"))
	for c: Vector2i in cells:
		if not GridCoords.is_within_bounds(c, grid_size): return _res(false, &"HIDEOUT_ERR_OUT_OF_BOUNDS", cells, layer)
	var blocks: bool = bool(fdef.get("blocks_movement", layer == "SOLID_FURNITURE"))
	if layer == "WALL_DECOR":
		for c: Vector2i in cells:
			if c.y != 0 and c.x != 0 and c.x != grid_size.x - 1: return _res(false, &"HIDEOUT_ERR_WALL_PERIMETER", cells, layer)
		return _res(false, &"HIDEOUT_ERR_WALL_OVERLAP", cells, layer) if _overlaps_layer(cells, "WALL_DECOR", ignore_instance_id) else _res(true, &"HIDEOUT_STATUS_VALID", cells, layer)
	if layer == "FLOOR_RUG":
		return _res(false, &"HIDEOUT_ERR_RUG_OVERLAP", cells, layer) if _overlaps_layer(cells, "FLOOR_RUG", ignore_instance_id) else _res(true, &"HIDEOUT_STATUS_VALID", cells, layer)
	if layer == "WARM_LIGHT":
		if _overlaps_layer(cells, "WARM_LIGHT", ignore_instance_id) or (blocks and _overlaps_solid_or_fixture(cells, ignore_instance_id)):
			return _res(false, &"HIDEOUT_ERR_LIGHT_OVERLAP", cells, layer)
	elif _overlaps_solid_or_fixture(cells, ignore_instance_id):
		return _res(false, &"HIDEOUT_ERR_SOLID_OVERLAP", cells, layer)
	if blocks and (cells.has(get_doorway_cell()) or cells.has(get_spawn_cell()) or not _is_doorway_connected_with(cells, ignore_instance_id)):
		return _res(false, &"HIDEOUT_ERR_DOORWAY_BLOCKED", cells, layer)
	return _res(true, &"HIDEOUT_STATUS_VALID", cells, layer)


func place_furniture(furniture_id: String, cell: Vector2i, rot: int) -> Dictionary:
	var check: Dictionary = can_place_furniture(furniture_id, cell, rot)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason_key": check.get("reason_key", &"HIDEOUT_ERR_SOLID_OVERLAP"), "instance": {}}
	var fdef: Dictionary = _registry.get_furniture(furniture_id)
	var fp: Vector2i = HideoutGridIO.read_vec2i(fdef.get("footprint", [1, 1]), Vector2i(1, 1))
	var inst: Dictionary = {
		"instance_id": alloc_instance_id(), "furniture_id": furniture_id,
		"name_key": str(fdef.get("name_key", "")), "desc_key": str(fdef.get("desc_key", "")),
		"layer": str(fdef.get("layer", "SOLID_FURNITURE")),
		"x": cell.x, "z": cell.y, "rot": normalize_rot(rot),
		"footprint": [fp.x, fp.y], "blocks_movement": bool(fdef.get("blocks_movement", true)),
	}
	placed_furniture.append(inst)
	return {"ok": true, "reason_key": &"HIDEOUT_STATUS_PLACED", "instance": inst.duplicate(true)}


func move_or_rotate_instance(instance_id: String, new_cell: Vector2i, new_rot: int) -> Dictionary:
	var idx: int = _find_instance_index(instance_id)
	if idx < 0: return {"ok": false, "reason_key": &"HIDEOUT_ERR_UNKNOWN_ITEM", "instance": {}}
	var item: Dictionary = placed_furniture[idx]
	var check: Dictionary = can_place_furniture(str(item.get("furniture_id", "")), new_cell, new_rot, instance_id)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason_key": check.get("reason_key", &"HIDEOUT_ERR_SOLID_OVERLAP"), "instance": {}}
	item["x"] = new_cell.x; item["z"] = new_cell.y; item["rot"] = normalize_rot(new_rot)
	return {"ok": true, "reason_key": &"HIDEOUT_STATUS_MOVED", "instance": item.duplicate(true)}


func find_item_at(cell: Vector2i, preferred_layer: String = "") -> Dictionary:
	var order: Array[String] = []
	if not preferred_layer.is_empty(): order.append(preferred_layer)
	for lyr: String in STOW_PRIORITY:
		if not order.has(lyr): order.append(lyr)
	for lyr: String in order:
		for i: int in range(placed_furniture.size() - 1, -1, -1):
			var item: Dictionary = placed_furniture[i]
			if str(item.get("layer", "")) == lyr and _get_item_cells(item).has(cell):
				return item.duplicate(true)
	return {}


func stow_item_at(cell: Vector2i, preferred_layer: String = "") -> Dictionary:
	var found: Dictionary = find_item_at(cell, preferred_layer)
	if found.is_empty(): return {"ok": false, "removed": {}}
	stow_instance(str(found.get("instance_id", "")))
	return {"ok": true, "removed": found}


func stow_instance(instance_id: String) -> bool:
	var idx: int = _find_instance_index(instance_id)
	if idx < 0: return false
	placed_furniture.remove_at(idx)
	return true


func is_cell_walkable(cell: Vector2i) -> bool:
	return GridCoords.is_within_bounds(cell, grid_size) and not _build_blocked_map("").has(cell)


func save_hideout() -> bool: return HideoutGridIO.save_atomic(self, SAVE_TMP, SAVE_PATH)
func load_hideout(meta: Dictionary = {}) -> bool: return HideoutGridIO.load_with_fallback(self, SAVE_PATH, SAVE_TMP, DEFAULT_HIDEOUT_PATH, meta)
func to_dict() -> Dictionary: return HideoutGridIO.to_dict(self)
func apply_dict(doc: Dictionary) -> void: HideoutGridIO.apply_dict(self, doc)


func _res(ok: bool, key: StringName, cells: Array[Vector2i], layer: String) -> Dictionary:
	return {"ok": ok, "reason_key": key, "cells": cells, "layer": layer}


func _overlaps_layer(cells: Array[Vector2i], layer_name: String, ignore_id: String) -> bool:
	for item: Dictionary in placed_furniture:
		if str(item.get("instance_id", "")) == ignore_id or str(item.get("layer", "")) != layer_name: continue
		for c: Vector2i in _get_item_cells(item):
			if cells.has(c): return true
	return false


func _overlaps_solid_or_fixture(cells: Array[Vector2i], ignore_id: String) -> bool:
	var blocked: Dictionary = _build_blocked_map(ignore_id)
	for c: Vector2i in cells:
		if blocked.has(c): return true
	return false


func _build_blocked_map(ignore_id: String) -> Dictionary:
	var blocked: Dictionary = {}
	for item: Dictionary in placed_furniture:
		if str(item.get("instance_id", "")) == ignore_id or not bool(item.get("blocks_movement", false)): continue
		for c: Vector2i in _get_item_cells(item): blocked[c] = true
	for p: Dictionary in relic_pedestals: blocked[Vector2i(int(p.get("x", 0)), int(p.get("z", 0)))] = true
	for m: Dictionary in mannequins: blocked[Vector2i(int(m.get("x", 0)), int(m.get("z", 0)))] = true
	return blocked


func _is_doorway_connected_with(extra_blocked: Array[Vector2i], ignore_id: String) -> bool:
	var blocked: Dictionary = _build_blocked_map(ignore_id)
	for c: Vector2i in extra_blocked: blocked[c] = true
	var start: Vector2i = get_doorway_cell()
	var goal: Vector2i = get_spawn_cell()
	if blocked.has(start) or blocked.has(goal): return false
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]; head += 1
		if cur == goal: return true
		for dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nxt: Vector2i = cur + dir
			if GridCoords.is_within_bounds(nxt, grid_size) and not blocked.has(nxt) and not visited.has(nxt):
				visited[nxt] = true; queue.append(nxt)
	return false


func _get_item_cells(item: Dictionary) -> Array[Vector2i]:
	var origin: Vector2i = Vector2i(int(item.get("x", 0)), int(item.get("z", 0)))
	var fp: Vector2i = HideoutGridIO.read_vec2i(item.get("footprint", [1, 1]), Vector2i(1, 1))
	return get_footprint_cells(origin, fp, int(item.get("rot", 0)))


func _find_instance_index(instance_id: String) -> int:
	for i: int in range(placed_furniture.size()):
		if str(placed_furniture[i].get("instance_id", "")) == instance_id: return i
	return -1
