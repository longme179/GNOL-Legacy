class_name CraftingModal
extends CanvasLayer
## CraftingModal — 100% keyboard-only Guild Crafting, Accessory Loadout & Boss Summoner UI (v3.0).

const TABS: Array[String] = ["ANVIL", "CAULDRON", "WORKBENCH", "LOADOUT"]

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _ico_head: TextureRect = null
var _lbl_head: Label = null
var _list_box: VBoxContainer = null
var _ico_detail: TextureRect = null
var _lbl_detail: Label = null
var _lbl_status: Label = null
var _tex_cache: Dictionary = {}
var _catalog: Dictionary = {}
var _tab_idx: int = 0
var _sel_idx: int = 0
var _rows: Array[Dictionary] = []
var is_open: bool = false


func _ready() -> void:
	layer = 26
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("gnol_modals")
	_catalog = CraftingSystem.load_catalog()
	_build_ui()


func open_modal(start_tab: int = 0) -> void:
	_build_ui()
	_catalog = CraftingSystem.load_catalog()
	_tab_idx = clampi(start_tab, 0, TABS.size() - 1)
	_sel_idx = 0
	is_open = true
	if _backdrop != null: _backdrop.visible = true
	_panel.visible = true
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("push_modal"):
		gs.call("push_modal", &"crafting")
	_refresh("")


func close_modal() -> void:
	if not is_open:
		return
	is_open = false
	if _backdrop != null: _backdrop.visible = false
	if _panel != null:
		_panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("pop_modal"):
		gs.call("pop_modal", &"crafting")


func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_Z:
		close_modal(); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_TAB:
		_tab_idx = (_tab_idx + 1) % TABS.size(); _sel_idx = 0; _refresh(""); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_UP or kev.keycode == KEY_W or kev.keycode == KEY_K:
		if not _rows.is_empty(): _sel_idx = posmod(_sel_idx - 1, _rows.size())
		_refresh(""); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_DOWN or kev.keycode == KEY_S or kev.keycode == KEY_J:
		if not _rows.is_empty(): _sel_idx = posmod(_sel_idx + 1, _rows.size())
		_refresh(""); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_LEFT or kev.keycode == KEY_A or kev.keycode == KEY_H:
		_tab_idx = posmod(_tab_idx - 1, TABS.size()); _sel_idx = 0; _refresh(""); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_RIGHT or kev.keycode == KEY_D or kev.keycode == KEY_L:
		_tab_idx = posmod(_tab_idx + 1, TABS.size()); _sel_idx = 0; _refresh(""); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_SPACE:
		_activate_selected(); get_viewport().set_input_as_handled(); return


func _activate_selected() -> void:
	if _rows.is_empty():
		return
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta == null:
		return
	GuildBagState.ensure_v3_defaults(meta)
	var item: Dictionary = _rows[clampi(_sel_idx, 0, _rows.size() - 1)]
	if TABS[_tab_idx] == "LOADOUT":
		var kind: String = str(item.get("_kind", ""))
		var iid: String = str(item.get("id", ""))
		if kind == "ACCESSORY":
			var on: bool = GuildBagState.toggle_equip_accessory(meta, iid)
			_refresh(("Equipped " if on else "Unequipped ") + str(item.get("name", iid)))
		elif kind == "SUMMONER":
			var res: Dictionary = AccessoryRules.activate_boss_summoner(meta, iid)
			_refresh(str(res.get("message", "")))
	else:
		var res: Dictionary = CraftingSystem.craft_recipe(meta, item)
		_refresh(str(res.get("message", res.get("reason", ""))))


func _build_ui() -> void:
	if _panel != null:
		return
	_backdrop = UiTextFormatter.make_modal_backdrop(self, "CraftingBackdrop")
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(760.0, 460.0)
	_panel.visible = false
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.07, 0.11, 0.96)
	st.border_color = Color(0.88, 0.68, 0.34, 0.92)
	st.set_border_width_all(2); st.set_corner_radius_all(8); st.set_content_margin_all(16.0)
	_panel.add_theme_stylebox_override("panel", st)
	add_child(_panel)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	_ico_head = UiIconHelper.make_icon_rect(&"craft", 22.0)
	head_row.add_child(_ico_head)
	_lbl_head = Label.new(); _lbl_head.add_theme_font_size_override("font_size", 17)
	_lbl_head.add_theme_color_override("font_color", Color(0.98, 0.87, 0.58)); head_row.add_child(_lbl_head)
	v.add_child(head_row)
	var h: HBoxContainer = HBoxContainer.new(); h.size_flags_vertical = Control.SIZE_EXPAND_FILL; h.add_theme_constant_override("separation", 16); v.add_child(h)
	_list_box = VBoxContainer.new(); _list_box.custom_minimum_size = Vector2(315.0, 0.0); _list_box.add_theme_constant_override("separation", 4); h.add_child(_list_box)
	var detail_v: VBoxContainer = VBoxContainer.new(); detail_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; detail_v.size_flags_vertical = Control.SIZE_EXPAND_FILL; detail_v.add_theme_constant_override("separation", 8); h.add_child(detail_v)
	_ico_detail = UiIconHelper.make_icon_rect(&"craft", 36.0); detail_v.add_child(_ico_detail)
	var sc: ScrollContainer = ScrollContainer.new(); sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; detail_v.add_child(sc)
	_lbl_detail = Label.new(); _lbl_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_detail.add_theme_font_size_override("font_size", 13); _lbl_detail.add_theme_color_override("font_color", Color(0.88, 0.92, 0.95)); sc.add_child(_lbl_detail)
	_lbl_status = Label.new(); _lbl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_status.add_theme_font_size_override("font_size", 12)
	_lbl_status.add_theme_color_override("font_color", Color(0.76, 0.92, 0.74)); v.add_child(_lbl_status)


func _refresh(status_msg: String) -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta != null: GuildBagState.ensure_v3_defaults(meta)
	var tab: String = TABS[_tab_idx]
	var tab_ico: StringName = &"hp" if tab == "CAULDRON" else (&"build" if tab == "WORKBENCH" else (&"shard" if tab == "LOADOUT" else &"craft"))
	if _ico_head != null: _ico_head.texture = UiIconHelper.get_tex(tab_ico)
	_lbl_head.text = "GUILD CRAFTING & LOADOUT  [%s]  (Tool T%d | Acc %d/2)" % [tab, int(meta.get("v3_tool_tier", 1)), (meta.get("v3_equipped_accessories", []) as Array).size()]
	_rows.clear()
	if tab == "LOADOUT":
		for a_v: Variant in _catalog.get("accessories", []) as Array:
			var a: Dictionary = (a_v as Dictionary).duplicate(true); a["_kind"] = "ACCESSORY"; _rows.append(a)
		for s_v: Variant in _catalog.get("boss_summoners", []) as Array:
			var s: Dictionary = (s_v as Dictionary).duplicate(true); s["_kind"] = "SUMMONER"; _rows.append(s)
	else:
		_rows = CraftingSystem.get_recipes_for_station(tab, _catalog)

	for c: Node in _list_box.get_children(): _list_box.remove_child(c); c.queue_free()
	var start: int = maxi(0, _sel_idx - 5)
	for i: int in range(start, mini(_rows.size(), start + 12)):
		var r: Dictionary = _rows[i]
		var row_h: HBoxContainer = HBoxContainer.new(); row_h.add_theme_constant_override("separation", 6)
		var r_ico: TextureRect = UiIconHelper.make_icon_rect(tab_ico, 18.0)
		var r_tex: Texture2D = _resolve_icon(r, tab_ico)
		if r_tex != null: r_ico.texture = r_tex
		row_h.add_child(r_ico)
		var lbl: Label = Label.new()
		var pre: String = "> " if i == _sel_idx else "  "
		var tag: String = ""
		if tab == "LOADOUT":
			if str(r.get("_kind", "")) == "ACCESSORY":
				tag = " [EQ]" if GuildBagState.has_accessory_equipped(meta, str(r["id"])) else (" [OWNED]" if (meta["v3_unlocked_accessories"] as Array).has(str(r["id"])) else " [LOCKED]")
			else:
				tag = " (x%d)" % int((meta["v3_summoners"] as Dictionary).get(str(r["id"]), 0))
		else:
			tag = " [READY]" if CraftingSystem.can_craft(meta, r) else ""
		lbl.text = "%s%s%s" % [pre, str(r.get("name", r.get("id", ""))), tag]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42) if i == _sel_idx else Color(0.84, 0.88, 0.92))
		row_h.add_child(lbl)
		_list_box.add_child(row_h)

	if _rows.is_empty():
		if _lbl_detail != null: _lbl_detail.text = "No recipes or items in this tab yet."
	else:
		var cur: Dictionary = _rows[clampi(_sel_idx, 0, _rows.size() - 1)]
		if _ico_detail != null: _ico_detail.texture = _resolve_icon(cur, tab_ico)
		var lines: Array[String] = [str(cur.get("name", "")), ""]
		if tab == "LOADOUT":
			lines.append(str(cur.get("desc", "")))
			if str(cur.get("_kind", "")) == "SUMMONER":
				lines.append("\nPress [Enter] to arm this Boss Summoner for your next Archive Rift floor!")
			else:
				lines.append("\nPress [Enter] to toggle equip (max 2 active Accessories).")
		else:
			lines.append("Station: %s  ·  Category: %s" % [str(cur.get("station", "")).capitalize(), str(cur.get("category", "")).capitalize()])
			var eff: String = _describe_recipe(cur)
			if not eff.is_empty():
				lines.append("\nEFFECT:\n  " + eff)
			lines.append("\nINGREDIENTS:")
			var ing: Dictionary = cur.get("ingredients", {}) as Dictionary
			for k: Variant in ing.keys():
				var have: int = GuildBagState.get_material_count(meta, str(k))
				lines.append("  • %s: %d / %d" % [_material_name(str(k)), have, int(ing[k])])
		_lbl_detail.text = "\n".join(lines)
	_lbl_status.text = status_msg if not status_msg.is_empty() else "[W/S] Select   |   [Tab] Station/Loadout   |   [Enter] Craft/Equip   |   [Z / Esc] Close"


func _material_name(mat_id: String) -> String:
	for m_v: Variant in _catalog.get("materials", []) as Array:
		if m_v is Dictionary and str((m_v as Dictionary).get("id", "")) == mat_id:
			return str((m_v as Dictionary).get("name", mat_id))
	return UiTextFormatter.humanize_id(mat_id)


func _describe_recipe(rec: Dictionary) -> String:
	var oid: String = str(rec.get("output_id", ""))
	if oid.begins_with("tool_tier_"):
		return "Upgrades your Overworld Harvesting Tool to Tier %s to mine rarer biome ores and crystals." % oid.right(1)
	for sec: String in ["potions", "accessories", "boss_summoners"]:
		for item_v: Variant in _catalog.get(sec, []) as Array:
			if item_v is Dictionary and str((item_v as Dictionary).get("id", "")) == oid:
				var d: String = str((item_v as Dictionary).get("desc", ""))
				if not d.is_empty(): return d
	return str(rec.get("desc", "Crafted Guild supply usable on Expeditions and Archive Rifts."))


func _resolve_icon(rec: Dictionary, fallback_key: StringName) -> Texture2D:
	var ipath: String = str(rec.get("icon", ""))
	if ipath.is_empty():
		var oid: String = str(rec.get("output_id", rec.get("id", "")))
		if oid.begins_with("sum_"): ipath = "res://assets/sprites/icons/ico_boss_summoner.png"
		else:
			for sec: String in ["potions", "accessories", "boss_summoners"]:
				for item_v: Variant in _catalog.get(sec, []) as Array:
					if item_v is Dictionary and str((item_v as Dictionary).get("id", "")) == oid:
						ipath = str((item_v as Dictionary).get("icon", ""))
						break
				if not ipath.is_empty(): break
	if not ipath.is_empty() and ResourceLoader.exists(ipath):
		if not _tex_cache.has(ipath): _tex_cache[ipath] = load(ipath) as Texture2D
		return _tex_cache[ipath] as Texture2D
	return UiIconHelper.get_tex(fallback_key)
