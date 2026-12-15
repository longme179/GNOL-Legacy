class_name HD2DCameraRig
extends Node3D
## HD2DCameraRig — front-tilted HD-2D diorama Camera3D follower on the XZ plane.
##
## Contract:
## - Camera3D pitch = -38.0 deg, FOV = 35.0 deg, local offset = (0.0, 7.5, 9.5).
## - Rig root tracks the target actor smoothly on the XZ plane (Y stays anchored at 0.0).

@export var target_path: NodePath
@export var camera_offset: Vector3 = Vector3(0.0, 7.5, 9.5)
@export var pitch_degrees: float = -38.0
@export var camera_fov: float = 35.0
@export var follow_speed: float = 10.0
@export var shake_enabled: bool = true
@export var shake_decay: float = 3.2
@export var max_shake_offset: Vector3 = Vector3(0.16, 0.11, 0.08)
@export var max_shake_roll_deg: float = 0.45

var _camera: Camera3D = null
var _target: Node3D = null
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _photo_mode: bool = false
var _photo_anchor: Vector3 = Vector3.ZERO
var _photo_pan: Vector3 = Vector3.ZERO
var _photo_zoom: float = 1.0
var _photo_pitch: float = -38.0
var _photo_yaw: float = 0.0


func _ready() -> void:
	_resolve_camera()
	_resolve_target()
	snap_to_target()
	_sync_settings_and_signals()


func _process(delta: float) -> void:
	if _target == null:
		_resolve_target()
	if _photo_mode:
		var base_pos: Vector3 = Vector3(_target.global_position.x, 0.0, _target.global_position.z) if _target != null else _photo_anchor
		global_position = base_pos + _photo_pan
		if _camera != null:
			_camera.position = camera_offset * _photo_zoom
			_camera.rotation_degrees = Vector3(_photo_pitch, _photo_yaw, 0.0)
		return
	if _target != null:
		var desired: Vector3 = Vector3(_target.global_position.x, 0.0, _target.global_position.z)
		var blend: float = 1.0 - exp(-follow_speed * delta)
		global_position = global_position.lerp(desired, clampf(blend, 0.0, 1.0))
	step_shake(delta)


func set_photo_framing(active: bool, pan: Vector3 = Vector3.ZERO, zoom: float = 1.0, pitch_deg: float = -38.0, yaw_deg: float = 0.0) -> void:
	if active and not _photo_mode:
		_photo_anchor = Vector3(_target.global_position.x, 0.0, _target.global_position.z) if _target != null else global_position
	_photo_mode = active
	_photo_pan = pan
	_photo_zoom = clampf(zoom, 0.55, 1.60)
	_photo_pitch = clampf(pitch_deg, -75.0, -10.0)
	_photo_yaw = yaw_deg
	if not _photo_mode:
		_reset_camera_shake()
		snap_to_target()
		return
	var base_pos: Vector3 = Vector3(_target.global_position.x, 0.0, _target.global_position.z) if _target != null else _photo_anchor
	global_position = base_pos + _photo_pan
	if _camera != null:
		_camera.position = camera_offset * _photo_zoom
		_camera.rotation_degrees = Vector3(_photo_pitch, _photo_yaw, 0.0)


func reset_photo_framing() -> void:
	set_photo_framing(false)


func is_photo_mode_active() -> bool:
	return _photo_mode


func get_photo_state() -> Dictionary:
	return {"active": _photo_mode, "pan": _photo_pan, "zoom": _photo_zoom, "pitch": _photo_pitch, "yaw": _photo_yaw}


func add_trauma(amount: float) -> void:
	if not shake_enabled:
		_trauma = 0.0
		_reset_camera_shake()
		return
	_trauma = clampf(_trauma + maxf(0.0, amount), 0.0, 1.0)


func trigger_micro_shake(intensity: float = 0.25) -> void:
	add_trauma(intensity)


func set_shake_enabled(enabled: bool) -> void:
	shake_enabled = enabled
	if not shake_enabled:
		_trauma = 0.0
		_reset_camera_shake()


func get_trauma() -> float:
	return _trauma


func get_camera() -> Camera3D:
	return _camera


func step_shake(delta: float) -> void:
	if _camera == null:
		return
	if not shake_enabled or _trauma <= 0.0:
		if _trauma != 0.0:
			_trauma = 0.0
		_reset_camera_shake()
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
	_trauma = maxf(_trauma - shake_decay * real_dt, 0.0)
	if _trauma <= 0.0:
		_trauma = 0.0
		_reset_camera_shake()
		return
	_shake_time += real_dt * 30.0
	var shake: float = _trauma * _trauma
	var ox: float = max_shake_offset.x * shake * sin(_shake_time * 1.7)
	var oy: float = max_shake_offset.y * shake * sin(_shake_time * 2.3)
	var oz: float = max_shake_offset.z * shake * sin(_shake_time * 1.3)
	var roll: float = max_shake_roll_deg * shake * sin(_shake_time * 1.1)
	_camera.position = camera_offset + Vector3(ox, oy, oz)
	_camera.rotation_degrees = Vector3(pitch_degrees, 0.0, roll)


func _reset_camera_shake() -> void:
	if _camera == null:
		return
	_camera.position = camera_offset
	_camera.rotation_degrees = Vector3(pitch_degrees, 0.0, 0.0)


func _sync_settings_and_signals() -> void:
	var gs: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null:
		set_shake_enabled(GameSettings.is_screen_shake_enabled(gs))
	var bus: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if bus == null:
		return
	if bus.has_signal(&"settings_changed"):
		var cb_cfg: Callable = Callable(self, "_on_settings_changed")
		if not bus.is_connected(&"settings_changed", cb_cfg):
			bus.connect(&"settings_changed", cb_cfg)
	if bus.has_signal(&"combat_turn_resolved"):
		var cb_turn: Callable = Callable(self, "_on_combat_turn_resolved")
		if not bus.is_connected(&"combat_turn_resolved", cb_turn):
			bus.connect(&"combat_turn_resolved", cb_turn)


func _on_settings_changed(settings: Dictionary) -> void:
	set_shake_enabled(bool(settings.get("screen_shake_enabled", true)))


func _on_combat_turn_resolved(report: Dictionary) -> void:
	if not shake_enabled:
		return
	var raw_events: Variant = report.get("events", [])
	if not (raw_events is Array):
		return
	var total_trauma: float = 0.0
	for ev_var: Variant in raw_events as Array:
		if not (ev_var is Dictionary):
			continue
		var ev_type: String = str((ev_var as Dictionary).get("type", ""))
		if ev_type in ["displacement_wall_slam", "displacement_pillar_slam", "displacement_pillar_toppled", "pillar_crush", "displacement_unit_collision"]:
			total_trauma += 0.28
		elif ev_type in ["lightning_hit", "lightning_arc", "oil_ignited", "tile_reaction", "rune_triggered", "rune_storm_arc", "firestorm_spread", "mortar_hit"]:
			total_trauma += 0.20
		elif ev_type == "player_skill_hit":
			total_trauma += 0.14
	if total_trauma > 0.0:
		add_trauma(minf(total_trauma, 0.50))


func snap_to_target() -> void:
	if _target != null:
		global_position = Vector3(_target.global_position.x, 0.0, _target.global_position.z)
	else:
		var gs: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
		var pcell: Vector2i = (gs.get("player_cell") as Vector2i) if gs != null else Vector2i.ZERO
		global_position = GridCoords.cell_to_world(pcell, 0.0)


func _resolve_camera() -> void:
	_camera = get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		add_child(_camera)
	_camera.position = camera_offset
	_camera.rotation_degrees = Vector3(pitch_degrees, 0.0, 0.0)
	_camera.fov = camera_fov
	_camera.near = 0.1
	_camera.far = 120.0
	_camera.current = true


func _resolve_target() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D

func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null: return
	if bus.is_connected(&"settings_changed", _on_settings_changed): bus.disconnect(&"settings_changed", _on_settings_changed)
	if bus.is_connected(&"combat_turn_resolved", _on_combat_turn_resolved): bus.disconnect(&"combat_turn_resolved", _on_combat_turn_resolved)
