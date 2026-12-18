class_name VfxDirector2D
extends Node2D
## VfxDirector2D — Combat juice hub: swing trails, hit sparks, death pops, tiered hitstop, camera kick/shake, screen flashes & material chips (v4.9.0).
const MAT_COLORS: Dictionary = {
	"ore_copper": Color(0.95, 0.56, 0.28), "ore_iron": Color(0.80, 0.78, 0.74), "ore_gold": Color(1.0, 0.84, 0.30),
	"ore_frostglass": Color(0.56, 0.94, 1.0), "ore_emberite": Color(1.0, 0.42, 0.20), "mat_obsidian": Color(0.62, 0.42, 0.92),
	"mat_wood": Color(0.62, 0.44, 0.26), "mat_dirt_block": Color(0.52, 0.38, 0.26), "mat_stone": Color(0.66, 0.66, 0.62),
}
var _camera: Camera2D = null
var _player: Node2D = null
var _shake_strength: float = 0.0
var _kick: Vector2 = Vector2.ZERO
var _hitstop_timer: float = 0.0
var _footstep_timer: float = 0.0
var _flash_rect: ColorRect = null
func setup(p_player: Node2D, p_camera: Camera2D) -> void:
	_player = p_player
	_camera = p_camera
	z_index = 12


func _ready() -> void:
	add_to_group("vfx")
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 14
	add_child(layer)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	layer.add_child(_flash_rect)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect("boss_spawned", _on_boss_spawned)
		eb.connect("boss_defeated", _on_boss_defeated)
		eb.connect("vfx_burst_requested", _on_vfx_burst)
		eb.connect("damage_number_requested", spawn_damage_number)
		eb.connect("screen_shake_requested", add_screen_shake)


func _exit_tree() -> void:
	if Engine.time_scale < 0.99:
		Engine.time_scale = 1.0
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb == null:
		return
	for pair: Array in [["boss_spawned", _on_boss_spawned], ["boss_defeated", _on_boss_defeated], ["vfx_burst_requested", _on_vfx_burst],
			["damage_number_requested", spawn_damage_number], ["screen_shake_requested", add_screen_shake]]:
		if eb.is_connected(str(pair[0]), pair[1] as Callable):
			eb.disconnect(str(pair[0]), pair[1] as Callable)


func trigger_hitstop(duration_sec: float = 0.038) -> void:
	_hitstop_timer = maxf(_hitstop_timer, clampf(duration_sec, 0.015, 0.09))
	Engine.time_scale = 0.12


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(0.05, Engine.time_scale)
	if _hitstop_timer > 0.0:
		_hitstop_timer -= real_dt
		if _hitstop_timer <= 0.0:
			_hitstop_timer = 0.0
			Engine.time_scale = 1.0
	if _camera != null and is_instance_valid(_camera):
		var shake: Vector2 = Vector2.ZERO
		if _shake_strength > 0.05:
			shake = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
			_shake_strength = lerpf(_shake_strength, 0.0, minf(1.0, real_dt * 14.0))
		else:
			_shake_strength = 0.0
		_kick = _kick.lerp(Vector2.ZERO, minf(1.0, real_dt * 18.0))
		_camera.offset = (shake + _kick).round()
	if _player != null and is_instance_valid(_player) and _player is CharacterBody2D and (_player as CharacterBody2D).velocity.length() > 35.0:
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.24
			spawn_burst(_player.global_position + Vector2(0.0, 6.0), Color(0.76, 0.72, 0.64, 0.75), 3, 24.0, 2.0, 0.26)
			_play_footstep()


func add_screen_shake(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, clampf(strength, 0.0, 10.0))


func camera_kick(dir: Vector2, px: float) -> void:
	_kick += dir.normalized() * px


func flash_screen(col: Color, dur: float = 0.16) -> void:
	if _flash_rect == null:
		return
	_flash_rect.color = col
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_flash_rect, "color:a", 0.0, dur)


func spawn_damage_number(world_pos: Vector2, text_val: String, col: Color = Color(1.0, 0.94, 0.72)) -> void:
	var dn: DamageNumber2D = DamageNumber2D.new()
	dn.setup(world_pos, text_val, col)
	add_child(dn)


func spawn_burst(world_pos: Vector2, col: Color, count: int = 8, speed: float = 64.0, size_px: float = 2.5, life: float = 0.36) -> void:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.global_position = world_pos; p.one_shot = true; p.explosiveness = 0.92
	p.amount = clampi(count, 2, 24); p.lifetime = life; p.direction = Vector2.UP
	p.spread = 180.0; p.gravity = Vector2(0.0, 140.0)
	p.initial_velocity_min = speed * 0.45; p.initial_velocity_max = speed
	p.scale_amount_min = size_px * 0.75; p.scale_amount_max = size_px * 1.25
	p.color = col; p.emitting = true; p.finished.connect(p.queue_free)
	add_child(p)


func spawn_swing_trail(world_pos: Vector2, aim_dir: Vector2, style: int) -> void:
	var tr: SwingTrail2D = SwingTrail2D.new()
	if style == 0:
		tr.setup(world_pos, aim_dir, 13.0, 5.0, 1.7, Color(0.96, 0.94, 0.86, 0.75), 0.09, false)
	elif style == 3:
		tr.setup(world_pos, aim_dir, 22.0, 10.0, 5.2, Color(1.0, 0.76, 0.28, 0.95), 0.16, false)
	else:
		tr.setup(world_pos, aim_dir, 18.0, 8.0, 2.6, Color(1.0, 0.94, 0.70, 0.9), 0.10, style == 2)
	add_child(tr)


func spawn_hit_spark(world_pos: Vector2, dir: Vector2, col: Color, big: bool = false) -> void:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.global_position = world_pos; p.one_shot = true; p.explosiveness = 1.0
	p.amount = 9 if big else 5; p.lifetime = 0.16; p.direction = dir if dir.length_squared() > 0.01 else Vector2.UP
	p.spread = 32.0; p.gravity = Vector2.ZERO; p.damping_min = 380.0; p.damping_max = 520.0
	p.initial_velocity_min = 110.0; p.initial_velocity_max = 230.0 if big else 170.0
	p.scale_amount_min = 1.0; p.scale_amount_max = 2.0; p.color = col.lerp(Color.WHITE, 0.45)
	p.emitting = true; p.finished.connect(p.queue_free)
	add_child(p)
	AnimatedFx2D.spawn(self, "crit_burst" if big else "slash_hit", world_pos, 0.45 if big else 0.34, dir.angle(), 22.0)
	var star: Polygon2D = Polygon2D.new()
	var r: float = 7.0 if big else 4.5
	star.polygon = PackedVector2Array([Vector2(0, -r), Vector2(1.2, -1.2), Vector2(r, 0), Vector2(1.2, 1.2), Vector2(0, r), Vector2(-1.2, 1.2), Vector2(-r, 0), Vector2(-1.2, -1.2)])
	star.global_position = world_pos; star.rotation = randf() * 0.8; star.color = Color(1.0, 1.0, 0.94, 0.95)
	add_child(star)
	var tw: Tween = star.create_tween()
	tw.set_parallel(true)
	tw.tween_property(star, "scale", Vector2(1.6, 1.6), 0.09)
	tw.tween_property(star, "modulate:a", 0.0, 0.09)
	tw.chain().tween_callback(star.queue_free)


func melee_impact(world_pos: Vector2, dir: Vector2, hits: int, is_crit: bool, is_heavy: bool) -> void:
	if hits <= 0:
		return
	var tier: float = 2.0 if is_heavy else (1.0 if is_crit else 0.0)
	trigger_hitstop(0.026 + 0.016 * tier + 0.004 * float(mini(hits, 4)))
	add_screen_shake(1.4 + 1.3 * tier)
	camera_kick(dir, 1.5 + 1.5 * tier)
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null and is_crit:
		ad.call("play", "crit")


func spawn_death_pop(src: Sprite2D, world_pos: Vector2) -> void:
	if src == null or src.texture == null:
		return
	var g: Sprite2D = _sprite_copy(src)
	g.global_position = world_pos; g.modulate = Color(2.4, 2.4, 2.2, 0.95)
	var tw: Tween = g.create_tween()
	tw.set_parallel(true)
	tw.tween_property(g, "scale", g.scale * Vector2(1.45, 0.6), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(g, "modulate:a", 0.0, 0.2)
	tw.chain().tween_callback(g.queue_free)
	spawn_shockwave(world_pos, Color(1.0, 0.95, 0.85, 0.7), 1.6)


func spawn_shockwave(world_pos: Vector2, col: Color = Color(0.96, 0.62, 0.34, 0.85), max_scale: float = 3.2) -> void:
	var ring: Line2D = Line2D.new()
	ring.global_position = world_pos; ring.width = 2.5; ring.default_color = col; ring.closed = true
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(20):
		var a: float = TAU * float(i) / 20.0
		pts.append(Vector2(cos(a), sin(a)) * 14.0)
	ring.points = pts; add_child(ring)
	var tw: Tween = create_tween(); tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(max_scale, max_scale), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.38)
	tw.chain().tween_callback(ring.queue_free)


func spawn_dash_ghost(world_pos: Vector2, col: Color = Color(0.68, 0.90, 1.0, 0.55), src: Sprite2D = null) -> void:
	var g: CanvasItem = null
	if src != null and src.texture != null:
		var sg: Sprite2D = _sprite_copy(src)
		sg.global_position = src.global_position
		g = sg
	else:
		var pg: Polygon2D = Polygon2D.new()
		pg.polygon = PackedVector2Array([Vector2(-5, -10), Vector2(5, -10), Vector2(6, 4), Vector2(-6, 4)])
		pg.global_position = world_pos
		add_child(pg)
		g = pg
	g.modulate = col
	var tw: Tween = g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


func _sprite_copy(src: Sprite2D) -> Sprite2D:
	var g: Sprite2D = Sprite2D.new()
	g.texture = src.texture; g.hframes = src.hframes; g.vframes = src.vframes; g.frame = src.frame
	g.offset = src.offset; g.flip_h = src.flip_h; g.scale = src.global_scale; g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(g)
	return g


func _on_boss_spawned(_bid: String, _bn: String, _hp: int, _mhp: int) -> void:
	add_screen_shake(6.0)
	flash_screen(Color(0.95, 0.30, 0.28, 0.22), 0.4)
	if _player != null and is_instance_valid(_player):
		spawn_shockwave(_player.global_position + Vector2(0.0, -96.0), Color(0.95, 0.36, 0.36, 0.9), 4.2)


func _on_boss_defeated(_bid: String, _bn: String) -> void:
	if not _bid.is_empty():
		add_screen_shake(7.0)
		trigger_hitstop(0.09)
		flash_screen(Color(1.0, 0.96, 0.82, 0.55), 0.6)
		if _player != null and is_instance_valid(_player): AnimatedFx2D.spawn(self, "level_up", _player.global_position, 0.62, 0.0, 14.0)


func _on_vfx_burst(pos: Vector2, col: Color, cnt: int, spd: float) -> void: spawn_burst(pos, col, cnt, spd)


func emit_tool_vfx(pos: Vector2, cell: Vector2i, res: Dictionary, cursor: TileCursor2D) -> void:
	var chip: Color = MAT_COLORS.get(str(res.get("drop_id", "")), Color(0.78, 0.72, 0.62)) as Color
	if bool(res.get("broken", false)):
		if cursor != null: cursor.clear_crack()
		spawn_burst(pos, chip, 14, 78.0); spawn_burst(pos, chip.darkened(0.35), 6, 40.0, 3.0, 0.5); add_screen_shake(2.4)
	elif res.has("ratio"):
		if cursor != null: cursor.show_crack(cell, float(res.get("ratio", 0.5)))
		spawn_burst(pos, chip, 6, 52.0, 2.0, 0.3); add_screen_shake(0.7)
		if _player != null and is_instance_valid(_player): spawn_hit_spark(pos, (_player.global_position - pos).normalized(), chip)
	elif str(res.get("action", "")) == "watered": spawn_burst(pos, Color(0.45, 0.82, 0.96), 8, 48.0)
	elif str(res.get("action", "")) == "tilled": spawn_burst(pos, Color(0.58, 0.42, 0.28), 6, 36.0)
func _play_footstep() -> void:
	var adf: Node = get_node_or_null("/root/AudioDirector")
	if adf == null or _player == null: return
	var cm: Node = get_parent().get("chunk_mgr") as Node if get_parent() != null else null
	var g: int = int(cm.call("get_cell_data", cm.call("world_to_cell", _player.global_position)).get("ground", 0)) if cm != null and cm.has_method("get_cell_data") else 0
	adf.call("play", "step_snow" if g == 11 else ("step_sand" if g == 10 else ("step_wood" if g == 7 else ("step_stone" if g in [8, 9, 12] else "step_grass"))))
