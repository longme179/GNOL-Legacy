class_name TileBreakSystem
extends RefCounted
## TileBreakSystem — Terraria mining/chopping/placing + Stardew hoe/water/interact tile logic (v4.0).

var _damage_map: Dictionary = {} # "f0:x,y" -> int accumulated damage


func use_tool_at(chunk_mgr: ChunkManager2D, cell: Vector2i, tool_def: Dictionary, spawn_drop_cb: Callable, crop_mgr: Node = null) -> Dictionary:
	if chunk_mgr == null:
		return {"ok": false}
	var tool_kind: String = str(tool_def.get("tool_kind", "pick"))
	var power: int = int(tool_def.get("power", 15))
	var c: Dictionary = chunk_mgr.get_cell_data(cell)
	var wid: int = int(c.get("wall", -1))
	var oid: int = int(c.get("object", -1))
	var gid: int = int(c.get("ground", 0))
	var gd: Node = chunk_mgr.get_node_or_null("/root/GameData")
	var ad: Node = chunk_mgr.get_node_or_null("/root/AudioDirector")

	# 1. Stardew Hoe -> till Grass/Dirt into Tilled Soil (tile 3)
	if tool_kind == "hoe":
		if wid < 0 and oid < 0 and (gid == 0 or gid == 1 or gid == 2):
			chunk_mgr.set_tile_at(&"ground", cell, 3)
			if ad != null: ad.call("play", "hoe_till")
			return {"ok": true, "action": "tilled"}
		return {"ok": false}

	# 2. Stardew Watering Can -> water Tilled Soil (3 -> 4)
	if tool_kind == "water":
		if gid == 3 or gid == 4:
			chunk_mgr.set_tile_at(&"ground", cell, 4)
			if crop_mgr != null and crop_mgr.has_method("water_cell"):
				crop_mgr.call("water_cell", chunk_mgr.active_floor, cell)
			if ad != null: ad.call("play", "water_splash")
			return {"ok": true, "action": "watered"}
		return {"ok": false}

	# 3. Fishing Rod -> cast into Shallow/Deep Water (5 or 6)
	if tool_kind == "rod":
		if gid == 5 or gid == 6:
			var bm: Dictionary = chunk_mgr.generator.get_biome_for_cell(cell, chunk_mgr.active_floor)
			var eb: Node = chunk_mgr.get_node_or_null("/root/EventBus")
			if ad != null: ad.call("play", "cast_rod")
			if eb != null:
				eb.emit_signal(&"fishing_requested", cell, StringName(str(bm.get("id", "mossy_guildlands"))))
			return {"ok": true, "action": "fishing"}
		return {"ok": false}

	# 4. Mine Wall / Ore Vein with Pickaxe
	if wid >= 0 and tool_kind == "pick" and gd != null:
		var wdef: Dictionary = gd.call("get_wall_def", wid) as Dictionary
		var req: int = int(wdef.get("req_pick", 10))
		if req >= 999:
			return {"ok": false, "reason": "unbreakable"}
		if power < req:
			if ad != null: ad.call("play", "pick_clink_fail")
			var eb2: Node = chunk_mgr.get_node_or_null("/root/EventBus")
			if eb2 != null: eb2.emit_signal(&"toast_requested", "Need Pickaxe Power %d+ for %s!" % [req, str(wdef.get("name", "Wall"))], Color(1.0, 0.48, 0.38))
			return {"ok": false, "reason": "low_power"}
		return _apply_tile_damage(chunk_mgr, &"wall", cell, wdef, power, spawn_drop_cb, ad)

	# 5. Chop Tree / Break Placed Object with Axe or Pickaxe
	if oid >= 0 and gd != null:
		var odef: Dictionary = gd.call("get_object_def", oid) as Dictionary
		var req_tool: String = str(odef.get("tool", "any"))
		if req_tool == "none":
			return {"ok": false}
		if req_tool != "any" and req_tool != tool_kind:
			return {"ok": false}
		return _apply_tile_damage(chunk_mgr, &"object", cell, odef, power, spawn_drop_cb, ad)

	return {"ok": false}


func place_item_at(chunk_mgr: ChunkManager2D, cell: Vector2i, item_def: Dictionary, crop_mgr: Node = null) -> bool:
	if chunk_mgr == null:
		return false
	var c: Dictionary = chunk_mgr.get_cell_data(cell)
	var itype: String = str(item_def.get("type", ""))
	if itype == "seed":
		var gid: int = int(c.get("ground", 0))
		if (gid == 3 or gid == 4) and int(c.get("wall", -1)) < 0 and int(c.get("object", -1)) < 0:
			chunk_mgr.set_tile_at(&"object", cell, 12)
			if crop_mgr != null and crop_mgr.has_method("plant_crop"):
				crop_mgr.call("plant_crop", chunk_mgr.active_floor, cell, str(item_def.get("crop_id", "crop_sunblossom")), gid == 4)
			var ads: Node = chunk_mgr.get_node_or_null("/root/AudioDirector")
			if ads != null: ads.call("play", "plant_seed")
			return true
		return false
	if itype != "placeable":
		return false
	var layer_s: String = str(item_def.get("place_layer", "object"))
	var tid: int = int(item_def.get("place_tile", -1))
	if tid < 0:
		return false
	if layer_s == "ground":
		chunk_mgr.set_tile_at(&"ground", cell, tid)
		return true
	if layer_s == "wall" and int(c.get("wall", -1)) < 0 and int(c.get("object", -1)) < 0:
		chunk_mgr.set_tile_at(&"wall", cell, tid)
		return true
	if layer_s == "object" and int(c.get("wall", -1)) < 0 and int(c.get("object", -1)) < 0:
		chunk_mgr.set_tile_at(&"object", cell, tid)
		return true
	return false


func interact_tile(chunk_mgr: ChunkManager2D, cell: Vector2i, chest_mgr: Node = null, crop_mgr: Node = null, spawn_drop_cb: Callable = Callable()) -> Dictionary:
	var c: Dictionary = chunk_mgr.get_cell_data(cell)
	var wid: int = int(c.get("wall", -1))
	var oid: int = int(c.get("object", -1))
	# Toggle wooden door (10 <-> 11)
	var adi: Node = chunk_mgr.get_node_or_null("/root/AudioDirector")
	if wid == 10 or wid == 11:
		chunk_mgr.set_tile_at(&"wall", cell, 11 if wid == 10 else 10)
		if adi != null: adi.call("play", "door_toggle")
		return {"handled": true, "action": "door"}
	# Mine Shaft Ladder Down (14) / Up (15)
	if wid == 14:
		if adi != null: adi.call("play", "stairs_climb", 0.9)
		return {"handled": true, "action": "mine_down"}
	if wid == 15:
		if adi != null: adi.call("play", "stairs_climb", 1.15)
		return {"handled": true, "action": "mine_up"}
	# Ready Crop Harvest (tile 14)
	if oid == 14:
		chunk_mgr.set_tile_at(&"object", cell, -1)
		if crop_mgr != null and crop_mgr.has_method("harvest_cell"):
			var drop: Dictionary = crop_mgr.call("harvest_cell", chunk_mgr.active_floor, cell) as Dictionary
			if not drop.is_empty() and spawn_drop_cb.is_valid():
				spawn_drop_cb.call(chunk_mgr.cell_to_world_center(cell), str(drop.get("id", "herb_sunblossom")), int(drop.get("qty", 2)))
		if adi != null: adi.call("play", "crop_harvest")
		return {"handled": true, "action": "harvest"}
	# Wooden Chest (tile 6)
	if oid == 6 and chest_mgr != null and chest_mgr.has_method("open_chest"):
		chest_mgr.call("open_chest", chunk_mgr.active_floor, cell)
		if adi != null: adi.call("play", "chest_open")
		return {"handled": true, "action": "chest"}
	# Bed (tile 7) -> Set respawn & sleep to morning
	if oid == 7:
		if adi != null: adi.call("play", "bed_rest")
		return {"handled": true, "action": "bed", "cell": cell}
	# Boss Altar (tile 10)
	if oid == 10:
		if adi != null: adi.call("play", "altar_summon")
		return {"handled": true, "action": "altar", "cell": cell}
	return {"handled": false}


func _apply_tile_damage(chunk_mgr: ChunkManager2D, layer_name: StringName, cell: Vector2i, def: Dictionary, power: int, spawn_drop_cb: Callable, ad: Node) -> Dictionary:
	var key: String = "f%d:%s:%d,%d" % [chunk_mgr.active_floor, String(layer_name), cell.x, cell.y]
	var cur: int = int(_damage_map.get(key, 0)) + power
	var max_hp: int = maxi(1, int(def.get("hp", 25)))
	if cur >= max_hp:
		_damage_map.erase(key)
		chunk_mgr.set_tile_at(layer_name, cell, -1)
		var drop_id: String = str(def.get("drop_id", ""))
		if ad != null: ad.call("play", "wood_break" if drop_id == "mat_wood" else ("shatter_ore" if (drop_id.begins_with("ore_") or drop_id == "mat_obsidian") else "block_break"))
		var qty: int = int(def.get("drop_qty", 1))
		if not drop_id.is_empty() and qty > 0 and spawn_drop_cb.is_valid():
			spawn_drop_cb.call(chunk_mgr.cell_to_world_center(cell), drop_id, qty)
		return {"ok": true, "broken": true, "drop_id": drop_id, "qty": qty}
	_damage_map[key] = cur
	var did: String = str(def.get("drop_id", ""))
	if ad != null: ad.call("play", "wood_hit" if did == "mat_wood" else ("vein_hit" if (did.begins_with("ore_") or did == "mat_obsidian") else "mine_hit"), 0.8 + 0.4 * float(cur) / float(max_hp))
	return {"ok": true, "broken": false, "ratio": float(cur) / float(max_hp), "drop_id": did}
