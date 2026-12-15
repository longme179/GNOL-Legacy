class_name ArenaCombatHudView
extends RefCounted
## ArenaCombatHudView — Core Keeper HP bar, Stardew-style bottom 6-slot hotbar & Into the Breach aim preview (v3.2).

const SHORT_NAMES: Dictionary = {
	&"skill_1": "Push",
	&"skill_2": "Bolt",
	&"skill_3": "Leap",
	&"skill_4": "Hook",
	&"skill_5": "Frost",
	&"skill_6": "Swap",
}


static func build_ui(host: CanvasLayer) -> Dictionary:
	var root: Control = Control.new()
	root.name = "CombatHudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(root)

	# Top-Left: Compact Core Keeper-style Vital Card (HP bar + Move pip + Wave)
	var vital_panel: PanelContainer = PanelContainer.new()
	vital_panel.name = "ArenaStatusPanel"
	vital_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vital_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	vital_panel.offset_left = 14.0
	vital_panel.offset_top = 48.0
	vital_panel.custom_minimum_size = Vector2(216.0, 0.0)
	vital_panel.add_theme_stylebox_override("panel", make_box(Color(0.08, 0.07, 0.12, 0.84), Color(0.76, 0.62, 0.38, 0.72), 1, 8.0))
	root.add_child(vital_panel)

	var v_box: VBoxContainer = VBoxContainer.new()
	v_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_box.add_theme_constant_override("separation", 4)
	vital_panel.add_child(v_box)

	var hp_row: HBoxContainer = HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 6)
	v_box.add_child(hp_row)

	UiIconHelper.add_icon(hp_row, "hp", 16.0)
	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(130.0, 14.0)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.16, 0.08, 0.10, 0.95); bg_sb.set_corner_radius_all(3)
	var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.84, 0.25, 0.30, 1.0); fill_sb.set_corner_radius_all(3)
	hp_bar.add_theme_stylebox_override("background", bg_sb)
	hp_bar.add_theme_stylebox_override("fill", fill_sb)
	hp_row.add_child(hp_bar)

	var lbl_hp: Label = make_lbl(hp_row, 12, Color(0.98, 0.94, 0.90), HORIZONTAL_ALIGNMENT_RIGHT)
	lbl_hp.custom_minimum_size = Vector2(56.0, 0.0)

	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_theme_constant_override("separation", 8)
	v_box.add_child(sub_row)
	UiIconHelper.add_icon(sub_row, "move", 14.0)
	var lbl_move: Label = make_lbl(sub_row, 11, Color(0.56, 0.95, 0.72), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lbl_wave: Label = make_lbl(sub_row, 11, Color(0.98, 0.88, 0.60), HORIZONTAL_ALIGNMENT_RIGHT)
	var lbl_checksum: Label = make_lbl(v_box, 10, Color(0.65, 0.70, 0.78), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_checksum.visible = false

	# Bottom-Center: Predictive Aim Strip (Hidden when empty) + Stardew/Core Keeper Skill Hotbar
	var bot_v: VBoxContainer = VBoxContainer.new()
	bot_v.name = "CombatBottomDock"
	bot_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_v.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot_v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bot_v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot_v.offset_bottom = -12.0
	bot_v.add_theme_constant_override("separation", 6)
	root.add_child(bot_v)

	var status_panel: PanelContainer = PanelContainer.new()
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_theme_stylebox_override("panel", make_box(Color(0.08, 0.07, 0.13, 0.90), Color(0.95, 0.76, 0.36, 0.85), 1, 6.0))
	status_panel.visible = false
	bot_v.add_child(status_panel)
	var lbl_status: Label = make_lbl(status_panel, 12, Color(0.99, 0.88, 0.56), HORIZONTAL_ALIGNMENT_CENTER)

	var hotbar_wrap: PanelContainer = PanelContainer.new()
	hotbar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar_wrap.add_theme_stylebox_override("panel", make_box(Color(0.07, 0.06, 0.11, 0.86), Color(0.76, 0.62, 0.36, 0.78), 1, 6.0))
	bot_v.add_child(hotbar_wrap)

	var slot_row: HBoxContainer = HBoxContainer.new()
	slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_row.add_theme_constant_override("separation", 5)
	hotbar_wrap.add_child(slot_row)

	var slot_panels: Array[PanelContainer] = []
	var slot_labels: Array[Label] = []
	for i: int in range(PlayerSkillKit.SKILL_ORDER.size() + 1):
		var sp: PanelContainer = PanelContainer.new()
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.custom_minimum_size = Vector2(76.0, 40.0)
		sp.add_theme_stylebox_override("panel", make_box(Color(0.13, 0.11, 0.18, 0.92), Color(0.45, 0.40, 0.52, 0.80), 1, 4.0))
		slot_row.add_child(sp)
		var sl: Label = make_lbl(sp, 11, Color(0.92, 0.93, 0.96), HORIZONTAL_ALIGNMENT_CENTER)
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_panels.append(sp)
		slot_labels.append(sl)

	var lbl_skills: Label = make_lbl(bot_v, 10, Color(0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	lbl_skills.visible = false
	return {
		"hp_bar": hp_bar, "lbl_hp": lbl_hp, "lbl_move": lbl_move, "lbl_wave": lbl_wave,
		"lbl_checksum": lbl_checksum, "status_panel": status_panel, "lbl_status": lbl_status,
		"slot_panels": slot_panels, "slot_labels": slot_labels, "lbl_skills": lbl_skills,
	}


static func predict_aim_outcome(pipe: CombatTurnPipeline, aim_skill: StringName, aim_cell: Vector2i) -> Dictionary:
	var res: Dictionary = {"summary": "", "dest_cell": aim_cell, "has_dest": false, "is_slam": false}
	if pipe == null or aim_skill == &"":
		return res
	var player: CombatActorState = pipe.get_player()
	if player == null:
		return res
	var def: Dictionary = PlayerSkillKit.get_skill_def(aim_skill)
	var verb: StringName = def.get("verb", &"") as StringName
	var dmg: int = int(def.get("damage", 0))
	var occ_id: StringName = pipe.grid.get_occupant(aim_cell)
	var occ: CombatActorState = DisplacementHazards.lookup_actor(pipe.actors, occ_id) if occ_id != &"" else null
	var notes: Array[String] = []
	if dmg > 0:
		notes.append("%d DMG" % dmg)
	if verb == &"PUSH" and occ != null and occ.alive:
		var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(aim_cell - player.cell)
		var push_d: int = int(def.get("push_distance", 2))
		var cur: Vector2i = aim_cell
		for _s: int in range(push_d):
			var nxt: Vector2i = cur + dir
			if not pipe.grid.in_bounds(nxt):
				res["is_slam"] = true; notes.append("WALL SLAM +2"); break
			var tile: TileState = pipe.grid.get_tile(nxt)
			if tile != null and tile.is_hazard_pit():
				cur = nxt; res["is_slam"] = true; notes.append("CHASM KO!"); break
			if tile == null or not tile.is_walkable(occ.is_flying()) or pipe.grid.get_occupant(nxt) != &"":
				res["is_slam"] = true; notes.append("COLLISION +2"); break
			cur = nxt
		res["dest_cell"] = cur
		res["has_dest"] = cur != aim_cell or bool(res["is_slam"])
		notes.insert(0, "Push %s" % GridCoords.facing_to_label(dir))
	elif verb == &"PULL" and occ != null and occ.alive:
		var pdir: Vector2i = EnemyIntentResolver.normalize_cardinal(player.cell - aim_cell)
		var dest: Vector2i = GridCoords.clamp_to_bounds(aim_cell + pdir * 2, Vector2i(pipe.grid.width, pipe.grid.height))
		res["dest_cell"] = dest; res["has_dest"] = true; notes.append("Pull %s" % GridCoords.facing_to_label(pdir))
	elif verb == &"LIGHTNING":
		var t: TileState = pipe.grid.get_tile(aim_cell)
		if t != null and (t.base_terrain == &"shallow_water" or t.base_terrain == &"deep_water"):
			res["is_slam"] = true; notes.append("WATER CHAIN!")
	elif verb == &"FROST":
		notes.append("Freeze Tile")
	elif verb == &"SWAP" and occ != null:
		res["dest_cell"] = player.cell; res["has_dest"] = true; notes.append("Swap Positions")
	elif verb == &"VAULT":
		var vdir: Vector2i = EnemyIntentResolver.normalize_cardinal(aim_cell - player.cell)
		res["dest_cell"] = aim_cell + vdir; res["has_dest"] = true; notes.append("Vault Over")
	res["summary"] = " · ".join(notes)
	return res


static func make_box(bg: Color, border: Color, bw: int, pad: float) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(5); s.set_content_margin_all(pad)
	return s


static func make_lbl(parent: Node, fsize: int, col: Color, align: HorizontalAlignment) -> Label:
	var l: Label = Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
