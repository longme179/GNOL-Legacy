class_name TelegraphOverlay3D
extends Node3D
## TelegraphOverlay3D — batched 3-MultiMeshInstance3D gl_compatibility telegraphs & Tab focus dimming (P1-T4/P4-T2).

const BASE_TILE_ALPHA: float = 0.42
const BASE_BORDER_ALPHA: float = 0.85
const DIM_ALPHA_FACTOR: float = 0.25
const TILE_Y_OFFSET: float = 0.025
const LABEL_Y_OFFSET: float = 1.85

var _focused_actor_id: StringName = &""
var _actor_groups: Dictionary = {}
var _shared_plane_mesh: PlaneMesh = null
var _shared_arrow_mesh: BoxMesh = null
var _shared_edge_mesh: BoxMesh = null
var _shared_mat: StandardMaterial3D = null
var _tiles_mm: MultiMeshInstance3D = null
var _arrows_mm: MultiMeshInstance3D = null
var _edges_mm: MultiMeshInstance3D = null


func _ready() -> void:
	_ensure_meshes()


func clear_telegraphs() -> void:
	_actor_groups.clear()
	_tiles_mm = null
	_arrows_mm = null
	_edges_mm = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func render_telegraphs(grid: TacticalGrid, actors: Dictionary, locked_intents: Array[Dictionary]) -> void:
	clear_telegraphs()
	_ensure_meshes()
	if grid == null:
		return

	var tile_items: Array[Dictionary] = []
	var arrow_items: Array[Dictionary] = []
	var edge_items: Array[Dictionary] = []

	for idx: int in range(locked_intents.size()):
		var intent: Dictionary = locked_intents[idx]
		var actor_id: StringName = StringName(str(intent.get("actor_id", "")))
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_id)
		if actor == null or not actor.alive:
			continue
		var order_idx: int = int(intent.get("order_index", idx + 1))
		_collect_actor_telegraph(grid, actor, intent, order_idx, idx, tile_items, arrow_items, edge_items)

	_tiles_mm = _build_mm_node("TelegraphTilesMM", _shared_plane_mesh, tile_items)
	_arrows_mm = _build_mm_node("TelegraphArrowsMM", _shared_arrow_mesh, arrow_items)
	_edges_mm = _build_mm_node("TelegraphEdgesMM", _shared_edge_mesh, edge_items)
	set_focused_actor(_focused_actor_id)


func set_focused_actor(actor_id: StringName) -> void:
	_focused_actor_id = actor_id
	var has_focus: bool = actor_id != &"" and _actor_groups.has(actor_id)
	for aid: Variant in _actor_groups.keys():
		var group: Dictionary = _actor_groups[aid] as Dictionary
		var mult: float = 1.0 if (not has_focus or (aid as StringName) == actor_id) else DIM_ALPHA_FACTOR
		group["current_alpha"] = BASE_TILE_ALPHA * mult
		_apply_mm_group_mult(_tiles_mm, group.get("tile_entries", []) as Array, mult)
		_apply_mm_group_mult(_arrows_mm, group.get("arrow_entries", []) as Array, mult)
		_apply_mm_group_mult(_edges_mm, group.get("edge_entries", []) as Array, mult)
		for lbl_var: Variant in group.get("labels", []) as Array:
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
	var entries: Array = group.get("tile_entries", []) as Array
	if entries.is_empty():
		return 0.0
	return float(group.get("current_alpha", BASE_TILE_ALPHA))


func get_tile_count_for_actor(actor_id: StringName) -> int:
	if not _actor_groups.has(actor_id):
		return 0
	var group: Dictionary = _actor_groups[actor_id] as Dictionary
	return int(group.get("tile_count", 0))


func _collect_actor_telegraph(
	grid: TacticalGrid,
	actor: CombatActorState,
	intent: Dictionary,
	order_idx: int,
	layer_idx: int,
	tile_items: Array[Dictionary],
	arrow_items: Array[Dictionary],
	edge_items: Array[Dictionary]
) -> void:
	var family: StringName = StringName(str(intent.get("intent_family", "MELEE_CLEAVE")))
	var base_color: Color = EnemyIntentResolver.get_family_color(family)
	var cells: Array[Vector2i] = EnemyIntentResolver.resolve_current_target_cells(grid, actor, intent)
	var y_pos: float = TILE_Y_OFFSET + float(layer_idx) * 0.002
	var push_dist: int = int(intent.get("push_distance", 0))
	var lock_mode: StringName = StringName(str(intent.get("lock_mode", "ACTOR_RELATIVE")))
	var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)

	var tile_entries: Array[Dictionary] = []
	var arrow_entries: Array[Dictionary] = []
	var edge_entries: Array[Dictionary] = []

	for c: Vector2i in cells:
		var t_col: Color = Color(base_color.r, base_color.g, base_color.b, BASE_TILE_ALPHA)
		var t_idx: int = tile_items.size()
		tile_items.append({"xform": Transform3D(Basis.IDENTITY, GridCoords.cell_to_world(c, y_pos)), "color": t_col})
		tile_entries.append({"idx": t_idx, "color": t_col})

		var indicator_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(c - actor.cell) if lock_mode == &"ACTOR_RING" else dir
		if push_dist > 0 or family == &"LINEAR_CHARGE" or family == &"GRAPPLING_FORCE" or family == &"REACTIVE_STANCE":
			var light_col: Color = base_color.lightened(0.25)
			var i_col: Color = Color(light_col.r, light_col.g, light_col.b, BASE_BORDER_ALPHA)
			var yaw: float = atan2(float(indicator_dir.x), float(indicator_dir.y))
			var i_xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw), GridCoords.cell_to_world(c, y_pos + 0.005))
			if family == &"REACTIVE_STANCE":
				var e_idx: int = edge_items.size()
				edge_items.append({"xform": i_xform, "color": i_col})
				edge_entries.append({"idx": e_idx, "color": i_col})
			else:
				var a_idx: int = arrow_items.size()
				arrow_items.append({"xform": i_xform, "color": i_col})
				arrow_entries.append({"idx": a_idx, "color": i_col})

	var badge: Label3D = Label3D.new()
	badge.name = "OrderBadge_" + String(actor.actor_id)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.no_depth_test = true
	badge.pixel_size = 0.012
	badge.font_size = 28
	badge.outline_size = 6
	badge.modulate = base_color.lightened(0.35)
	var is_stag: bool = actor.has_status("staggered")
	badge.text = _format_order_badge(order_idx, is_stag)
	badge.position = GridCoords.cell_to_world(actor.cell, LABEL_Y_OFFSET + 0.42)
	badge.visible = is_stag
	add_child(badge)

	_actor_groups[actor.actor_id] = {
		"tile_entries": tile_entries,
		"arrow_entries": arrow_entries,
		"edge_entries": edge_entries,
		"labels": [badge],
		"tile_count": cells.size(),
	}


func _build_mm_node(node_name: String, mesh: Mesh, items: Array[Dictionary]) -> MultiMeshInstance3D:
	if items.is_empty():
		return null
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i: int in range(items.size()):
		var item: Dictionary = items[i]
		mm.set_instance_transform(i, item["xform"] as Transform3D)
		mm.set_instance_color(i, item["color"] as Color)
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = _shared_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst


func _apply_mm_group_mult(inst: MultiMeshInstance3D, entries: Array, mult: float) -> void:
	if inst == null or inst.multimesh == null:
		return
	var mm: MultiMesh = inst.multimesh
	for entry_var: Variant in entries:
		var entry: Dictionary = entry_var as Dictionary
		var idx: int = int(entry["idx"])
		var base_col: Color = entry["color"] as Color
		mm.set_instance_color(idx, Color(base_col.r, base_col.g, base_col.b, base_col.a * mult))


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
	if _shared_mat == null:
		_shared_mat = StandardMaterial3D.new()
		_shared_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_mat.vertex_color_use_as_albedo = true
		_shared_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
