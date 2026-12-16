class_name SwingTrail2D
extends Node2D
## SwingTrail2D — Animated crescent swing trail: the leading edge sweeps the arc (eased), the tail chases it, then it fades (v4.9.0).

const SEGMENTS: int = 14

var radius: float = 20.0
var width: float = 7.0
var arc: float = 2.4
var col: Color = Color(1.0, 0.94, 0.68, 0.9)
var sweep_dur: float = 0.11
var reverse: bool = false
var _t: float = 0.0
var _life: float = 0.24


func setup(world_pos: Vector2, aim_dir: Vector2, p_radius: float, p_width: float, p_arc: float, p_col: Color, p_sweep: float, p_reverse: bool) -> void:
	global_position = world_pos
	rotation = aim_dir.angle()
	radius = p_radius
	width = p_width
	arc = p_arc
	col = p_col
	sweep_dur = maxf(0.04, p_sweep)
	reverse = p_reverse
	_life = sweep_dur + 0.13
	z_index = 3


func _process(delta: float) -> void:
	_t += delta
	if _t >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p: float = clampf(_t / sweep_dur, 0.0, 1.0)
	var lead_f: float = 1.0 - pow(1.0 - p, 3.0)
	var fade: float = 1.0 - clampf((_t - sweep_dur) / maxf(0.01, _life - sweep_dur), 0.0, 1.0)
	var tail_f: float = lerpf(maxf(0.0, lead_f - 0.8), lead_f, 1.0 - fade)
	if lead_f - tail_f < 0.01:
		return
	var sgn: float = -1.0 if reverse else 1.0
	var outer: PackedVector2Array = PackedVector2Array()
	var inner: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	for i: int in range(SEGMENTS + 1):
		var k: float = float(i) / float(SEGMENTS)
		var a: float = sgn * (-arc * 0.5 + arc * lerpf(tail_f, lead_f, k))
		var w: float = width * (0.25 + 0.75 * k)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		outer.append(dir * (radius + w * 0.35))
		inner.append(dir * (radius - w * 0.65))
		cols.append(Color(col.r, col.g, col.b, col.a * fade * (0.15 + 0.85 * k)))
	var poly: PackedVector2Array = PackedVector2Array()
	var pcols: PackedColorArray = PackedColorArray()
	for i: int in range(SEGMENTS + 1):
		poly.append(outer[i])
		pcols.append(cols[i])
	for i: int in range(SEGMENTS, -1, -1):
		poly.append(inner[i])
		pcols.append(Color(cols[i].r, cols[i].g, cols[i].b, cols[i].a * 0.55))
	draw_polygon(poly, pcols)
	var lead_a: float = sgn * (-arc * 0.5 + arc * lead_f)
	var ld: Vector2 = Vector2(cos(lead_a), sin(lead_a))
	draw_line(ld * (radius - width * 0.7), ld * (radius + width * 0.45), Color(1.0, 1.0, 0.96, fade), 1.5)
