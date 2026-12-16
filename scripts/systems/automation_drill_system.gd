class_name AutomationDrillSystem
extends Node
## AutomationDrillSystem — Stage B Powered Drills: Tier-Flagged Power Gating, 2x2 Bulk Ore Boulders, Conveyors & Chests (v4.7.0).

const DRILL_INTERVAL_SEC: float = 4.0
const CARDINALS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _drills_by_floor: Dictionary = {} # "f0" -> Array[Vector2i]
var _timer: float = 0.0
var _chunk_mgr: ChunkManager2D = null
var _chest_storage: ChestStorage2D = null
var _prog_state: ProgressionState = null
var _boulders: OreBoulderSystem = null
var _conveyors: ConveyorLogisticsSystem = null
var _spawn_drop_cb: Callable = Callable()


func setup(cm: ChunkManager2D, cs: ChestStorage2D, ps: ProgressionState, spawn_drop: Callable, boulders: OreBoulderSystem = null, conveyors: ConveyorLogisticsSystem = null) -> void:
	_chunk_mgr = cm; _chest_storage = cs; _prog_state = ps; _spawn_drop_cb = spawn_drop
	_boulders = boulders; _conveyors = conveyors


func register_drill(floor_idx: int, cell: Vector2i) -> void:
	var fk: String = "f%d" % floor_idx
	if not _drills_by_floor.has(fk): _drills_by_floor[fk] = []
	var arr: Array = _drills_by_floor[fk] as Array
	if not arr.has(cell): arr.append(cell)


func unregister_drill(floor_idx: int, cell: Vector2i) -> void:
	var fk: String = "f%d" % floor_idx
	if _drills_by_floor.has(fk): (_drills_by_floor[fk] as Array).erase(cell)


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
		# Priority 1: Adjacent 2x2 Bulk Ore Boulder (1,800 ore yield or Bedrock Tap!)
		if _boulders != null:
			var bkey: String = _boulders.find_boulder_adjacent_to(_chunk_mgr.active_floor, cell)
			if not bkey.is_empty():
				var bres: Dictionary = _boulders.extract_from_boulder(bkey, 1)
				best_drop = str(bres.get("ore_id", ""))
		# Priority 2: Adjacent solid wall/ore tile within unlocked tool-power flag
		if best_drop.is_empty():
			var best_is_ore: bool = false
			for off: Vector2i in CARDINALS:
				var wid: int = int(_chunk_mgr.get_cell_data(cell + off).get("wall", -1))
				if wid < 0 or wid >= 10: continue
				var wdef: Dictionary = gd.call("get_wall_def", wid) as Dictionary
				if int(wdef.get("req_pick", 10)) > drill_pwr: continue
				var drop_id: String = str(wdef.get("drop_id", ""))
				if drop_id.is_empty(): continue
				var is_ore: bool = drop_id.begins_with("ore_")
				if best_drop.is_empty() or (is_ore and not best_is_ore):
					best_drop = drop_id; best_is_ore = is_ore
		if not best_drop.is_empty():
			var routed: bool = false
			if _conveyors != null:
				routed = _conveyors.inject_item_from_drill(_chunk_mgr.active_floor, cell, best_drop, 1)
			if not routed:
				routed = _route_to_adjacent_chest(cell, best_drop, 1)
			if not routed and _spawn_drop_cb.is_valid():
				_spawn_drop_cb.call(_chunk_mgr.cell_to_world_center(cell), best_drop, 1)
			extracted += 1
	return extracted


func _route_to_adjacent_chest(drill_cell: Vector2i, item_id: String, qty: int) -> bool:
	if _chest_storage == null or _chunk_mgr == null: return false
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c: Vector2i = drill_cell + Vector2i(dx, dy)
			if int(_chunk_mgr.get_cell_data(c).get("object", -1)) == 6:
				if _chest_storage.insert_into_chest(_chunk_mgr.active_floor, c, item_id, qty) > 0:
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
