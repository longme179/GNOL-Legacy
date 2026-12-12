class_name CombatTweenDirector
extends Node3D
## CombatTweenDirector — snappy HD-2D step animations (< 180ms/step) with instant key-press skip_all() (P1-T6).

const STEP_DURATION: float = 0.12

var _active_entries: Array[Dictionary] = []


func play_hop(
	target: Node3D,
	from_pos: Vector3,
	to_pos: Vector3,
	height: float = 0.24,
	duration: float = STEP_DURATION
) -> Tween:
	if target == null or not is_inside_tree():
		return null
	_cancel_for_node(target)
	target.position = from_pos
	var d: float = clampf(duration, 0.02, 0.175)
	var mid: Vector3 = (from_pos + to_pos) * 0.5 + Vector3(0.0, height, 0.0)
	var tw: Tween = create_tween()
	tw.tween_property(target, "position", mid, d * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "position", to_pos, d * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_register_tween(tw, target, to_pos)
	return tw


func play_slide(
	target: Node3D,
	from_pos: Vector3,
	to_pos: Vector3,
	duration: float = STEP_DURATION
) -> Tween:
	if target == null or not is_inside_tree():
		return null
	_cancel_for_node(target)
	target.position = from_pos
	var d: float = clampf(duration, 0.02, 0.175)
	var tw: Tween = create_tween()
	tw.tween_property(target, "position", to_pos, d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_register_tween(tw, target, to_pos)
	return tw


func play_slam_shake(
	target: Node3D,
	dir: Vector3,
	intensity: float = 0.16,
	duration: float = STEP_DURATION
) -> Tween:
	if target == null or not is_inside_tree():
		return null
	_cancel_for_node(target)
	var origin: Vector3 = target.position
	var flat_dir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3(1.0, 0.0, 0.0)
	flat_dir = flat_dir.normalized()
	var d: float = clampf(duration, 0.02, 0.175)
	var tw: Tween = create_tween()
	tw.tween_property(target, "position", origin + flat_dir * intensity, d * 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(target, "position", origin - flat_dir * (intensity * 0.45), d * 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(target, "position", origin, d * 0.30).set_trans(Tween.TRANS_SINE)
	_register_tween(tw, target, origin)
	return tw


func skip_all() -> void:
	for entry: Dictionary in _active_entries:
		var tw: Tween = entry.get("tween", null) as Tween
		var node: Node3D = entry.get("node", null) as Node3D
		var target_pos: Vector3 = entry.get("target_pos", Vector3.ZERO) as Vector3
		if tw != null and is_instance_valid(tw) and tw.is_valid():
			tw.kill()
		if node != null and is_instance_valid(node):
			node.position = target_pos
	_active_entries.clear()


func is_animating() -> bool:
	_prune_finished()
	return not _active_entries.is_empty()


func get_active_count() -> int:
	_prune_finished()
	return _active_entries.size()


func _register_tween(tw: Tween, node: Node3D, target_pos: Vector3) -> void:
	var entry: Dictionary = {"tween": tw, "node": node, "target_pos": target_pos}
	_active_entries.append(entry)
	tw.finished.connect(func() -> void: _active_entries.erase(entry))


func _cancel_for_node(node: Node3D) -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in _active_entries:
		var entry_node: Node3D = entry.get("node", null) as Node3D
		var tw: Tween = entry.get("tween", null) as Tween
		if entry_node == node:
			if tw != null and is_instance_valid(tw) and tw.is_valid():
				tw.kill()
		elif tw != null and is_instance_valid(tw) and tw.is_valid():
			kept.append(entry)
	_active_entries = kept


func _prune_finished() -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in _active_entries:
		var tw: Tween = entry.get("tween", null) as Tween
		if tw != null and is_instance_valid(tw) and tw.is_valid():
			kept.append(entry)
	_active_entries = kept
