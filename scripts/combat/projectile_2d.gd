class_name Projectile2D
extends Area2D
## Projectile2D — Real-time Terraria-style arrow, magic bolt & enemy/boss projectile (v4.0).

var velocity: Vector2 = Vector2.ZERO
var damage: int = 12
var knockback: float = 100.0
var is_player_owned: bool = true
var lifetime: float = 2.0
var tint_color: Color = Color(0.95, 0.85, 0.45)
var _pierce_left: int = 1


func setup(origin: Vector2, dir: Vector2, speed: float, p_damage: int, p_kb: float, player_owned: bool, col: Color = Color(0.95, 0.85, 0.45), pierce: int = 1) -> void:
	position = origin
	velocity = dir.normalized() * speed
	damage = p_damage
	knockback = p_kb
	is_player_owned = player_owned
	tint_color = col
	_pierce_left = maxi(1, pierce)
	rotation = velocity.angle()


func _ready() -> void:
	add_to_group("projectiles")
	collision_layer = 0
	collision_mask = 1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var circ: CircleShape2D = CircleShape2D.new()
	circ.radius = 5.0
	cs.shape = circ
	add_child(cs)
	var poly: Polygon2D = Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(6, 0), Vector2(-4, -3), Vector2(-4, 3)])
	poly.color = tint_color
	add_child(poly)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == null:
		return
	if is_player_owned:
		if body.is_in_group("enemies") and body.has_method("take_damage"):
			body.call("take_damage", damage, velocity.normalized() * knockback)
			_pierce_left -= 1
			if _pierce_left <= 0:
				queue_free()
		elif body is TileMapLayer:
			queue_free()
	else:
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.call("take_damage", damage, velocity.normalized() * knockback)
			queue_free()
		elif body is TileMapLayer:
			queue_free()
