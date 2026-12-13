class_name HideoutGridIO
extends RefCounted
## HideoutGridIO — atomic JSON persistence & default_hideout hydration helpers for HideoutGridManager (P3-T3).


static func save_atomic(mgr: HideoutGridManager, save_tmp: String, save_path: String) -> bool:
	var dir_err: Error = DirAccess.make_dir_recursive_absolute("user://saves")
	if dir_err != OK and not DirAccess.dir_exists_absolute("user://saves"):
		return false
	mgr.updated_at_iso = Time.get_datetime_string_from_system(false, false)
	var json_text: String = JSON.stringify(to_dict(mgr), "\t")
	var f: FileAccess = FileAccess.open(save_tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(json_text)
	f.flush()
	f.close()
	if DirAccess.rename_absolute(save_tmp, save_path) != OK:
		var f2: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(json_text)
		f2.flush()
		f2.close()
		DirAccess.remove_absolute(save_tmp)
	SaveWebSync.sync_to_idbfs()
	return true


static func load_with_fallback(mgr: HideoutGridManager, save_path: String, save_tmp: String, default_path: String, meta: Dictionary) -> bool:
	var doc: Dictionary = read_json_file(save_path)
	if doc.is_empty():
		doc = read_json_file(save_tmp)
	if doc.is_empty():
		doc = read_json_file(default_path)
	if doc.is_empty():
		return false
	apply_dict(mgr, doc)
	if not meta.is_empty():
		mgr.sync_grid_tier(meta)
	return true


static func to_dict(mgr: HideoutGridManager) -> Dictionary:
	var furn_out: Array[Dictionary] = []
	for f: Dictionary in mgr.placed_furniture:
		furn_out.append(f.duplicate(true))
	return {
		"schema_version": 1,
		"room_id": mgr.room_id,
		"room_name_key": mgr.room_name_key,
		"share_code": mgr.share_code,
		"grid_size": [mgr.grid_size.x, mgr.grid_size.y],
		"floor_tile_key": mgr.floor_tile_key,
		"updated_at_iso": mgr.updated_at_iso,
		"furniture": furn_out,
		"relic_pedestals": mgr.relic_pedestals.duplicate(true),
		"mannequins": mgr.mannequins.duplicate(true),
		"owner_showcase": mgr.owner_showcase.duplicate(true),
	}


static func apply_dict(mgr: HideoutGridManager, raw_doc: Dictionary) -> void:
	var doc: Dictionary = raw_doc
	if raw_doc.has("layout") or raw_doc.has("f") or raw_doc.has("p") or raw_doc.has("m"):
		doc = HideoutSerializer.hydrate_dict(raw_doc, mgr.get_registry())
	mgr.room_id = str(doc.get("room_id", "guild_corner_tier1"))
	mgr.room_name_key = str(doc.get("room_name_key", "FURNITURE_ROOM_CORNER_T1_NAME"))
	mgr.share_code = str(doc.get("share_code", "GNOL-ARCH-0001"))
	mgr.grid_size = read_vec2i(doc.get("grid_size", [12, 12]), Vector2i(12, 12))
	mgr.floor_tile_key = str(doc.get("floor_tile_key", "TILE_STONE_FLOOR"))
	mgr.updated_at_iso = str(doc.get("updated_at_iso", ""))
	mgr.placed_furniture.clear()
	mgr.relic_pedestals.clear()
	mgr.mannequins.clear()
	mgr.reset_instance_seq()
	for raw: Variant in doc.get("furniture", []) as Array:
		if raw is Dictionary:
			mgr.placed_furniture.append(_hydrate_furniture(mgr, raw as Dictionary))
	for raw_p: Variant in doc.get("relic_pedestals", []) as Array:
		if raw_p is Dictionary:
			var p_rec: Dictionary = (raw_p as Dictionary).duplicate(true)
			p_rec["rot"] = HideoutGridManager.normalize_rot(int(p_rec.get("rot", 0)))
			mgr.relic_pedestals.append(p_rec)
	for raw_m: Variant in doc.get("mannequins", []) as Array:
		if raw_m is Dictionary:
			var m_rec: Dictionary = (raw_m as Dictionary).duplicate(true)
			m_rec["rot"] = HideoutGridManager.normalize_rot(int(m_rec.get("rot", 0)))
			mgr.mannequins.append(m_rec)
	mgr.owner_showcase = (doc.get("owner_showcase", {}) as Dictionary).duplicate(true) if doc.get("owner_showcase") is Dictionary else {}


static func _hydrate_furniture(mgr: HideoutGridManager, raw: Dictionary) -> Dictionary:
	var rec: Dictionary = raw.duplicate(true)
	var fid: String = str(rec.get("furniture_id", ""))
	var fdef: Dictionary = mgr.get_registry().get_furniture(fid)
	if not fdef.is_empty():
		rec["layer"] = str(rec.get("layer", fdef.get("layer", "SOLID_FURNITURE")))
		rec["blocks_movement"] = bool(rec.get("blocks_movement", fdef.get("blocks_movement", true)))
		if not rec.has("footprint"):
			rec["footprint"] = fdef.get("footprint", [1, 1])
	else:
		rec["layer"] = str(rec.get("layer", "SOLID_FURNITURE" if bool(rec.get("blocks_movement", true)) else "FLOOR_RUG"))
	var iid: String = str(rec.get("instance_id", ""))
	if iid.is_empty():
		rec["instance_id"] = mgr.alloc_instance_id()
	elif iid.begins_with("furn_"):
		mgr.observe_instance_seq(int(iid.substr(5)))
	rec["rot"] = HideoutGridManager.normalize_rot(int(rec.get("rot", 0)))
	return rec


static func read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return (parsed as Dictionary) if (parsed is Dictionary and int((parsed as Dictionary).get("schema_version", 0)) == 1) else {}


static func read_vec2i(raw: Variant, fallback: Vector2i) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(int((raw as Array)[0]), int((raw as Array)[1]))
	return fallback
