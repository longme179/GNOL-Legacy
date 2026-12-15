class_name CraftingSystem2D
extends RefCounted
## CraftingSystem2D — Terraria proximity-station crafting filter and executor (v4.0).


static func get_available_recipes(nearby_stations: Array[String]) -> Array[Dictionary]:
	var gd: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null
	if gd == null:
		return []
	var out: Array[Dictionary] = []
	for rec_v: Variant in gd.get("recipes") as Array:
		var rec: Dictionary = rec_v as Dictionary
		var st: String = str(rec.get("station", "hand"))
		if nearby_stations.has(st):
			out.append(rec)
	return out


static func can_craft(inv: InventoryComponent, rec: Dictionary) -> bool:
	if inv == null or rec.is_empty():
		return false
	var ing: Dictionary = rec.get("ingredients", {}) as Dictionary
	for item_id_v: Variant in ing.keys():
		if inv.count_item(str(item_id_v)) < int(ing[item_id_v]):
			return false
	return true


static func craft_recipe(inv: InventoryComponent, rec: Dictionary) -> bool:
	if not can_craft(inv, rec):
		return false
	var out_id: String = str(rec.get("output_id", ""))
	var out_qty: int = int(rec.get("output_qty", 1))
	var backup_slots: Array[Dictionary] = inv.slots.duplicate(true)
	var ing: Dictionary = rec.get("ingredients", {}) as Dictionary
	for item_id_v: Variant in ing.keys():
		inv.consume_item(str(item_id_v), int(ing[item_id_v]))
	var added: int = inv.add_item(out_id, out_qty)
	if added < out_qty:
		inv.slots = backup_slots
		return false
	var ad: Node = Engine.get_main_loop().root.get_node_or_null("/root/AudioDirector") if Engine.get_main_loop() is SceneTree else null
	if ad != null: ad.call("play_craft")
	return true
