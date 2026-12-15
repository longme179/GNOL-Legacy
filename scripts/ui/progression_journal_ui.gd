class_name ProgressionJournalUI
extends CanvasLayer
## ProgressionJournalUI — [J] 5-tab Progression Journal: Milestones & Travel, Skill Trees, Archive Bundles, Guild Quests & Reforge/Tiers (v4.5.0).

signal closed()
signal elevator_warp_requested(target_floor: int)
signal waystone_warp_requested(target_cell: Vector2i, label_name: String)

const TABS: Array[String] = ["Milestones & Travel", "Skill Trees", "Archive Bundles", "Guild & Quests", "Reforge & Tiers"]

var _hub: ProgressionHub = null
var _player: PlayerController2D = null
var _spawner: WorldSpawner2D = null
var _tab_idx: int = 0
var _tab_btns: Array[Button] = []
var _content_box: VBoxContainer = null
var _sub_lbl: Label = null


func setup(p_hub: ProgressionHub, p_player: PlayerController2D, p_spawner: WorldSpawner2D) -> void:
	_hub = p_hub
	_player = p_player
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
	if not visible or _content_box == null or _hub == null:
		return
	for i: int in range(_tab_btns.size()):
		_tab_btns[i].disabled = (i == _tab_idx)
	for ch: Node in _content_box.get_children():
		ch.queue_free()
	var st: ProgressionState = _hub.state
	_sub_lbl.text = "%s Day %d [%s]  |  Bosses: %d/5  |  Bundles: %d/4  |  Hearts: %d/%d (+%d HP)  |  Starlight: %d/%d (+%d MP)" % [
		_hub.seasons.get_season_name(), _hub.seasons.day_in_season, String(_hub.seasons.current_weather),
		st.bosses_defeated.size(), st.completed_bundles.size(),
		st.heart_crystals_used, ProgressionState.HEART_CRYSTAL_CAP, st.get_perm_hp_bonus(),
		st.mana_crystals_used, ProgressionState.STARLIGHT_CRYSTAL_CAP, st.get_perm_mana_bonus()
	]
	var inv: InventoryComponent = _player.inventory if _player != null else null
	var doll: PaperDoll2D = _player.paper_doll if _player != null else null
	match _tab_idx:
		0: _build_milestones_tab()
		1: _build_skills_tab()
		2: JournalTabsHelper.build_bundles_tab(_content_box, _hub, inv, refresh)
		3: JournalTabsHelper.build_guild_quests_tab(_content_box, _hub, inv, _spawner, doll, refresh)
		4: JournalTabsHelper.build_reforge_tiers_tab(_content_box, _hub, inv, refresh)


func _build_milestones_tab() -> void:
	var st: ProgressionState = _hub.state
	var elev_card: VBoxContainer = JournalTabsHelper.make_card(_content_box, "Mine Shaft Elevators (F5-F30) & Surface Waystones")
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8); row.add_theme_constant_override("v_separation", 6)
	elev_card.add_child(row)
	for fl: int in st.get_unlocked_elevators():
		var b: Button = Button.new()
		b.text = "Warp: Surface" if fl == 0 else "Warp: Mine F%d" % fl
		b.custom_minimum_size = Vector2(122, 30)
		var target_f: int = fl
		b.pressed.connect(func() -> void:
			close_ui(); elevator_warp_requested.emit(target_f)
		)
		row.add_child(b)
	if _hub.bundles.has_waystones():
		var wrow: HFlowContainer = HFlowContainer.new()
		wrow.add_theme_constant_override("h_separation", 8); wrow.add_theme_constant_override("v_separation", 6)
		elev_card.add_child(wrow)
		for ws: Dictionary in _hub.bundles.get_waystones():
			var wb: Button = Button.new()
			wb.text = "Waystone: %s" % str(ws.get("name", "Biome"))
			wb.custom_minimum_size = Vector2(150, 30)
			var wc: Vector2i = Vector2i(int(ws.get("x", 0)), int(ws.get("y", 0)))
			var wn: String = str(ws.get("name", "Biome"))
			wb.pressed.connect(func() -> void:
				close_ui(); waystone_warp_requested.emit(wc, wn)
			)
			wrow.add_child(wb)
	else:
		JournalTabsHelper.add_line(elev_card, "Surface Waystone Fast-Travel: Complete the Guild Smelter Bundle to unlock!", Color(0.78, 0.84, 0.94))
	var ec_txt: String = "ECLIPSE AWAKENING: ACTIVE — Abyssal Mines F21-30, Astral Shards & Eclipse Cores Unlocked!" if st.eclipse_awakened else "Eclipse Awakening: Locked (Defeat Ember Basalt Titan to unseal Abyssal Mines F21-30)"
	JournalTabsHelper.add_line(elev_card, ec_txt, Color(0.98, 0.56, 0.96) if st.eclipse_awakened else Color(0.76, 0.80, 0.88))

	var boss_card: VBoxContainer = JournalTabsHelper.make_card(_content_box, "Gatekeeper Bosses & First-Kill Milestones")
	var gd: Node = get_node_or_null("/root/GameData")
	var bosses: Dictionary = gd.get("bosses_by_id") as Dictionary if gd != null else {}
	for bid_v: Variant in bosses.keys():
		var bid: String = str(bid_v)
		var bdef: Dictionary = bosses[bid] as Dictionary
		var slain: bool = st.has_defeated_boss(bid)
		var cnt: int = int(st.boss_kill_counts.get(bid, 0))
		var mark: String = "[SLAIN x%d]" % cnt if slain else "[UNDEFEATED]"
		JournalTabsHelper.add_line(boss_card, "%s  %s — Biome: %s (HP %d)" % [mark, str(bdef.get("name", bid)), str(bdef.get("biome", "")).replace("_", " ").capitalize(), int(bdef.get("hp", 400))], Color(0.58, 0.98, 0.68) if slain else Color(0.92, 0.86, 0.78))


func _build_skills_tab() -> void:
	var gd: Node = get_node_or_null("/root/GameData")
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for tr_v: Variant in pdata.get("skill_tracks", []) as Array:
		var tr: Dictionary = tr_v as Dictionary
		var tid: String = str(tr.get("id", "mining"))
		var prog: Dictionary = _hub.skills.get_level_progress(tid)
		var lv: int = int(prog.get("level", 1))
		var xp_s: String = "MAX" if bool(prog.get("is_max", false)) else "%d / %d XP" % [int(prog.get("into_level", 0)), int(prog.get("needed", 80))]
		var card: VBoxContainer = JournalTabsHelper.make_card(_content_box, "%s — Level %d / %d  (%s)" % [str(tr.get("name", tid)), lv, SkillMasterySystem.MAX_LEVEL, xp_s])
		JournalTabsHelper.add_line(card, "Passive: %s" % str(tr.get("passive_desc", "")), Color(0.78, 0.92, 1.0))
		for tier_lv: int in [3, 6]:
			var perks: Array = tr.get("lv%d_perks" % tier_lv, []) as Array
			var chosen: String = _hub.skills.get_selected_perk(tid, tier_lv)
			var pr: HBoxContainer = HBoxContainer.new(); pr.add_theme_constant_override("separation", 8); card.add_child(pr)
			var plbl: Label = Label.new(); plbl.text = "Lv.%d Perk:" % tier_lv; plbl.add_theme_font_size_override("font_size", 11); pr.add_child(plbl)
			for p_v: Variant in perks:
				var pd: Dictionary = p_v as Dictionary
				var pid: String = str(pd.get("id", ""))
				var btn: Button = Button.new(); btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; btn.custom_minimum_size = Vector2(0, 34); btn.disabled = (lv < tier_lv)
				btn.text = ("%s [ACTIVE] — %s" if chosen == pid else "%s — %s") % [str(pd.get("name", pid)), str(pd.get("desc", ""))]
				btn.add_theme_font_size_override("font_size", 11)
				var tid_c: String = tid; var tlv_c: int = tier_lv; var pid_c: String = pid
				btn.pressed.connect(func() -> void:
					if _hub.skills.select_perk(tid_c, tlv_c, pid_c): refresh()
				)
				pr.add_child(btn)


func _build_ui() -> void:
	var root: Control = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.03, 0.03, 0.06, 0.84); root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER); panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.custom_minimum_size = Vector2(880, 520)
	var sb: StyleBoxFlat = StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.07, 0.13, 0.98); sb.border_color = Color(0.88, 0.74, 0.44, 0.96); sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(12); panel.add_theme_stylebox_override("panel", sb); root.add_child(panel)
	var main_vb: VBoxContainer = VBoxContainer.new(); main_vb.add_theme_constant_override("separation", 8); panel.add_child(main_vb)
	var hdr: HBoxContainer = HBoxContainer.new(); main_vb.add_child(hdr)
	var title: Label = Label.new(); title.text = "GNOL Legacy v4.5 — Progression & Archive Journal [J]"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title.add_theme_font_size_override("font_size", 16); title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.54)); hdr.add_child(title)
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
