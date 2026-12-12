class_name ArenaWaveBuilder
extends RefCounted
## ArenaWaveBuilder — 12x12 arena grid setup, 3 sequential enemy waves & HD-2D tile/actor sync (P1-T6).

const ARENA_SIZE: int = 12
const MAX_WAVES: int = 3
const PLAYER_START_CELL: Vector2i = Vector2i(2, 5)
const PLAYER_MAX_HP: int = 14

const WAVE_SPECS: Dictionary = {
	1: [
		{"actor_id": &"w1_beetle", "def_id": "enemy_ruin_beetle", "cell": Vector2i(5, 5), "facing": Vector2i(-1, 0), "rank": 1},
		{"actor_id": &"w1_wisp", "def_id": "enemy_conduit_wisp", "cell": Vector2i(6, 7), "facing": Vector2i(0, -1), "rank": 2},
	],
	2: [
		{"actor_id": &"w2_hooker", "def_id": "enemy_tether_hooker", "cell": Vector2i(8, 4), "facing": Vector2i(-1, 0), "rank": 1},
		{"actor_id": &"w2_sentinel", "def_id": "enemy_mortar_sentinel", "cell": Vector2i(9, 6), "facing": Vector2i(-1, 0), "rank": 2},
	],
	3: [
		{"actor_id": &"w3_cantor", "def_id": "enemy_rune_cantor", "cell": Vector2i(8, 2), "facing": Vector2i(0, 1), "rank": 1},
		{"actor_id": &"w3_golem", "def_id": "enemy_archive_golem", "cell": Vector2i(7, 5), "facing": Vector2i(-1, 0), "rank": 2},
	],
}

const TILE_TEXTURE_PATHS: Dictionary = {
	&"stone_floor": "res://assets/sprites/placeholders/tile_stone_floor.png",
	&"stone_bridge": "res://assets/sprites/placeholders/tile_stone_floor.png",
	&"rubble_low_cover": "res://assets/sprites/placeholders/tile_stone_floor.png",
	&"moss_grass": "res://assets/sprites/placeholders/tile_moss_grass.png",
	&"shallow_water": "res://assets/sprites/placeholders/tile_shallow_water.png",
	&"deep_water": "res://assets/sprites/placeholders/tile_shallow_water.png",
	&"ruin_pillar": "res://assets/sprites/placeholders/tile_ruin_pillar.png",
	&"burning_ember": "res://assets/sprites/placeholders/tile_burning_ember.png",
	&"oil_slick": "res://assets/sprites/placeholders/tile_oil_slick.png",
	&"oil_slicked_water": "res://assets/sprites/placeholders/tile_oil_slick.png",
	&"sheet_ice": "res://assets/sprites/placeholders/tile_sheet_ice.png",
	&"frosted_grass": "res://assets/sprites/placeholders/tile_sheet_ice.png",
	&"chasm_pit": "res://assets/sprites/placeholders/tile_chasm_pit.png",
	&"resonance_rune": "res://assets/sprites/placeholders/tile_resonance_rune.png",
}


static func build_initial_pipeline(seed_text: String, enemy_defs: Dictionary) -> CombatTurnPipeline:
	var grid: TacticalGrid = build_arena_grid()
	var actors: Dictionary = {}
	var player: CombatActorState = CombatActorState.new(&"player", &"player", PLAYER_START_CELL, PLAYER_MAX_HP, &"normal", PackedStringArray(["PLAYER"]))
	player.facing = GridCoords.DIR_EAST
	actors[&"player"] = player
	grid.set_occupant(PLAYER_START_CELL, &"player")

	spawn_wave(grid, actors, enemy_defs, 1)
	var rng: DeterministicRNG = DeterministicRNG.new(seed_text if not seed_text.is_empty() else "GNOL-PHASE0-SEED")
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, rng, enemy_defs)
	pipe.wave_index = 1
	pipe.plan_initial_intents()
	return pipe


static func build_arena_grid() -> TacticalGrid:
	var grid: TacticalGrid = TacticalGrid.new(ARENA_SIZE, ARENA_SIZE, &"stone_floor")
	for z: int in range(ARENA_SIZE):
		for x: int in range(ARENA_SIZE):
			if x == 0 or z == 0 or x == ARENA_SIZE - 1 or z == ARENA_SIZE - 1:
				grid.set_base_terrain(Vector2i(x, z), &"moss_grass")
	for moss_cell: Vector2i in [Vector2i(4, 2), Vector2i(5, 2), Vector2i(4, 3), Vector2i(6, 9)]:
		grid.set_base_terrain(moss_cell, &"moss_grass")
	for water_cell: Vector2i in [Vector2i(4, 7), Vector2i(5, 7), Vector2i(6, 7), Vector2i(5, 8), Vector2i(6, 8)]:
		grid.set_base_terrain(water_cell, &"shallow_water")
	for oil_cell: Vector2i in [Vector2i(7, 3), Vector2i(8, 3)]:
		grid.set_surface(oil_cell, &"oil_slick", -1)
	for pillar_cell: Vector2i in [Vector2i(3, 3), Vector2i(8, 5), Vector2i(3, 8), Vector2i(9, 8)]:
		grid.set_base_terrain(pillar_cell, &"ruin_pillar", 2)
	for chasm_cell: Vector2i in [Vector2i(1, 5), Vector2i(1, 6), Vector2i(10, 5), Vector2i(10, 6)]:
		grid.set_base_terrain(chasm_cell, &"chasm_pit")
	for rune_cell: Vector2i in [Vector2i(5, 4), Vector2i(6, 4)]:
		grid.set_base_terrain(rune_cell, &"resonance_rune")
	return grid


static func spawn_wave(grid: TacticalGrid, actors: Dictionary, enemy_defs: Dictionary, wave_idx: int) -> Array[CombatActorState]:
	var spawned: Array[CombatActorState] = []
	var specs: Array = WAVE_SPECS.get(wave_idx, []) as Array
	for idx: int in range(specs.size()):
		var spec: Dictionary = specs[idx] as Dictionary
		var aid: StringName = spec["actor_id"] as StringName
		var def_id: String = str(spec["def_id"])
		var edef: Dictionary = enemy_defs.get(def_id, {}) as Dictionary
		var weight_str: String = str(edef.get("weight_class", "normal")).to_lower()
		var tags: PackedStringArray = PackedStringArray([def_id])
		for t_var: Variant in edef.get("tags", []) as Array:
			tags.append(str(t_var))
		var actor: CombatActorState = CombatActorState.new(
			aid, &"enemy", Vector2i.ZERO, int(edef.get("max_hp", 4)), StringName(weight_str), tags
		)
		actor.armor = int(edef.get("armor", 0))
		actor.facing = spec["facing"] as Vector2i
		actor.initiative_rank = int(spec.get("rank", idx + 1))
		actor.spawn_index = actors.size() + 1
		var spawn_cell: Vector2i = _find_spawn_cell(grid, spec["cell"] as Vector2i, actor.is_flying())
		actor.cell = spawn_cell
		actor.last_land_cell = spawn_cell
		actors[aid] = actor
		grid.set_occupant(spawn_cell, aid)
		spawned.append(actor)
	return spawned


static func count_living_enemies(actors: Dictionary) -> int:
	var count: int = 0
	for k: Variant in actors.keys():
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(str(k)))
		if actor != null and actor.alive and actor.team == &"enemy":
			count += 1
	return count


static func evaluate_battle_state(pipe: CombatTurnPipeline, enemy_defs: Dictionary, allow_wave_advance: bool) -> Dictionary:
	if pipe == null:
		return {"outcome": &"", "wave_spawned": false}
	var player: CombatActorState = pipe.get_player()
	if player == null or not player.alive:
		return {"outcome": &"DEFEAT", "wave_spawned": false}
	if count_living_enemies(pipe.actors) > 0:
		return {"outcome": &"", "wave_spawned": false}
	if allow_wave_advance and pipe.wave_index < MAX_WAVES:
		pipe.wave_index += 1
		spawn_wave(pipe.grid, pipe.actors, enemy_defs, pipe.wave_index)
		pipe.plan_initial_intents()
		return {"outcome": &"", "wave_spawned": true}
	if pipe.wave_index >= MAX_WAVES:
		return {"outcome": &"VICTORY", "wave_spawned": false}
	return {"outcome": &"", "wave_spawned": false}


static func sync_grid_visuals(arena_tiles_root: Node3D, grid: TacticalGrid, tex_cache: Dictionary, mat_cache: Dictionary) -> void:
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

	for tile: TileState in grid.cells:
		var floor_key: StringName = tile.base_terrain
		if floor_key == &"ruin_pillar" or floor_key == &"rubble_low_cover":
			floor_key = &"stone_floor"
		var floor_inst: MeshInstance3D = MeshInstance3D.new()
		floor_inst.mesh = plane
		floor_inst.material_override = _get_tile_mat(floor_key, tex_cache, mat_cache, false)
		floor_inst.position = GridCoords.cell_to_world(tile.coords, -0.05 if tile.base_terrain == &"chasm_pit" else 0.0)
		arena_tiles_root.add_child(floor_inst)

		if tile.surface_state != &"" and tile.surface_state != &"none":
			var surf_inst: MeshInstance3D = MeshInstance3D.new()
			surf_inst.mesh = plane
			surf_inst.material_override = _get_tile_mat(tile.surface_state, tex_cache, mat_cache, true)
			surf_inst.position = GridCoords.cell_to_world(tile.coords, 0.01)
			arena_tiles_root.add_child(surf_inst)

		if tile.base_terrain == &"ruin_pillar":
			_add_obstacle_box(arena_tiles_root, pillar_box, tile.coords, 0.575, _get_tile_mat(&"ruin_pillar", tex_cache, mat_cache, false))
		elif tile.base_terrain == &"rubble_low_cover":
			_add_obstacle_box(arena_tiles_root, rubble_box, tile.coords, 0.17, _get_tile_mat(&"rubble_low_cover", tex_cache, mat_cache, false))


static func sync_enemy_nodes(
	actors_root: Node3D,
	enemy_scene: PackedScene,
	actors: Dictionary,
	locked_intents: Array[Dictionary],
	enemy_nodes: Dictionary
) -> void:
	if actors_root == null:
		return
	var order_by_id: Dictionary = {}
	for i: int in range(locked_intents.size()):
		var item: Dictionary = locked_intents[i]
		order_by_id[StringName(str(item.get("actor_id", "")))] = int(item.get("order_index", i + 1))

	for k: Variant in actors.keys():
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(str(k)))
		if actor == null or actor.team != &"enemy":
			continue
		var node: EnemyActor = enemy_nodes.get(actor.actor_id, null) as EnemyActor
		if node == null or not is_instance_valid(node):
			node = enemy_scene.instantiate() as EnemyActor
			node.name = "Enemy_" + String(actor.actor_id)
			actors_root.add_child(node)
			enemy_nodes[actor.actor_id] = node
		var def_id: StringName = actor.actor_id
		if not actor.tags.is_empty() and String(actor.tags[0]).begins_with("enemy_"):
			def_id = StringName(actor.tags[0])
		node.bind_state(actor, def_id, int(order_by_id.get(actor.actor_id, actor.spawn_index)))


static func _find_spawn_cell(grid: TacticalGrid, preferred: Vector2i, is_flying: bool) -> Vector2i:
	var pref_tile: TileState = grid.get_tile(preferred)
	if pref_tile != null and pref_tile.is_walkable(is_flying) and grid.get_occupant(preferred) == &"":
		return preferred
	return DisplacementHazards.find_nearest_walkable_land_cell(grid, preferred, false)


static func _add_obstacle_box(parent: Node3D, mesh: BoxMesh, cell: Vector2i, y: float, mat: StandardMaterial3D) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	inst.position = GridCoords.cell_to_world(cell, y)
	parent.add_child(inst)


static func _get_tile_mat(key: StringName, tex_cache: Dictionary, mat_cache: Dictionary, is_overlay: bool) -> StandardMaterial3D:
	var cache_key: String = "%s:%s" % [String(key), "1" if is_overlay else "0"]
	if mat_cache.has(cache_key):
		return mat_cache[cache_key] as StandardMaterial3D
	var path: String = str(TILE_TEXTURE_PATHS.get(key, TILE_TEXTURE_PATHS[&"stone_floor"]))
	if not tex_cache.has(path):
		tex_cache[path] = load(path) as Texture2D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex_cache[path] as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.25 if key == &"shallow_water" else 0.88
	if is_overlay:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.86)
	mat_cache[cache_key] = mat
	return mat
