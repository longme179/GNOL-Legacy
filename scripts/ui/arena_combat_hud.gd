class_name ArenaCombatHud
extends CanvasLayer
## ArenaCombatHud — Day-1 localized wave, HP, 6-skill bar, aim cursor & checksum panel (P1-T6).

var _lbl_wave: Label = null
var _lbl_hp: Label = null
var _lbl_skills: Label = null
var _lbl_status: Label = null
var _lbl_checksum: Label = null
var _ui_built: bool = false
var _aim_cursor: MeshInstance3D = null


func _ready() -> void:
	_ensure_ui()


func refresh(pipe: CombatTurnPipeline, aim_skill: StringName, aim_cell: Vector2i, status_message: String, move_used: bool = false) -> void:
	_ensure_ui()
	if pipe == null:
		return
	var player: CombatActorState = pipe.get_player()
	_lbl_wave.text = _t(&"WAVE_COUNTER", {"wave": pipe.wave_index, "total": ArenaWaveBuilder.MAX_WAVES})
	var tm: Node = get_node_or_null("/root/TurnManager")
	var is_move_used: bool = bool(tm.get("move_used_this_turn")) if tm != null else move_used
	var move_key: StringName = &"ARENA_MOVE_USED" if is_move_used else &"ARENA_MOVE_READY"
	if player != null:
		_lbl_hp.text = _t(&"ARENA_HP_LABEL", {"hp": player.hp, "max_hp": player.max_hp, "move_status": _t(move_key)})

	var sk_parts: PackedStringArray = PackedStringArray()
	for idx: int in range(PlayerSkillKit.SKILL_ORDER.size()):
		var sid: StringName = PlayerSkillKit.SKILL_ORDER[idx]
		var def: Dictionary = PlayerSkillKit.get_skill_def(sid)
		var sk_name: String = _t(def["name_key"] as StringName)
		var cd: int = PlayerSkillKit.get_cooldown_remaining(player, sid)
		if cd > 0:
			sk_parts.append(_t(&"SKILL_SLOT_CD", {"slot": idx + 1, "name": sk_name, "cd": cd}))
		else:
			sk_parts.append(_t(&"SKILL_SLOT_LABEL", {"slot": idx + 1, "name": sk_name}))
	_lbl_skills.text = " | ".join(sk_parts)

	if aim_skill != &"":
		var aim_def: Dictionary = PlayerSkillKit.get_skill_def(aim_skill)
		_lbl_status.text = _t(&"SKILL_AIM_PROMPT", {"skill": _t(aim_def["name_key"] as StringName), "x": aim_cell.x, "z": aim_cell.y})
	else:
		_lbl_status.text = status_message
	_lbl_checksum.text = _t(&"ARENA_CHECKSUM_LABEL", {"checksum": pipe.checksum_logger.get_checksum_hex().left(16)})


func update_aim_cursor(world_parent: Node3D, pipe: CombatTurnPipeline, aim_skill: StringName, aim_cell: Vector2i) -> void:
	if _aim_cursor == null and world_parent != null:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = Vector2(0.90, 0.90)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_aim_cursor = MeshInstance3D.new()
		_aim_cursor.name = "AimCursorMesh"
		_aim_cursor.mesh = plane
		_aim_cursor.material_override = mat
		_aim_cursor.visible = false
		world_parent.add_child(_aim_cursor)
	if _aim_cursor == null:
		return
	if aim_skill == &"":
		_aim_cursor.visible = false
		return
	var valid: bool = pipe != null and PlayerSkillKit.can_cast(pipe.grid, pipe.actors, pipe.get_player(), aim_skill, aim_cell)
	(_aim_cursor.material_override as StandardMaterial3D).albedo_color = Color(0.24, 0.94, 0.68, 0.55) if valid else Color(0.95, 0.30, 0.30, 0.55)
	_aim_cursor.position = GridCoords.cell_to_world(aim_cell, 0.045)
	_aim_cursor.visible = true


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
	return _lbl_status.text


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ArenaStatusPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 320.0
	panel.offset_right = -320.0
	panel.offset_top = 14.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.13, 0.88)
	style.border_color = Color(0.78, 0.64, 0.36, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)
	_lbl_wave = _make_label(vbox, 16, Color(0.99, 0.89, 0.62))
	_lbl_hp = _make_label(vbox, 14, Color(0.72, 0.94, 0.78))
	_lbl_skills = _make_label(vbox, 12, Color(0.88, 0.92, 0.98))
	_lbl_status = _make_label(vbox, 13, Color(0.98, 0.74, 0.44))
	_lbl_checksum = _make_label(vbox, 11, Color(0.70, 0.76, 0.84))


func _make_label(parent: Container, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


func _t(key: StringName, params: Dictionary = {}) -> String:
	var helper: Node = get_node_or_null("/root/TranslationHelper") if is_inside_tree() else null
	if helper != null and helper.has_method("t"):
		return str(helper.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)
