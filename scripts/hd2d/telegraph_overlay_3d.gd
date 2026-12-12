class_name TelegraphOverlay3D
extends Node3D
## TelegraphOverlay3D — gl_compatibility-safe 3D tile telegraphs, push indicators, [1]..[N] badges, and Tab focus dimming (P1-T4).

const BASE_TILE_ALPHA: float = 0.42
const BASE_BORDER_ALPHA: float = 0.85
const DIM_ALPHA_FACTOR: float = 0.25
const TILE_Y_OFFSET: float = 0.025
const LABEL_Y_OFFSET: float = 1.85

var _focused_actor_id: StringName = &""
var _actor_groups: Dictionary = {} # StringName -> Dictionary
var _shared_plane_mesh: PlaneMesh = null
var _shared_arrow_mesh: BoxMesh = null
var _shared_edge_mesh: BoxMesh = null


func _ready() -> void:
	_ensure_meshes()


func clear_telegraphs() -> void:
	_actor_groups.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func render_telegraphs(
	grid: TacticalGrid,
	actors: Dictionary,
	locked_intents: Array[Dictionary]
) -> void:
	clear_telegraphs()
	_ensure_meshes()
	if grid == null:
		return

	for idx: int in range(locked_intents.size()):
		var intent: Dictionary = locked_intents[idx]
		var actor_id: StringName = StringName(str(intent.get("actor_id", "")))
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_id)
		if actor == null or not actor.alive:
			continue
		var order_idx: int = int(intent.get("order_index", idx + 1))
		_build_actor_telegraph(grid, actor, intent, order_idx, idx)

	set_focused_actor(_focused_actor_id)


func set_focused_actor(actor_id: StringName) -> void:
	_focused_actor_id = actor_id
	var has_focus: bool = actor_id != &"" and _actor_groups.has(actor_id)
	for aid: Variant in _actor_groups.keys():
		var group: Dictionary = _actor_groups[aid] as Dictionary
		var mult: float = 1.0 if (not has_focus or (aid as StringName) == actor_id) else DIM_ALPHA_FACTOR
		var mats: Array = group.get("materials", []) as Array
		var base_alphas: Array = group.get("base_alphas", []) as Array
		for i: int in range(mats.size()):
			var mat: StandardMaterial3D = mats[i] as StandardMaterial3D
			var base_a: float = float(base_alphas[i])
			var c: Color = mat.albedo_color
			c.a = base_a * mult
			mat.albedo_color = c
		var labels: Array = group.get("labels", []) as Array
		for lbl_var: Variant in labels:
			var lbl: Label3D = lbl_var as Label3D
			var lc: Color = lbl.modulate
			lc.a = mult
			lbl.modulate = lc


func get_focused_actor() -> StringName:
	return _focused_actor_id


func get_rendered_count() -> int:
	return _actor_groups.size()


func get_actor_group_alpha(actor_id: StringName) -> float:
	if not _actor_groups.has(actor_id):
		return 0.0
	var group: Dictionary = _actor_groups[actor_id] as Dictionary
	var mats: Array = group.get("materials", []) as Array
	if mats.is_empty():
		return 0.0
	return (mats[0] as StandardMaterial3D).albedo_color.a


func get_tile_count_for_actor(actor_id: StringName) -> int:
	if not _actor_groups.has(actor_id):
		return 0
	var group: Dictionary = _actor_groups[actor_id] as Dictionary
	return int(group.get("tile_count", 0))


func _build_actor_telegraph(
	grid: TacticalGrid,
	actor: CombatActorState,
	intent: Dictionary,
	order_idx: int,
	layer_idx: int
) -> void:
	var family: StringName = StringName(str(intent.get("intent_family", "MELEE_CLEAVE")))
	var base_color: Color = EnemyIntentResolver.get_family_color(family)
	var cells: Array[Vector2i] = EnemyIntentResolver.resolve_current_target_cells(grid, actor, intent)
	var group_root: Node3D = Node3D.new()
	group_root.name = "Telegraph_" + String(actor.actor_id)
	add_child(group_root)

	var mats: Array[StandardMaterial3D] = []
	var base_alphas: Array[float] = []
	var labels: Array[Label3D] = []
	var y_pos: float = TILE_Y_OFFSET + float(layer_idx) * 0.002

	var push_dist: int = int(intent.get("push_distance", 0))
	var lock_mode: StringName = StringName(str(intent.get("lock_mode", "ACTOR_RELATIVE")))
	var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)

	for c: Vector2i in cells:
		var tile_mat: StandardMaterial3D = _make_telegraph_material(base_color, BASE_TILE_ALPHA)
		var tile_inst: MeshInstance3D = MeshInstance3D.new()
		tile_inst.mesh = _shared_plane_mesh
		tile_inst.material_override = tile_mat
		tile_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile_inst.position = GridCoords.cell_to_world(c, y_pos)
		group_root.add_child(tile_inst)
		mats.append(tile_mat)
		base_alphas.append(BASE_TILE_ALPHA)

		var indicator_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(c - actor.cell) if lock_mode == &"ACTOR_RING" else dir
		if push_dist > 0 or family == &"LINEAR_CHARGE" or family == &"GRAPPLING_FORCE" or family == &"REACTIVE_STANCE":
			var ind_mat: StandardMaterial3D = _make_telegraph_material(base_color.lightened(0.25), BASE_BORDER_ALPHA)
			var ind_inst: MeshInstance3D = MeshInstance3D.new()
			ind_inst.mesh = _shared_edge_mesh if family == &"REACTIVE_STANCE" else _shared_arrow_mesh
			ind_inst.material_override = ind_mat
			ind_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var yaw: float = atan2(float(indicator_dir.x), float(indicator_dir.y))
			ind_inst.rotation = Vector3(0.0, yaw, 0.0)
			ind_inst.position = GridCoords.cell_to_world(c, y_pos + 0.005)
			group_root.add_child(ind_inst)
			mats.append(ind_mat)
			base_alphas.append(BASE_BORDER_ALPHA)

	var badge: Label3D = Label3D.new()
	badge.name = "OrderBadge"
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.no_depth_test = true
	badge.pixel_size = 0.012
	badge.font_size = 28
	badge.outline_size = 6
	badge.modulate = base_color.lightened(0.35)
	badge.text = _format_order_badge(order_idx, actor.has_status("staggered"))
	badge.position = GridCoords.cell_to_world(actor.cell, LABEL_Y_OFFSET)
	group_root.add_child(badge)
	labels.append(badge)

	_actor_groups[actor.actor_id] = {
		"root": group_root,
		"materials": mats,
		"base_alphas": base_alphas,
		"labels": labels,
		"tile_count": cells.size(),
	}


func _format_order_badge(order_idx: int, staggered: bool) -> String:
	var helper: Node = get_tree().root.get_node_or_null("TranslationHelper") if is_inside_tree() else null
	var base_txt: String = "[%d]" % order_idx
	if helper != null and helper.has_method("t"):
		base_txt = str(helper.call("t", &"TELEGRAPH_ORDER_BADGE", {"order": order_idx}))
	if staggered:
		var stag_txt: String = "[STAGGERED]"
		if helper != null and helper.has_method("t"):
			stag_txt = str(helper.call("t", &"TELEGRAPH_STAGGERED_CANCELLED", {}))
		return "%s %s" % [base_txt, stag_txt]
	return base_txt


func _make_telegraph_material(color: Color, alpha: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _ensure_meshes() -> void:
	if _shared_plane_mesh == null:
		_shared_plane_mesh = PlaneMesh.new()
		_shared_plane_mesh.size = Vector2(0.86, 0.86)
	if _shared_arrow_mesh == null:
		_shared_arrow_mesh = BoxMesh.new()
		_shared_arrow_mesh.size = Vector3(0.14, 0.015, 0.52)
	if _shared_edge_mesh == null:
		_shared_edge_mesh = BoxMesh.new()
		_shared_edge_mesh.size = Vector3(0.76, 0.04, 0.14)
