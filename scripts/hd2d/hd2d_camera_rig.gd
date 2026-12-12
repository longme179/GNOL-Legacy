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

var _camera: Camera3D = null
var _target: Node3D = null


func _ready() -> void:
	_resolve_camera()
	_resolve_target()
	snap_to_target()


func _process(delta: float) -> void:
	if _target == null:
		_resolve_target()
		if _target == null:
			return
	var desired: Vector3 = Vector3(_target.global_position.x, 0.0, _target.global_position.z)
	var blend: float = 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(desired, clampf(blend, 0.0, 1.0))


func snap_to_target() -> void:
	if _target != null:
		global_position = Vector3(_target.global_position.x, 0.0, _target.global_position.z)
	else:
		global_position = GridCoords.cell_to_world(GameState.player_cell, 0.0)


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
