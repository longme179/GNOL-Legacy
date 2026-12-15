class_name CropManager2D
extends Node
## CropManager2D — Stardew Valley crop planting, watering, daily growth & harvesting on 2D tiles (v4.0).

var crops: Dictionary = {} # "f0:x,y" -> {"crop_id": String, "stage": int, "watered": bool, "floor": int, "x": int, "y": int}


func plant_crop(floor_idx: int, cell: Vector2i, crop_id: String, is_watered: bool) -> void:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	crops[key] = {"crop_id": crop_id, "stage": 0, "watered": is_watered, "floor": floor_idx, "x": cell.x, "y": cell.y}


func water_cell(floor_idx: int, cell: Vector2i) -> void:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	if crops.has(key):
		(crops[key] as Dictionary)["watered"] = true


func water_all_surface_crops(chunk_mgr: ChunkManager2D = null) -> int:
	var count: int = 0
	for k: Variant in crops.keys():
		var rec: Dictionary = crops[k] as Dictionary
		if int(rec.get("floor", 0)) == 0:
			rec["watered"] = true
			count += 1
			if chunk_mgr != null and chunk_mgr.active_floor == 0:
				var cell: Vector2i = Vector2i(int(rec.get("x", 0)), int(rec.get("y", 0)))
				chunk_mgr.set_tile_at(&"ground", cell, 4)
	return count


func on_new_day(chunk_mgr: ChunkManager2D, seasons: SeasonWeatherSystem = null, has_greenhouse: bool = false, keep_water_chance: float = 0.0) -> void:
	if chunk_mgr == null:
		return
	for k: Variant in crops.keys():
		var rec: Dictionary = crops[k] as Dictionary
		var fl: int = int(rec.get("floor", 0))
		var cell: Vector2i = Vector2i(int(rec.get("x", 0)), int(rec.get("y", 0)))
		var cid: String = str(rec.get("crop_id", "crop_sunblossom"))
		var can_grow: bool = seasons == null or seasons.is_crop_in_season(cid, has_greenhouse)
		if bool(rec.get("watered", false)) and can_grow:
			var st: int = mini(2, int(rec.get("stage", 0)) + 1)
			rec["stage"] = st
			var stay_wet: bool = keep_water_chance > 0.0 and randf() < keep_water_chance
			rec["watered"] = stay_wet
			if fl == chunk_mgr.active_floor:
				chunk_mgr.set_tile_at(&"object", cell, 12 + st)
				chunk_mgr.set_tile_at(&"ground", cell, 4 if stay_wet else 3)


func harvest_cell(floor_idx: int, cell: Vector2i) -> Dictionary:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	if not crops.has(key):
		return {"id": "herb_sunblossom", "qty": 2}
	var rec: Dictionary = crops[key] as Dictionary
	crops.erase(key)
	var gd: Node = get_node_or_null("/root/GameData") if is_inside_tree() else null
	var cdef: Dictionary = (gd.get("crops_by_id") as Dictionary).get(str(rec.get("crop_id", "crop_sunblossom")), {}) as Dictionary if gd != null else {}
	return {
		"id": str(cdef.get("yield_id", "herb_sunblossom")),
		"qty": randi_range(int(cdef.get("yield_min", 2)), int(cdef.get("yield_max", 3))),
	}


func export_dict() -> Dictionary:
	return crops.duplicate(true)


func load_dict(saved: Dictionary) -> void:
	crops = saved.duplicate(true)
