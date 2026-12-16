class_name PaperDoll2D
extends Node2D
## PaperDoll2D — Painterly Archivist-Explorer Hero Sprite2D with dye tinting, hit flash & 4-dir animation (v4.6).

const HERO_SHEET_PATH: String = "res://assets/v4_sprites/v4_player_hero.png"
const HIT_SHADER_PATH: String = "res://assets/shaders/hit_flash_2d.gdshader"

var active_dye_id: String = "dye_guild_classic"
var equipped_cosmetics: Dictionary = {
	"cloak_wings": "cosmetic_cloak_first_keeper",
	"body": "cosmetic_body_base",
	"armor": "cosmetic_armor_guild",
	"hair": "cosmetic_hair_archivist",
	"hat": "cosmetic_hat_starlit_hood",
	"weapon": "cosmetic_weapon_astral_staff",
	"aura_vfx": "cosmetic_aura_fireflies",
}

var _hero_sprite: Sprite2D = null
var _mat: ShaderMaterial = null
var _facing_row: int = 0
var _anim_col: int = 0
var _walk_timer: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	_build_hero_sprite()
	apply_dye_by_id(active_dye_id)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _mat != null:
			_mat.set_shader_parameter("hit_flash", 1.0 if _flash_timer > 0.0 else 0.0)


func update_motion(vel: Vector2, is_attacking: bool, delta: float) -> void:
	if vel.length_squared() > 4.0:
		if absf(vel.x) > absf(vel.y):
			_facing_row = 1 if vel.x < 0.0 else 2
		else:
			_facing_row = 3 if vel.y < 0.0 else 0
		_walk_timer += delta * 8.5
		_anim_col = 1 if (int(_walk_timer) % 2 == 0) else 3
	else:
		_anim_col = 0
	if is_attacking:
		_anim_col = 2
		scale = scale.lerp(Vector2(1.12, 0.90), minf(1.0, delta * 22.0))
	elif vel.length_squared() > 16.0:
		var bob: float = sin(_walk_timer * 2.4)
		scale = scale.lerp(Vector2(1.0 + bob * 0.05, 1.0 - bob * 0.05), minf(1.0, delta * 16.0))
		position.y = -absf(bob) * 1.6
	else:
		scale = scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
		position.y = lerpf(position.y, 0.0, minf(1.0, delta * 12.0))
	if _hero_sprite != null and _hero_sprite.hframes == 4 and _hero_sprite.vframes == 4:
		_hero_sprite.frame_coords = Vector2i(_anim_col, _facing_row)


func trigger_hit_flash() -> void:
	_flash_timer = 0.14


func get_sprite() -> Sprite2D:
	return _hero_sprite


func set_charge(ratio: float) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	var pulse: float = (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.04)) if r >= 1.0 else 0.0
	modulate = Color.WHITE.lerp(Color(1.55, 1.3, 0.7), r * r * 0.6 + pulse * 0.4)


func cycle_dye_palette() -> String:
	var gd: Node = get_node_or_null("/root/GameData")
	if gd == null: return active_dye_id
	var order: Array = gd.get("dye_order") as Array
	if order.is_empty(): return active_dye_id
	var idx: int = order.find(active_dye_id)
	active_dye_id = str(order[(idx + 1) % order.size()])
	apply_dye_by_id(active_dye_id)
	return active_dye_id


func apply_dye_by_id(dye_id: String) -> void:
	active_dye_id = dye_id
	if _hero_sprite == null: return
	if dye_id == "dye_guild_classic":
		_hero_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return
	var gd: Node = get_node_or_null("/root/GameData") if is_inside_tree() else null
	var dp: Dictionary = gd.call("get_dye", dye_id) as Dictionary if gd != null else {}
	var c1: Color = Color.html(str(dp.get("primary_hex", "#8EA8A8")))
	_hero_sprite.modulate = Color.WHITE.lerp(c1, 0.24)


func equip_cosmetic(slot: String, cosmetic_id: String) -> void:
	equipped_cosmetics[slot] = cosmetic_id


func _build_hero_sprite() -> void:
	_hero_sprite = Sprite2D.new()
	_hero_sprite.name = "HeroSprite"
	_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero_sprite.scale = Vector2(0.38, 0.38)
	_hero_sprite.offset = Vector2(0.0, -16.0)
	if ResourceLoader.exists(HERO_SHEET_PATH):
		_hero_sprite.texture = load(HERO_SHEET_PATH) as Texture2D
		_hero_sprite.hframes = 4
		_hero_sprite.vframes = 4
	if ResourceLoader.exists(HIT_SHADER_PATH):
		_mat = ShaderMaterial.new()
		_mat.shader = load(HIT_SHADER_PATH) as Shader
		_hero_sprite.material = _mat
	add_child(_hero_sprite)
