class_name AutomationDrillSystem
extends Node
## AutomationDrillSystem — Core Keeper Powered Drills with Tier-Flagged Power Gating & Chest Routing (v4.6).

const DRILL_INTERVAL_SEC: float = 4.0
const CARDINALS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _drills_by_floor: Dictionary = {} # "f0" -> Array[Vector2i]
var _timer: float = 0.0
var _chunk_mgr: ChunkManager2D = null
var _chest_storage: ChestStorage2D = null
var _prog_state: ProgressionState = null
var _spawn_drop_cb: Callable = Callable()


func setup(cm: ChunkManager2D, cs: ChestStorage2D, ps: ProgressionState, spawn_drop: Callable) -> void:
	_chunk_mgr = cm
	_chest_storage = cs
	_prog_state = ps
	_spawn_drop_cb = spawn_drop


func register_drill(floor_idx: int, cell: Vector2i) -> void:
	var fk: String = "f%d" % floor_idx
	if not _drills_by_floor.has(fk):
		_drills_by_floor[fk] = []
	var arr: Array = _drills_by_floor[fk] as Array
	if not arr.has(cell):
		arr.append(cell)


func unregister_drill(floor_idx: int, cell: Vector2i) -> void:
	var fk: String = "f%d" % floor_idx
	if _drills_by_floor.has(fk):
		(_drills_by_floor[fk] as Array).erase(cell)


func get_unlocked_drill_power() -> int:
	# Bridge #1: Drills inherit highest unlocked boss Tool-Power flag (prevents sequence-breaking).
	var pwr: int = 15
	if _prog_state == null: return pwr
	if _prog_state.has_defeated_boss("boss_briar_stag"): pwr = maxi(pwr, 30)
	if _prog_state.has_defeated_boss("boss_tide_automaton"): pwr = maxi(pwr, 50)
	if _prog_state.has_defeated_boss("boss_frost_archon"): pwr = maxi(pwr, 75)
	if _prog_state.has_defeated_boss("boss_ember_titan"): pwr = maxi(pwr, 110)
	return pwr


func _process(delta: float) -> void:
	if _chunk_mgr == null: return
	_timer += delta
	if _timer < DRILL_INTERVAL_SEC: return
	_timer = 0.0
	tick_active_floor()


func tick_active_floor() -> int:
	if _chunk_mgr == null: return 0
	var fk: String = "f%d" % _chunk_mgr.active_floor
	if not _drills_by_floor.has(fk): return 0
	var gd: Node = get_node_or_null("/root/GameData")
	if gd == null: return 0
	var drill_pwr: int = get_unlocked_drill_power()
	var extracted: int = 0
	var list: Array = (_drills_by_floor[fk] as Array).duplicate()
	for cell_v: Variant in list:
		var cell: Vector2i = cell_v as Vector2i
		if int(_chunk_mgr.get_cell_data(cell).get("object", -1)) != 15:
			unregister_drill(_chunk_mgr.active_floor, cell)
			continue
		var best_drop: String = ""
		var best_is_ore: bool = false
		for off: Vector2i in CARDINALS:
			var target: Vector2i = cell + off
			var wid: int = int(_chunk_mgr.get_cell_data(target).get("wall", -1))
			if wid < 0 or wid >= 10: continue
			var wdef: Dictionary = gd.call("get_wall_def", wid) as Dictionary
			if int(wdef.get("req_pick", 10)) > drill_pwr: continue
			var drop_id: String = str(wdef.get("drop_id", ""))
			if drop_id.is_empty(): continue
			var is_ore: bool = drop_id.begins_with("ore_")
			if best_drop.is_empty() or (is_ore and not best_is_ore):
				best_drop = drop_id
				best_is_ore = is_ore
		if not best_drop.is_empty():
			if not _route_to_adjacent_chest(cell, best_drop, 1) and _spawn_drop_cb.is_valid():
				_spawn_drop_cb.call(_chunk_mgr.cell_to_world_center(cell), best_drop, 1)
			extracted += 1
	return extracted


func _route_to_adjacent_chest(drill_cell: Vector2i, item_id: String, qty: int) -> bool:
	if _chest_storage == null or _chunk_mgr == null: return false
	var gd: Node = get_node_or_null("/root/GameData")
	var max_st: int = maxi(1, int((gd.call("get_item", item_id) as Dictionary).get("max_stack", 99))) if gd != null else 99
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c: Vector2i = drill_cell + Vector2i(dx, dy)
			if int(_chunk_mgr.get_cell_data(c).get("object", -1)) == 6:
				var slots: Array = _chest_storage.get_or_create_chest(_chunk_mgr.active_floor, c)
				for i: int in range(slots.size()):
					var sl: Dictionary = slots[i] as Dictionary
					if str(sl.get("id", "")) == item_id and int(sl.get("qty", 0)) < max_st:
						sl["qty"] = mini(max_st, int(sl["qty"]) + qty)
						return true
				for i2: int in range(slots.size()):
					if (slots[i2] as Dictionary).is_empty():
						slots[i2] = {"id": item_id, "qty": mini(max_st, qty)}
						return true
	return false


func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for fk: Variant in _drills_by_floor.keys():
		var arr_out: Array = []
		for c_v: Variant in _drills_by_floor[fk] as Array:
			var c: Vector2i = c_v as Vector2i
			arr_out.append([c.x, c.y])
		out[str(fk)] = arr_out
	return out


func apply_dict(d: Dictionary) -> void:
	_drills_by_floor.clear()
	for fk: Variant in d.keys():
		var arr: Array = []
		for pair_v: Variant in d[fk] as Array:
			if pair_v is Array and (pair_v as Array).size() >= 2:
				arr.append(Vector2i(int((pair_v as Array)[0]), int((pair_v as Array)[1])))
		_drills_by_floor[str(fk)] = arr
