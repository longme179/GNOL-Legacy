class_name Projectile2D
extends Area2D
## Projectile2D — Real-time arrow, magic bolt, returning Sun-Brass Chakram boomerang & enemy projectile (v4.8.0).

var velocity: Vector2 = Vector2.ZERO
var damage: int = 12
var knockback: float = 100.0
var is_player_owned: bool = true
var is_boomerang: bool = false
var pierce_terrain: bool = false
var lifetime: float = 2.0
var tint_color: Color = Color(0.95, 0.85, 0.45)
var _pierce_left: int = 1
var _elapsed: float = 0.0
var _speed: float = 240.0
var _owner_node: Node2D = null
var _trail: Line2D = null


func setup(origin: Vector2, dir: Vector2, speed: float, p_damage: int, p_kb: float, player_owned: bool, col: Color = Color(0.95, 0.85, 0.45), pierce: int = 1, p_pierce_terrain: bool = false) -> void:
	position = origin
	_speed = speed
	velocity = dir.normalized() * speed
	damage = p_damage
	knockback = p_kb
	is_player_owned = player_owned
	tint_color = col
	_pierce_left = maxi(1, pierce)
	pierce_terrain = p_pierce_terrain
	rotation = velocity.angle()


func setup_boomerang(origin: Vector2, dir: Vector2, speed: float, p_damage: int, p_kb: float, owner_node: Node2D) -> void:
	setup(origin, dir, speed, p_damage, p_kb, true, Color(0.98, 0.82, 0.34), 4)
	is_boomerang = true
	_owner_node = owner_node
	lifetime = 2.4


func _ready() -> void:
	add_to_group("projectiles")
	collision_layer = 0
	collision_mask = 7 # World(1) + Player(2) + Enemies/Bosses(4), ignores NPCs(8)
	var cs: CollisionShape2D = CollisionShape2D.new()
	var circ: CircleShape2D = CircleShape2D.new()
	circ.radius = 6.5 if is_boomerang else 5.0
	cs.shape = circ
	add_child(cs)
	var poly: Polygon2D = Polygon2D.new()
	if is_boomerang:
		poly.polygon = PackedVector2Array([Vector2(7, 0), Vector2(3, -6), Vector2(-5, -5), Vector2(-7, 0), Vector2(-5, 5), Vector2(3, 6)])
	else:
		poly.polygon = PackedVector2Array([Vector2(6, 0), Vector2(-4, -3), Vector2(-4, 3)])
	poly.color = tint_color
	add_child(poly)
	var core: Polygon2D = Polygon2D.new()
	core.polygon = PackedVector2Array([Vector2(3, 0), Vector2(0, -1.5), Vector2(-2, 0), Vector2(0, 1.5)])
	core.color = tint_color.lerp(Color.WHITE, 0.7)
	add_child(core)
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.width = 3.0
	_trail.z_index = -1
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(tint_color.r, tint_color.g, tint_color.b, 0.0), Color(tint_color.r, tint_color.g, tint_color.b, 0.6)])
	_trail.gradient = grad
	add_child(_trail)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if is_boomerang:
		rotation += delta * 18.0
		if _elapsed >= 0.38 and _owner_node != null and is_instance_valid(_owner_node):
			var to_owner: Vector2 = _owner_node.global_position - global_position
			if to_owner.length() <= 14.0:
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
			_impact(Color(1.0, 0.95, 0.8))
			_pierce_left -= 1
			if _pierce_left <= 0:
				queue_free()
		elif body is TileMapLayer:
			if is_boomerang:
				_elapsed = maxf(_elapsed, 0.38)
				velocity = -velocity * 0.75
			else:
				_impact(Color(0.75, 0.70, 0.62))
				queue_free()
	else:
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.call("take_damage", damage, velocity.normalized() * knockback)
			_impact(tint_color)
			queue_free()
		elif body is TileMapLayer and not pierce_terrain:
			_impact(tint_color)
			queue_free()


func _impact(col: Color) -> void:
	var vfx: Node = get_tree().get_first_node_in_group("vfx") if is_inside_tree() else null
	if vfx != null: vfx.call("spawn_hit_spark", global_position, -velocity.normalized(), col, false)
