class_name BossStateMachine2D
extends CharacterBody2D
## BossStateMachine2D — Unique 3-Phase Telegraphed Gatekeeper Boss AI with AoE Slams, Blinks & Enrage (v4.8.1).

const HIT_SHADER_PATH: String = "res://assets/shaders/hit_flash_2d.gdshader"

var boss_id: String = "boss_briar_stag"; var boss_name: String = "Briar Stag Sovereign"
var max_hp: int = 420; var hp: int = 420; var damage: int = 18; var move_speed: float = 72.0
var drop_table: Array = []; var phase: int = 1; var accent_color: Color = Color(1.0, 0.42, 0.42)
var _spawn_drop_cb: Callable = Callable(); var _spawn_proj_cb: Callable = Callable()
var _sprite: Sprite2D = null; var _mat: ShaderMaterial = null
var _attack_timer: float = 1.6; var _dash_timer: float = 0.0; var _dash_dir: Vector2 = Vector2.ZERO
var _telegraph_timer: float = 0.0; var _pending_pattern: String = ""; var _pending_dir: Vector2 = Vector2.DOWN
var _pending_aoe_pos: Vector2 = Vector2.ZERO; var _pattern_step: int = 0; var _spin_accum: float = 0.0
var _contact_cd: float = 0.0; var _flash_t: float = 0.0; var _cast_lock_timer: float = 0.0; var _punch: float = 0.0; var _base_scale: Vector2 = Vector2.ONE


func setup(def: Dictionary, world_pos: Vector2, spawn_drop: Callable, spawn_proj: Callable) -> void:
	boss_id = str(def.get("id", "boss_briar_stag"))
	boss_name = str(def.get("name", "Boss"))
	max_hp = maxi(100, int(def.get("hp", 420)))
	hp = max_hp
	damage = maxi(10, int(def.get("damage", 18)))
	move_speed = float(def.get("speed", 72.0)) * 0.80
	drop_table = (def.get("drops", []) as Array).duplicate(true)
	accent_color = BossPatternsV4.get_profile(boss_id).get("color", Color(1.0, 0.42, 0.42)) as Color
	_spawn_drop_cb = spawn_drop; _spawn_proj_cb = spawn_proj; position = world_pos


func _ready() -> void:
	add_to_group("enemies"); add_to_group("bosses"); collision_layer = 4; collision_mask = 0
	var cs: CollisionShape2D = CollisionShape2D.new(); var c: CircleShape2D = CircleShape2D.new()
	c.radius = 15.0; cs.shape = c; add_child(cs); add_child(ActorShadow.make(36.0, 22.0))
	_sprite = Sprite2D.new(); _sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gd: Node = get_node_or_null("/root/GameData")
	var def: Dictionary = (gd.get("bosses_by_id") as Dictionary).get(boss_id, {}) as Dictionary if gd != null else {}
	var sp: String = str(def.get("sprite", "res://assets/sprites/icons/ico_ui_rift.png"))
	if ResourceLoader.exists(sp):
		var tex: Texture2D = load(sp) as Texture2D
		_sprite.texture = tex
		_sprite.scale = Vector2(0.42, 0.42) if (tex != null and tex.get_width() >= 96) else (Vector2(0.78, 0.78) if (tex != null and tex.get_width() >= 64) else Vector2.ONE)
	_mat = ShaderMaterial.new(); _mat.shader = load(HIT_SHADER_PATH) as Shader
	_sprite.material = _mat; add_child(_sprite); _base_scale = _sprite.scale
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play_boss_roar", boss_id)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"boss_spawned", boss_id, boss_name, hp, max_hp)
		eb.emit_signal(&"toast_requested", "%s has awoken!" % boss_name, accent_color)


func _physics_process(delta: float) -> void:
	_spin_accum += delta * 2.4
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		if _mat != null: _mat.set_shader_parameter("hit_flash", 1.0 if _flash_t > 0.0 else 0.0)
	if _contact_cd > 0.0: _contact_cd -= delta
	_punch = maxf(0.0, _punch - delta * 6.0)
	if _sprite != null: _sprite.scale = _base_scale * Vector2(1.0 + _punch * 0.18, 1.0 - _punch * 0.14) * (1.0 + (0.05 * sin(_spin_accum * 12.0) if _telegraph_timer > 0.0 else 0.0))
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty(): return
	var player: Node2D = players[0] as Node2D
	var diff: Vector2 = player.global_position - global_position
	var dist: float = diff.length()
	var dir: Vector2 = diff.normalized() if dist > 1.0 else Vector2.DOWN

	if _telegraph_timer > 0.0:
		_telegraph_timer -= delta
		velocity = Vector2.ZERO
		if _telegraph_timer <= 0.0:
			_execute_pending_pattern(player)
		return
	if _cast_lock_timer > 0.0:
		_cast_lock_timer -= delta
		velocity = Vector2.ZERO
		return

	if _dash_timer > 0.0:
		_dash_timer -= delta
		var dash_m: float = 2.15 + float(phase - 1) * 0.42
		velocity = _dash_dir * (move_speed * dash_m)
	else:
		var chase_m: float = 1.0 + float(phase - 1) * 0.18
		velocity = dir * (move_speed * chase_m)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_begin_telegraph(dir, player.global_position)

	move_and_slide()
	if dist < 21.0 and _contact_cd <= 0.0 and player.has_method("take_damage"):
		player.call("take_damage", damage, dir * 185.0)
		_contact_cd = 0.68


func _begin_telegraph(dir: Vector2, player_pos: Vector2) -> void:
	_pending_pattern = BossPatternsV4.pick_pattern(boss_id, phase, _pattern_step)
	_pattern_step += 1
	_pending_dir = dir
	_pending_aoe_pos = player_pos
	var dur: float = 0.62 if phase == 1 else (0.52 if phase == 2 else 0.44)
	_telegraph_timer = dur
	velocity = Vector2.ZERO
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "telegraph", 0.8 + 0.15 * float(phase))
	if _pending_pattern == "lane_charge":
		BossPatternsV4.spawn_lane_telegraph(self, dir, 136.0, accent_color, dur)
	elif _pending_pattern == "aoe_slam" or _pending_pattern == "frost_blink":
		BossPatternsV4.spawn_ring_telegraph(self, player_pos - global_position, 44.0, accent_color, dur)
	else:
		BossPatternsV4.spawn_ring_telegraph(self, Vector2.ZERO, 32.0, accent_color, dur * 0.8)


func _execute_pending_pattern(player: Node2D) -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	var pkind: String = str(BossPatternsV4.get_profile(boss_id).get("proj_kind", "boss"))
	if _pending_pattern == "lane_charge":
		_dash_dir = _pending_dir
		_dash_timer = 0.46 if phase >= 2 else 0.40
		if eb != null: eb.emit_signal(&"screen_shake_requested", 3.2)
	elif _pending_pattern == "aoe_slam":
		global_position = global_position.lerp(_pending_aoe_pos, 0.55)
		if player != null and player.global_position.distance_to(_pending_aoe_pos) <= 46.0 and player.has_method("take_damage"):
			player.call("take_damage", int(roundf(float(damage) * 1.25)), (player.global_position - _pending_aoe_pos).normalized() * 210.0)
		BossPatternsV4.execute_projectile_pattern("prism_nova", _pending_aoe_pos, _pending_dir, phase, damage, accent_color, _spawn_proj_cb, _spin_accum, pkind)
		if eb != null:
			eb.emit_signal(&"vfx_burst_requested", _pending_aoe_pos, accent_color, 18, 92.0)
			eb.emit_signal(&"screen_shake_requested", 5.2)
	elif _pending_pattern == "frost_blink":
		var flank: Vector2 = _pending_aoe_pos + _pending_dir.rotated(PI * 0.65) * 68.0
		global_position = flank
		var aim_back: Vector2 = (_pending_aoe_pos - global_position).normalized()
		BossPatternsV4.execute_projectile_pattern("cross_shatter", global_position, aim_back, phase, damage, accent_color, _spawn_proj_cb, _spin_accum, pkind)
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position, accent_color, 14, 72.0)
	else:
		BossPatternsV4.execute_projectile_pattern(_pending_pattern, global_position, _pending_dir, phase, damage, accent_color, _spawn_proj_cb, _spin_accum, pkind)
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position, accent_color, 10, 64.0)
	if _pending_pattern != "lane_charge":
		_cast_lock_timer = 0.45 if phase == 1 else (0.34 if phase == 2 else 0.25)
		velocity = Vector2.ZERO
	_attack_timer = 1.95 if phase == 1 else (1.42 if phase == 2 else 1.05)


func take_damage(amount: int, _kb: Vector2 = Vector2.ZERO, is_crit: bool = false) -> void:
	if hp <= 0: return
	hp = maxi(0, hp - maxi(1, amount))
	_flash_t = 0.11; _punch = 1.0
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		var lbl: String = ("CRIT! %d" % amount) if is_crit else str(amount)
		eb.emit_signal(&"damage_number_requested", global_position, lbl, Color(1.0, 0.78, 0.24) if is_crit else Color(1.0, 0.90, 0.52))
		eb.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.80, 0.28) if is_crit else Color(1.0, 0.62, 0.34), 12 if is_crit else 8, 86.0 if is_crit else 72.0)
	_check_phase_shift()
	if eb != null: eb.emit_signal(&"boss_hp_changed", boss_id, hp, max_hp)
	if hp <= 0:
		_die()


func _check_phase_shift() -> void:
	var new_phase: int = phase
	if phase == 1 and hp <= int(max_hp * 0.60):
		new_phase = 2
	elif phase < 3 and hp <= int(max_hp * 0.25):
		new_phase = 3
	if new_phase == phase:
		return
	phase = new_phase
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		var tag: String = "ENRAGED PHASE 2!" if phase == 2 else "DESPERATION PHASE 3!"
		eb.emit_signal(&"toast_requested", "%s enters %s" % [boss_name, tag], accent_color)
		eb.emit_signal(&"screen_shake_requested", 6.5)
		eb.emit_signal(&"vfx_burst_requested", global_position, accent_color, 24, 110.0)
	var vfx: Node = get_tree().get_first_node_in_group("vfx") if is_inside_tree() else null
	if vfx != null: vfx.call("trigger_hitstop", 0.08); vfx.call("spawn_shockwave", global_position, accent_color, 5.0); vfx.call("flash_screen", Color(accent_color.r, accent_color.g, accent_color.b, 0.25), 0.35)
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "boss_phase")


func _die() -> void:
	if _spawn_drop_cb.is_valid():
		for d_v: Variant in drop_table:
			var d: Dictionary = d_v as Dictionary
			_spawn_drop_cb.call(global_position, str(d.get("id", "bar_copper")), int(d.get("qty", 1)))
		_spawn_drop_cb.call(global_position + Vector2(12.0, 0.0), "item_infusion_core", 1)
	var vfx: Node = get_tree().get_first_node_in_group("vfx") if is_inside_tree() else null
	if vfx != null:
		vfx.call("spawn_death_pop", _sprite, global_position)
		AnimatedFx2D.spawn(vfx, "frost_nova" if "frost" in boss_id else ("portal_vortex" if "astral" in boss_id else "fire_burst"), global_position, 0.72)
	var ad_d: Node = get_node_or_null("/root/AudioDirector")
	if ad_d != null: ad_d.call("play", "boss_death")
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"boss_defeated", boss_id, boss_name)
		eb.emit_signal(&"toast_requested", "%s defeated! Claim your Treasure Drops & Infusion Core!" % boss_name, Color(1.0, 0.88, 0.38))
	queue_free()
