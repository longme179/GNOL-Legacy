class_name DamageNumber2D
extends Node2D
## DamageNumber2D — Floating pixel-art combat damage, heal, and loot popup (v4.1.0).

var _vel: Vector2 = Vector2(0.0, -34.0)
var _life: float = 0.72
var _max_life: float = 0.72
var _label: Label = null


func setup(world_pos: Vector2, text_val: String, col: Color = Color(1.0, 0.94, 0.72)) -> void:
	global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -10.0)
	_vel = Vector2(randf_range(-12.0, 12.0), -38.0)
	z_index = 20
	_label = Label.new()
	_label.text = text_val
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-24.0, -8.0)
	_label.size = Vector2(96.0, 22.0)
	_label.scale = Vector2(0.5, 0.5)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", col)
	_label.add_theme_color_override("font_outline_color", Color(0.10, 0.08, 0.13, 1.0))
	_label.add_theme_constant_override("outline_size", 3)
	add_child(_label)
	scale = Vector2(1.25, 1.25)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	global_position += _vel * delta
	_vel.y += 46.0 * delta
	scale = scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
	modulate.a = clampf(_life / (_max_life * 0.45), 0.0, 1.0)
