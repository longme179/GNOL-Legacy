class_name ChestStorage2D
extends Node
## ChestStorage2D — Persisted 20-slot Terraria chests placed anywhere in the 2D world (v4.0).

const CHEST_SLOTS: int = 20

var chests: Dictionary = {} # "f0:3,2" -> Array[Dictionary]


func load_dict(saved: Dictionary) -> void:
	chests = saved.duplicate(true)
	# Seed starter chest at Surface (3, 2) if brand new
	var starter_k: String = "f0:3,2"
	if not chests.has(starter_k):
		var arr: Array = _make_empty_slots()
		arr[0] = {"id": "place_torch", "qty": 10}
		arr[1] = {"id": "mat_wood", "qty": 20}
		arr[2] = {"id": "ore_copper", "qty": 9}
		arr[3] = {"id": "seed_sunblossom", "qty": 6}
		arr[4] = {"id": "sum_briar_stag", "qty": 1}
		chests[starter_k] = arr


func get_or_create_chest(floor_idx: int, cell: Vector2i) -> Array:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	if not chests.has(key):
		chests[key] = _make_empty_slots()
	return chests[key] as Array


func open_chest(floor_idx: int, cell: Vector2i) -> void:
	var key: String = "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
	var slots: Array = get_or_create_chest(floor_idx, cell)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"open_chest_requested", key, slots)


func export_dict() -> Dictionary:
	return chests.duplicate(true)


func _make_empty_slots() -> Array:
	var arr: Array = []
	for _i: int in range(CHEST_SLOTS):
		arr.append({})
	return arr
