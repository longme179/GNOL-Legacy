class_name DamageNumber2D
extends Node2D
## DamageNumber2D — Floating pixel-art combat number with overshoot pop; CRIT/PARRY/STAGGER callouts punch bigger & linger (v4.9.0).

var _vel: Vector2 = Vector2(0.0, -34.0)
var _life: float = 0.72
var _max_life: float = 0.72
var _rest_scale: float = 1.0
var _label: Label = null


func setup(world_pos: Vector2, text_val: String, col: Color = Color(1.0, 0.94, 0.72)) -> void:
	var callout: bool = text_val.begins_with("CRIT") or text_val.ends_with("!")
	global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -10.0)
	_vel = Vector2(randf_range(-14.0, 14.0), -44.0 if callout else -38.0)
	z_index = 20
	_life = 0.95 if callout else 0.72
	_max_life = _life
	_rest_scale = 1.2 if callout else 1.0
	rotation = randf_range(-0.12, 0.12) if callout else 0.0
	_label = Label.new()
	_label.text = text_val
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-24.0, -8.0)
	_label.size = Vector2(96.0, 22.0)
	_label.scale = Vector2(0.5, 0.5)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", col)
	_label.add_theme_color_override("font_outline_color", Color(0.10, 0.08, 0.13, 1.0))
	_label.add_theme_constant_override("outline_size", 4 if callout else 3)
	add_child(_label)
	scale = Vector2.ONE * (2.1 if callout else 1.55)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	global_position += _vel * delta
	_vel.y += 46.0 * delta
	_vel.x = lerpf(_vel.x, 0.0, minf(1.0, delta * 4.0))
	scale = scale.lerp(Vector2.ONE * _rest_scale, minf(1.0, delta * 16.0))
	modulate.a = clampf(_life / (_max_life * 0.45), 0.0, 1.0)
