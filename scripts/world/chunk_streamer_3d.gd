class_name ChunkStreamer3D
extends Node3D
## ChunkStreamer3D — Seamless 3x3 Multi-Chunk (96x96 tiles) MultiMeshInstance3D streamer (P2-T3 / v3.1).
signal chunk_loaded(chunk_coord: Vector2i, biome_id: StringName)
const RENDER_RADIUS: int = 1 # 3x3 neighborhood = 9 chunks (96x96 tiles) rendered seamlessly!
const TILE_TEXTURE_PATHS: Dictionary = {
	&"stone_floor": "res://assets/sprites/placeholders/tile_stone_floor.png",
	&"stone_bridge": "res://assets/sprites/placeholders/tile_stone_floor.png",
	&"moss_grass": "res://assets/sprites/placeholders/tile_moss_grass.png",
	&"shallow_water": "res://assets/sprites/placeholders/tile_shallow_water.png",
	&"deep_water": "res://assets/sprites/placeholders/tile_shallow_water.png",
	&"burning_ember": "res://assets/sprites/placeholders/tile_burning_ember.png",
	&"oil_slick": "res://assets/sprites/placeholders/tile_oil_slick.png",
	&"sheet_ice": "res://assets/sprites/placeholders/tile_sheet_ice.png",
	&"frosted_grass": "res://assets/sprites/placeholders/tile_sheet_ice.png",
	&"chasm_pit": "res://assets/sprites/placeholders/tile_chasm_pit.png",
	&"resonance_rune": "res://assets/sprites/placeholders/tile_resonance_rune.png",
	&"ruin_pillar": "res://assets/sprites/placeholders/tile_ruin_pillar.png",
	&"solid_wall": "res://assets/sprites/placeholders/tile_ruin_pillar.png",
}
const ENV_PROP_TEXTURE_PATHS: Dictionary = {
	&"lantern_post": "res://assets/sprites/environment/env_lantern_post.png",
	&"mossy_obelisk": "res://assets/sprites/environment/env_mossy_obelisk.png",
	&"ancient_tree": "res://assets/sprites/environment/env_ancient_tree.png",
	&"ruin_portal": "res://assets/sprites/environment/env_ruin_portal.png",
}
const ENV_PROP_PIXEL_SIZE: float = 0.03125
var run_seed: String = OverworldGenerator.DEFAULT_RUN_SEED
var generator: OverworldGenerator = null
var active_chunk_coord: Vector2i = Vector2i(999999, 999999)
var _chunk_cache: Dictionary = {} # Vector2i -> Dictionary
var _mat_cache: Dictionary = {} # StringName -> Material
var _floor_mesh: PlaneMesh = null
var _pillar_mesh: BoxMesh = null
var _wall_mesh: BoxMesh = null
var _render_root: Node3D = null
var _rendered_chunk_count: int = 0
func _ready() -> void:
	_ensure_meshes()
	if generator == null:
		var gs: Node = get_node_or_null("/root/GameState")
		var seed_str: String = str(gs.get("run_seed")) if gs != null else OverworldGenerator.DEFAULT_RUN_SEED
		configure(seed_str)
func configure(p_run_seed: String, registry: ResourceRegistry = null) -> void:
	run_seed = p_run_seed if not p_run_seed.is_empty() else OverworldGenerator.DEFAULT_RUN_SEED
	generator = OverworldGenerator.new(registry)
	_chunk_cache.clear()
	active_chunk_coord = Vector2i(999999, 999999)
	_rendered_chunk_count = 0
	_ensure_meshes()
func stream_around_world_cell(world_cell: Vector2i) -> Dictionary:
	if generator == null:
		configure(run_seed)
	var target_chunk: Vector2i = world_to_chunk(world_cell)
	var chunk_data: Dictionary = get_or_generate_chunk(target_chunk)
	var neighborhood: Array[Dictionary] = []
	for dz: int in range(-RENDER_RADIUS, RENDER_RADIUS + 1):
		for dx: int in range(-RENDER_RADIUS, RENDER_RADIUS + 1):
			neighborhood.append(get_or_generate_chunk(target_chunk + Vector2i(dx, dz)))
	if target_chunk != active_chunk_coord:
		active_chunk_coord = target_chunk
		_rebuild_multimeshes_neighborhood(neighborhood, chunk_data)
		chunk_loaded.emit(target_chunk, chunk_data.get("biome_id", &"mossy_guildlands") as StringName)
	return chunk_data
func get_or_generate_chunk(chunk_coord: Vector2i) -> Dictionary:
	if _chunk_cache.has(chunk_coord):
		return _chunk_cache[chunk_coord] as Dictionary
	if generator == null:
		configure(run_seed)
	var data: Dictionary = generator.generate_chunk(run_seed, chunk_coord)
	_chunk_cache[chunk_coord] = data
	return data
func get_active_chunk_data() -> Dictionary:
	return _chunk_cache.get(active_chunk_coord, {}) as Dictionary
func get_loaded_chunk_count() -> int:
	return _chunk_cache.size()
func get_rendered_chunk_count() -> int:
	return _rendered_chunk_count
func get_multimesh_count() -> int:
	if _render_root == null:
		return 0
	return _render_root.get_child_count()
func is_world_cell_walkable(world_cell: Vector2i, is_flying: bool = false) -> bool:
	var tile: TileState = get_tile_at_world_cell(world_cell)
	if tile == null:
		return false
	return tile.is_walkable(is_flying)
func get_tile_at_world_cell(world_cell: Vector2i) -> TileState:
	var chunk_coord: Vector2i = world_to_chunk(world_cell)
	var chunk_data: Dictionary = get_or_generate_chunk(chunk_coord)
	var grid: TacticalGrid = chunk_data.get("grid", null) as TacticalGrid
	if grid == null:
		return null
	return grid.get_tile(world_to_local(world_cell))
static func world_to_chunk(world_cell: Vector2i) -> Vector2i:
	return Vector2i(
		floori(float(world_cell.x) / float(OverworldGenerator.CHUNK_SIZE)),
		floori(float(world_cell.y) / float(OverworldGenerator.CHUNK_SIZE))
	)
static func world_to_local(world_cell: Vector2i) -> Vector2i:
	return Vector2i(
		posmod(world_cell.x, OverworldGenerator.CHUNK_SIZE),
		posmod(world_cell.y, OverworldGenerator.CHUNK_SIZE)
	)
func _ensure_meshes() -> void:
	if _render_root == null:
		_render_root = get_node_or_null("RenderedChunk") as Node3D
		if _render_root == null:
			_render_root = Node3D.new()
			_render_root.name = "RenderedChunk"
			add_child(_render_root)
	if _floor_mesh == null:
		_floor_mesh = PlaneMesh.new()
		_floor_mesh.size = Vector2(GridCoords.TILE_SIZE, GridCoords.TILE_SIZE)
	if _pillar_mesh == null:
		_pillar_mesh = BoxMesh.new()
		_pillar_mesh.size = Vector3(0.82, 1.15, 0.82)
	if _wall_mesh == null:
		_wall_mesh = BoxMesh.new()
		_wall_mesh.size = Vector3(0.96, 1.60, 0.96)
func _rebuild_multimeshes_neighborhood(neighborhood: Array[Dictionary], center_chunk: Dictionary) -> void:
	_ensure_meshes()
	for child: Node in _render_root.get_children():
		_render_root.remove_child(child)
		child.queue_free()
	var floor_buckets: Dictionary = {}
	var pillar_positions: Array[Vector3] = []
	var wall_positions: Array[Vector3] = []
	_rendered_chunk_count = 0
	for chunk_data: Dictionary in neighborhood:
		var grid: TacticalGrid = chunk_data.get("grid", null) as TacticalGrid
		if grid == null:
			continue
		_rendered_chunk_count += 1
		var chunk_coord: Vector2i = chunk_data.get("chunk_coord", Vector2i.ZERO) as Vector2i
		var base_wx: int = chunk_coord.x * OverworldGenerator.CHUNK_SIZE
		var base_wz: int = chunk_coord.y * OverworldGenerator.CHUNK_SIZE
		for z: int in range(grid.height):
			for x: int in range(grid.width):
				var tile: TileState = grid.get_tile(Vector2i(x, z))
				if tile == null:
					continue
				var world_cell: Vector2i = Vector2i(base_wx + x, base_wz + z)
				var floor_key: StringName = _resolve_floor_visual_key(tile)
				var list: Array = floor_buckets.get(floor_key, []) as Array
				var y_off: float = -0.08 if tile.base_terrain == &"chasm_pit" else 0.0
				list.append(GridCoords.cell_to_world(world_cell, y_off))
				floor_buckets[floor_key] = list
				if tile.base_terrain == &"ruin_pillar":
					pillar_positions.append(GridCoords.cell_to_world(world_cell, 0.575))
				elif tile.base_terrain == &"solid_wall":
					wall_positions.append(GridCoords.cell_to_world(world_cell, 0.80))
	var bucket_keys: Array[String] = []
	for k: Variant in floor_buckets.keys():
		bucket_keys.append(str(k))
	bucket_keys.sort()
	for key_str: String in bucket_keys:
		var k_name: StringName = StringName(key_str)
		var pos_list: Array = floor_buckets[k_name] as Array
		_spawn_multimesh("Floor_" + key_str, _floor_mesh, _get_material(k_name), pos_list, false)
	if not pillar_positions.is_empty():
		_spawn_multimesh("Obstacles_RuinPillar", _pillar_mesh, _get_material(&"ruin_pillar"), pillar_positions, true)
	if not wall_positions.is_empty():
		_spawn_multimesh("Obstacles_SolidWall", _wall_mesh, _get_material(&"solid_wall"), wall_positions, true)
	# Spawn decorative props on active chunk and cardinal neighbors for seamless horizon continuity
	var c_coord: Vector2i = center_chunk.get("chunk_coord", Vector2i.ZERO) as Vector2i
	for chunk_data: Dictionary in neighborhood:
		var cc: Vector2i = chunk_data.get("chunk_coord", Vector2i.ZERO) as Vector2i
		if absi(cc.x - c_coord.x) + absi(cc.y - c_coord.y) <= 1:
			var g: TacticalGrid = chunk_data.get("grid", null) as TacticalGrid
			if g != null:
				_spawn_environment_props(chunk_data, g, cc.x * OverworldGenerator.CHUNK_SIZE, cc.y * OverworldGenerator.CHUNK_SIZE, cc == c_coord)
func _spawn_multimesh(node_name: String, mesh: Mesh, mat: Material, positions: Array, cast_shadow: bool) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	for idx: int in range(positions.size()):
		mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, positions[idx] as Vector3))
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_render_root.add_child(inst)
func _resolve_floor_visual_key(tile: TileState) -> StringName:
	if tile.surface_state != &"" and TILE_TEXTURE_PATHS.has(tile.surface_state):
		return tile.surface_state
	if tile.base_terrain == &"ruin_pillar" or tile.base_terrain == &"solid_wall":
		return &"stone_floor"
	if TILE_TEXTURE_PATHS.has(tile.base_terrain):
		return tile.base_terrain
	return &"stone_floor"
func _get_material(key: StringName) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key] as Material
	var tex_path: String = str(TILE_TEXTURE_PATHS.get(key, TILE_TEXTURE_PATHS[&"stone_floor"]))
	var tex: Texture2D = load(tex_path) as Texture2D
	if key == &"shallow_water" or key == &"deep_water":
		var w_shader: Shader = load(ArenaGridBatcher.WATER_SHADER_PATH) as Shader
		var w_mat: ShaderMaterial = ShaderMaterial.new()
		w_mat.shader = w_shader
		w_mat.set_shader_parameter("albedo_texture", tex)
		w_mat.set_shader_parameter("tint_color", Color(0.68, 0.82, 0.95, 1.0) if key == &"deep_water" else Color(1.0, 1.0, 1.0, 1.0))
		_mat_cache[key] = w_mat
		return w_mat
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.25 if key == &"sheet_ice" else 0.90
	mat.metallic = 0.10 if key == &"sheet_ice" else 0.0
	if key == &"solid_wall":
		mat.albedo_color = Color(0.72, 0.72, 0.78, 1.0)
	_mat_cache[key] = mat
	return mat
func _spawn_environment_props(chunk_data: Dictionary, grid: TacticalGrid, base_wx: int, base_wz: int, allow_lights: bool = true) -> void:
	ChunkEnvPropBuilder.spawn_environment_props(_render_root, run_seed, chunk_data, grid, base_wx, base_wz, ENV_PROP_TEXTURE_PATHS, ENV_PROP_PIXEL_SIZE, allow_lights)
