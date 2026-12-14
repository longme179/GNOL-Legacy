class_name EnemyActor
extends Node3D
## EnemyActor — HD-2D Sprite3D visual controller for enemy & boss combatants (P1-T4 + HD-2D Expansion).

const DYE_SHADER_PATH: String = "res://assets/shaders/paper_doll_dye.gdshader"
const DEFAULT_SPRITE_PATH: String = "res://assets/sprites/placeholders/spr_body_base.png"

const ENEMY_SPRITE_PATHS: Dictionary = {
	&"enemy_ruin_beetle": "res://assets/sprites/enemies/spr_enemy_ruin_beetle.png",
	&"enemy_briar_charger": "res://assets/sprites/enemies/spr_enemy_ruin_beetle.png",
	&"enemy_cinder_ram": "res://assets/sprites/enemies/spr_enemy_ruin_beetle.png",
	&"enemy_conduit_wisp": "res://assets/sprites/enemies/spr_enemy_conduit_wisp.png",
	&"enemy_gale_hawker": "res://assets/sprites/enemies/spr_enemy_conduit_wisp.png",
	&"enemy_sluice_drifter": "res://assets/sprites/enemies/spr_enemy_conduit_wisp.png",
	&"enemy_archive_golem": "res://assets/sprites/enemies/spr_enemy_archive_golem.png",
	&"enemy_frostglass_warden": "res://assets/sprites/enemies/spr_enemy_archive_golem.png",
	&"enemy_mortar_sentinel": "res://assets/sprites/enemies/spr_enemy_mortar_sentinel.png",
	&"enemy_slag_artillerist": "res://assets/sprites/enemies/spr_enemy_mortar_sentinel.png",
	&"enemy_tether_hooker": "res://assets/sprites/enemies/spr_enemy_tether_hooker.png",
	&"enemy_rune_cantor": "res://assets/sprites/enemies/spr_enemy_rune_cantor.png",
	&"boss_briar_stag": "res://assets/sprites/bosses/spr_boss_briar_stag.png",
	&"boss_tide_automaton": "res://assets/sprites/bosses/spr_boss_tide_automaton.png",
	&"boss_cinder_colossus": "res://assets/sprites/bosses/spr_boss_cinder_colossus.png",
	&"boss_clockwork_warden": "res://assets/sprites/bosses/spr_boss_clockwork_warden.png",
	&"boss_hollow_archivist": "res://assets/sprites/bosses/boss_hollow_archivist.png",
}

const ENEMY_PALETTES: Dictionary = {
	&"enemy_ruin_beetle": {"primary": Color("#9E2A2B"), "secondary": Color("#FF9F1C"), "accent": Color("#FFD166"), "metallic": 0.45, "roughness": 0.40, "glow": 0.08},
	&"enemy_conduit_wisp": {"primary": Color("#2EC4B6"), "secondary": Color("#72EFDD"), "accent": Color("#FFF3B0"), "metallic": 0.15, "roughness": 0.25, "glow": 0.85},
	&"enemy_archive_golem": {"primary": Color("#4A5568"), "secondary": Color("#A0AEC0"), "accent": Color("#4EA8DE"), "metallic": 0.60, "roughness": 0.65, "glow": 0.20},
	&"enemy_mortar_sentinel": {"primary": Color("#7F1D1D"), "secondary": Color("#D97706"), "accent": Color("#FDE047"), "metallic": 0.70, "roughness": 0.35, "glow": 0.35},
	&"enemy_tether_hooker": {"primary": Color("#5B21B6"), "secondary": Color("#A78BFA"), "accent": Color("#EC4899"), "metallic": 0.30, "roughness": 0.55, "glow": 0.25},
	&"enemy_rune_cantor": {"primary": Color("#065F46"), "secondary": Color("#80ED99"), "accent": Color("#A7F3D0"), "metallic": 0.20, "roughness": 0.45, "glow": 0.60},
	&"enemy_briar_charger": {"primary": Color("#3A5A40"), "secondary": Color("#A3B18A"), "accent": Color("#DDA15E"), "metallic": 0.15, "roughness": 0.65, "glow": 0.10},
	&"enemy_gale_hawker": {"primary": Color("#48CAE4"), "secondary": Color("#ADE8F4"), "accent": Color("#E9C46A"), "metallic": 0.20, "roughness": 0.35, "glow": 0.30},
	&"enemy_sluice_drifter": {"primary": Color("#0077B6"), "secondary": Color("#90E0EF"), "accent": Color("#CAF0F8"), "metallic": 0.25, "roughness": 0.20, "glow": 0.75},
	&"enemy_slag_artillerist": {"primary": Color("#6A040F"), "secondary": Color("#E85D04"), "accent": Color("#FAA307"), "metallic": 0.75, "roughness": 0.40, "glow": 0.45},
	&"enemy_cinder_ram": {"primary": Color("#9D0208"), "secondary": Color("#F48C06"), "accent": Color("#FFBA08"), "metallic": 0.65, "roughness": 0.35, "glow": 0.55},
	&"enemy_frostglass_warden": {"primary": Color("#2B4C7E"), "secondary": Color("#8ECAE6"), "accent": Color("#E0FBFC"), "metallic": 0.80, "roughness": 0.25, "glow": 0.50},
	&"boss_briar_stag": {"primary": Color("#3D5E3A"), "secondary": Color("#7B4B2A"), "accent": Color("#F5B841"), "metallic": 0.20, "roughness": 0.55, "glow": 0.25},
	&"boss_tide_automaton": {"primary": Color("#2A7F78"), "secondary": Color("#C8923B"), "accent": Color("#72EFDD"), "metallic": 0.70, "roughness": 0.35, "glow": 0.45},
	&"boss_cinder_colossus": {"primary": Color("#4A3B36"), "secondary": Color("#C8923B"), "accent": Color("#FF7B00"), "metallic": 0.75, "roughness": 0.40, "glow": 0.55},
	&"boss_clockwork_warden": {"primary": Color("#3D5E3A"), "secondary": Color("#C8923B"), "accent": Color("#F5B841"), "metallic": 0.65, "roughness": 0.30, "glow": 0.45},
	&"boss_hollow_archivist": {"primary": Color("#2E1F47"), "secondary": Color("#8B5CF6"), "accent": Color("#FDE047"), "metallic": 0.55, "roughness": 0.30, "glow": 0.75},
}

@export var enemy_id: StringName = &"enemy_ruin_beetle"
@export var dye_shader: Shader

var _sprite: Sprite3D = null
var _order_label: Label3D = null
var _shader_mat: ShaderMaterial = null
var _using_full_color_art: bool = false


func _ready() -> void:
	_sprite = get_node_or_null("BodySprite") as Sprite3D
	_order_label = get_node_or_null("OrderLabel") as Label3D
	if dye_shader == null:
		dye_shader = load(DYE_SHADER_PATH) as Shader
	_configure_sprite()
	apply_enemy_palette(enemy_id)


func bind_state(state: CombatActorState, p_enemy_id: StringName = &"", order_index: int = 0) -> void:
	if p_enemy_id != &"":
		enemy_id = p_enemy_id
	elif state != null and state.actor_id != &"":
		enemy_id = state.actor_id
	_apply_enemy_texture(enemy_id)
	apply_enemy_palette(enemy_id)
	if state == null:
		return
	visible = state.alive
	position = GridCoords.cell_to_world(state.cell, 0.0)
	if _sprite != null:
		if state.facing.x < 0:
			_sprite.flip_h = true
		elif state.facing.x > 0:
			_sprite.flip_h = false
	if _order_label != null and order_index > 0:
		var is_boss: bool = String(enemy_id).begins_with("boss_")
		_order_label.text = "[BOSS %d] %d/%d" % [order_index, state.hp, state.max_hp] if is_boss else "[%d] %d/%d" % [order_index, state.hp, state.max_hp]
		_order_label.modulate = Color(1.0, 0.86, 0.36) if is_boss else Color(0.96, 0.96, 0.98)
		_order_label.position.y = 2.45 if is_boss else 1.55


func apply_enemy_palette(p_enemy_id: StringName) -> void:
	if _shader_mat == null:
		return
	var pal: Dictionary = ENEMY_PALETTES.get(
		p_enemy_id,
		ENEMY_PALETTES[&"enemy_ruin_beetle"]
	) as Dictionary
	# Disable 3-channel RGB dye remapping when using full-color HD-2D pixel art
	_shader_mat.set_shader_parameter("enable_dye", not _using_full_color_art)
	_shader_mat.set_shader_parameter("dye_primary", pal["primary"] as Color)
	_shader_mat.set_shader_parameter("dye_secondary", pal["secondary"] as Color)
	_shader_mat.set_shader_parameter("dye_accent", pal["accent"] as Color)
	_shader_mat.set_shader_parameter("metallic_finish", float(pal["metallic"]))
	_shader_mat.set_shader_parameter("roughness_finish", float(pal["roughness"]))
	_shader_mat.set_shader_parameter("glow_strength", float(pal["glow"]))


func _apply_enemy_texture(p_enemy_id: StringName) -> void:
	if _sprite == null:
		return
	var target_path: String = str(ENEMY_SPRITE_PATHS.get(p_enemy_id, ""))
	var tex: Texture2D = null
	if not target_path.is_empty() and ResourceLoader.exists(target_path):
		tex = load(target_path) as Texture2D
		_using_full_color_art = tex != null
	else:
		_using_full_color_art = false
	if tex == null:
		tex = load(DEFAULT_SPRITE_PATH) as Texture2D
	_sprite.texture = tex
	if tex != null:
		_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("albedo_texture", tex)


func _configure_sprite() -> void:
	if _sprite == null:
		return
	_sprite.pixel_size = GridCoords.PIXEL_SIZE
	_sprite.centered = true
	_sprite.offset = Vector2(0.0, 32.0)
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.shaded = true
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = dye_shader
	_sprite.material_override = _shader_mat
	_apply_enemy_texture(enemy_id)
