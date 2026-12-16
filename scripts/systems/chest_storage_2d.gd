class_name ChestStorage2D
extends Node
## ChestStorage2D — Persisted 20-slot Tagged Stratum Vaults with per-chest Crafting Pool linking (v4.7.0).

const CHEST_SLOTS: int = 20

var chests: Dictionary = {} # "f0:3,2" -> Array[Dictionary]
var linked_chests: Dictionary = {} # "f0:3,2" -> bool (default true = linked to crafting pool)


func load_dict(saved: Dictionary) -> void:
	if saved.has("_chests") and saved["_chests"] is Dictionary:
		chests = (saved["_chests"] as Dictionary).duplicate(true)
		linked_chests = (saved.get("_linked", {}) as Dictionary).duplicate(true)
	else:
		chests = saved.duplicate(true)
		linked_chests.clear()
	var starter_k: String = "f0:3,2"
	if not chests.has(starter_k):
		var arr: Array = _make_empty_slots()
		arr[0] = {"id": "place_torch", "qty": 10}
		arr[1] = {"id": "mat_wood", "qty": 20}
		arr[2] = {"id": "ore_copper", "qty": 9}
		arr[3] = {"id": "seed_sunblossom", "qty": 6}
		arr[4] = {"id": "sum_briar_stag", "qty": 1}
		chests[starter_k] = arr
		linked_chests[starter_k] = true


func get_or_create_chest(floor_idx: int, cell: Vector2i) -> Array:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	if not chests.has(key):
		chests[key] = _make_empty_slots()
		linked_chests[key] = true
	return chests[key] as Array


func get_chest_slots(floor_idx: int, cell: Vector2i) -> Array[Dictionary]:
	var raw: Array = get_or_create_chest(floor_idx, cell)
	var out: Array[Dictionary] = []
	for s_v: Variant in raw:
		out.append(s_v as Dictionary if s_v is Dictionary else {})
	return out


func is_chest_linked(chest_key: String) -> bool:
	return bool(linked_chests.get(chest_key, true))


func set_chest_linked(chest_key: String, linked: bool) -> void:
	linked_chests[chest_key] = linked


func insert_into_chest(floor_idx: int, cell: Vector2i, item_id: String, qty: int) -> int:
	return insert_into_slots(get_or_create_chest(floor_idx, cell), item_id, qty)


func insert_into_slots(slots: Array, item_id: String, qty: int) -> int:
	if item_id.is_empty() or qty <= 0: return 0
	var gd: Node = get_node_or_null("/root/GameData") if is_inside_tree() else null
	var max_st: int = maxi(1, int((gd.call("get_item", item_id) as Dictionary).get("max_stack", 99))) if gd != null else 99
	var rem: int = qty
	for i: int in range(slots.size()):
		var sl: Dictionary = slots[i] as Dictionary
		if str(sl.get("id", "")) == item_id and int(sl.get("qty", 0)) < max_st:
			var add_n: int = mini(rem, max_st - int(sl["qty"]))
			sl["qty"] = int(sl["qty"]) + add_n
			rem -= add_n
			if rem <= 0: return qty
	for i2: int in range(slots.size()):
		if (slots[i2] as Dictionary).is_empty():
			var add_n2: int = mini(rem, max_st)
			slots[i2] = {"id": item_id, "qty": add_n2}
			rem -= add_n2
			if rem <= 0: return qty
	return qty - rem


func open_chest(floor_idx: int, cell: Vector2i) -> void:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	var slots: Array = get_or_create_chest(floor_idx, cell)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"open_chest_requested", key, slots)


func export_dict() -> Dictionary:
	return {"_chests": chests.duplicate(true), "_linked": linked_chests.duplicate(true)}


func _make_empty_slots() -> Array:
	var arr: Array = []
	for _i: int in range(CHEST_SLOTS):
		arr.append({})
	return arr
