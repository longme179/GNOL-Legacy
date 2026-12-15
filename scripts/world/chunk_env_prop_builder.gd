class_name ChunkEnvPropBuilder
extends RefCounted
## ChunkEnvPropBuilder — scatters 2.5D environment props & warm lanterns into loaded Overworld chunks.


static func spawn_environment_props(
	render_root: Node3D,
	run_seed: String,
	chunk_data: Dictionary,
	grid: TacticalGrid,
	base_wx: int,
	base_wz: int,
	prop_paths: Dictionary,
	prop_pixel_size: float,
	allow_lights: bool = true
) -> void:
	var prop_root: Node3D = Node3D.new()
	prop_root.name = "EnvironmentProps"
	render_root.add_child(prop_root)
	var biome_id: StringName = chunk_data.get("biome_id", &"mossy_guildlands") as StringName
	var chunk_coord: Vector2i = chunk_data.get("chunk_coord", Vector2i.ZERO) as Vector2i
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%s::ENV_PROPS::%d:%d" % [run_seed, chunk_coord.x, chunk_coord.y])
	var primary_prop: StringName = &"ancient_tree" if biome_id == &"mossy_guildlands" else &"mossy_obelisk"
	var spawned: int = 0
	var lights: int = 0
	for _attempt: int in range(64):
		if spawned >= 14:
			break
		var lx: int = rng.randi_range(2, grid.width - 3)
		var lz: int = rng.randi_range(2, grid.height - 3)
		if lx >= 13 and lx <= 18 and lz >= 13 and lz <= 18:
			continue
		var tile: TileState = grid.get_tile(Vector2i(lx, lz))
		if tile == null or not tile.is_walkable(false):
			continue
		if tile.base_terrain == &"shallow_water" or tile.base_terrain == &"chasm_pit":
			continue
		var prop_key: StringName = &"lantern_post" if (spawned % 4 == 0 and lights < 4) else primary_prop
		var tex_path: String = str(prop_paths.get(prop_key, prop_paths[&"mossy_obelisk"]))
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex == null:
			continue
		var spr: Sprite3D = Sprite3D.new()
		spr.name = "EnvProp_%s_%d" % [String(prop_key), spawned]
		spr.texture = tex
		spr.pixel_size = prop_pixel_size
		spr.centered = false
		spr.offset = Vector2(-32.0, 0.0)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		spr.shaded = true
		spr.position = GridCoords.cell_to_world(Vector2i(base_wx + lx, base_wz + lz), 0.02)
		prop_root.add_child(spr)
		if allow_lights and prop_key == &"lantern_post" and lights < 4:
			var lamp: OmniLight3D = OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.80, 0.48)
			lamp.light_energy = 1.15
			lamp.omni_range = 4.2
			lamp.position = Vector3(0.0, 1.35, 0.15)
			spr.add_child(lamp)
			lights += 1
		spawned += 1
