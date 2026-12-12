class_name PaperDollRig
extends Node3D
## PaperDollRig — 6-layer HD-2D Sprite3D Paper-Doll stack + multi-channel dye binder.
##
## Layer Z-ordering contract (see docs/04_SPRITE_SHADER_CONTRACT.md):
##   Cloak (-0.006) -> Body (0.000) -> Armor (+0.002) -> Hair (+0.004)
##   -> Hat (+0.006) -> Weapon (+0.008)
## All frames are 64x64 px at pixel_size = 0.03125 with bottom-center pivot
## (centered = true, offset = Vector2(0, 32)) so row y=63 touches Y = 0.0.

const PIXEL_OFFSET_BOTTOM_CENTER: Vector2 = Vector2(0.0, 32.0)
const DYE_SHADER_PATH: String = "res://assets/shaders/paper_doll_dye.gdshader"

const LAYER_SPECS: Array[Dictionary] = [
	{"name": "Cloak", "z": -0.006, "texture": "res://assets/sprites/placeholders/spr_cloak_traveler.png"},
	{"name": "Body", "z": 0.000, "texture": "res://assets/sprites/placeholders/spr_body_base.png"},
	{"name": "Armor", "z": 0.002, "texture": "res://assets/sprites/placeholders/spr_armor_guild.png"},
	{"name": "Hair", "z": 0.004, "texture": "res://assets/sprites/placeholders/spr_hair_archivist.png"},
	{"name": "Hat", "z": 0.006, "texture": "res://assets/sprites/placeholders/spr_hat_beret.png"},
	{"name": "Weapon", "z": 0.008, "texture": "res://assets/sprites/placeholders/spr_weapon_relic_staff.png"},
]

## Palette definitions synchronized 1:1 with data/cosmetics/sample_cosmetics.json.
const PALETTE_PRESETS: Dictionary = {
	&"DYE_GUILD_CLASSIC": {
		"primary": Color("#3B5B8C"),
		"secondary": Color("#D9B36C"),
		"accent": Color("#C84B31"),
		"metallic": 0.10,
		"roughness": 0.82,
		"glow": 0.00,
	},
	&"DYE_EMBER_GOLD": {
		"primary": Color("#9E2A2B"),
		"secondary": Color("#E09F3E"),
		"accent": Color("#FFF3B0"),
		"metallic": 0.65,
		"roughness": 0.32,
		"glow": 0.12,
	},
	&"DYE_CELESTIAL_MINT": {
		"primary": Color("#4ECDC4"),
		"secondary": Color("#E8F8F5"),
		"accent": Color("#FFE66D"),
		"metallic": 0.25,
		"roughness": 0.40,
		"glow": 0.45,
	},
	&"DYE_TWILIGHT_ARCHIVE": {
		"primary": Color("#4A306D"),
		"secondary": Color("#A188A6"),
		"accent": Color("#F4A261"),
		"metallic": 0.50,
		"roughness": 0.28,
		"glow": 0.65,
	},
}

@export var dye_shader: Shader

var _layer_sprites: Dictionary = {} # String -> Sprite3D
var _layer_materials: Array[ShaderMaterial] = []


func _ready() -> void:
	if dye_shader == null:
		dye_shader = load(DYE_SHADER_PATH) as Shader
	_build_or_bind_layers()
	EventBus.dye_palette_changed.connect(_on_dye_palette_changed)
	EventBus.actor_moved.connect(_on_actor_moved)
	apply_palette_by_id(GameState.get_active_dye_id())
	apply_facing(GameState.player_facing)


func apply_palette_by_id(palette_id: StringName) -> void:
	var preset: Dictionary = PALETTE_PRESETS.get(
		palette_id,
		PALETTE_PRESETS[&"DYE_GUILD_CLASSIC"]
	) as Dictionary
	var primary: Color = preset["primary"] as Color
	var secondary: Color = preset["secondary"] as Color
	var accent: Color = preset["accent"] as Color
	var metallic_val: float = float(preset["metallic"])
	var roughness_val: float = float(preset["roughness"])
	var glow_val: float = float(preset["glow"])

	for mat: ShaderMaterial in _layer_materials:
		mat.set_shader_parameter("enable_dye", true)
		mat.set_shader_parameter("dye_primary", primary)
		mat.set_shader_parameter("dye_secondary", secondary)
		mat.set_shader_parameter("dye_accent", accent)
		mat.set_shader_parameter("metallic_finish", metallic_val)
		mat.set_shader_parameter("roughness_finish", roughness_val)
		mat.set_shader_parameter("glow_strength", glow_val)


func apply_facing(facing: Vector2i) -> void:
	if facing.x < 0:
		_set_flip_h(true)
	elif facing.x > 0:
		_set_flip_h(false)


func _build_or_bind_layers() -> void:
	_layer_sprites.clear()
	_layer_materials.clear()
	for spec: Dictionary in LAYER_SPECS:
		var layer_name: String = str(spec["name"])
		var z_offset: float = float(spec["z"])
		var tex_path: String = str(spec["texture"])
		var sprite: Sprite3D = get_node_or_null(layer_name) as Sprite3D
		if sprite == null:
			sprite = Sprite3D.new()
			sprite.name = layer_name
			add_child(sprite)
		_configure_sprite_layer(sprite, z_offset, tex_path)
		_layer_sprites[layer_name] = sprite


func _configure_sprite_layer(sprite: Sprite3D, z_offset: float, fallback_tex_path: String) -> void:
	sprite.position = Vector3(0.0, 0.0, z_offset)
	sprite.pixel_size = GridCoords.PIXEL_SIZE
	sprite.centered = true
	sprite.offset = PIXEL_OFFSET_BOTTOM_CENTER
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.shaded = true
	if sprite.texture == null:
		sprite.texture = load(fallback_tex_path) as Texture2D

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = dye_shader
	if sprite.texture != null:
		mat.set_shader_parameter("albedo_texture", sprite.texture)
	sprite.material_override = mat
	_layer_materials.append(mat)


func _set_flip_h(flipped: bool) -> void:
	for key: String in _layer_sprites.keys():
		var sprite: Sprite3D = _layer_sprites[key] as Sprite3D
		sprite.flip_h = flipped


func _on_dye_palette_changed(_palette_index: int, palette_id: StringName) -> void:
	apply_palette_by_id(palette_id)


func _on_actor_moved(actor_id: StringName, _from_cell: Vector2i, _to_cell: Vector2i, facing: Vector2i) -> void:
	if actor_id == GameState.PLAYER_ACTOR_ID:
		apply_facing(facing)
