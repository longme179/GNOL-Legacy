class_name BossStateMachine2D
extends CharacterBody2D
## BossStateMachine2D — Multi-phase Terraria Boss with dash, radial bullet nova, enrage & Treasure Bag drops (v4.0).

const HIT_SHADER_PATH: String = "res://assets/shaders/hit_flash_2d.gdshader"

var boss_id: String = "boss_briar_stag"
var boss_name: String = "Briar Stag Sovereign"
var max_hp: int = 420
var hp: int = 420
var damage: int = 18
var move_speed: float = 72.0
var drop_table: Array = []
var phase: int = 1
var _spawn_drop_cb: Callable = Callable()
var _spawn_proj_cb: Callable = Callable()
var _sprite: Sprite2D = null
var _mat: ShaderMaterial = null
var _attack_timer: float = 1.6
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _contact_cd: float = 0.0
var _flash_t: float = 0.0


func setup(def: Dictionary, world_pos: Vector2, spawn_drop: Callable, spawn_proj: Callable) -> void:
	boss_id = str(def.get("id", "boss_briar_stag"))
	boss_name = str(def.get("name", "Boss"))
	max_hp = maxi(100, int(def.get("hp", 420)))
	hp = max_hp
	damage = maxi(10, int(def.get("damage", 18)))
	move_speed = float(def.get("speed", 72.0))
	drop_table = (def.get("drops", []) as Array).duplicate(true)
	_spawn_drop_cb = spawn_drop
	_spawn_proj_cb = spawn_proj
	position = world_pos


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	var cs: CollisionShape2D = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 15.0
	cs.shape = c
	add_child(cs)

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gd: Node = get_node_or_null("/root/GameData")
	var def: Dictionary = (gd.get("bosses_by_id") as Dictionary).get(boss_id, {}) as Dictionary if gd != null else {}
	var sp: String = str(def.get("sprite", "res://assets/sprites/icons/ico_ui_rift.png"))
	if ResourceLoader.exists(sp):
		var tex: Texture2D = load(sp) as Texture2D
		_sprite.texture = tex
		if tex != null and tex.get_width() >= 96:
			_sprite.scale = Vector2(0.42, 0.42)
		else:
			_sprite.scale = Vector2(1.0, 1.0)
	_mat = ShaderMaterial.new()
	_mat.shader = load(HIT_SHADER_PATH) as Shader
	_sprite.material = _mat
	add_child(_sprite)

	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play_boss_roar")
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"boss_spawned", boss_id, boss_name, hp, max_hp)
		eb.emit_signal(&"toast_requested", "%s has awoken!" % boss_name, Color(1.0, 0.42, 0.42))


func _physics_process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		if _mat != null: _mat.set_shader_parameter("hit_flash", 1.0 if _flash_t > 0.0 else 0.0)
	if _contact_cd > 0.0: _contact_cd -= delta

	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player: Node2D = players[0] as Node2D
	var diff: Vector2 = player.global_position - global_position
	var dist: float = diff.length()
	var dir: Vector2 = diff.normalized() if dist > 1.0 else Vector2.DOWN

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity = _dash_dir * (move_speed * (2.6 if phase == 2 else 2.1))
	else:
		velocity = dir * (move_speed * (1.25 if phase == 2 else 1.0))
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_perform_pattern(dir)

	move_and_slide()
	if dist < 21.0 and _contact_cd <= 0.0 and player.has_method("take_damage"):
		player.call("take_damage", damage, dir * 180.0)
		_contact_cd = 0.70


func _perform_pattern(dir: Vector2) -> void:
	if randf() < 0.45:
		# Enraged charge dash
		_dash_dir = dir
		_dash_timer = 0.45
		_attack_timer = 1.4 if phase == 2 else 2.1
	else:
		# Radial Terraria bullet nova
		var count: int = 10 if phase == 2 else 6
		if _spawn_proj_cb.is_valid():
			for i: int in range(count):
				var ang: float = dir.angle() + (TAU * float(i) / float(count))
				var v: Vector2 = Vector2(cos(ang), sin(ang))
				_spawn_proj_cb.call(global_position, v, 155.0 if phase == 2 else 125.0, damage, 110.0, false, Color(1.0, 0.38, 0.52))
		_attack_timer = 1.6 if phase == 2 else 2.3


func take_damage(amount: int, _kb: Vector2 = Vector2.ZERO) -> void:
	hp = maxi(0, hp - maxi(1, amount))
	_flash_t = 0.10
	var ebb: Node = get_node_or_null("/root/EventBus")
	if ebb != null: ebb.emit_signal("damage_number_requested", global_position, str(amount), Color(1.0, 0.88, 0.42)); ebb.emit_signal("vfx_burst_requested", global_position, Color(1.0, 0.62, 0.34), 8, 72.0)
	if phase == 1 and hp <= int(max_hp * 0.55):
		phase = 2
		var eb2: Node = get_node_or_null("/root/EventBus")
		if eb2 != null: eb2.emit_signal(&"toast_requested", "%s enters ENRAGED PHASE 2!" % boss_name, Color(1.0, 0.35, 0.25))
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"boss_hp_changed", boss_id, hp, max_hp)
	if hp <= 0:
		_die()


func _die() -> void:
	if _spawn_drop_cb.is_valid():
		for d_v: Variant in drop_table:
			var d: Dictionary = d_v as Dictionary
			_spawn_drop_cb.call(global_position, str(d.get("id", "bar_copper")), int(d.get("qty", 1)))
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"boss_defeated", boss_id, boss_name)
		eb.emit_signal(&"toast_requested", "%s defeated! Claim your Treasure Drops!" % boss_name, Color(1.0, 0.88, 0.38))
	queue_free()
