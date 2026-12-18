class_name SummonMinion2D
extends Node2D
## SummonMinion2D — Terraria-style autonomous Lantern Wisp minion that orbits player and fires arcane bolts (v4.0).

const PET_TEX: String = "res://assets/v4_sprites/v4_summon_minion.png"
const DETECT_RANGE: float = 160.0

var owner_player: Node2D = null
var damage: int = 16
var _fire_cd: float = 0.0
var _orbit_t: float = 0.0
var _spawn_proj_cb: Callable = Callable()


func setup(player: Node2D, p_damage: int, spawn_proj: Callable) -> void:
	owner_player = player
	damage = p_damage
	_spawn_proj_cb = spawn_proj
	if player != null:
		global_position = player.global_position + Vector2(18, -14)


func _ready() -> void:
	add_to_group("summons")
	var spr: Sprite2D = Sprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(PET_TEX):
		spr.texture = load(PET_TEX) as Texture2D
	spr.scale = Vector2(0.56, 0.56)
	add_child(spr)


func _process(delta: float) -> void:
	if owner_player == null or not is_instance_valid(owner_player):
		queue_free()
		return
	_orbit_t += delta * 2.8
	var desired: Vector2 = owner_player.global_position + Vector2(cos(_orbit_t) * 24.0, sin(_orbit_t) * 18.0 - 12.0)
	global_position = global_position.lerp(desired, minf(1.0, delta * 6.0))
	if _fire_cd > 0.0:
		_fire_cd -= delta
		return
	var target: Node2D = _find_nearest_enemy()
	if target != null and _spawn_proj_cb.is_valid():
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("play", "summon_bolt")
		var dir: Vector2 = (target.global_position - global_position).normalized()
		_spawn_proj_cb.call(global_position, dir, 220.0, damage, 80.0, true, Color(0.58, 0.92, 1.0))
		_fire_cd = 0.85


func _find_nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d: float = DETECT_RANGE
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e: Node2D = n as Node2D
		if e == null: continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d; best = e
	return best
