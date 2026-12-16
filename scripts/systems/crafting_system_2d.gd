class_name CraftingSystem2D
extends RefCounted
## CraftingSystem2D — Proximity-station + Proximity-Pooled Chest Crafting (up to 20 chests within 10 tiles) (v4.6).


static func get_available_recipes(nearby_stations: Array[String]) -> Array[Dictionary]:
	var gd: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null
	if gd == null: return []
	var out: Array[Dictionary] = []
	for rec_v: Variant in gd.get("recipes") as Array:
		var rec: Dictionary = rec_v as Dictionary
		if nearby_stations.has(str(rec.get("station", "hand"))):
			out.append(rec)
	return out


static func count_pooled(inv: InventoryComponent, item_id: String, nearby_chests: Array[Array] = []) -> int:
	var total: int = inv.count_item(item_id) if inv != null else 0
	for chest: Array in nearby_chests:
		for sl_v: Variant in chest:
			var sl: Dictionary = sl_v as Dictionary
			if str(sl.get("id", "")) == item_id:
				total += int(sl.get("qty", 0))
	return total


static func can_craft(inv: InventoryComponent, rec: Dictionary, nearby_chests: Array[Array] = []) -> bool:
	if inv == null or rec.is_empty(): return false
	var ing: Dictionary = rec.get("ingredients", {}) as Dictionary
	for item_id_v: Variant in ing.keys():
		if count_pooled(inv, str(item_id_v), nearby_chests) < int(ing[item_id_v]):
			return false
	return true


static func craft_recipe(inv: InventoryComponent, rec: Dictionary, nearby_chests: Array[Array] = []) -> bool:
	if not can_craft(inv, rec, nearby_chests): return false
	var out_id: String = str(rec.get("output_id", ""))
	var out_qty: int = int(rec.get("output_qty", 1))
	var backup_slots: Array[Dictionary] = inv.slots.duplicate(true)
	var backup_chests: Array = []
	for ch: Array in nearby_chests:
		backup_chests.append(ch.duplicate(true))
	var ing: Dictionary = rec.get("ingredients", {}) as Dictionary
	for item_id_v: Variant in ing.keys():
		var iid: String = str(item_id_v)
		var need: int = int(ing[item_id_v])
		var from_inv: int = mini(need, inv.count_item(iid))
		if from_inv > 0:
			inv.consume_item(iid, from_inv)
			need -= from_inv
		if need > 0:
			_consume_from_chests(nearby_chests, iid, need)
	var added: int = inv.add_item(out_id, out_qty)
	if added < out_qty:
		inv.slots = backup_slots
		for ci: int in range(mini(nearby_chests.size(), backup_chests.size())):
			var src_c: Array = backup_chests[ci] as Array
			var dst_c: Array = nearby_chests[ci]
			for si: int in range(mini(dst_c.size(), src_c.size())):
				dst_c[si] = (src_c[si] as Dictionary).duplicate(true)
		var eb: Node = Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
		if eb != null: eb.emit_signal(&"inventory_changed"); eb.emit_signal(&"toast_requested", "Inventory full — cannot craft!", Color(1.0, 0.55, 0.45))
		return false
	var ad: Node = Engine.get_main_loop().root.get_node_or_null("/root/AudioDirector") if Engine.get_main_loop() is SceneTree else null
	if ad != null: ad.call("play_craft")
	return true


static func _consume_from_chests(chests: Array[Array], item_id: String, qty: int) -> void:
	var rem: int = qty
	for chest: Array in chests:
		if rem <= 0: break
		for i: int in range(chest.size()):
			if rem <= 0: break
			var sl: Dictionary = chest[i] as Dictionary
			if str(sl.get("id", "")) == item_id:
				var take: int = mini(rem, int(sl.get("qty", 0)))
				sl["qty"] = int(sl["qty"]) - take
				rem -= take
				if int(sl["qty"]) <= 0:
					chest[i] = {}
