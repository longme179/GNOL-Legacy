class_name BiomeLightingDirector
extends Node
## BiomeLightingDirector — unified gl_compatibility & Godot 4.3+ safe HD-2D lighting and dust mote manager (P4-T2).

const DUST_MOTES_SCENE_PATH: String = "res://scenes/vfx/cozy_dust_motes.tscn"
const BIOME_SKY_PATHS: Dictionary = {
	&"mossy_guildlands": "res://assets/backgrounds/bg_mossy_guildlands.png",
	&"sunken_aqueducts": "res://assets/backgrounds/bg_sunken_aqueducts.png",
	&"ember_basalt_ruins": "res://assets/backgrounds/bg_ember_basalt_ruins.png",
	&"frostglass_conservatory": "res://assets/backgrounds/bg_frostglass_conservatory.png",
	&"guild_library": "res://assets/backgrounds/bg_guild_hideout_dusk.png",
	&"dusk": "res://assets/backgrounds/bg_guild_hideout_dusk.png",
	&"dawn": "res://assets/backgrounds/bg_mossy_guildlands.png",
	&"night": "res://assets/backgrounds/bg_frostglass_conservatory.png",
}
const PRESET_ALIASES: Dictionary = {
	&"forest": &"mossy_guildlands",
	&"crypt": &"sunken_aqueducts",
	&"volcano": &"ember_basalt_ruins",
	&"frost": &"frostglass_conservatory",
	&"library": &"guild_library",
	&"hideout_warm_hearth": &"dusk",
	&"hideout_twilight_study": &"night",
	&"hideout_dawn_archive": &"dawn",
}
const BUILTIN_PALETTES: Dictionary = {
	&"mossy_guildlands": {"background_color": "#1C2421", "ambient_color": "#CFE4C2", "ambient_energy": 0.58, "directional_color": "#FFEEC8", "directional_energy": 1.15, "fill_color": "#FFD28F", "fill_energy": 0.45, "tint_color": "#9BC48A"},
	&"sunken_aqueducts": {"background_color": "#14202B", "ambient_color": "#B6DCE8", "ambient_energy": 0.55, "directional_color": "#E2F4FF", "directional_energy": 1.05, "fill_color": "#7FD0D8", "fill_energy": 0.48, "tint_color": "#6BAFC4"},
	&"ember_basalt_ruins": {"background_color": "#231518", "ambient_color": "#F0B998", "ambient_energy": 0.52, "directional_color": "#FFD1A3", "directional_energy": 1.20, "fill_color": "#FF8C4A", "fill_energy": 0.55, "tint_color": "#D47A53"},
	&"frostglass_conservatory": {"background_color": "#182130", "ambient_color": "#D3EAFF", "ambient_energy": 0.62, "directional_color": "#EEF7FF", "directional_energy": 1.10, "fill_color": "#9ED4FF", "fill_energy": 0.45, "tint_color": "#94BFE8"},
	&"guild_library": {"background_color": "#1B1726", "ambient_color": "#F6E3C4", "ambient_energy": 0.58, "directional_color": "#FFEBC4", "directional_energy": 1.15, "fill_color": "#FFB969", "fill_energy": 0.52, "tint_color": "#FFE0A8"},
	&"arena_tactical": {"background_color": "#1C1A26", "ambient_color": "#F5E0C2", "ambient_energy": 0.55, "directional_color": "#FFECC9", "directional_energy": 1.15, "fill_color": "#FFC785", "fill_energy": 0.45, "tint_color": "#FFE2B3"},
	&"dawn": {"background_color": "#1A141E", "ambient_color": "#F4CFA8", "ambient_energy": 0.56, "directional_color": "#FFDAB9", "directional_energy": 1.05, "fill_color": "#FFB37A", "fill_energy": 0.55, "tint_color": "#FFE1B8", "dir_rot": Vector3(-32.0, -25.0, 0.0)},
	&"day": {"background_color": "#161822", "ambient_color": "#FCEFD8", "ambient_energy": 0.64, "directional_color": "#FFF3DC", "directional_energy": 1.18, "fill_color": "#FFC880", "fill_energy": 0.45, "tint_color": "#FFF2D6", "dir_rot": Vector3(-45.0, -30.0, 0.0)},
	&"dusk": {"background_color": "#1C131C", "ambient_color": "#E8B598", "ambient_energy": 0.54, "directional_color": "#FFBC80", "directional_energy": 1.08, "fill_color": "#FF964F", "fill_energy": 0.62, "tint_color": "#FFC491", "dir_rot": Vector3(-28.0, 30.0, 0.0)},
	&"night": {"background_color": "#0E0E18", "ambient_color": "#9EB2D8", "ambient_energy": 0.44, "directional_color": "#B8CCFF", "directional_energy": 0.72, "fill_color": "#FFAE58", "fill_energy": 0.85, "tint_color": "#B8D0FF", "dir_rot": Vector3(-50.0, 20.0, 0.0)},
}


static func get_preset_palette(preset_id: StringName, registry: ResourceRegistry = null) -> Dictionary:
	var canonical: StringName = PRESET_ALIASES.get(preset_id, preset_id) as StringName
	if registry != null:
		var bdef: Dictionary = registry.get_biome(String(canonical))
		if not bdef.is_empty():
			var pal: Dictionary = bdef.get("ambient_palette", {}) as Dictionary
			if not pal.is_empty():
				return pal.duplicate(true)
	if BUILTIN_PALETTES.has(canonical):
		return (BUILTIN_PALETTES[canonical] as Dictionary).duplicate(true)
	return (BUILTIN_PALETTES[&"arena_tactical"] as Dictionary).duplicate(true)


static func enforce_compat_environment(env: Environment) -> void:
	if env == null:
		return
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.85
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false
	env.fog_enabled = false


static func get_biome_sky_path(biome_id: String) -> String:
	var canonical: StringName = PRESET_ALIASES.get(StringName(biome_id), StringName(biome_id)) as StringName
	return str(BIOME_SKY_PATHS.get(canonical, ""))


static func _apply_sky_backdrop(env: Environment, sky_path: String, energy: float = 0.90) -> void:
	if env == null or sky_path.is_empty() or not ResourceLoader.exists(sky_path):
		return
	var tex: Texture2D = load(sky_path) as Texture2D
	if tex == null:
		return
	var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	sky_mat.panorama = tex
	sky_mat.energy_multiplier = energy
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY


static func apply_biome_palette(
	world_env: WorldEnvironment,
	dir_light: DirectionalLight3D,
	fill_light: OmniLight3D,
	biome_def: Dictionary,
	dust_motes: Node = null
) -> void:
	var bid_str: String = str(biome_def.get("id", "arena_tactical"))
	var pal: Dictionary = biome_def.get("ambient_palette", {}) as Dictionary
	if pal.is_empty():
		pal = get_preset_palette(StringName(bid_str))
	apply_palette_dict(world_env, dir_light, fill_light, pal, dust_motes)
	if world_env != null and world_env.environment != null:
		_apply_sky_backdrop(world_env.environment, get_biome_sky_path(bid_str), 0.90)


static func apply_palette_dict(
	world_env: WorldEnvironment,
	dir_light: DirectionalLight3D,
	fill_light: OmniLight3D,
	pal: Dictionary,
	dust_motes: Node = null
) -> void:
	if pal.is_empty():
		return
	if world_env != null and world_env.environment != null:
		enforce_compat_environment(world_env.environment)
		world_env.environment.background_color = Color.from_string(str(pal.get("background_color", "")), Color("#1C1A26"))
		world_env.environment.ambient_light_color = Color.from_string(str(pal.get("ambient_color", "")), Color("#F5E0C2"))
		world_env.environment.ambient_light_energy = float(pal.get("ambient_energy", 0.55))
	if dir_light != null:
		dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		dir_light.light_color = Color.from_string(str(pal.get("directional_color", "")), Color("#FFECC9"))
		dir_light.light_energy = float(pal.get("directional_energy", 1.15))
		if pal.has("dir_rot") and pal["dir_rot"] is Vector3:
			dir_light.rotation_degrees = pal["dir_rot"] as Vector3
	if fill_light != null:
		fill_light.shadow_enabled = false
		fill_light.light_color = Color.from_string(str(pal.get("fill_color", "")), Color("#FFC785"))
		if pal.has("fill_energy"):
			fill_light.light_energy = float(pal.get("fill_energy", 0.48))
	if dust_motes != null and dust_motes.has_method("set_tint"):
		dust_motes.call("set_tint", Color.from_string(str(pal.get("tint_color", "")), Color("#FFE2B3")))


static func apply_preset(scene_root: Node3D, preset_id: StringName, registry: ResourceRegistry = null) -> void:
	if scene_root == null:
		return
	var world_env: WorldEnvironment = scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var dir_light: DirectionalLight3D = scene_root.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	var fill_light: OmniLight3D = scene_root.get_node_or_null("HearthFillLight") as OmniLight3D
	var dust_motes: Node = scene_root.get_node_or_null("CozyDustMotes")
	var pal: Dictionary = get_preset_palette(preset_id, registry)
	apply_palette_dict(world_env, dir_light, fill_light, pal, dust_motes)
	if world_env != null and world_env.environment != null:
		_apply_sky_backdrop(world_env.environment, get_biome_sky_path(String(preset_id)), 0.88)


static func apply_hideout_time_of_day(scene_root: Node3D, time_of_day: StringName = &"dusk") -> void:
	apply_preset(scene_root, time_of_day)


static func ensure_dust_motes(parent: Node3D, bounds_center: Vector3 = Vector3(5.5, 1.4, 5.5)) -> CozyDustMotes:
	if parent == null:
		return null
	var existing: CozyDustMotes = parent.get_node_or_null("CozyDustMotes") as CozyDustMotes
	if existing != null:
		existing.position = bounds_center
		return existing
	var packed: PackedScene = load(DUST_MOTES_SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var motes: CozyDustMotes = packed.instantiate() as CozyDustMotes
	if motes == null:
		return null
	motes.name = "CozyDustMotes"
	motes.position = bounds_center
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(motes)
	return motes
