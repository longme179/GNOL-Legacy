class_name Hud2D
extends CanvasLayer
## Hud2D — Warm Aged Walnut & Tarnished Brass HUD: Vitals, Meal Buff Timer, Clock/Floor, Boss Bar & Hotbar (v4.8.0).

var _hp_bar: ProgressBar = null
var _mana_bar: ProgressBar = null
var _lbl_vitals: Label = null
var _lbl_buff: Label = null
var _lbl_world: Label = null
var _boss_panel: PanelContainer = null
var _boss_bar: ProgressBar = null
var _boss_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _hotbar_panels: Array[PanelContainer] = []
var _hotbar_icons: Array[TextureRect] = []
var _hotbar_qtys: Array[Label] = []
var _lbl_selected: Label = null
var _inv: InventoryComponent = null
var _food_buffs: FoodBuffSystem = null
var _hover_slot: int = -1
var _hotbar_hovered: bool = false

var _biome_name: String = "Mossy Guildlands"
var _floor_idx: int = 0
var _day_str: String = "08:00 (DAWN)"
var _season_str: String = "Spring Day 1 [SUNNY]"
var _last_vitals: Array[int] = [100, 100, 50, 50, 0]


func setup(inv: InventoryComponent, food_buffs: FoodBuffSystem = null) -> void:
	_inv = inv
	_food_buffs = food_buffs
	_refresh_hotbar()


func is_mouse_over_hud() -> bool:
	return _hotbar_hovered or _hover_slot >= 0


func _ready() -> void:
	layer = 15
	_build_ui()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"player_stats_changed", _on_stats)
		eb.connect(&"inventory_changed", _refresh_hotbar)
		eb.connect(&"hotbar_selected", _on_hotbar_sel)
		eb.connect(&"world_time_changed", _on_time)
		eb.connect(&"biome_changed", _on_biome)
		eb.connect(&"mine_floor_changed", _on_floor)
		eb.connect(&"boss_spawned", _on_boss_spawned)
		eb.connect(&"boss_hp_changed", _on_boss_hp)
		eb.connect(&"boss_defeated", _on_boss_defeated)
		eb.connect(&"toast_requested", _on_toast)
		eb.connect(&"season_changed", _on_season)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb == null: return
	for pair: Array in [
		[&"player_stats_changed", _on_stats], [&"inventory_changed", _refresh_hotbar], [&"hotbar_selected", _on_hotbar_sel],
		[&"world_time_changed", _on_time], [&"biome_changed", _on_biome], [&"mine_floor_changed", _on_floor],
		[&"boss_spawned", _on_boss_spawned], [&"boss_hp_changed", _on_boss_hp], [&"boss_defeated", _on_boss_defeated], [&"toast_requested", _on_toast], [&"season_changed", _on_season],
	]:
		if eb.is_connected(pair[0], pair[1]): eb.disconnect(pair[0], pair[1])


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null: _toast_panel.visible = false
	if _lbl_buff != null:
		var btxt: String = _food_buffs.get_hud_text() if _food_buffs != null else ""
		_lbl_buff.visible = not btxt.is_empty()
		if _lbl_buff.visible: _lbl_buff.text = btxt


func _on_stats(hp: int, max_hp: int, mana: int, max_mana: int, _stam: float, def_val: int) -> void:
	if not is_inside_tree(): return
	_last_vitals = [hp, max_hp, mana, max_mana, def_val]
	_hp_bar.max_value = max_hp; _hp_bar.value = hp
	_mana_bar.max_value = max_mana; _mana_bar.value = mana
	var g: int = _inv.gold if _inv != null else 0
	_lbl_vitals.text = "HP %d/%d  |  MP %d/%d  |  DEF %d  |  %dg" % [hp, max_hp, mana, max_mana, def_val, g]


func _on_time(_day: int, hour: float, phase: StringName, ev: StringName) -> void:
	if not is_inside_tree(): return
	var h_int: int = int(hour); var m_int: int = int((hour - float(h_int)) * 60.0)
	var ev_tag: String = (" [%s]" % String(ev)) if ev != &"NONE" else ""
	_day_str = "%02d:%02d (%s)%s" % [h_int, m_int, String(phase), ev_tag]
	_update_world_label()


func _on_biome(_id: StringName, bname: String) -> void:
	_biome_name = bname; _update_world_label()


func _on_floor(fidx: int) -> void:
	_floor_idx = fidx; _update_world_label()


func _on_season(sid: StringName, d_in_s: int, weather: StringName) -> void:
	_season_str = "%s Day %d [%s]" % [String(sid).capitalize(), d_in_s, String(weather)]
	_update_world_label()


func _update_world_label() -> void:
	if _lbl_world == null: return
	var loc: String = _biome_name if not _biome_name.is_empty() else ("Underground Mine F%d" % _floor_idx)
	_lbl_world.text = "%s  ·  %s\n%s  |  [Q] Heal · [T] Torch · [K] Stack · [N] Map · [I] Inv · [J] Log" % [_season_str, _day_str, loc]


func _on_boss_spawned(_bid: String, bname: String, hp: int, max_hp: int) -> void:
	if not is_inside_tree(): return
	_boss_lbl.text = "%s  (%d / %d)" % [bname, hp, max_hp]
	_boss_bar.max_value = max_hp; _boss_bar.value = hp; _boss_panel.visible = true


func _on_boss_hp(_bid: String, hp: int, max_hp: int) -> void:
	if not is_inside_tree(): return
	_boss_bar.max_value = max_hp; _boss_bar.value = hp
	var parts: PackedStringArray = _boss_lbl.text.split("  (")
	_boss_lbl.text = "%s  (%d / %d)" % [parts[0], hp, max_hp]


func _on_boss_defeated(_bid: String, _bname: String) -> void:
	if is_inside_tree() and _boss_panel != null: _boss_panel.visible = false


func _on_toast(text: String, accent: Color) -> void:
	if not is_inside_tree() or _toast_lbl == null or _toast_panel == null: return
	_toast_lbl.text = text; _toast_lbl.add_theme_color_override("font_color", accent)
	_toast_panel.visible = true; _toast_timer = 4.2


func _on_hotbar_sel(_idx: int) -> void:
	_refresh_hotbar()


func _on_hotbar_slot_input(event: InputEvent, idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _inv != null:
			_inv.select_hotbar(idx); get_viewport().set_input_as_handled()


func _refresh_hotbar() -> void:
	if not is_inside_tree() or _inv == null: return
	if _lbl_vitals != null:
		_lbl_vitals.text = "HP %d/%d  |  MP %d/%d  |  DEF %d  |  %dg" % [_last_vitals[0], _last_vitals[1], _last_vitals[2], _last_vitals[3], _last_vitals[4], _inv.gold]
	var gd: Node = get_node_or_null("/root/GameData")
	for i: int in range(mini(10, _hotbar_panels.size())):
		var sl: Dictionary = _inv.slots[i]
		_hotbar_panels[i].add_theme_stylebox_override("panel", UIThemeV4.make_slot_box(i == _inv.selected_hotbar, i == _hover_slot))
		var iid: String = str(sl.get("id", ""))
		_hotbar_icons[i].texture = gd.call("get_item_icon", iid) as Texture2D if (gd != null and not iid.is_empty()) else null
		var q: int = int(sl.get("qty", 0))
		_hotbar_qtys[i].text = str(q) if q > 1 else ""
	var cur: Dictionary = _inv.get_selected_slot()
	var cid: String = str(cur.get("id", ""))
	var off_name: String = str(_inv.equip.get("offhand", "off_dash_feather")).replace("off_", "").replace("_", " ").capitalize()
	if cid.is_empty():
		_lbl_selected.text = "[Empty Hand] · Click Hotbar or [1-0] · Off-Hand [Space]: %s" % off_name
	else:
		var def: Dictionary = gd.call("get_item", cid) as Dictionary if gd != null else {}
		var nm_p: String = ReforgeTinkerSystem.format_item_name(def, str(cur.get("prefix", "")))
		var inf_lvl: int = int(cur.get("infuse_lvl", 0))
		var inf_tag: String = (" +%d" % inf_lvl) if inf_lvl > 0 else ""
		var dur: int = int(cur.get("dur", 100))
		var dur_tag: String = (" [%d%%]" % dur) if str(def.get("type", "")) in ["tool", "weapon"] else ""
		_lbl_selected.text = "%s%s%s (%s) · Off-Hand [Space]: %s" % [nm_p, inf_tag, dur_tag, str(def.get("type", "item")).capitalize(), off_name]


func _build_ui() -> void:
	var root: Control = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	var vp: PanelContainer = PanelContainer.new(); vp.set_anchors_preset(Control.PRESET_TOP_LEFT); vp.offset_left = 12; vp.offset_top = 12; vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_theme_stylebox_override("panel", UIThemeV4.make_hud_box()); root.add_child(vp)
	var vvb: VBoxContainer = VBoxContainer.new(); vvb.add_theme_constant_override("separation", 4); vvb.mouse_filter = Control.MOUSE_FILTER_IGNORE; vp.add_child(vvb)
	_hp_bar = UIThemeV4.make_bar(vvb, UIThemeV4.BAR_HP, 224, 12)
	_mana_bar = UIThemeV4.make_bar(vvb, UIThemeV4.BAR_MP, 224, 9)
	_lbl_vitals = Label.new(); _lbl_vitals.add_theme_font_size_override("font_size", 11); _lbl_vitals.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT); vvb.add_child(_lbl_vitals)
	_lbl_buff = Label.new(); _lbl_buff.visible = false; _lbl_buff.add_theme_font_size_override("font_size", 10); _lbl_buff.add_theme_color_override("font_color", UIThemeV4.TEXT_SAGE); vvb.add_child(_lbl_buff)

	var wp: PanelContainer = PanelContainer.new(); wp.set_anchors_preset(Control.PRESET_TOP_RIGHT); wp.grow_horizontal = Control.GROW_DIRECTION_BEGIN; wp.offset_right = -12; wp.offset_top = 12; wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wp.add_theme_stylebox_override("panel", UIThemeV4.make_hud_box()); root.add_child(wp)
	_lbl_world = Label.new(); _lbl_world.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _lbl_world.add_theme_font_size_override("font_size", 11); _lbl_world.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); wp.add_child(_lbl_world)

	_boss_panel = PanelContainer.new(); _boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP); _boss_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; _boss_panel.offset_top = 14; _boss_panel.visible = false; _boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel(Color(0.16, 0.08, 0.07, 0.96), UIThemeV4.BORDER_DANGER, 2, 6, 12, 8, 4)); root.add_child(_boss_panel)
	var bvb: VBoxContainer = VBoxContainer.new(); _boss_panel.add_child(bvb)
	_boss_lbl = Label.new(); _boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _boss_lbl.add_theme_font_size_override("font_size", 13); _boss_lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT); bvb.add_child(_boss_lbl)
	_boss_bar = UIThemeV4.make_bar(bvb, UIThemeV4.BAR_BOSS, 340, 14)

	_toast_panel = PanelContainer.new(); _toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP); _toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; _toast_panel.offset_top = 76; _toast_panel.visible = false; _toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel(Color(0.09, 0.07, 0.06, 0.88), UIThemeV4.BORDER_BRASS, 1, 5, 12, 5, 2)); root.add_child(_toast_panel)
	_toast_lbl = Label.new(); _toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _toast_lbl.add_theme_font_size_override("font_size", 13); _toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; _toast_panel.add_child(_toast_lbl)

	var bbot: VBoxContainer = VBoxContainer.new(); bbot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); bbot.grow_horizontal = Control.GROW_DIRECTION_BOTH; bbot.grow_vertical = Control.GROW_DIRECTION_BEGIN; bbot.offset_bottom = -10; bbot.add_theme_constant_override("separation", 4); bbot.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(bbot)
	_lbl_selected = Label.new(); _lbl_selected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _lbl_selected.add_theme_font_size_override("font_size", 12); _lbl_selected.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); _lbl_selected.mouse_filter = Control.MOUSE_FILTER_IGNORE; bbot.add_child(_lbl_selected)
	var bar_wrap: PanelContainer = PanelContainer.new(); bar_wrap.add_theme_stylebox_override("panel", UIThemeV4.make_panel(UIThemeV4.BG_PANEL, UIThemeV4.BORDER_BRASS, 2, 6, 6, 6, 4)); bar_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	bar_wrap.mouse_entered.connect(func() -> void: _hotbar_hovered = true)
	bar_wrap.mouse_exited.connect(func() -> void: _hotbar_hovered = false)
	bbot.add_child(bar_wrap)
	var hrow: HBoxContainer = HBoxContainer.new(); hrow.add_theme_constant_override("separation", 4); hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar_wrap.add_child(hrow)
	for i: int in range(10):
		var sp: PanelContainer = PanelContainer.new(); sp.custom_minimum_size = Vector2(44, 44); sp.mouse_filter = Control.MOUSE_FILTER_STOP; sp.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var idx_copy: int = i
		sp.gui_input.connect(func(ev: InputEvent) -> void: _on_hotbar_slot_input(ev, idx_copy))
		sp.mouse_entered.connect(func() -> void: _hover_slot = idx_copy; _refresh_hotbar())
		sp.mouse_exited.connect(func() -> void: _on_slot_exit(idx_copy))
		hrow.add_child(sp); _hotbar_panels.append(sp)
		var slot_ctl: Control = Control.new(); slot_ctl.custom_minimum_size = Vector2(36, 36); slot_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE; sp.add_child(slot_ctl)
		var tr: TextureRect = TextureRect.new(); tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; slot_ctl.add_child(tr); _hotbar_icons.append(tr)
		var kl: Label = Label.new(); kl.text = str((i + 1) % 10); kl.add_theme_font_size_override("font_size", 10); kl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72, 0.95)); kl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.9)); kl.add_theme_constant_override("outline_size", 2); kl.mouse_filter = Control.MOUSE_FILTER_IGNORE; slot_ctl.add_child(kl)
		var ql: Label = Label.new(); ql.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); ql.grow_horizontal = Control.GROW_DIRECTION_BEGIN; ql.grow_vertical = Control.GROW_DIRECTION_BEGIN; ql.add_theme_font_size_override("font_size", 10); ql.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT); ql.mouse_filter = Control.MOUSE_FILTER_IGNORE; slot_ctl.add_child(ql); _hotbar_qtys.append(ql)


func _on_slot_exit(idx: int) -> void:
	if _hover_slot == idx: _hover_slot = -1; _refresh_hotbar()
