class_name ArenaGridBatcher
extends RefCounted
## ArenaGridBatcher — MultiMeshInstance3D tile/surface/obstacle batcher + WebGL2 water shader wiring (P4-T2).

const WATER_SHADER_PATH: String = "res://assets/shaders/water_ripple_compat.gdshader"


static func sync_grid_visuals(
	arena_tiles_root: Node3D,
	grid: TacticalGrid,
	tex_cache: Dictionary,
	mat_cache: Dictionary,
	tile_texture_paths: Dictionary
) -> void:
	if arena_tiles_root == null or grid == null:
		return
	for child: Node in arena_tiles_root.get_children():
		arena_tiles_root.remove_child(child)
		child.queue_free()

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GridCoords.TILE_SIZE, GridCoords.TILE_SIZE)
	var pillar_box: BoxMesh = BoxMesh.new()
	pillar_box.size = Vector3(0.82, 1.15, 0.82)
	var rubble_box: BoxMesh = BoxMesh.new()
	rubble_box.size = Vector3(0.76, 0.34, 0.76)

	var floor_buckets: Dictionary = {}
	var surface_buckets: Dictionary = {}
	var pillar_positions: Array[Vector3] = []
	var rubble_positions: Array[Vector3] = []

	for tile: TileState in grid.cells:
		var floor_key: StringName = tile.base_terrain
		if floor_key == &"ruin_pillar" or floor_key == &"rubble_low_cover":
			floor_key = &"stone_floor"
		var f_list: Array = floor_buckets.get(floor_key, []) as Array
		f_list.append(GridCoords.cell_to_world(tile.coords, -0.05 if tile.base_terrain == &"chasm_pit" else 0.0))
		floor_buckets[floor_key] = f_list

		if tile.surface_state != &"" and tile.surface_state != &"none":
			var s_list: Array = surface_buckets.get(tile.surface_state, []) as Array
			s_list.append(GridCoords.cell_to_world(tile.coords, 0.01))
			surface_buckets[tile.surface_state] = s_list

		if tile.base_terrain == &"ruin_pillar":
			pillar_positions.append(GridCoords.cell_to_world(tile.coords, 0.575))
		elif tile.base_terrain == &"rubble_low_cover":
			rubble_positions.append(GridCoords.cell_to_world(tile.coords, 0.17))

	_emit_buckets(arena_tiles_root, "Floor_", plane, floor_buckets, tex_cache, mat_cache, tile_texture_paths, false, false)
	_emit_buckets(arena_tiles_root, "Surface_", plane, surface_buckets, tex_cache, mat_cache, tile_texture_paths, true, false)

	if not pillar_positions.is_empty():
		_spawn_multimesh(arena_tiles_root, "Obstacles_ruin_pillar", pillar_box, get_tile_material(&"ruin_pillar", tile_texture_paths, tex_cache, mat_cache, false), pillar_positions, true)
	if not rubble_positions.is_empty():
		_spawn_multimesh(arena_tiles_root, "Obstacles_rubble_low_cover", rubble_box, get_tile_material(&"rubble_low_cover", tile_texture_paths, tex_cache, mat_cache, false), rubble_positions, true)
	_spawn_arena_border_props(arena_tiles_root, grid, tex_cache)


static func _emit_buckets(
	parent: Node3D,
	prefix: String,
	mesh: Mesh,
	buckets: Dictionary,
	tex_cache: Dictionary,
	mat_cache: Dictionary,
	tile_texture_paths: Dictionary,
	is_overlay: bool,
	cast_shadow: bool
) -> void:
	var keys: Array[String] = []
	for k: Variant in buckets.keys():
		keys.append(str(k))
	keys.sort()
	for key_str: String in keys:
		var key_name: StringName = StringName(key_str)
		var positions: Array = buckets[key_name] as Array
		var mat: Material = get_tile_material(key_name, tile_texture_paths, tex_cache, mat_cache, is_overlay)
		_spawn_multimesh(parent, prefix + key_str, mesh, mat, positions, cast_shadow)


static func _spawn_multimesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, positions: Array, cast_shadow: bool) -> void:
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
	parent.add_child(inst)


static func get_tile_material(
	key: StringName,
	tile_texture_paths: Dictionary,
	tex_cache: Dictionary,
	mat_cache: Dictionary,
	is_overlay: bool
) -> Material:
	if key == &"shallow_water" or key == &"deep_water":
		var water_key: String = "water:%s" % String(key)
		if mat_cache.has(water_key):
			return mat_cache[water_key] as Material
		var w_path: String = str(tile_texture_paths.get(key, tile_texture_paths.get(&"shallow_water", "")))
		if not tex_cache.has(w_path):
			tex_cache[w_path] = load(w_path) as Texture2D
		var w_shader: Shader = load(WATER_SHADER_PATH) as Shader
		var w_mat: ShaderMaterial = ShaderMaterial.new()
		w_mat.shader = w_shader
		w_mat.set_shader_parameter("albedo_texture", tex_cache[w_path] as Texture2D)
		w_mat.set_shader_parameter("tint_color", Color(0.68, 0.82, 0.95, 1.0) if key == &"deep_water" else Color(1.0, 1.0, 1.0, 1.0))
		mat_cache[water_key] = w_mat
		return w_mat

	var cache_key: String = "%s:%s" % [String(key), "1" if is_overlay else "0"]
	if mat_cache.has(cache_key):
		return mat_cache[cache_key] as Material
	var path: String = str(tile_texture_paths.get(key, tile_texture_paths[&"stone_floor"]))
	if not tex_cache.has(path):
		tex_cache[path] = load(path) as Texture2D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex_cache[path] as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.25 if key == &"sheet_ice" else 0.88
	if is_overlay:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.86)
	mat_cache[cache_key] = mat
	return mat


static func _spawn_arena_border_props(tiles_root: Node3D, grid: TacticalGrid, tex_cache: Dictionary) -> void:
	var host: Node = tiles_root.get_parent() if tiles_root.get_parent() != null else tiles_root
	var old_deco: Node = host.get_node_or_null("ArenaBorderProps")
	if old_deco != null:
		host.remove_child(old_deco)
		old_deco.queue_free()
	var corners: Array[Dictionary] = [
		{"pos": GridCoords.cell_to_world(Vector2i(0, 0), 0.0) + Vector3(-0.42, 0.0, -0.42), "tex": "res://assets/sprites/environment/env_lantern_post.png", "light": true},
		{"pos": GridCoords.cell_to_world(Vector2i(grid.width - 1, 0), 0.0) + Vector3(0.42, 0.0, -0.42), "tex": "res://assets/sprites/environment/env_lantern_post.png", "light": true},
		{"pos": GridCoords.cell_to_world(Vector2i(0, grid.height - 1), 0.0) + Vector3(-0.42, 0.0, 0.42), "tex": "res://assets/sprites/environment/env_mossy_obelisk.png", "light": false},
		{"pos": GridCoords.cell_to_world(Vector2i(grid.width - 1, grid.height - 1), 0.0) + Vector3(0.42, 0.0, 0.42), "tex": "res://assets/sprites/environment/env_mossy_obelisk.png", "light": false},
	]
	var deco_root: Node3D = Node3D.new()
	deco_root.name = "ArenaBorderProps"
	host.add_child(deco_root)
	for idx: int in range(corners.size()):
		var cfg: Dictionary = corners[idx]
		var tpath: String = str(cfg["tex"])
		if not tex_cache.has(tpath):
			tex_cache[tpath] = load(tpath) as Texture2D
		var tex: Texture2D = tex_cache[tpath] as Texture2D
		if tex == null:
			continue
		var spr: Sprite3D = Sprite3D.new()
		spr.name = "BorderProp_%d" % idx
		spr.texture = tex
		spr.pixel_size = 0.03125
		spr.centered = false
		spr.offset = Vector2(-32.0, 0.0)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.shaded = true
		spr.position = cfg["pos"] as Vector3
		deco_root.add_child(spr)
		if bool(cfg["light"]):
			var lamp: OmniLight3D = OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.82, 0.50)
			lamp.light_energy = 1.25
			lamp.omni_range = 5.5
			lamp.position = Vector3(0.0, 1.4, 0.2)
			spr.add_child(lamp)
