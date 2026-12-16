class_name ChunkManager2D
extends Node2D
## ChunkManager2D — 4-layer seamless TileMapLayer streamer: auto-connected walls, water shores, tall tree canopies & lights (v4.7.0).

const TILE_SIZE: int = 16
const CHUNK_SIZE: int = 32
const LOAD_RADIUS_CHUNKS: int = 1

var generator: WorldGenerator2D = null
var active_floor: int = 0
var ground_layer: TileMapLayer = null
var shore_layer: TileMapLayer = null
var wall_layer: TileMapLayer = null
var object_layer: TileMapLayer = null
var tree_canopy_mgr: TreeCanopyManager2D = null
var _lights_root: Node2D = null
var _light_tex: GradientTexture2D = null
var _loaded_chunks: Dictionary = {}
var _floor_deltas: Dictionary = {}
var _light_nodes: Dictionary = {}
var _last_center_chunk: Vector2i = Vector2i(999999, 999999)


func setup(world_seed: int, saved_deltas: Dictionary = {}) -> void:
	generator = WorldGenerator2D.new(world_seed)
	_floor_deltas = saved_deltas.duplicate(true)
	_ensure_layers(); _build_light_texture(); switch_floor(0, Vector2i.ZERO)


func switch_floor(floor_index: int, center_cell: Vector2i) -> void:
	active_floor = maxi(0, floor_index)
	_loaded_chunks.clear(); _last_center_chunk = Vector2i(999999, 999999)
	if ground_layer != null: ground_layer.clear()
	if shore_layer != null: shore_layer.clear()
	if wall_layer != null: wall_layer.clear()
	if object_layer != null: object_layer.clear()
	if tree_canopy_mgr != null: tree_canopy_mgr.clear_all()
	for k: Variant in _light_nodes.keys():
		var ln: Node = _light_nodes[k] as Node
		if ln != null: ln.queue_free()
	_light_nodes.clear(); stream_around_cell(center_cell)
	var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if eb != null: eb.emit_signal(&"mine_floor_changed", active_floor)


func stream_around_cell(world_cell: Vector2i) -> void:
	if generator == null: return
	var cc: Vector2i = Vector2i(floori(float(world_cell.x) / float(CHUNK_SIZE)), floori(float(world_cell.y) / float(CHUNK_SIZE)))
	if cc == _last_center_chunk: return
	_last_center_chunk = cc
	for cy: int in range(cc.y - LOAD_RADIUS_CHUNKS, cc.y + LOAD_RADIUS_CHUNKS + 1):
		for cx: int in range(cc.x - LOAD_RADIUS_CHUNKS, cc.x + LOAD_RADIUS_CHUNKS + 1):
			var c_coord: Vector2i = Vector2i(cx, cy)
			if not _loaded_chunks.has(c_coord): _load_chunk(c_coord)


func get_cell_data(cell: Vector2i) -> Dictionary:
	var base: Dictionary = generator.generate_cell(cell, active_floor) if generator != null else {"ground": 0, "wall": -1, "object": -1}
	var fd: Dictionary = _get_floor_delta(); var key: String = "%d,%d" % [cell.x, cell.y]
	var g_map: Dictionary = fd.get("g", {}) as Dictionary
	var w_map: Dictionary = fd.get("w", {}) as Dictionary
	var o_map: Dictionary = fd.get("o", {}) as Dictionary
	if g_map.has(key): base["ground"] = int(g_map[key])
	if w_map.has(key): base["wall"] = int(w_map[key])
	if o_map.has(key): base["object"] = int(o_map[key])
	return base


func is_player_modified(cell: Vector2i) -> bool:
	var fd: Dictionary = _get_floor_delta(); var key: String = "%d,%d" % [cell.x, cell.y]
	return (fd.get("g", {}) as Dictionary).has(key) or (fd.get("w", {}) as Dictionary).has(key) or (fd.get("o", {}) as Dictionary).has(key)


func clear_floor_delta(floor_key: String) -> void:
	_floor_deltas.erase(floor_key)


func set_tile_at(layer_name: StringName, cell: Vector2i, tile_id: int) -> void:
	var fd: Dictionary = _get_floor_delta(); var key: String = "%d,%d" % [cell.x, cell.y]
	if layer_name == &"ground":
		(fd["g"] as Dictionary)[key] = tile_id
		_paint_cell(ground_layer, cell, tile_id, 4); _paint_shore_cell(cell)
		for off: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			_paint_shore_cell(cell + off)
	elif layer_name == &"wall":
		(fd["w"] as Dictionary)[key] = tile_id
		_paint_wall_cell(cell, tile_id)
		var north: Vector2i = cell + Vector2i(0, -1)
		_paint_wall_cell(north, int(get_cell_data(north).get("wall", -1)))
		_sync_cell_light(cell)
	elif layer_name == &"object":
		(fd["o"] as Dictionary)[key] = tile_id
		_paint_cell(object_layer, cell, tile_id, 1)
		if tree_canopy_mgr != null: tree_canopy_mgr.sync_tree_cell(cell, tile_id)
		_sync_cell_light(cell)
	var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if eb != null: eb.emit_signal(&"tile_changed", layer_name, cell, tile_id)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / float(TILE_SIZE)), floori(world_pos.y / float(TILE_SIZE)))


func cell_to_world_center(cell: Vector2i) -> Vector2:
	return Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))


func get_nearby_stations(center_cell: Vector2i, radius_tiles: int = 3) -> Array[String]:
	var stations: Array[String] = ["hand"]
	var gd: Node = get_node_or_null("/root/GameData") if is_inside_tree() else null
	if gd == null: return stations
	for dy: int in range(-radius_tiles, radius_tiles + 1):
		for dx: int in range(-radius_tiles, radius_tiles + 1):
			var oid: int = int(get_cell_data(center_cell + Vector2i(dx, dy)).get("object", -1))
			if oid >= 0:
				var st: String = str((gd.call("get_object_def", oid) as Dictionary).get("station", ""))
				if not st.is_empty() and not stations.has(st): stations.append(st)
	return stations


func is_cell_lit(cell: Vector2i, max_dist: float = 8.0) -> bool:
	for lk: Variant in _light_nodes.keys():
		if Vector2(cell).distance_to(Vector2(lk as Vector2i)) <= max_dist: return true
	return false


func export_deltas() -> Dictionary:
	return _floor_deltas.duplicate(true)


func _load_chunk(chunk_coord: Vector2i) -> void:
	_loaded_chunks[chunk_coord] = true
	var bx: int = chunk_coord.x * CHUNK_SIZE; var by: int = chunk_coord.y * CHUNK_SIZE
	for ly: int in range(CHUNK_SIZE):
		for lx: int in range(CHUNK_SIZE):
			var cell: Vector2i = Vector2i(bx + lx, by + ly); var c: Dictionary = get_cell_data(cell)
			var gid: int = int(c.get("ground", 0)); var wid: int = int(c.get("wall", -1)); var oid: int = int(c.get("object", -1))
			_paint_cell(ground_layer, cell, gid, 4)
			if gid == 5 or gid == 6 or gid == 13: _paint_shore_cell(cell)
			_paint_wall_cell(cell, wid); _paint_cell(object_layer, cell, oid, 1)
			if (oid == 0 or oid == 1) and tree_canopy_mgr != null: tree_canopy_mgr.sync_tree_cell(cell, oid)
			if wid == 13 or oid in [3, 8, 9, 15]: _sync_cell_light(cell)


func _paint_wall_cell(cell: Vector2i, wid: int) -> void:
	if wall_layer == null: return
	if wid < 0: wall_layer.erase_cell(cell); return
	var v: int = 0
	if wid <= 9:
		var south_wid: int = int(get_cell_data(cell + Vector2i(0, 1)).get("wall", -1))
		v = 1 if (south_wid >= 0 and south_wid <= 9) else 0
	wall_layer.set_cell(cell, 0, Vector2i(wid % 8, (wid / 8) + v * 2))


func _paint_shore_cell(cell: Vector2i) -> void:
	if shore_layer == null: return
	var gid: int = int(get_cell_data(cell).get("ground", 0))
	var is_water: bool = (gid == 5 or gid == 6)
	var is_lava: bool = (gid == 13)
	if not is_water and not is_lava: shore_layer.erase_cell(cell); return
	var mask: int = 0
	var gn: int = int(get_cell_data(cell + Vector2i(0, -1)).get("ground", 0))
	var ge: int = int(get_cell_data(cell + Vector2i(1, 0)).get("ground", 0))
	var gs: int = int(get_cell_data(cell + Vector2i(0, 1)).get("ground", 0))
	var gw: int = int(get_cell_data(cell + Vector2i(-1, 0)).get("ground", 0))
	if is_water:
		if gn != 5 and gn != 6: mask |= 1
		if ge != 5 and ge != 6: mask |= 2
		if gs != 5 and gs != 6: mask |= 4
		if gw != 5 and gw != 6: mask |= 8
	else:
		if gn != 13: mask |= 1
		if ge != 13: mask |= 2
		if gs != 13: mask |= 4
		if gw != 13: mask |= 8
	if mask == 0: shore_layer.erase_cell(cell)
	else: shore_layer.set_cell(cell, 0, Vector2i(mask % 8, (mask / 8) + (2 if is_lava else 0)))


func _paint_cell(layer: TileMapLayer, cell: Vector2i, tile_id: int, variants: int = 1) -> void:
	if layer == null: return
	if tile_id < 0: layer.erase_cell(cell); return
	var v: int = ((cell.x & 1) + ((cell.y & 1) * 2)) if variants == 4 else 0
	layer.set_cell(cell, 0, Vector2i(tile_id % 8, (tile_id / 8) + v * 2))


func _sync_cell_light(cell: Vector2i) -> void:
	if _lights_root == null: return
	var c: Dictionary = get_cell_data(cell)
	var oid: int = int(c.get("object", -1)); var wid: int = int(c.get("wall", -1))
	var needs_light: bool = (wid == 13 or oid == 3 or oid == 8 or oid == 9 or oid == 15)
	if needs_light and not _light_nodes.has(cell):
		var pl: PointLight2D = PointLight2D.new(); pl.texture = _light_tex
		var dim_mult: float = 0.70 if (generator != null and str(generator.get_stratum_mutator(active_floor).get("id", "")) == "dim_light") else 1.0
		pl.texture_scale = (2.6 if oid == 9 else (1.15 if oid == 15 else 2.0)) * dim_mult
		pl.color = Color(0.55, 0.92, 1.0, 1.0) if oid == 15 else Color(1.0, 0.84, 0.56, 1.0)
		pl.energy = 1.15 if oid == 9 else (0.38 if oid == 15 else 0.90); pl.position = cell_to_world_center(cell)
		_lights_root.add_child(pl); _light_nodes[cell] = pl
	elif not needs_light and _light_nodes.has(cell):
		var old: Node = _light_nodes[cell] as Node
		if old != null: old.queue_free()
		_light_nodes.erase(cell)


func _get_floor_delta() -> Dictionary:
	var fk: String = "f%d" % active_floor
	if not _floor_deltas.has(fk): _floor_deltas[fk] = {"g": {}, "w": {}, "o": {}}
	return _floor_deltas[fk] as Dictionary


func _ensure_layers() -> void:
	if ground_layer != null: return
	ground_layer = TileMapLayer.new(); ground_layer.name = "GroundLayer"; ground_layer.z_index = -10; ground_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_layer.tile_set = _build_tileset("res://assets/tilesets/gnol_v4_terrain.png", [5, 6, 13], 4, TILE_SIZE); add_child(ground_layer)
	shore_layer = TileMapLayer.new(); shore_layer.name = "ShoreLayer"; shore_layer.z_index = -9; shore_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shore_layer.tile_set = _build_tileset("res://assets/tilesets/gnol_v4_shores.png", [], 2, TILE_SIZE); add_child(shore_layer)
	wall_layer = TileMapLayer.new(); wall_layer.name = "WallLayer"; wall_layer.y_sort_enabled = true; wall_layer.scale = Vector2(0.5, 0.5); wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall_layer.tile_set = _build_tileset("res://assets/tilesets/gnol_v4_walls.png", [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12], 2, 32); add_child(wall_layer)
	object_layer = TileMapLayer.new(); object_layer.name = "ObjectLayer"; object_layer.y_sort_enabled = true; object_layer.scale = Vector2(0.5, 0.5); object_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	object_layer.tile_set = _build_tileset("res://assets/tilesets/gnol_v4_objects.png", [0, 1, 2, 3, 4, 5, 6, 10, 15], 1, 32); add_child(object_layer)
	_lights_root = Node2D.new(); _lights_root.name = "LightsRoot"; add_child(_lights_root)


func _build_tileset(atlas_path: String, solid_ids: Array[int], variants: int = 1, tile_px: int = TILE_SIZE) -> TileSet:
	var ts: TileSet = TileSet.new(); ts.tile_size = Vector2i(tile_px, tile_px); ts.add_physics_layer()
	var src: TileSetAtlasSource = TileSetAtlasSource.new()
	src.texture = load(atlas_path) as Texture2D; src.texture_region_size = Vector2i(tile_px, tile_px); ts.add_source(src, 0)
	var half: float = float(tile_px) * 0.5
	var poly: PackedVector2Array = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for v: int in range(variants):
		for tid: int in range(16):
			var coords: Vector2i = Vector2i(tid % 8, (tid / 8) + v * 2)
			src.create_tile(coords)
			if solid_ids.has(tid):
				var td: TileData = src.get_tile_data(coords, 0)
				if td != null: td.add_collision_polygon(0); td.set_collision_polygon_points(0, 0, poly)
	return ts


func _build_light_texture() -> void:
	if _light_tex != null: return
	_light_tex = GradientTexture2D.new(); _light_tex.width = 128; _light_tex.height = 128
	_light_tex.fill = GradientTexture2D.FILL_RADIAL; _light_tex.fill_from = Vector2(0.5, 0.5); _light_tex.fill_to = Vector2(1.0, 0.5)
	var g: Gradient = Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.9, 0.7, 0.35), Color(0, 0, 0, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); _light_tex.gradient = g
