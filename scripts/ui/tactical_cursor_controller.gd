class_name TacticalCursorController
extends Node3D
## TacticalCursorController — Zero-Mouse Tab/Shift+Tab enemy telegraph inspector (P1-T5).

const CURSOR_Y_OFFSET: float = 0.04

var grid: TacticalGrid = null
var actors: Dictionary = {}
var locked_intents: Array[Dictionary] = []
var enemy_defs: Dictionary = {}
var telegraph_overlay: TelegraphOverlay3D = null
var readout_bar: TelegraphReadoutBar = null

var _focused_index: int = -1
var _focused_actor_id: StringName = &""
var _last_readout: Dictionary = {}
var _cursor_mesh: MeshInstance3D = null

func _ready() -> void:
	_ensure_cursor_mesh()

func _unhandled_input(event: InputEvent) -> void:
	var gs_tc: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs_tc != null and (bool(gs_tc.call("is_paused")) or bool(gs_tc.call("has_open_modals"))): return
	if locked_intents.is_empty():
		return
	if InputMap.has_action(&"target_next") and event.is_action_pressed(&"target_next", false):
		var backward: bool = (event is InputEventKey) and (event as InputEventKey).shift_pressed
		cycle_target(-1 if backward else 1)
		_mark_input_handled()
		return
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_TAB:
			cycle_target(-1 if key_ev.shift_pressed else 1)
			_mark_input_handled()

func bind_context(
	p_grid: TacticalGrid,
	p_actors: Dictionary,
	p_locked_intents: Array[Dictionary],
	p_enemy_defs: Dictionary = {},
	p_overlay: TelegraphOverlay3D = null,
	p_readout_bar: TelegraphReadoutBar = null
) -> void:
	grid = p_grid
	actors = p_actors
	locked_intents = p_locked_intents.duplicate(true)
	enemy_defs = p_enemy_defs
	telegraph_overlay = p_overlay
	readout_bar = p_readout_bar
	_focused_index = -1
	_focused_actor_id = &""
	_last_readout = {}
	if telegraph_overlay != null:
		telegraph_overlay.set_focused_actor(&"")
	if readout_bar != null:
		readout_bar.clear_readout()
	if _cursor_mesh != null:
		_cursor_mesh.visible = false

func cycle_target(step: int = 1) -> Dictionary:
	var ordered: Array[Dictionary] = _get_ordered_living_intents()
	if ordered.is_empty():
		clear_focus()
		return {}
	if _focused_index < 0 or _focused_index >= ordered.size():
		_focused_index = 0 if step >= 0 else ordered.size() - 1
	else:
		_focused_index = posmod(_focused_index + step, ordered.size())
	return _apply_focus(ordered[_focused_index], _focused_index + 1, ordered.size())

func focus_index(index_zero_based: int) -> Dictionary:
	var ordered: Array[Dictionary] = _get_ordered_living_intents()
	if ordered.is_empty() or index_zero_based < 0 or index_zero_based >= ordered.size():
		clear_focus()
		return {}
	_focused_index = index_zero_based
	return _apply_focus(ordered[_focused_index], _focused_index + 1, ordered.size())

func clear_focus() -> void:
	_focused_index = -1
	_focused_actor_id = &""
	_last_readout = {}
	if _cursor_mesh != null:
		_cursor_mesh.visible = false
	if telegraph_overlay != null:
		telegraph_overlay.set_focused_actor(&"")
	if readout_bar != null:
		readout_bar.clear_readout()
	_emit_target_changed(&"", {})

func get_focused_actor_id() -> StringName:
	return _focused_actor_id

func get_current_readout() -> Dictionary:
	return _last_readout.duplicate(true)

func build_readout_data(intent: Dictionary, index_one_based: int, total_count: int) -> Dictionary:
	var actor_id: StringName = StringName(str(intent.get("actor_id", "")))
	var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_id)
	var edef: Dictionary = _lookup_enemy_def(actor, String(actor_id))
	var enemy_name_key: StringName = StringName(str(edef.get("name_key", "ENEMY_RUIN_BEETLE_NAME")))
	var target_cells: Array[Vector2i] = EnemyIntentResolver.resolve_current_target_cells(grid, actor, intent)
	var slam_info: Dictionary = _predict_slam_risk(actor, intent, target_cells)

	return {
		"actor_id": actor_id,
		"enemy_name_key": enemy_name_key,
		"intent_name_key": StringName(str(intent.get("name_key", ""))),
		"intent_family": StringName(str(intent.get("intent_family", "MELEE_CLEAVE"))),
		"lock_mode": StringName(str(intent.get("lock_mode", "ACTOR_RELATIVE"))),
		"damage": int(intent.get("damage", 0)),
		"push_distance": int(intent.get("push_distance", 0)),
		"slam_risk": bool(slam_info.get("slam_risk", false)),
		"slam_cell": slam_info.get("slam_cell", Vector2i.ZERO),
		"index": index_one_based,
		"total": total_count,
		"hp": actor.hp if actor != null else 0,
		"max_hp": actor.max_hp if actor != null else 0,
		"facing": actor.facing if actor != null else GridCoords.DIR_SOUTH,
		"staggered": actor.has_status("staggered") if actor != null else false,
		"target_cells": target_cells,
	}

func _apply_focus(intent: Dictionary, index_one_based: int, total_count: int) -> Dictionary:
	var actor_id: StringName = StringName(str(intent.get("actor_id", "")))
	_focused_actor_id = actor_id
	_last_readout = build_readout_data(intent, index_one_based, total_count)
	var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_id)
	if actor != null:
		_ensure_cursor_mesh()
		_cursor_mesh.position = GridCoords.cell_to_world(actor.cell, CURSOR_Y_OFFSET)
		_cursor_mesh.visible = true
	if telegraph_overlay != null:
		telegraph_overlay.set_focused_actor(actor_id)
	if readout_bar != null:
		readout_bar.update_readout(_last_readout)
	_emit_target_changed(actor_id, _last_readout)
	return _last_readout

func _get_ordered_living_intents() -> Array[Dictionary]:
	var ordered: Array[Dictionary] = []
	for item: Dictionary in locked_intents:
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(str(item.get("actor_id", ""))))
		if actor != null and actor.alive:
			ordered.append(item)
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa: int = int(a.get("order_index", 0))
		var ob: int = int(b.get("order_index", 0))
		return oa < ob if oa != ob else str(a.get("actor_id", "")) < str(b.get("actor_id", ""))
	)
	return ordered

func _predict_slam_risk(actor: CombatActorState, intent: Dictionary, target_cells: Array[Vector2i]) -> Dictionary:
	if grid == null or actor == null or not actor.alive:
		return {"slam_risk": false, "slam_cell": Vector2i.ZERO}
	var family: StringName = StringName(str(intent.get("intent_family", "MELEE_CLEAVE")))
	var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)
	var push_dist: int = int(intent.get("push_distance", 0))
	var lock_mode: StringName = StringName(str(intent.get("lock_mode", "ACTOR_RELATIVE")))
	if family == &"LINEAR_CHARGE":
		for s: int in range(1, maxi(1, int(intent.get("charge_range", 4))) + 1):
			var c: Vector2i = actor.cell + dir * s
			var t: TileState = grid.get_tile(c)
			if t == null or TileState.BLOCKING_TERRAINS.has(t.base_terrain):
				return {"slam_risk": true, "slam_cell": c}
			if grid.get_occupant(c) != &"":
				return _check_push_slam(c, dir, maxi(1, push_dist))
		return {"slam_risk": false, "slam_cell": Vector2i.ZERO}
	if push_dist > 0:
		for c: Vector2i in target_cells:
			if grid.get_occupant(c) == &"":
				continue
			var push_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(c - actor.cell) if lock_mode == &"ACTOR_RING" else dir
			if String(intent.get("displacement_mode", "")) == "PULL":
				push_dir = -EnemyIntentResolver.normalize_cardinal(c - actor.cell)
			var res: Dictionary = _check_push_slam(c, push_dir, push_dist)
			if bool(res.get("slam_risk", false)):
				return res
	return {"slam_risk": false, "slam_cell": Vector2i.ZERO}

func _check_push_slam(origin_cell: Vector2i, push_dir: Vector2i, dist: int) -> Dictionary:
	for s: int in range(1, dist + 1):
		var c_next: Vector2i = origin_cell + push_dir * s
		if not grid.in_bounds(c_next):
			return {"slam_risk": true, "slam_cell": c_next}
		var t: TileState = grid.get_tile(c_next)
		if t == null or TileState.BLOCKING_TERRAINS.has(t.base_terrain) or t.is_hazard_pit() or grid.get_occupant(c_next) != &"":
			return {"slam_risk": true, "slam_cell": c_next}
	return {"slam_risk": false, "slam_cell": Vector2i.ZERO}

func _lookup_enemy_def(actor: CombatActorState, def_id: String) -> Dictionary:
	if enemy_defs.has(def_id):
		return enemy_defs[def_id] as Dictionary
	if actor != null:
		for tag: String in actor.tags:
			if enemy_defs.has(tag):
				return enemy_defs[tag] as Dictionary
	for key: Variant in enemy_defs.keys():
		if def_id.begins_with(str(key)):
			return enemy_defs[key] as Dictionary
	return {}

func _emit_target_changed(actor_id: StringName, readout: Dictionary) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var bus: Node = tree.root.get_node_or_null("EventBus")
	if bus != null and bus.has_signal("tactical_target_changed"):
		bus.emit_signal("tactical_target_changed", actor_id, readout)

func _mark_input_handled() -> void:
	if is_inside_tree() and get_viewport() != null:
		get_viewport().set_input_as_handled()

func _ensure_cursor_mesh() -> void:
	if _cursor_mesh != null:
		return
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(0.96, 0.96)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.92, 0.45, 0.55)
	_cursor_mesh = MeshInstance3D.new()
	_cursor_mesh.name = "CursorHighlight"
	_cursor_mesh.mesh = plane
	_cursor_mesh.material_override = mat
	_cursor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cursor_mesh.visible = false
	add_child(_cursor_mesh)
