class_name HideoutPropBuilder
extends RefCounted
## HideoutPropBuilder — 3D floor, perimeter wall, furniture sprite, & OmniLight3D builder for PersonalHideout (P3-T3).


static func al(node: Node, autoload_name: String) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_node_or_null("/root/" + autoload_name)
	var ml: MainLoop = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null(autoload_name) if ml is SceneTree else null


static func t(node: Node, key: StringName, params: Dictionary = {}) -> String:
	var th: Node = al(node, "TranslationHelper")
	return String(th.call("t", key, params)) if th != null else String(key)


static func build_floor_and_walls(floor_root: Node3D, grid_mgr: HideoutGridManager) -> void:
	if floor_root == null or grid_mgr == null:
		return
	for child: Node in floor_root.get_children():
		child.queue_free()
	var tex_stone: Texture2D = load("res://assets/sprites/placeholders/tile_stone_floor.png") as Texture2D
	var mat_floor: StandardMaterial3D = make_mat(tex_stone, Color(0.95, 0.90, 0.84), 0.88)
	var mat_door: StandardMaterial3D = make_mat(tex_stone, Color(0.86, 0.72, 0.48), 0.75)
	var mat_wall: StandardMaterial3D = make_mat(tex_stone, Color(0.45, 0.40, 0.44), 0.92)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GridCoords.TILE_SIZE, GridCoords.TILE_SIZE)
	var wall_mesh: BoxMesh = BoxMesh.new()
	wall_mesh.size = Vector3(1.0, 1.35, 0.18)
	var doorway: Vector2i = grid_mgr.get_doorway_cell()
	for z: int in range(grid_mgr.grid_size.y):
		for x: int in range(grid_mgr.grid_size.x):
			var cell: Vector2i = Vector2i(x, z)
			var tile: MeshInstance3D = MeshInstance3D.new()
			tile.mesh = plane
			tile.material_override = mat_door if cell == doorway else mat_floor
			tile.position = GridCoords.cell_to_world(cell, 0.0)
			floor_root.add_child(tile)
	for wx: int in range(grid_mgr.grid_size.x):
		var north_wall: MeshInstance3D = MeshInstance3D.new()
		north_wall.mesh = wall_mesh
		north_wall.material_override = mat_wall
		north_wall.position = Vector3(float(wx), 0.675, -0.58)
		floor_root.add_child(north_wall)


static func rebuild_props(props_root: Node3D, grid_mgr: HideoutGridManager, registry: ResourceRegistry, spawned_lights: Array[OmniLight3D]) -> void:
	if props_root == null or grid_mgr == null:
		return
	for child: Node in props_root.get_children():
		child.queue_free()
	spawned_lights.clear()
	for inst: Dictionary in grid_mgr.placed_furniture:
		_spawn_furniture_node(props_root, inst, registry, spawned_lights)
	for ped: Dictionary in grid_mgr.relic_pedestals:
		_spawn_fixture_placeholder(props_root, Vector2i(int(ped.get("x", 0)), int(ped.get("z", 0))), Color(0.78, 0.68, 0.36), "Pedestal")
	for man: Dictionary in grid_mgr.mannequins:
		_spawn_fixture_placeholder(props_root, Vector2i(int(man.get("x", 0)), int(man.get("z", 0))), Color(0.56, 0.72, 0.86), "Mannequin")


static func _spawn_furniture_node(props_root: Node3D, inst: Dictionary, registry: ResourceRegistry, spawned_lights: Array[OmniLight3D]) -> void:
	var fid: String = str(inst.get("furniture_id", ""))
	var fdef: Dictionary = registry.get_furniture(fid)
	var layer: String = str(inst.get("layer", fdef.get("layer", "SOLID_FURNITURE")))
	var base_fp: Vector2i = HideoutGridIO.read_vec2i(inst.get("footprint", fdef.get("footprint", [1, 1])), Vector2i(1, 1))
	var rot: int = int(inst.get("rot", 0))
	var eff: Vector2i = HideoutGridManager.get_effective_footprint(base_fp, rot)
	var root_node: Node3D = Node3D.new()
	root_node.name = "Prop_" + str(inst.get("instance_id", fid))
	root_node.position = Vector3((float(inst.get("x", 0)) + float(eff.x - 1) * 0.5) * GridCoords.TILE_SIZE, 0.0, (float(inst.get("z", 0)) + float(eff.y - 1) * 0.5) * GridCoords.TILE_SIZE)
	var tex_path: String = str(fdef.get("sprite_path", ""))
	var tex: Texture2D = load(tex_path) as Texture2D if (not tex_path.is_empty() and ResourceLoader.exists(tex_path)) else null
	if layer == "FLOOR_RUG":
		var rug_mesh: MeshInstance3D = MeshInstance3D.new()
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(float(eff.x) * 0.94, float(eff.y) * 0.94)
		rug_mesh.mesh = plane
		rug_mesh.position = Vector3(0.0, 0.015, 0.0)
		rug_mesh.material_override = make_mat(tex, Color.WHITE, 0.95)
		root_node.add_child(rug_mesh)
	else:
		var spr: Sprite3D = Sprite3D.new()
		spr.pixel_size = GridCoords.PIXEL_SIZE
		spr.centered = true
		spr.offset = Vector2(0.0, 32.0)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		spr.shaded = true
		spr.texture = tex
		spr.flip_h = (rot == 180 or rot == 270)
		if layer == "WALL_DECOR":
			spr.position = Vector3(0.0, 0.45, -0.35)
		root_node.add_child(spr)
	if layer == "WARM_LIGHT":
		var light: OmniLight3D = OmniLight3D.new()
		light.name = "WarmOmniLight"
		light.position = Vector3(0.0, 0.95, 0.0)
		light.light_color = Color.from_string(str(fdef.get("light_color", "#FFAE58")), Color("#FFAE58"))
		light.light_energy = float(fdef.get("light_energy", 1.2))
		light.omni_range = float(fdef.get("light_range", 6.0))
		root_node.add_child(light)
		spawned_lights.append(light)
	props_root.add_child(root_node)


static func _spawn_fixture_placeholder(props_root: Node3D, cell: Vector2i, col: Color, prefix: String) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = "%s_%d_%d" % [prefix, cell.x, cell.y]
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.62, 0.72, 0.62)
	inst.mesh = box
	inst.material_override = make_mat(null, col, 0.7)
	inst.position = GridCoords.cell_to_world(cell, 0.36)
	props_root.add_child(inst)


static func make_mat(tex: Texture2D, tint: Color, rough: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = rough
	return mat
