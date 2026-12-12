class_name HideoutFixtureOps
extends RefCounted
## HideoutFixtureOps — placement, move/rotate, stow, & relic/preset cycling for Pedestals & Mannequins (P3-T4).

const MAX_PEDESTALS: int = 12
const MAX_MANNEQUINS: int = 6


static func can_place_fixture(mgr: HideoutGridManager, cell: Vector2i, ignore_fixture_id: String = "") -> Dictionary:
	if mgr == null or not GridCoords.is_within_bounds(cell, mgr.grid_size):
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_OUT_OF_BOUNDS"}
	if cell == mgr.get_doorway_cell() or cell == mgr.get_spawn_cell():
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_DOORWAY_BLOCKED"}
	if _cell_has_solid_or_fixture(mgr, cell, ignore_fixture_id):
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_SOLID_OVERLAP"}
	if not _doorway_connected_without(mgr, [cell] as Array[Vector2i], ignore_fixture_id):
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_DOORWAY_BLOCKED"}
	return {"ok": true, "reason_key": &"HIDEOUT_STATUS_VALID"}


static func place_pedestal(mgr: HideoutGridManager, cell: Vector2i, rot: int, meta: Dictionary = {}) -> Dictionary:
	if mgr == null:
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_UNKNOWN_ITEM", "params": {}}
	if mgr.relic_pedestals.size() >= MAX_PEDESTALS:
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_MAX_PEDESTALS", "params": {"max": MAX_PEDESTALS}}
	var chk: Dictionary = can_place_fixture(mgr, cell)
	if not bool(chk.get("ok", false)):
		return {"ok": false, "reason_key": chk["reason_key"], "params": {}}
	var pid: String = _alloc_fixture_id(mgr.relic_pedestals, "pedestal_id", "ped_%03d")
	var entry: Dictionary = {
		"pedestal_id": pid,
		"name_key": "FURNITURE_RELIC_PEDESTAL_NAME",
		"desc_key": "FURNITURE_RELIC_PEDESTAL_DESC",
		"x": cell.x,
		"z": cell.y,
		"rot": HideoutGridManager.normalize_rot(rot),
		"displayed_item_id": "",
		"displayed_tier": 1,
		"displayed_rarity": "COMMON",
		"affix_ids": [],
	}
	var options: Array[Dictionary] = RelicPedestal3D.get_donated_relic_options(meta, mgr.get_registry())
	if not options.is_empty():
		_apply_relic_option(entry, options[0], mgr.get_registry())
	mgr.relic_pedestals.append(entry)
	return {"ok": true, "reason_key": &"HIDEOUT_STATUS_PEDESTAL_PLACED", "params": {"x": cell.x, "z": cell.y}, "entry": entry.duplicate(true)}


static func place_mannequin(mgr: HideoutGridManager, cell: Vector2i, rot: int, meta: Dictionary = {}) -> Dictionary:
	if mgr == null:
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_UNKNOWN_ITEM", "params": {}}
	if mgr.mannequins.size() >= MAX_MANNEQUINS:
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_MAX_MANNEQUINS", "params": {"max": MAX_MANNEQUINS}}
	var chk: Dictionary = can_place_fixture(mgr, cell)
	if not bool(chk.get("ok", false)):
		return {"ok": false, "reason_key": chk["reason_key"], "params": {}}
	var mid: String = _alloc_fixture_id(mgr.mannequins, "mannequin_id", "man_%03d")
	var preset: Dictionary = TransmogProfile.get_preset(meta)
	var entry: Dictionary = {
		"mannequin_id": mid,
		"name_key": "FURNITURE_TROPHY_MANNEQUIN_NAME",
		"desc_key": "FURNITURE_TROPHY_MANNEQUIN_DESC",
		"x": cell.x,
		"z": cell.y,
		"rot": HideoutGridManager.normalize_rot(rot),
		"preset_index": int(preset.get("preset_index", 0)),
		"label": str(preset.get("label", "")),
		"dye_palette_id": str(preset.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID)),
		"slot_dyes": (preset.get("slot_dyes", {}) as Dictionary).duplicate(true),
		"equipped_cosmetics": (preset.get("cosmetics", {}) as Dictionary).duplicate(true),
	}
	mgr.mannequins.append(entry)
	return {"ok": true, "reason_key": &"HIDEOUT_STATUS_MANNEQUIN_PLACED", "params": {"x": cell.x, "z": cell.y}, "entry": entry.duplicate(true)}


static func find_fixture_at(mgr: HideoutGridManager, cell: Vector2i) -> Dictionary:
	if mgr == null:
		return {}
	for i: int in range(mgr.relic_pedestals.size()):
		var p: Dictionary = mgr.relic_pedestals[i]
		if int(p.get("x", -1)) == cell.x and int(p.get("z", -1)) == cell.y:
			return {"kind": "pedestal", "index": i, "id": str(p.get("pedestal_id", "")), "entry": p}
	for j: int in range(mgr.mannequins.size()):
		var m: Dictionary = mgr.mannequins[j]
		if int(m.get("x", -1)) == cell.x and int(m.get("z", -1)) == cell.y:
			return {"kind": "mannequin", "index": j, "id": str(m.get("mannequin_id", "")), "entry": m}
	return {}


static func move_or_rotate_fixture(mgr: HideoutGridManager, fixture_id: String, new_cell: Vector2i, new_rot: int) -> Dictionary:
	var found: Dictionary = _find_by_id(mgr, fixture_id)
	if found.is_empty():
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_UNKNOWN_ITEM"}
	var chk: Dictionary = can_place_fixture(mgr, new_cell, fixture_id)
	if not bool(chk.get("ok", false)):
		return {"ok": false, "reason_key": chk["reason_key"]}
	var entry: Dictionary = found["entry"] as Dictionary
	entry["x"] = new_cell.x
	entry["z"] = new_cell.y
	entry["rot"] = HideoutGridManager.normalize_rot(new_rot)
	return {"ok": true, "reason_key": &"HIDEOUT_STATUS_MOVED", "entry": entry.duplicate(true)}


static func stow_fixture_at(mgr: HideoutGridManager, cell: Vector2i) -> Dictionary:
	var found: Dictionary = find_fixture_at(mgr, cell)
	if found.is_empty():
		return {"ok": false}
	var idx: int = int(found["index"])
	var entry: Dictionary = (found["entry"] as Dictionary).duplicate(true)
	if str(found["kind"]) == "pedestal":
		mgr.relic_pedestals.remove_at(idx)
	else:
		mgr.mannequins.remove_at(idx)
	return {"ok": true, "kind": str(found["kind"]), "removed": entry}


static func stow_fixture_by_id(mgr: HideoutGridManager, fixture_id: String) -> Dictionary:
	var found: Dictionary = _find_by_id(mgr, fixture_id)
	if found.is_empty():
		return {"ok": false}
	var idx: int = int(found["index"])
	var entry: Dictionary = (found["entry"] as Dictionary).duplicate(true)
	if str(found["kind"]) == "pedestal":
		mgr.relic_pedestals.remove_at(idx)
	else:
		mgr.mannequins.remove_at(idx)
	return {"ok": true, "kind": str(found["kind"]), "removed": entry}


static func cycle_fixture_at(mgr: HideoutGridManager, cell: Vector2i, meta: Dictionary) -> Dictionary:
	var found: Dictionary = find_fixture_at(mgr, cell)
	if found.is_empty():
		return {"ok": false, "reason_key": &"HIDEOUT_ERR_NOTHING_TO_STOW"}
	if str(found["kind"]) == "pedestal":
		var options: Array[Dictionary] = RelicPedestal3D.get_donated_relic_options(meta, mgr.get_registry())
		if options.is_empty():
			return {"ok": false, "reason_key": &"HIDEOUT_ERR_NO_DONATED_RELICS"}
		var ped: Dictionary = found["entry"] as Dictionary
		var cur_rid: String = str(ped.get("relic_id", ""))
		var next_idx: int = 0
		for i: int in range(options.size()):
			if str(options[i].get("id", "")) == cur_rid:
				next_idx = (i + 1) % options.size()
				break
		_apply_relic_option(ped, options[next_idx], mgr.get_registry())
		return {"ok": true, "kind": "pedestal", "name_key": "FURNITURE_RELIC_PEDESTAL_NAME"}
	var man: Dictionary = found["entry"] as Dictionary
	var next_p: int = posmod(int(man.get("preset_index", -1)) + 1, TransmogProfile.PRESET_COUNT)
	var preset: Dictionary = TransmogProfile.get_preset(meta, next_p)
	man["preset_index"] = next_p
	man["label"] = str(preset.get("label", ""))
	man["dye_palette_id"] = str(preset.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID))
	man["slot_dyes"] = (preset.get("slot_dyes", {}) as Dictionary).duplicate(true)
	man["equipped_cosmetics"] = (preset.get("cosmetics", {}) as Dictionary).duplicate(true)
	return {"ok": true, "kind": "mannequin", "name_key": "FURNITURE_TROPHY_MANNEQUIN_NAME"}


static func _apply_relic_option(ped: Dictionary, relic_rec: Dictionary, registry: ResourceRegistry) -> void:
	var item_id: String = str(relic_rec.get("item_id", ""))
	var item_def: Dictionary = registry.get_item(item_id) if registry != null else {}
	ped["relic_id"] = str(relic_rec.get("id", ""))
	ped["displayed_item_id"] = item_id
	ped["displayed_tier"] = maxi(1, int(item_def.get("tier", relic_rec.get("min_tier", 1))))
	ped["displayed_rarity"] = str(item_def.get("rarity", "RELIC")).to_upper()
	var affixes: Variant = item_def.get("default_affix_ids", [])
	ped["affix_ids"] = (affixes as Array).duplicate(true) if affixes is Array else []


static func _find_by_id(mgr: HideoutGridManager, fixture_id: String) -> Dictionary:
	if mgr == null or fixture_id.is_empty():
		return {}
	for i: int in range(mgr.relic_pedestals.size()):
		if str(mgr.relic_pedestals[i].get("pedestal_id", "")) == fixture_id:
			return {"kind": "pedestal", "index": i, "id": fixture_id, "entry": mgr.relic_pedestals[i]}
	for j: int in range(mgr.mannequins.size()):
		if str(mgr.mannequins[j].get("mannequin_id", "")) == fixture_id:
			return {"kind": "mannequin", "index": j, "id": fixture_id, "entry": mgr.mannequins[j]}
	return {}


static func _alloc_fixture_id(list: Array[Dictionary], key: String, fmt: String) -> String:
	var n: int = list.size() + 1
	while true:
		var cand: String = fmt % n
		var dup: bool = false
		for entry: Dictionary in list:
			if str(entry.get(key, "")) == cand:
				dup = true
				break
		if not dup:
			return cand
		n += 1
	return fmt % (list.size() + 1)


static func _cell_has_solid_or_fixture(mgr: HideoutGridManager, cell: Vector2i, ignore_fixture_id: String) -> bool:
	for item: Dictionary in mgr.placed_furniture:
		if not bool(item.get("blocks_movement", false)): continue
		var origin: Vector2i = Vector2i(int(item.get("x", 0)), int(item.get("z", 0)))
		var fp: Vector2i = HideoutGridIO.read_vec2i(item.get("footprint", [1, 1]), Vector2i(1, 1))
		if HideoutGridManager.get_footprint_cells(origin, fp, int(item.get("rot", 0))).has(cell): return true
	for p: Dictionary in mgr.relic_pedestals:
		if str(p.get("pedestal_id", "")) != ignore_fixture_id and Vector2i(int(p.get("x", 0)), int(p.get("z", 0))) == cell: return true
	for m: Dictionary in mgr.mannequins:
		if str(m.get("mannequin_id", "")) != ignore_fixture_id and Vector2i(int(m.get("x", 0)), int(m.get("z", 0))) == cell: return true
	return false


static func _doorway_connected_without(mgr: HideoutGridManager, extra_blocked: Array[Vector2i], ignore_fixture_id: String) -> bool:
	var blocked: Dictionary = {}
	for item: Dictionary in mgr.placed_furniture:
		if not bool(item.get("blocks_movement", false)): continue
		var origin: Vector2i = Vector2i(int(item.get("x", 0)), int(item.get("z", 0)))
		var fp: Vector2i = HideoutGridIO.read_vec2i(item.get("footprint", [1, 1]), Vector2i(1, 1))
		for c: Vector2i in HideoutGridManager.get_footprint_cells(origin, fp, int(item.get("rot", 0))): blocked[c] = true
	for p: Dictionary in mgr.relic_pedestals:
		if str(p.get("pedestal_id", "")) != ignore_fixture_id: blocked[Vector2i(int(p.get("x", 0)), int(p.get("z", 0)))] = true
	for m: Dictionary in mgr.mannequins:
		if str(m.get("mannequin_id", "")) != ignore_fixture_id: blocked[Vector2i(int(m.get("x", 0)), int(m.get("z", 0)))] = true
	for c: Vector2i in extra_blocked: blocked[c] = true
	var start: Vector2i = mgr.get_doorway_cell()
	var goal: Vector2i = mgr.get_spawn_cell()
	if blocked.has(start) or blocked.has(goal): return false
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]; head += 1
		if cur == goal: return true
		for dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nxt: Vector2i = cur + dir
			if GridCoords.is_within_bounds(nxt, mgr.grid_size) and not blocked.has(nxt) and not visited.has(nxt):
				visited[nxt] = true; queue.append(nxt)
	return false
