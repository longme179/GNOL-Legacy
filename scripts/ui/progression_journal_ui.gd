class_name ProgressionJournalUI
extends CanvasLayer
## ProgressionJournalUI — [J] 4-tab Progression Journal: Milestones & Mine Elevators, Skill Trees, World Tiers & NPCs (v4.2.0).

signal closed()
signal elevator_warp_requested(target_floor: int)

const TABS: Array[String] = ["Milestones & Elevators", "Skill Trees", "World Tiers", "Guild NPCs"]

var _state: ProgressionState = null
var _skills: SkillMasterySystem = null
var _spawner: WorldSpawner2D = null
var _tab_idx: int = 0
var _tab_btns: Array[Button] = []
var _content_box: VBoxContainer = null
var _sub_lbl: Label = null


func setup(p_state: ProgressionState, p_skills: SkillMasterySystem, p_spawner: WorldSpawner2D) -> void:
	_state = p_state
	_skills = p_skills
	_spawner = p_spawner


func _ready() -> void:
	layer = 34
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_ESCAPE or kc == KEY_J:
			get_viewport().set_input_as_handled()
			close_ui()


func toggle_open() -> void:
	if visible: close_ui()
	else: open_ui()


func open_ui(tab_index: int = -1) -> void:
	if tab_index >= 0:
		_tab_idx = clampi(tab_index, 0, TABS.size() - 1)
	visible = true
	refresh()


func close_ui() -> void:
	visible = false
	closed.emit()


func refresh() -> void:
	if not visible or _content_box == null:
		return
	for i: int in range(_tab_btns.size()):
		_tab_btns[i].disabled = (i == _tab_idx)
	for ch: Node in _content_box.get_children():
		ch.queue_free()
	if _state == null:
		return
	_sub_lbl.text = "Bosses Slain: %d/5  |  Heart Crystals: %d/%d (+%d HP)  |  Starlight: %d/%d (+%d MP)  |  Elevator Max: F%d" % [
		_state.bosses_defeated.size(), _state.heart_crystals_used, ProgressionState.HEART_CRYSTAL_CAP, _state.get_perm_hp_bonus(),
		_state.mana_crystals_used, ProgressionState.STARLIGHT_CRYSTAL_CAP, _state.get_perm_mana_bonus(), _state.mine_elevator_max
	]
	match _tab_idx:
		0: _build_milestones_tab()
		1: _build_skills_tab()
		2: _build_tiers_tab()
		3: _build_npcs_tab()


func _build_milestones_tab() -> void:
	var elev_card: VBoxContainer = _make_card("Mine Shaft Elevator Checkpoints (1-Click Fast Travel)")
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8); row.add_theme_constant_override("v_separation", 6)
	elev_card.add_child(row)
	for fl: int in _state.get_unlocked_elevators():
		var b: Button = Button.new()
		b.text = "Warp: Surface" if fl == 0 else "Warp: Mine F%d" % fl
		b.custom_minimum_size = Vector2(126, 32)
		var target_f: int = fl
		b.pressed.connect(func() -> void:
			close_ui()
			elevator_warp_requested.emit(target_f)
		)
		row.add_child(b)
	var ec_txt: String = "ECLIPSE AWAKENING: ACTIVE — Astral Archive Wyrm & Hardmode Loot Unlocked!" if _state.eclipse_awakened else "Eclipse Awakening: Locked (Defeat Ember Basalt Titan on Rim / Mine F16-20)"
	_add_line(elev_card, ec_txt, Color(0.98, 0.56, 0.96) if _state.eclipse_awakened else Color(0.76, 0.80, 0.88))

	var boss_card: VBoxContainer = _make_card("Gatekeeper Bosses & First-Kill Milestones")
	var gd: Node = get_node_or_null("/root/GameData")
	var bosses: Dictionary = gd.get("bosses_by_id") as Dictionary if gd != null else {}
	for bid_v: Variant in bosses.keys():
		var bid: String = str(bid_v)
		var bdef: Dictionary = bosses[bid] as Dictionary
		var slain: bool = _state.has_defeated_boss(bid)
		var cnt: int = int(_state.boss_kill_counts.get(bid, 0))
		var mark: String = "[SLAIN x%d]" % cnt if slain else "[UNDEFEATED]"
		_add_line(boss_card, "%s  %s — Biome: %s (HP %d)" % [mark, str(bdef.get("name", bid)), str(bdef.get("biome", "")).replace("_", " ").capitalize(), int(bdef.get("hp", 400))], Color(0.58, 0.98, 0.68) if slain else Color(0.92, 0.86, 0.78))


func _build_skills_tab() -> void:
	if _skills == null:
		return
	var gd: Node = get_node_or_null("/root/GameData")
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for tr_v: Variant in pdata.get("skill_tracks", []) as Array:
		var tr: Dictionary = tr_v as Dictionary
		var tid: String = str(tr.get("id", "mining"))
		var prog: Dictionary = _skills.get_level_progress(tid)
		var lv: int = int(prog.get("level", 1))
		var xp_s: String = "MAX" if bool(prog.get("is_max", false)) else "%d / %d XP" % [int(prog.get("into_level", 0)), int(prog.get("needed", 80))]
		var card: VBoxContainer = _make_card("%s — Level %d / %d  (%s)" % [str(tr.get("name", tid)), lv, SkillMasterySystem.MAX_LEVEL, xp_s])
		_add_line(card, "Passive: %s" % str(tr.get("passive_desc", "")), Color(0.78, 0.92, 1.0))
		for tier_lv: int in [3, 6]:
			var perk_key: String = "lv%d_perks" % tier_lv
			var perks: Array = tr.get(perk_key, []) as Array
			var chosen: String = _skills.get_selected_perk(tid, tier_lv)
			var pr: HBoxContainer = HBoxContainer.new(); pr.add_theme_constant_override("separation", 8); card.add_child(pr)
			var plbl: Label = Label.new(); plbl.text = "Lv.%d Perk:" % tier_lv; plbl.add_theme_font_size_override("font_size", 11); pr.add_child(plbl)
			for p_v: Variant in perks:
				var pd: Dictionary = p_v as Dictionary
				var pid: String = str(pd.get("id", ""))
				var btn: Button = Button.new()
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				btn.custom_minimum_size = Vector2(0, 34)
				btn.disabled = (lv < tier_lv)
				btn.text = ("%s [ACTIVE] — %s" if chosen == pid else "%s — %s") % [str(pd.get("name", pid)), str(pd.get("desc", ""))]
				btn.add_theme_font_size_override("font_size", 11)
				var tid_c: String = tid; var tlv_c: int = tier_lv; var pid_c: String = pid
				btn.pressed.connect(func() -> void:
					if _skills.select_perk(tid_c, tlv_c, pid_c): refresh()
				)
				pr.add_child(btn)


func _build_tiers_tab() -> void:
	var gd: Node = get_node_or_null("/root/GameData")
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for t_v: Variant in pdata.get("tiers", []) as Array:
		var t: Dictionary = t_v as Dictionary
		var gboss: String = str(t.get("gate_boss", ""))
		var done: bool = gboss.is_empty() or _state.has_defeated_boss(gboss)
		var card: VBoxContainer = _make_card("%s  [%s]" % [str(t.get("name", "")), "CLEARED" if done else "ACTIVE / LOCKED"])
		_add_line(card, "Zone: %s  |  Materials: %s  |  Station: %s" % [str(t.get("zone", "")), str(t.get("materials", "")), str(t.get("station", ""))], Color(0.86, 0.90, 0.96))
		_add_line(card, "Unlocks: %s" % str(t.get("unlock_summary", "")), Color(0.68, 0.96, 0.74) if done else Color(0.96, 0.86, 0.58))


func _build_npcs_tab() -> void:
	var card: VBoxContainer = _make_card("Guild Village Residents & Friendship Hearts (0-10)")
	var gd: Node = get_node_or_null("/root/GameData")
	var npcs: Dictionary = gd.get("npcs_by_id") as Dictionary if gd != null else {}
	for nid_v: Variant in npcs.keys():
		var nid: String = str(nid_v)
		var nd: Dictionary = npcs[nid] as Dictionary
		var housed: bool = _spawner != null and _spawner.housed_npcs.has(nid)
		var hts: int = _state.get_npc_hearts(nid)
		var status: String = "HOUSED" if housed else "Needs Valid Room [H]"
		_add_line(card, "%s (%s) — %s  |  Friendship: %d/10 Hearts" % [str(nd.get("name", nid)), str(nd.get("role", "Guild")), status, hts], Color(0.72, 0.96, 0.78) if housed else Color(0.88, 0.82, 0.74))


func _make_card(title_s: String) -> VBoxContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new(); sb.bg_color = Color(0.13, 0.12, 0.20, 0.95); sb.border_color = Color(0.46, 0.42, 0.58, 0.82); sb.set_border_width_all(1); sb.set_corner_radius_all(5); sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb); _content_box.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 5); pc.add_child(vb)
	var l: Label = Label.new(); l.text = title_s; l.add_theme_font_size_override("font_size", 13); l.add_theme_color_override("font_color", Color(0.98, 0.88, 0.54)); vb.add_child(l)
	return vb


func _add_line(parent: VBoxContainer, txt: String, col: Color) -> void:
	var l: Label = Label.new(); l.text = txt; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_font_size_override("font_size", 12); l.add_theme_color_override("font_color", col); parent.add_child(l)


func _build_ui() -> void:
	var root: Control = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.03, 0.03, 0.06, 0.84); root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER); panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.custom_minimum_size = Vector2(860, 500)
	var sb: StyleBoxFlat = StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.07, 0.13, 0.98); sb.border_color = Color(0.88, 0.74, 0.44, 0.96); sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(12); panel.add_theme_stylebox_override("panel", sb); root.add_child(panel)
	var main_vb: VBoxContainer = VBoxContainer.new(); main_vb.add_theme_constant_override("separation", 8); panel.add_child(main_vb)
	var hdr: HBoxContainer = HBoxContainer.new(); main_vb.add_child(hdr)
	var title: Label = Label.new(); title.text = "GNOL Legacy v4.2 — Progression Journal [J]"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title.add_theme_font_size_override("font_size", 16); title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.54)); hdr.add_child(title)
	var btn_close: Button = Button.new(); btn_close.text = "Close [Esc]"; btn_close.pressed.connect(close_ui); hdr.add_child(btn_close)
	_sub_lbl = Label.new(); _sub_lbl.add_theme_font_size_override("font_size", 11); _sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 0.98)); main_vb.add_child(_sub_lbl)
	var tab_row: HBoxContainer = HBoxContainer.new(); tab_row.add_theme_constant_override("separation", 6); main_vb.add_child(tab_row)
	_tab_btns.clear()
	for i: int in range(TABS.size()):
		var tb: Button = Button.new(); tb.text = TABS[i]; tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx: int = i
		tb.pressed.connect(func() -> void: _tab_idx = idx; refresh())
		tab_row.add_child(tb); _tab_btns.append(tb)
	var sc: ScrollContainer = ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; main_vb.add_child(sc)
	_content_box = VBoxContainer.new(); _content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _content_box.add_theme_constant_override("separation", 8); sc.add_child(_content_box)
