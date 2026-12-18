class_name BossPatternsV4
extends RefCounted
## BossPatternsV4 — Unique 3-Phase Attack Profiles & Ground Telegraphs for all 5 Gatekeeper Bosses (v4.8.1).

const BOSS_PROFILES: Dictionary = {
	"boss_briar_stag": {"color": Color(0.29, 0.88, 0.48), "proj_kind": "boss_briar", "patterns": ["lane_charge", "thorn_fan", "root_ring"]},
	"boss_tide_automaton": {"color": Color(0.31, 0.65, 1.0), "proj_kind": "boss_tide", "patterns": ["hydro_spiral", "aoe_slam", "lane_charge"]},
	"boss_frost_archon": {"color": Color(0.47, 0.94, 1.0), "proj_kind": "boss_frost", "patterns": ["frost_blink", "cross_shatter", "prism_nova"]},
	"boss_ember_titan": {"color": Color(1.0, 0.45, 0.20), "proj_kind": "boss_ember", "patterns": ["aoe_slam", "molten_fan", "lane_charge"]},
	"boss_astral_wyrm": {"color": Color(0.91, 0.66, 1.0), "proj_kind": "boss_astral", "patterns": ["astral_vortex", "frost_blink", "eclipse_nova"]},
}


static func get_profile(boss_id: String) -> Dictionary:
	return BOSS_PROFILES.get(boss_id, BOSS_PROFILES["boss_briar_stag"]) as Dictionary


static func pick_pattern(boss_id: String, phase: int, step_idx: int) -> String:
	var pats: Array = get_profile(boss_id).get("patterns", ["lane_charge", "thorn_fan"]) as Array
	if pats.is_empty():
		return "lane_charge"
	if phase == 1:
		return str(pats[step_idx % mini(2, pats.size())])
	return str(pats[step_idx % pats.size()])


static func spawn_lane_telegraph(parent: Node2D, dir: Vector2, length: float, col: Color, dur: float = 0.58) -> Line2D:
	# Outline shows the full danger lane instantly; the fill races to the tip exactly when the charge fires.
	var d: Vector2 = dir.normalized()
	var side: Vector2 = d.orthogonal() * 9.0
	var outline: Line2D = Line2D.new()
	outline.width = 1.5; outline.closed = true; outline.z_index = -1
	outline.default_color = Color(col.r, col.g, col.b, 0.85)
	outline.points = PackedVector2Array([side, d * length + side, d * length - side, -side])
	parent.add_child(outline)
	var line: Line2D = Line2D.new()
	line.width = 18.0; line.z_index = -1
	line.default_color = Color(col.r, col.g, col.b, 0.38)
	line.points = PackedVector2Array([Vector2.ZERO, d * 2.0])
	parent.add_child(line)
	var tw: Tween = line.create_tween()
	tw.tween_method(func(f: float) -> void: line.set_point_position(1, d * maxf(2.0, length * f)), 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(outline.queue_free)
	tw.tween_callback(line.queue_free)
	return line


static func spawn_ring_telegraph(parent: Node2D, world_offset: Vector2, radius: float, col: Color, dur: float = 0.62) -> Polygon2D:
	# Fixed outer ring = exact hit radius; inner fill grows to meet it at impact, flashing white in the last beat.
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(24):
		var a: float = TAU * float(i) / 24.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	var edge: Line2D = Line2D.new()
	edge.points = pts; edge.closed = true; edge.width = 1.5; edge.z_index = -1; edge.position = world_offset
	edge.default_color = Color(col.r, col.g, col.b, 0.9)
	parent.add_child(edge)
	var ring: Polygon2D = Polygon2D.new()
	ring.polygon = pts
	ring.position = world_offset
	ring.color = Color(col.r, col.g, col.b, 0.30)
	ring.scale = Vector2(0.05, 0.05)
	ring.z_index = -1
	parent.add_child(ring)
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector2.ONE, dur * 0.85)
	tw.tween_property(ring, "color", Color(1.0, 1.0, 0.95, 0.55), dur * 0.15)
	tw.tween_callback(edge.queue_free)
	tw.tween_callback(ring.queue_free)
	return ring


static func execute_projectile_pattern(pattern: String, origin: Vector2, dir: Vector2, phase: int, damage: int, col: Color, spawn_proj: Callable, spin_offset: float, proj_kind: String = "boss") -> void:
	if not spawn_proj.is_valid():
		return
	var spd: float = 135.0 + float(phase - 1) * 22.0
	if pattern == "thorn_fan" or pattern == "molten_fan":
		var n: int = 3 + phase * 2
		var spread: float = 1.15
		for i: int in range(n):
			var frac: float = (float(i) / float(maxi(1, n - 1))) - 0.5
			var ang: float = dir.angle() + frac * spread
			spawn_proj.call(origin, Vector2(cos(ang), sin(ang)), spd, damage, 105.0, false, col, 1, true, proj_kind)
	elif pattern == "hydro_spiral" or pattern == "astral_vortex":
		var arms: int = 4 + phase * 2
		for i: int in range(arms):
			var ang: float = spin_offset + TAU * float(i) / float(arms)
			spawn_proj.call(origin, Vector2(cos(ang), sin(ang)), spd * 0.95, damage, 95.0, false, col, 1, true, proj_kind)
		if pattern == "astral_vortex" and phase >= 2:
			for j: int in range(4):
				var ang2: float = -spin_offset + TAU * float(j) / 4.0
				spawn_proj.call(origin, Vector2(cos(ang2), sin(ang2)), spd * 1.15, damage, 95.0, false, Color(1.0, 0.84, 0.42), 1, true, proj_kind)
	elif pattern == "cross_shatter":
		var dirs: int = 8 if phase >= 2 else 4
		var base_a: float = 0.0 if (phase == 1) else (PI * 0.25)
		for i: int in range(dirs):
			var ang: float = base_a + TAU * float(i) / float(dirs)
			spawn_proj.call(origin, Vector2(cos(ang), sin(ang)), spd * 1.18, damage, 115.0, false, col, 1, true, proj_kind)
	else:
		var count: int = 6 + phase * 3
		for i: int in range(count):
			var ang: float = dir.angle() + TAU * float(i) / float(count)
			spawn_proj.call(origin, Vector2(cos(ang), sin(ang)), spd, damage, 110.0, false, col, 1, true, proj_kind)
