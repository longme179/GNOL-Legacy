class_name VfxDirector2D
extends Node2D
## VfxDirector2D — Pixel-art particles, melee slash arcs, shockwaves, dash ghosts, micro-hitstop & camera shake (v4.8.1).

var _camera: Camera2D = null
var _player: Node2D = null
var _shake_strength: float = 0.0
var _hitstop_timer: float = 0.0
var _ambient_timer: float = 0.35
var _footstep_timer: float = 0.0
var _active_biome: StringName = &"mossy_guildlands"
var _is_night: bool = false
var _in_mine: bool = false


func setup(p_player: Node2D, p_camera: Camera2D) -> void:
	_player = p_player
	_camera = p_camera
	z_index = 12


func _ready() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect("biome_changed", _on_biome_changed)
		eb.connect("world_time_changed", _on_time_changed)
		eb.connect("mine_floor_changed", _on_floor_changed)
		eb.connect("boss_spawned", _on_boss_spawned)
		eb.connect("boss_defeated", _on_boss_defeated)
		eb.connect("vfx_burst_requested", _on_vfx_burst)
		eb.connect("damage_number_requested", spawn_damage_number)
		eb.connect("screen_shake_requested", add_screen_shake)


func _exit_tree() -> void:
	if Engine.time_scale < 0.99:
		Engine.time_scale = 1.0
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		if eb.is_connected("biome_changed", _on_biome_changed): eb.disconnect("biome_changed", _on_biome_changed)
		if eb.is_connected("world_time_changed", _on_time_changed): eb.disconnect("world_time_changed", _on_time_changed)
		if eb.is_connected("mine_floor_changed", _on_floor_changed): eb.disconnect("mine_floor_changed", _on_floor_changed)
		if eb.is_connected("boss_spawned", _on_boss_spawned): eb.disconnect("boss_spawned", _on_boss_spawned)
		if eb.is_connected("boss_defeated", _on_boss_defeated): eb.disconnect("boss_defeated", _on_boss_defeated)
		if eb.is_connected("vfx_burst_requested", _on_vfx_burst): eb.disconnect("vfx_burst_requested", _on_vfx_burst)
		if eb.is_connected("damage_number_requested", spawn_damage_number): eb.disconnect("damage_number_requested", spawn_damage_number)
		if eb.is_connected("screen_shake_requested", add_screen_shake): eb.disconnect("screen_shake_requested", add_screen_shake)


func trigger_hitstop(duration_sec: float = 0.038) -> void:
	_hitstop_timer = maxf(_hitstop_timer, clampf(duration_sec, 0.015, 0.075))
	Engine.time_scale = 0.14


func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		var real_dt: float = delta / maxf(0.05, Engine.time_scale)
		_hitstop_timer -= real_dt
		if _hitstop_timer <= 0.0:
			_hitstop_timer = 0.0
			Engine.time_scale = 1.0
	if _camera != null and is_instance_valid(_camera):
		if _shake_strength > 0.05:
			_camera.offset = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
			_shake_strength = lerpf(_shake_strength, 0.0, minf(1.0, delta * 14.0))
		else:
			_camera.offset = Vector2.ZERO
			_shake_strength = 0.0
	if _player != null and is_instance_valid(_player):
		_ambient_timer -= delta
		if _ambient_timer <= 0.0:
			_ambient_timer = 0.42
			_spawn_ambient_mote()
		if _player is CharacterBody2D and (_player as CharacterBody2D).velocity.length() > 35.0:
			_footstep_timer -= delta
			if _footstep_timer <= 0.0:
				_footstep_timer = 0.24
				spawn_burst(_player.global_position + Vector2(0.0, 6.0), Color(0.76, 0.72, 0.64, 0.75), 3, 24.0, 2.0, 0.26)


func add_screen_shake(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, clampf(strength, 0.0, 10.0))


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


func spawn_slash_arc(world_pos: Vector2, aim_dir: Vector2, col: Color = Color(1.0, 0.94, 0.68, 0.85), scale_mult: float = 1.0) -> void:
	var arc: Polygon2D = Polygon2D.new()
	arc.global_position = world_pos; arc.rotation = aim_dir.angle(); arc.color = col
	arc.scale = Vector2(scale_mult, scale_mult)
	arc.polygon = PackedVector2Array([
		Vector2(6, -16), Vector2(18, -11), Vector2(24, 0), Vector2(18, 11), Vector2(6, 16),
		Vector2(14, 7), Vector2(17, 0), Vector2(14, -7)
	])
	add_child(arc)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "scale", Vector2(1.35 * scale_mult, 1.35 * scale_mult), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(arc, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(arc.queue_free)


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


func spawn_dash_ghost(world_pos: Vector2, col: Color = Color(0.68, 0.90, 1.0, 0.55)) -> void:
	var g: Polygon2D = Polygon2D.new()
	g.global_position = world_pos; g.color = col
	g.polygon = PackedVector2Array([Vector2(-5, -10), Vector2(5, -10), Vector2(6, 4), Vector2(-6, 4)])
	add_child(g)
	var tw: Tween = create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


func _spawn_ambient_mote() -> void:
	var col: Color = Color(0.95, 0.92, 0.52, 0.72); var grav: Vector2 = Vector2(0.0, -8.0)
	if _in_mine: col = Color(0.68, 0.72, 0.88, 0.45)
	elif _active_biome == &"frostglass_hollow": col = Color(0.84, 0.95, 1.0, 0.80); grav = Vector2(-6.0, 18.0)
	elif _active_biome == &"ember_caldera": col = Color(1.0, 0.56, 0.24, 0.85); grav = Vector2(4.0, -24.0)
	elif not _is_night: col = Color(0.86, 0.96, 0.68, 0.48)
	var off: Vector2 = Vector2(randf_range(-160.0, 160.0), randf_range(-100.0, 100.0))
	var p: CPUParticles2D = CPUParticles2D.new()
	p.global_position = _player.global_position + off; p.one_shot = true; p.amount = 1; p.lifetime = 1.6
	p.gravity = grav; p.initial_velocity_min = 4.0; p.initial_velocity_max = 10.0
	p.scale_amount_min = 1.8; p.scale_amount_max = 2.6; p.color = col; p.emitting = true
	p.finished.connect(p.queue_free); add_child(p)


func _on_biome_changed(bid: StringName, _bname: String) -> void: _active_biome = bid
func _on_time_changed(_d: int, h: float, _ph: StringName, _ev: StringName) -> void: _is_night = (h >= 19.0 or h < 5.5)
func _on_floor_changed(fidx: int) -> void: _in_mine = (fidx > 0)
func _on_boss_spawned(_bid: String, _bn: String, _hp: int, _mhp: int) -> void:
	add_screen_shake(6.0)
	if _player != null and is_instance_valid(_player):
		spawn_shockwave(_player.global_position + Vector2(0.0, -96.0), Color(0.95, 0.36, 0.36, 0.9), 4.2)
func _on_boss_defeated(_bid: String, _bn: String) -> void:
	if not _bid.is_empty(): add_screen_shake(5.0)
func _on_vfx_burst(pos: Vector2, col: Color, cnt: int, spd: float) -> void: spawn_burst(pos, col, cnt, spd)


func emit_tool_vfx(pos: Vector2, cell: Vector2i, res: Dictionary, cursor: TileCursor2D) -> void:
	if bool(res.get("broken", false)):
		if cursor != null: cursor.clear_crack()
		spawn_burst(pos, Color(0.82, 0.74, 0.58), 11, 68.0); add_screen_shake(2.2)
	elif res.has("ratio"):
		if cursor != null: cursor.show_crack(cell, float(res.get("ratio", 0.5)))
		spawn_burst(pos, Color(0.76, 0.72, 0.66), 5, 44.0)
	elif str(res.get("action", "")) == "watered": spawn_burst(pos, Color(0.45, 0.82, 0.96), 8, 48.0)
	elif str(res.get("action", "")) == "tilled": spawn_burst(pos, Color(0.58, 0.42, 0.28), 6, 36.0)
