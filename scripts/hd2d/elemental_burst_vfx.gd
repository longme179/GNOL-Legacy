class_name ElementalBurstVfx
extends Node3D
## ElementalBurstVfx — pooled gl_compatibility CPUParticles3D burst emitter (P4-T2).

const ELEMENT_COLORS: Dictionary = {
	&"LIGHTNING": Color(0.42, 0.92, 1.0, 1.0),
	&"FIRE": Color(1.0, 0.48, 0.16, 1.0),
	&"FROST": Color(0.68, 0.90, 1.0, 1.0),
	&"WATER": Color(0.32, 0.72, 0.98, 1.0),
	&"OIL": Color(0.95, 0.58, 0.18, 1.0),
	&"ARCANE": Color(0.76, 0.56, 1.0, 1.0),
	&"FORCE": Color(0.98, 0.88, 0.62, 1.0),
	&"PILLAR": Color(0.86, 0.76, 0.58, 1.0),
	&"WIND": Color(0.74, 0.96, 0.84, 1.0),
	&"PHYSICAL": Color(1.0, 0.92, 0.72, 1.0),
}

var _particles: CPUParticles3D = null


func _ready() -> void:
	_particles = get_node_or_null("BurstParticles") as CPUParticles3D
	if _particles != null:
		_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_particles.emitting = false


func play_burst(element: StringName, world_pos: Vector3) -> void:
	if _particles == null:
		_particles = get_node_or_null("BurstParticles") as CPUParticles3D
	if _particles == null:
		return
	var norm_key: StringName = StringName(String(element).to_upper())
	var tint: Color = ELEMENT_COLORS.get(norm_key, ELEMENT_COLORS[&"PHYSICAL"]) as Color
	position = world_pos + Vector3(0.0, 0.35, 0.0)
	_particles.color = tint
	if norm_key == &"FROST" or norm_key == &"ARCANE":
		_particles.gravity = Vector3(0.0, -1.2, 0.0)
	elif norm_key == &"FIRE" or norm_key == &"OIL":
		_particles.gravity = Vector3(0.0, 1.2, 0.0)
	else:
		_particles.gravity = Vector3(0.0, -3.2, 0.0)
	_particles.restart()
	_particles.emitting = true


func stop_burst() -> void:
	if _particles != null:
		_particles.emitting = false


func is_busy() -> bool:
	return _particles != null and _particles.emitting
