class_name Projectile2D
extends Area2D
## Projectile2D — Animated Pixelbolt pixel-art projectiles: arrow, magic bolt, chakram, summon orb, enemy spit & boss orb (v4.11.0).

const PROJ_PATHS: Dictionary = {
	"arrow": "res://assets/v4_fx/proj_arrow.png",
	"magic": "res://assets/v4_fx/proj_magic_bolt.png",
	"chakram": "res://assets/v4_fx/proj_chakram.png",
	"summon": "res://assets/v4_fx/proj_summon_orb.png",
	"enemy": "res://assets/v4_fx/proj_enemy_spit.png",
	"enemy_jelly": "res://assets/v4_fx/proj_enemy_jelly.png",
	"enemy_wisp": "res://assets/v4_fx/proj_enemy_wisp.png",
	"enemy_imp": "res://assets/v4_fx/proj_enemy_imp.png",
	"boss": "res://assets/v4_fx/proj_boss_orb.png",
	"boss_briar": "res://assets/v4_fx/proj_boss_briar.png",
	"boss_tide": "res://assets/v4_fx/proj_boss_tide.png",
	"boss_frost": "res://assets/v4_fx/proj_boss_frost.png",
	"boss_ember": "res://assets/v4_fx/proj_boss_ember.png",
	"boss_astral": "res://assets/v4_fx/proj_boss_astral.png",
}

var velocity: Vector2 = Vector2.ZERO
var damage: int = 12
var knockback: float = 100.0
var is_player_owned: bool = true
var is_boomerang: bool = false
var pierce_terrain: bool = false
var proj_kind: String = "arrow"
var lifetime: float = 2.0
var tint_color: Color = Color(0.95, 0.85, 0.45)
var _pierce_left: int = 1
var _elapsed: float = 0.0
var _speed: float = 240.0
var _owner_node: Node2D = null
var _trail: Line2D = null
var _spr: Sprite2D = null


func setup(origin: Vector2, dir: Vector2, speed: float, p_damage: int, p_kb: float, player_owned: bool, col: Color = Color(0.95, 0.85, 0.45), pierce: int = 1, p_pierce_terrain: bool = false, p_kind: String = "") -> void:
	position = origin
	_speed = speed
	velocity = dir.normalized() * speed
	damage = p_damage
	knockback = p_kb
	is_player_owned = player_owned
	tint_color = col
	_pierce_left = maxi(1, pierce)
	pierce_terrain = p_pierce_terrain
	if not p_kind.is_empty():
		proj_kind = p_kind
	elif p_pierce_terrain:
		proj_kind = "boss"
	elif not player_owned:
		proj_kind = "enemy"
	elif pierce >= 2 or col.b > 0.72:
		proj_kind = "magic"
	else:
		proj_kind = "arrow"
	rotation = velocity.angle()


func setup_boomerang(origin: Vector2, dir: Vector2, speed: float, p_damage: int, p_kb: float, owner_node: Node2D) -> void:
	setup(origin, dir, speed, p_damage, p_kb, true, Color(0.98, 0.82, 0.34), 4, false, "chakram")
	is_boomerang = true
	_owner_node = owner_node
	lifetime = 2.4


func _ready() -> void:
	add_to_group("projectiles")
	collision_layer = 0
	collision_mask = 7
	var is_boss_proj: bool = proj_kind == "boss" or proj_kind.begins_with("boss_")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var circ: CircleShape2D = CircleShape2D.new()
	circ.radius = 6.5 if is_boomerang else (6.0 if is_boss_proj else 5.0)
	cs.shape = circ
	add_child(cs)
	var sp_path: String = str(PROJ_PATHS.get(proj_kind, PROJ_PATHS["arrow"]))
	if ResourceLoader.exists(sp_path):
		_spr = Sprite2D.new()
		_spr.texture = load(sp_path) as Texture2D
		_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_spr.hframes = 4
		_spr.vframes = 1
		_spr.scale = Vector2(0.85, 0.85) if is_boss_proj else Vector2(0.78, 0.78)
		if proj_kind == "boss" or proj_kind == "enemy":
			_spr.modulate = tint_color.lerp(Color.WHITE, 0.45)
		add_child(_spr)
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.width = 4.2 if is_boss_proj else 3.0
	_trail.z_index = -1
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(tint_color.r, tint_color.g, tint_color.b, 0.0), Color(tint_color.r, tint_color.g, tint_color.b, 0.55)])
	_trail.gradient = grad
	add_child(_trail)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _spr != null:
		_spr.frame = int(_elapsed * 14.0) % 4
	if is_boomerang:
		rotation += delta * 18.0
		if _elapsed >= 0.38 and _owner_node != null and is_instance_valid(_owner_node):
			var to_owner: Vector2 = _owner_node.global_position - global_position
			if to_owner.length() <= 14.0:
				var adc: Node = get_node_or_null("/root/AudioDirector")
				if adc != null: adc.call("play", "boomerang_catch")
				queue_free()
				return
			velocity = velocity.lerp(to_owner.normalized() * (_speed * 1.15), minf(1.0, delta * 9.0))
	position += velocity * delta
	if _trail != null:
		_trail.add_point(global_position)
		if _trail.get_point_count() > 7: _trail.remove_point(0)
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == null:
		return
	if is_player_owned:
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			body.call("take_damage", damage, velocity.normalized() * knockback)
			_impact(Color(1.0, 0.95, 0.8), false)
			_pierce_left -= 1
			if _pierce_left <= 0:
				queue_free()
		elif body is TileMapLayer:
			if is_boomerang:
				_elapsed = maxf(_elapsed, 0.38)
				velocity = -velocity * 0.75
			else:
				_impact(Color(0.75, 0.70, 0.62), true)
				queue_free()
	else:
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.call("take_damage", damage, velocity.normalized() * knockback)
			_impact(tint_color, false)
			queue_free()
		elif body is TileMapLayer and not pierce_terrain:
			_impact(tint_color, true)
			queue_free()


func _impact(col: Color, hit_wall: bool) -> void:
	if hit_wall:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("play", "proj_hit_wall")
	var vfx: Node = get_tree().get_first_node_in_group("vfx") if is_inside_tree() else null
	if vfx != null: vfx.call("spawn_hit_spark", global_position, -velocity.normalized(), col, proj_kind == "boss")
