class_name ConveyorLogisticsSystem
extends Node2D
## ConveyorLogisticsSystem — Stage B: 4-Direction Conveyors & Core Conduits routing drilled ore into Vaults (v4.7.0).

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)] # 0=R, 1=D, 2=L, 3=U

var _chunk_mgr: ChunkManager2D = null
var _chest_storage: ChestStorage2D = null
var _conveyors: Dictionary = {} # "f<fl>:x,y" -> {"floor": int, "x": int, "y": int, "dir": int}
var _conduits: Dictionary = {}  # "f<fl>:x,y" -> {"floor": int, "x": int, "y": int}
var _items_on_belts: Array[Dictionary] = [] # {"floor": int, "x": int, "y": int, "item_id": String, "qty": int}
var _visuals_root: Node2D = null
var _tex_conv: Texture2D = null
var _tex_cond: Texture2D = null
var _tick_accum: float = 0.0


func setup(p_chunks: ChunkManager2D, p_chests: ChestStorage2D) -> void:
	_chunk_mgr = p_chunks
	_chest_storage = p_chests
	z_index = 1
	_tex_conv = load("res://assets/v4_sprites/v4_conveyor.png") as Texture2D
	_tex_cond = load("res://assets/v4_sprites/v4_core_conduit.png") as Texture2D
	_visuals_root = Node2D.new()
	add_child(_visuals_root)


static func cycle_dir_with_toast(cur_dir: int) -> int:
	var nxt: int = (cur_dir + 1) % 4
	var eb: Node = Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
	if eb != null:
		eb.emit_signal(&"toast_requested", "Conveyor Facing: %s [V]" % dir_name(nxt), UIThemeV4.TEXT_TITLE)
	return nxt


static func dir_name(dir_idx: int) -> String:
	const NAMES: Array[String] = ["East (->)", "South (v)", "West (<-)", "North (^)"]
	return NAMES[posmod(dir_idx, 4)]


func place_conveyor(floor_idx: int, cell: Vector2i, dir_idx: int = 0) -> bool:
	if _chunk_mgr != null and int(_chunk_mgr.get_cell_data(cell).get("wall", -1)) >= 0:
		return false
	var k: String = _key(floor_idx, cell)
	_conveyors[k] = {"floor": floor_idx, "x": cell.x, "y": cell.y, "dir": posmod(dir_idx, 4)}
	if _chunk_mgr != null and _chunk_mgr.active_floor == floor_idx:
		rebuild_visuals(floor_idx)
	return true


func place_core_conduit(floor_idx: int, cell: Vector2i) -> bool:
	if _chunk_mgr != null and int(_chunk_mgr.get_cell_data(cell).get("wall", -1)) >= 0:
		return false
	var k: String = _key(floor_idx, cell)
	_conduits[k] = {"floor": floor_idx, "x": cell.x, "y": cell.y}
	if _chunk_mgr != null and _chunk_mgr.active_floor == floor_idx:
		rebuild_visuals(floor_idx)
	return true


func remove_at(floor_idx: int, cell: Vector2i) -> String:
	var k: String = _key(floor_idx, cell)
	var removed_id: String = ""
	if _conveyors.erase(k):
		removed_id = "place_conveyor"
	elif _conduits.erase(k):
		removed_id = "place_core_conduit"
	if not removed_id.is_empty() and _chunk_mgr != null and _chunk_mgr.active_floor == floor_idx:
		rebuild_visuals(floor_idx)
	return removed_id


func inject_item_from_drill(floor_idx: int, drill_cell: Vector2i, item_id: String, qty: int = 1) -> bool:
	for off: Vector2i in DIRS:
		var adj: Vector2i = drill_cell + off
		var k: String = _key(floor_idx, adj)
		if _conduits.has(k):
			return _deposit_to_core_vault(item_id, qty)
		if _conveyors.has(k):
			_items_on_belts.append({"floor": floor_idx, "x": adj.x, "y": adj.y, "item_id": item_id, "qty": qty})
			return true
	return false


func _process(delta: float) -> void:
	if _items_on_belts.is_empty():
		return
	_tick_accum += delta
	if _tick_accum < 0.65:
		return
	_tick_accum = 0.0
	step_logistics()


func step_logistics() -> int:
	var delivered: int = 0
	var remaining: Array[Dictionary] = []
	for pkt: Dictionary in _items_on_belts:
		var fl: int = int(pkt.get("floor", 0))
		var cur: Vector2i = Vector2i(int(pkt.get("x", 0)), int(pkt.get("y", 0)))
		var k: String = _key(fl, cur)
		if not _conveyors.has(k):
			continue
		var dir_i: int = int((_conveyors[k] as Dictionary).get("dir", 0)) % 4
		var nxt: Vector2i = cur + DIRS[dir_i]
		var nk: String = _key(fl, nxt)
		if _conduits.has(nk):
			if _deposit_to_core_vault(str(pkt.get("item_id", "")), int(pkt.get("qty", 1))):
				delivered += int(pkt.get("qty", 1))
			continue
		if _chunk_mgr != null and int(_chunk_mgr.get_cell_data(nxt).get("object", -1)) == 6 and _chest_storage != null:
			if _chest_storage.insert_into_chest(fl, nxt, str(pkt.get("item_id", "")), int(pkt.get("qty", 1))) > 0:
				delivered += int(pkt.get("qty", 1))
				continue
		if _conveyors.has(nk):
			pkt["x"] = nxt.x; pkt["y"] = nxt.y
			remaining.append(pkt)
	_items_on_belts = remaining
	return delivered


func _deposit_to_core_vault(item_id: String, qty: int) -> bool:
	if _chest_storage == null or item_id.is_empty():
		return false
	# Deposits directly into the Surface Core Vault chest at (3, 2) on Floor 0!
	return _chest_storage.insert_into_chest(0, Vector2i(3, 2), item_id, qty) > 0


func rebuild_visuals(active_floor: int) -> void:
	if _visuals_root == null:
		return
	for ch: Node in _visuals_root.get_children():
		ch.queue_free()
	for cv_v: Variant in _conveyors.values():
		var cv: Dictionary = cv_v as Dictionary
		if int(cv.get("floor", -1)) != active_floor: continue
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = _tex_conv; sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.region_enabled = true; sp.region_rect = Rect2(float((int(cv.get("dir", 0)) % 4) * 16), 0.0, 16.0, 16.0)
		sp.centered = false; sp.position = Vector2(float(int(cv.get("x", 0)) * 16), float(int(cv.get("y", 0)) * 16))
		_visuals_root.add_child(sp)
	for cd_v: Variant in _conduits.values():
		var cd: Dictionary = cd_v as Dictionary
		if int(cd.get("floor", -1)) != active_floor: continue
		var sp2: Sprite2D = Sprite2D.new()
		sp2.texture = _tex_cond; sp2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp2.scale = Vector2(0.55, 0.55)
		sp2.position = Vector2(float(int(cd.get("x", 0)) * 16) + 8.0, float(int(cd.get("y", 0)) * 16) + 6.0)
		_visuals_root.add_child(sp2)


func get_conduit_cells(floor_idx: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cd_v: Variant in _conduits.values():
		var cd: Dictionary = cd_v as Dictionary
		if int(cd.get("floor", -1)) == floor_idx:
			out.append(Vector2i(int(cd.get("x", 0)), int(cd.get("y", 0))))
	return out


func to_dict() -> Dictionary:
	return {"conveyors": _conveyors.duplicate(true), "conduits": _conduits.duplicate(true)}


func apply_dict(d: Dictionary) -> void:
	_conveyors = (d.get("conveyors", {}) as Dictionary).duplicate(true)
	_conduits = (d.get("conduits", {}) as Dictionary).duplicate(true)


func _key(floor_idx: int, cell: Vector2i) -> String:
	return "f%d:%d,%d" % [floor_idx, cell.x, cell.y]
