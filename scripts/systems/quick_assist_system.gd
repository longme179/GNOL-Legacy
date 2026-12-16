class_name QuickAssistSystem
extends RefCounted
## QuickAssistSystem — Terraria [Q] Quick-Heal, [T] Quick-Torch, [K] Quick-Stack, Boss-Locked Block Swap & Proximity Chest Pool (v4.6).

static var _heal_cd_until_msec: int = 0


static func reset_cooldowns() -> void:
	_heal_cd_until_msec = 0


static func quick_heal(player: PlayerController2D) -> bool:
	if player == null: return false
	var now: int = Time.get_ticks_msec()
	var eb: Node = _eb()
	if now < _heal_cd_until_msec:
		var rem: int = int(ceilf(float(_heal_cd_until_msec - now) / 1000.0))
		if eb != null: eb.emit_signal(&"toast_requested", "Potion Sickness! (%ds left)" % rem, Color(1.0, 0.55, 0.45))
		return false
	var gd: Node = _gd()
	if gd == null: return false
	var best_idx: int = -1
	var best_heal: int = 0
	for i: int in range(player.inventory.slots.size()):
		var iid: String = str(player.inventory.slots[i].get("id", ""))
		if iid.is_empty(): continue
		var d: Dictionary = gd.call("get_item", iid) as Dictionary
		var h: int = int(d.get("heal_hp", 0))
		if str(d.get("type", "")) == "consumable" and h > best_heal and int(d.get("perm_max_hp", 0)) == 0:
			best_heal = h; best_idx = i
	if best_idx < 0:
		if eb != null: eb.emit_signal(&"toast_requested", "No healing potions in inventory!", Color(1.0, 0.65, 0.45))
		return false
	var sl: Dictionary = player.inventory.slots[best_idx]
	sl["qty"] = int(sl.get("qty", 1)) - 1
	if int(sl["qty"]) <= 0: player.inventory.slots[best_idx] = {}
	player.hp = mini(player.get_max_hp(), player.hp + best_heal)
	_heal_cd_until_msec = now + 25000
	player.emit_stats()
	if eb != null:
		eb.emit_signal(&"inventory_changed")
		eb.emit_signal(&"damage_number_requested", player.global_position, "+%d HP" % best_heal, Color(0.48, 1.0, 0.56))
	return true


static func quick_torch(player: PlayerController2D, cm: ChunkManager2D, vfx: VfxDirector2D = null) -> bool:
	if player == null or cm == null: return false
	if player.inventory.count_item("place_torch") <= 0:
		var eb: Node = _eb()
		if eb != null: eb.emit_signal(&"toast_requested", "No Torches in inventory!", Color(1.0, 0.65, 0.45))
		return false
	var cell: Vector2i = cm.world_to_cell(player.global_position)
	var cdata: Dictionary = cm.get_cell_data(cell)
	if int(cdata.get("object", -1)) >= 0 or int(cdata.get("wall", -1)) >= 0: return false
	cm.set_tile_at(&"object", cell, 8)
	player.inventory.consume_item("place_torch", 1)
	if vfx != null: vfx.spawn_burst(cm.cell_to_world_center(cell), Color(1.0, 0.82, 0.36), 6, 36.0)
	return true


static func quick_stack_nearby(inv: InventoryComponent, cs: ChestStorage2D, floor_idx: int, player_cell: Vector2i, radius: int = 14) -> int:
	if inv == null or cs == null: return 0
	var prefix: String = "f%d:" % floor_idx
	var moved: int = 0
	for ck_v: Variant in cs.chests.keys():
		var ck: String = str(ck_v)
		if not ck.begins_with(prefix): continue
		var coords: PackedStringArray = ck.substr(prefix.length()).split(",")
		if coords.size() != 2: continue
		var cpos: Vector2i = Vector2i(int(coords[0]), int(coords[1]))
		if Vector2(cpos).distance_to(Vector2(player_cell)) > float(radius): continue
		var cslots: Array = cs.chests[ck] as Array
		var present: Dictionary = {}
		for cs_v: Variant in cslots:
			var cid: String = str((cs_v as Dictionary).get("id", ""))
			if not cid.is_empty(): present[cid] = true
		var gd: Node = _gd()
		for i: int in range(InventoryComponent.HOTBAR_SIZE, inv.slots.size()):
			var sl: Dictionary = inv.slots[i]
			var iid: String = str(sl.get("id", ""))
			if iid.is_empty() or not present.has(iid): continue
			var max_st: int = maxi(1, int((gd.call("get_item", iid) as Dictionary).get("max_stack", 99))) if gd != null else 99
			var qty: int = int(sl.get("qty", 0))
			for j: int in range(cslots.size()):
				var csl: Dictionary = cslots[j] as Dictionary
				if str(csl.get("id", "")) == iid and int(csl.get("qty", 0)) < max_st:
					var add_n: int = mini(qty, max_st - int(csl["qty"]))
					csl["qty"] = int(csl["qty"]) + add_n; qty -= add_n; moved += add_n
					if qty <= 0: break
			if qty <= 0: inv.slots[i] = {}
			else: sl["qty"] = qty
	var eb: Node = _eb()
	if eb != null:
		if moved > 0: eb.emit_signal(&"inventory_changed")
		eb.emit_signal(&"toast_requested", "Quick-Stacked %d items into nearby chests!" % moved if moved > 0 else "No matching backpack items to Quick-Stack.", Color(0.75, 0.96, 0.72))
	return moved


static func get_nearby_chest_slots(cs: ChestStorage2D, floor_idx: int, center: Vector2i, radius: int = 10, max_chests: int = 20) -> Array[Array]:
	var out: Array[Array] = []
	if cs == null: return out
	var prefix: String = "f%d:" % floor_idx
	for ck_v: Variant in cs.chests.keys():
		if out.size() >= max_chests: break
		var ck: String = str(ck_v)
		if not ck.begins_with(prefix): continue
		var coords: PackedStringArray = ck.substr(prefix.length()).split(",")
		if coords.size() != 2: continue
		if Vector2(int(coords[0]), int(coords[1])).distance_to(Vector2(center)) <= float(radius):
			out.append(cs.chests[ck] as Array)
	return out


static func try_block_swap(player: PlayerController2D, cm: ChunkManager2D, cell: Vector2i, item_def: Dictionary, spawn_drop: Callable, boss_active: bool) -> bool:
	# Bridge #5: Swing-timed Block Swap, locked out during active Boss encounters.
	if boss_active or player == null or cm == null: return false
	if str(item_def.get("place_layer", "")) != "wall": return false
	var new_tid: int = int(item_def.get("place_tile", -1))
	var old_wid: int = int(cm.get_cell_data(cell).get("wall", -1))
	if new_tid < 0 or old_wid < 0 or old_wid == new_tid or old_wid >= 14: return false
	var gd: Node = _gd()
	if gd == null: return false
	var wdef: Dictionary = gd.call("get_wall_def", old_wid) as Dictionary
	var best_pick: int = 0
	for sl: Dictionary in player.inventory.slots:
		var iid: String = str(sl.get("id", ""))
		if iid.is_empty(): continue
		var d: Dictionary = gd.call("get_item", iid) as Dictionary
		if str(d.get("tool_kind", "")) == "pick": best_pick = maxi(best_pick, int(d.get("power", 0)))
	if best_pick < int(wdef.get("req_pick", 10)): return false
	cm.set_tile_at(&"wall", cell, new_tid)
	var drop_id: String = str(wdef.get("drop_id", ""))
	if not drop_id.is_empty() and spawn_drop.is_valid():
		spawn_drop.call(cm.cell_to_world_center(cell), drop_id, int(wdef.get("drop_qty", 1)))
	return true


static func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


static func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
