class_name HideoutPropBuilder
extends RefCounted
## HideoutPropBuilder — 3D floor, perimeter wall, furniture sprite, & OmniLight3D builder for PersonalHideout (P3-T3).


const PEDESTAL_SCENE_PATH: String = "res://scenes/hideout/relic_pedestal.tscn"
const MANNEQUIN_SCENE_PATH: String = "res://scenes/hideout/trophy_mannequin.tscn"


static func al(node: Node, autoload_name: String) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_node_or_null("/root/" + autoload_name)
	var ml: MainLoop = Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null(autoload_name) if ml is SceneTree else null


static func t(node: Node, key: StringName, params: Dictionary = {}) -> String:
	var th: Node = al(node, "TranslationHelper")
	return String(th.call("t", key, params)) if th != null else String(key)


static func prepare_hideout_entry(ctx: Node) -> void:
	var gs: Node = al(ctx, "GameState")
	var tm: Node = al(ctx, "TurnManager")
	var sm: Node = al(ctx, "SaveManager")
	var was_run_ended: bool = tm != null and bool(tm.get("run_ended"))
	var had_rift_state: bool = was_run_ended or (tm != null and tm.get("active_pipeline") != null) or (gs != null and (not (gs.get("combat_snapshot") as Dictionary).is_empty() or int(gs.get("rift_floor")) > 1 or not (gs.get("rift_pending_loot") as Array).is_empty() or not (gs.get("inventory_items") as Array).is_empty() or not (gs.get("equipped_gear") as Dictionary).is_empty())) or not DailyRunSession.export_snapshot_state().is_empty()
	ArenaSessionBridge.reset_scene_input_state(ctx)
	if tm != null and tm.has_method("end_tactical_combat"): tm.call("end_tactical_combat")
	DailyRunSession.clear_active_run()
	if sm != null: sm.set("restored_from_disk", false)
	if had_rift_state and gs != null and gs.has_method("reset_run"): gs.call("reset_run")
	if gs != null:
		gs.set("current_mode", 0)
		gs.set("mode_before_pause", 0)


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
		_spawn_pedestal_node(props_root, ped, registry)
	for man: Dictionary in grid_mgr.mannequins:
		_spawn_mannequin_node(props_root, man, registry)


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
		var rug_mat: StandardMaterial3D = make_mat(tex, Color.WHITE, 0.95)
		rug_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		rug_mesh.material_override = rug_mat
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


static func _spawn_pedestal_node(props_root: Node3D, ped_entry: Dictionary, registry: ResourceRegistry) -> void:
	var cell: Vector2i = Vector2i(int(ped_entry.get("x", 0)), int(ped_entry.get("z", 0)))
	var packed: PackedScene = load(PEDESTAL_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var node: RelicPedestal3D = packed.instantiate() as RelicPedestal3D
	node.name = "Pedestal_%d_%d" % [cell.x, cell.y]
	node.position = GridCoords.cell_to_world(cell, 0.0)
	props_root.add_child(node)
	node.configure(ped_entry, registry)


static func _spawn_mannequin_node(props_root: Node3D, man_entry: Dictionary, registry: ResourceRegistry) -> void:
	var cell: Vector2i = Vector2i(int(man_entry.get("x", 0)), int(man_entry.get("z", 0)))
	var packed: PackedScene = load(MANNEQUIN_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var node: TrophyMannequin3D = packed.instantiate() as TrophyMannequin3D
	node.name = "Mannequin_%d_%d" % [cell.x, cell.y]
	node.position = GridCoords.cell_to_world(cell, 0.0)
	props_root.add_child(node)
	node.configure(man_entry, registry)


static func find_adjacent_fixture_node(props_root: Node3D, player_cell: Vector2i, facing: Vector2i) -> Node3D:
	if props_root == null:
		return null
	var candidates: Array[Vector2i] = []
	if facing != Vector2i.ZERO:
		candidates.append(player_cell + facing)
	for d: Vector2i in GridCoords.CARDINAL_DIRS:
		var c: Vector2i = player_cell + d
		if not candidates.has(c):
			candidates.append(c)
	for target_cell: Vector2i in candidates:
		for child: Node in props_root.get_children():
			if child is RelicPedestal3D and (child as RelicPedestal3D).get_cell() == target_cell:
				return child as Node3D
			if child is TrophyMannequin3D and (child as TrophyMannequin3D).get_cell() == target_cell:
				return child as Node3D
	return null


static func make_mat(tex: Texture2D, tint: Color, rough: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = rough
	return mat
