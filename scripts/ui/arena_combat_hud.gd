class_name ArenaCombatHud
extends CanvasLayer
## ArenaCombatHud — Minimal Core Keeper HP bar, Stardew 6-slot Skill Hotbar & Into the Breach aim preview (P1-T6 / v3.2).

var _ui: Dictionary = {}
var _ui_built: bool = false
var _aim_cursor: MeshInstance3D = null
var _push_cursor: MeshInstance3D = null


func _ready() -> void:
	_ensure_ui()


func refresh(pipe: CombatTurnPipeline, aim_skill: StringName, aim_cell: Vector2i, status_message: String, move_used: bool = false) -> void:
	_ensure_ui()
	if pipe == null:
		return
	var player: CombatActorState = pipe.get_player()
	var is_rift: bool = (get_parent() != null and get_parent().name.contains("Rift")) or pipe.wave_index > ArenaWaveBuilder.MAX_WAVES
	(_ui["lbl_wave"] as Label).text = "Floor %d" % pipe.wave_index if is_rift else _t(&"WAVE_COUNTER", {"wave": pipe.wave_index, "total": ArenaWaveBuilder.MAX_WAVES})
	var tm: Node = get_node_or_null("/root/TurnManager")
	var is_move_used: bool = bool(tm.get("move_used_this_turn")) if tm != null else move_used
	var lbl_move: Label = _ui["lbl_move"] as Label
	lbl_move.text = "○ Move Used" if is_move_used else "● Move Ready"
	lbl_move.add_theme_color_override("font_color", Color(0.62, 0.65, 0.72) if is_move_used else Color(0.54, 0.94, 0.70))

	if player != null:
		var hp_bar: ProgressBar = _ui["hp_bar"] as ProgressBar
		hp_bar.max_value = maxf(1.0, float(player.max_hp))
		hp_bar.value = clampf(float(player.hp), 0.0, float(player.max_hp))
		(_ui["lbl_hp"] as Label).text = "%d/%d HP" % [player.hp, player.max_hp]

	var slot_panels: Array = _ui["slot_panels"] as Array
	var slot_labels: Array = _ui["slot_labels"] as Array
	var sk_parts: PackedStringArray = PackedStringArray()
	for idx: int in range(PlayerSkillKit.SKILL_ORDER.size()):
		var sid: StringName = PlayerSkillKit.SKILL_ORDER[idx]
		var def: Dictionary = PlayerSkillKit.get_skill_def(sid)
		var sk_name: String = _t(def["name_key"] as StringName)
		var short_nm: String = str(ArenaCombatHudView.SHORT_NAMES.get(sid, sk_name.left(6)))
		var cd: int = PlayerSkillKit.get_cooldown_remaining(player, sid)
		var is_aim: bool = aim_skill == sid
		var sp: PanelContainer = slot_panels[idx] as PanelContainer
		var sl: Label = slot_labels[idx] as Label
		if cd > 0:
			sk_parts.append(_t(&"SKILL_SLOT_CD", {"slot": idx + 1, "name": sk_name, "cd": cd}))
			sl.text = "[%d] %s\nCD %d" % [idx + 1, short_nm, cd]
			sl.add_theme_color_override("font_color", Color(0.52, 0.54, 0.60))
			sp.add_theme_stylebox_override("panel", ArenaCombatHudView.make_box(Color(0.09, 0.08, 0.12, 0.85), Color(0.30, 0.28, 0.36, 0.65), 1, 4.0))
		else:
			sk_parts.append(_t(&"SKILL_SLOT_LABEL", {"slot": idx + 1, "name": sk_name}))
			sl.text = "[%d]\n%s" % [idx + 1, short_nm]
			sl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62) if is_aim else Color(0.92, 0.93, 0.96))
			var bg_c: Color = Color(0.28, 0.22, 0.12, 0.96) if is_aim else Color(0.13, 0.11, 0.18, 0.90)
			var bd_c: Color = Color(1.0, 0.84, 0.34, 1.0) if is_aim else Color(0.54, 0.46, 0.34, 0.78)
			sp.add_theme_stylebox_override("panel", ArenaCombatHudView.make_box(bg_c, bd_c, 2 if is_aim else 1, 4.0))
	(_ui["lbl_skills"] as Label).text = " | ".join(sk_parts)

	# Slot 7: Quick Tactical Potion [Q]
	var gs: Node = get_node_or_null("/root/GameState")
	var pot_cnt: int = _count_potions(gs)
	var pot_lbl: Label = slot_labels[PlayerSkillKit.SKILL_ORDER.size()] as Label
	var pot_pan: PanelContainer = slot_panels[PlayerSkillKit.SKILL_ORDER.size()] as PanelContainer
	pot_lbl.text = "[Q] Pot\nx%d" % pot_cnt if pot_cnt > 0 else "[Q]\nPot (0)"
	pot_lbl.add_theme_color_override("font_color", Color(0.58, 0.92, 0.96) if pot_cnt > 0 else Color(0.48, 0.50, 0.56))
	pot_pan.add_theme_stylebox_override("panel", ArenaCombatHudView.make_box(Color(0.09, 0.12, 0.16, 0.88), Color(0.36, 0.66, 0.74, 0.72) if pot_cnt > 0 else Color(0.28, 0.28, 0.34, 0.55), 1, 4.0))

	var lbl_status: Label = _ui["lbl_status"] as Label
	var status_panel: PanelContainer = _ui["status_panel"] as PanelContainer
	if aim_skill != &"":
		var aim_def: Dictionary = PlayerSkillKit.get_skill_def(aim_skill)
		var pred: Dictionary = ArenaCombatHudView.predict_aim_outcome(pipe, aim_skill, aim_cell)
		var extra: String = "  ·  " + str(pred["summary"]) if not str(pred["summary"]).is_empty() else ""
		lbl_status.text = "%s → (%d,%d)%s   [Enter] Cast  [Esc] Cancel" % [_t(aim_def["name_key"] as StringName), aim_cell.x, aim_cell.y, extra]
		status_panel.visible = true
	else:
		lbl_status.text = status_message
		status_panel.visible = not status_message.strip_edges().is_empty()
	(_ui["lbl_checksum"] as Label).text = _t(&"ARENA_CHECKSUM_LABEL", {"checksum": pipe.checksum_logger.get_checksum_hex().left(16)})


func update_aim_cursor(world_parent: Node3D, pipe: CombatTurnPipeline, aim_skill: StringName, aim_cell: Vector2i) -> void:
	if _aim_cursor == null and world_parent != null:
		_aim_cursor = _make_tile_cursor(world_parent, "AimCursorMesh", 0.90)
		_push_cursor = _make_tile_cursor(world_parent, "PushPreviewMesh", 0.72)
	if _aim_cursor == null:
		return
	if aim_skill == &"":
		_aim_cursor.visible = false
		if _push_cursor != null: _push_cursor.visible = false
		return
	var valid: bool = pipe != null and PlayerSkillKit.can_cast(pipe.grid, pipe.actors, pipe.get_player(), aim_skill, aim_cell)
	(_aim_cursor.material_override as StandardMaterial3D).albedo_color = Color(0.24, 0.94, 0.68, 0.58) if valid else Color(0.95, 0.30, 0.30, 0.55)
	_aim_cursor.position = GridCoords.cell_to_world(aim_cell, 0.048)
	_aim_cursor.visible = true
	if _push_cursor != null:
		var pred: Dictionary = ArenaCombatHudView.predict_aim_outcome(pipe, aim_skill, aim_cell)
		if valid and bool(pred.get("has_dest", false)):
			var is_slam: bool = bool(pred.get("is_slam", false))
			(_push_cursor.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.28, 0.20, 0.68) if is_slam else Color(1.0, 0.78, 0.22, 0.60)
			_push_cursor.position = GridCoords.cell_to_world(pred["dest_cell"] as Vector2i, 0.052)
			_push_cursor.visible = true
		else:
			_push_cursor.visible = false


static func _make_tile_cursor(world_parent: Node3D, node_name: String, sz: float) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(sz, sz)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = plane
	mi.material_override = mat
	mi.visible = false
	world_parent.add_child(mi)
	return mi


static func pick_initial_aim_cell(pipe: CombatTurnPipeline, player: CombatActorState, skill_id: StringName, focused_id: StringName) -> Vector2i:
	var max_rng: int = int(PlayerSkillKit.get_skill_def(skill_id).get("range", 1))
	if focused_id != &"":
		var focused: CombatActorState = DisplacementHazards.lookup_actor(pipe.actors, focused_id)
		if focused != null and focused.alive and GridCoords.manhattan_distance(player.cell, focused.cell) <= max_rng:
			return focused.cell
	var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(player.facing)
	for s: int in range(1, max_rng + 1):
		var c: Vector2i = player.cell + dir * s
		if pipe.grid.in_bounds(c) and pipe.grid.get_occupant(c) != &"":
			return c
	return GridCoords.clamp_to_bounds(player.cell + dir, Vector2i(pipe.grid.width, pipe.grid.height))


func get_status_text() -> String:
	_ensure_ui()
	return (_ui["lbl_status"] as Label).text


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	_ui = ArenaCombatHudView.build_ui(self)


func _count_potions(gs: Node) -> int:
	if gs == null or not (gs.get("meta_progression") is Dictionary):
		return 0
	var pots: Variant = (gs.get("meta_progression") as Dictionary).get("v3_potions", {})
	if not (pots is Dictionary):
		return 0
	var total: int = 0
	for v: Variant in (pots as Dictionary).values():
		total += maxi(0, int(v))
	return total


func _t(key: StringName, params: Dictionary = {}) -> String:
	var helper: Node = get_node_or_null("/root/TranslationHelper") if is_inside_tree() else null
	if helper != null and helper.has_method("t"):
		return str(helper.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)
