class_name EnemyAI2D
extends CharacterBody2D
## EnemyAI2D — Terraria-style 2D enemy with charge windup telegraph, Ledge-Clamp Stagger & Crit feedback (v4.8.1).

const HIT_SHADER_PATH: String = "res://assets/shaders/hit_flash_2d.gdshader"

var enemy_id: String = "enemy_moss_slime"
var max_hp: int = 32
var hp: int = 32
var damage: int = 8
var move_speed: float = 46.0
var behavior: String = "hop_chase"
var drop_table: Array = []
var chunk_mgr: ChunkManager2D = null
var _spawn_drop_cb: Callable = Callable()
var _spawn_proj_cb: Callable = Callable()
var _sprite: Sprite2D = null
var _mat: ShaderMaterial = null
var _knockback: Vector2 = Vector2.ZERO
var _flash_t: float = 0.0
var _stagger_timer: float = 0.0
var _charge_windup: float = 0.0
var _ai_cd: float = 1.2
var _contact_cd: float = 0.0
var _punch: float = 0.0
var _flinch: float = 0.0
var _shot_windup: float = 0.0
var _weight: float = 1.0
var _base_scale: float = 0.55
var _tint: Color = Color.WHITE


func setup(def: Dictionary, world_pos: Vector2, spawn_drop: Callable, spawn_proj: Callable, scale_mult: float = 1.0) -> void:
	enemy_id = str(def.get("id", "enemy_moss_slime"))
	max_hp = maxi(10, int(float(def.get("hp", 32)) * scale_mult))
	hp = max_hp
	damage = maxi(4, int(float(def.get("damage", 8)) * scale_mult))
	move_speed = float(def.get("speed", 46.0)) * 0.80
	_weight = maxf(0.4, float(def.get("weight", 1.0)))
	_base_scale = float(def.get("scale", 0.55))
	_tint = Color.html(str(def.get("tint", "#ffffff")))
	behavior = str(def.get("behavior", "hop_chase"))
	drop_table = (def.get("drops", []) as Array).duplicate(true)
	_spawn_drop_cb = spawn_drop
	_spawn_proj_cb = spawn_proj
	position = world_pos


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4; collision_mask = 1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new(); c.radius = 6.5; cs.shape = c; add_child(cs)
	_sprite = Sprite2D.new(); _sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gd: Node = get_node_or_null("/root/GameData")
	var def: Dictionary = (gd.get("enemies_by_id") as Dictionary).get(enemy_id, {}) as Dictionary if gd != null else {}
	var sp: String = str(def.get("sprite", "res://assets/sprites/icons/ico_ui_bestiary.png"))
	var is_sheet: bool = false
	if ResourceLoader.exists(sp):
		var tex: Texture2D = load(sp) as Texture2D
		_sprite.texture = tex
		if tex != null and tex.get_width() >= 128:
			_sprite.hframes = 4; _sprite.vframes = 4; is_sheet = true
		_sprite.scale = Vector2(_base_scale, _base_scale)
	add_child(ActorShadow.make(14.0 if not is_sheet else 14.0 * _base_scale / 0.55, 9.0 if not is_sheet else 12.0 * _base_scale / 0.55))
	_mat = ShaderMaterial.new(); _mat.shader = load(HIT_SHADER_PATH) as Shader
	_sprite.material = _mat; add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		if _mat != null: _mat.set_shader_parameter("hit_flash", 1.0 if _flash_t > 0.0 else 0.0)
	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
		velocity = _knockback
		_knockback = _knockback.move_toward(Vector2.ZERO, 480.0 * delta)
		move_and_slide()
		if _sprite != null: _sprite.modulate = _tint * Color(1.0, 0.78, 0.48, 1.0)
		return
	elif _sprite != null:
		var warn: bool = _charge_windup > 0.0 or _shot_windup > 0.0
		_sprite.modulate = _tint * (Color(1.6, 1.1, 0.6, 1.0) if (warn and int(Time.get_ticks_msec() / 60) % 2 == 0) else Color.WHITE)
		_sprite.offset.x = randf_range(-1.0, 1.0) if (warn or _flash_t > 0.0) else 0.0
	if _punch > 0.0: _punch = maxf(0.0, _punch - delta * 7.0)
	if _flinch > 0.0:
		_flinch -= delta
		velocity = _knockback
		_knockback = _knockback.move_toward(Vector2.ZERO, 520.0 * delta)
		move_and_slide()
		_apply_squash(0.0)
		return
	if _contact_cd > 0.0: _contact_cd -= delta
	if _ai_cd > 0.0: _ai_cd -= delta

	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty(): return
	var player: Node2D = players[0] as Node2D
	var diff: Vector2 = player.global_position - global_position
	var dist: float = diff.length()
	if dist > 420.0:
		queue_free(); return

	var dir: Vector2 = diff.normalized() if dist > 1.0 else Vector2.ZERO
	if behavior == "ranged_kite":
		var desired: Vector2 = dir if dist > 95.0 else (-dir if dist < 60.0 else Vector2.ZERO)
		velocity = desired * move_speed + _knockback
		if _shot_windup > 0.0:
			_shot_windup -= delta
			velocity = _knockback
			if _shot_windup <= 0.0 and _spawn_proj_cb.is_valid():
				var ekind: String = "enemy_jelly" if "jelly" in enemy_id else ("enemy_wisp" if "wisp" in enemy_id else ("enemy_imp" if "imp" in enemy_id else "enemy"))
				_spawn_proj_cb.call(global_position, dir, 145.0, damage, 90.0, false, _tint.lerp(Color(0.55, 0.85, 1.0), 0.5), 1, false, ekind)
		elif _ai_cd <= 0.0 and dist < 170.0:
			_shot_windup = 0.32; _ai_cd = 1.9
			var adw: Node = get_node_or_null("/root/AudioDirector")
			if adw != null: adw.call("play", "enemy_telegraph", 1.15)
	elif behavior == "charge":
		if _charge_windup > 0.0:
			_charge_windup = maxf(0.0, _charge_windup - delta)
			velocity = _knockback
		else:
			if _ai_cd <= 0.0 and dist < 120.0:
				_charge_windup = 0.40; _ai_cd = 2.0
				var ebw: Node = get_node_or_null("/root/EventBus"); var adc: Node = get_node_or_null("/root/AudioDirector")
				if adc != null: adc.call("play", "enemy_telegraph", 0.85)
				if ebw != null: ebw.emit_signal(&"damage_number_requested", global_position + Vector2(0.0, -10.0), "!", Color(1.0, 0.55, 0.30))
			var spd: float = move_speed * (1.60 if _ai_cd > 1.55 else 1.0)
			velocity = dir * spd + _knockback
	else:
		velocity = dir * move_speed + _knockback
		if _ai_cd <= 0.0: _ai_cd = 1.6

	if _knockback.length() > 75.0 and chunk_mgr != null:
		var probe_cell: Vector2i = chunk_mgr.world_to_cell(global_position + _knockback.normalized() * 14.0)
		if int(chunk_mgr.get_cell_data(probe_cell).get("ground", 0)) in [5, 6, 13]:
			_knockback = Vector2.ZERO; _stagger_timer = 1.0
			var eb_st: Node = get_node_or_null("/root/EventBus")
			if eb_st != null:
				eb_st.emit_signal(&"damage_number_requested", global_position, "STAGGER!", Color(1.0, 0.78, 0.36))

	_knockback = _knockback.move_toward(Vector2.ZERO, 420.0 * delta)
	move_and_slide()
	_apply_squash(sin(float(Time.get_ticks_msec()) * 0.012) * (0.08 if velocity.length() > 6.0 else 0.03))
	if _sprite != null and absf(dir.x) > 0.1: _sprite.flip_h = dir.x < 0.0
	if dist < 13.0 and _contact_cd <= 0.0 and player.has_method("take_damage"):
		player.call("take_damage", damage, dir * 130.0)
		_contact_cd = 0.75


func _apply_squash(wb: float) -> void:
	if _sprite == null: return
	var sq: float = _punch * _punch * 0.35
	_sprite.scale = Vector2(_base_scale * (1.0 + wb + sq), _base_scale * (1.0 - wb - sq))
	if _sprite.hframes > 1: _sprite.frame = int(Time.get_ticks_msec() / 110) % _sprite.hframes


func take_damage(amount: int, kb: Vector2 = Vector2.ZERO, is_crit: bool = false) -> void:
	if hp <= 0: return
	_punch = 1.0; _flinch = 0.14 if is_crit else 0.09; _charge_windup = 0.0 if is_crit else _charge_windup
	var final_dmg: int = maxi(1, int(roundf(float(amount) * (1.25 if _stagger_timer > 0.0 else 1.0))))
	hp -= final_dmg
	_knockback = kb / _weight
	_flash_t = 0.12
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "enemy_hit_slime" if ("slime" in enemy_id or "jelly" in enemy_id) else ("enemy_hit_shell" if "beetle" in enemy_id else ("enemy_hit_wisp" if ("wisp" in enemy_id or "bat" in enemy_id) else ("enemy_hit_stone" if "golem" in enemy_id else "hit"))))
	var ebe: Node = get_node_or_null("/root/EventBus")
	if ebe != null:
		var txt: String = ("CRIT! %d" % final_dmg) if is_crit else str(final_dmg)
		var col: Color = Color(1.0, 0.78, 0.24) if is_crit else (Color(1.0, 0.80, 0.40) if _stagger_timer > 0.0 else Color(1.0, 0.94, 0.65))
		ebe.emit_signal(&"damage_number_requested", global_position, txt, col)
		ebe.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.82, 0.26) if is_crit else Color(1.0, 0.85, 0.45), 10 if is_crit else 6, 74.0 if is_crit else 60.0)
	if hp <= 0:
		_die()


func _die() -> void:
	if _spawn_drop_cb.is_valid():
		for d_v: Variant in drop_table:
			var d: Dictionary = d_v as Dictionary
			if randf() <= float(d.get("chance", 0.5)):
				_spawn_drop_cb.call(global_position, str(d.get("id", "mat_gel")), randi_range(int(d.get("min", 1)), int(d.get("max", 1))))
	var vfx: Node = get_tree().get_first_node_in_group("vfx")
	if vfx != null:
		vfx.call("spawn_death_pop", _sprite, global_position); vfx.call("trigger_hitstop", 0.045); vfx.call("add_screen_shake", 2.6)
		AnimatedFx2D.spawn(vfx, "slime_splash" if ("slime" in enemy_id or "jelly" in enemy_id) else ("frost_nova" if ("frost" in enemy_id or "wisp" in enemy_id) else ("fire_burst" if ("ember" in enemy_id or "magma" in enemy_id) else "dust_puff")), global_position, 0.36)
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "enemy_death")
	var ebd: Node = get_node_or_null("/root/EventBus")
	if ebd != null:
		ebd.emit_signal(&"vfx_burst_requested", global_position, _tint.lerp(Color(0.85, 0.80, 0.95), 0.5), 14, 84.0)
		ebd.emit_signal(&"enemy_killed", enemy_id, global_position)
	queue_free()
