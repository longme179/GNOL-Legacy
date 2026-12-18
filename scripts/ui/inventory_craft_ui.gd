class_name InventoryCraftUI
extends CanvasLayer
## InventoryCraftUI — Drag-and-Drop 40-Slot Inventory, Off-Hand, Salvage, Gear Infusion & Pooled Crafting UI (v4.7.0).

signal closed()

var _root: Control = null
var _grid_inv: GridContainer = null
var _craft_scroll: ScrollContainer = null
var _craft_list: VBoxContainer = null
var _lbl_stations: Label = null
var _lbl_equip: Label = null
var _lbl_gold: Label = null
var _lbl_sel_info: Label = null
var _inv: InventoryComponent = null
var _paper_doll: PaperDoll2D = null
var _chunk_mgr: ChunkManager2D = null
var _chest_storage: ChestStorage2D = null
var _player: PlayerController2D = null


func setup(player: PlayerController2D, chunk_mgr: ChunkManager2D, chest_storage: ChestStorage2D = null) -> void:
	_player = player; _inv = player.inventory if player != null else null
	_paper_doll = player.paper_doll if player != null else null; _chunk_mgr = chunk_mgr; _chest_storage = chest_storage

func _ready() -> void:
	layer = 30; _build_ui(); visible = false

func toggle_open() -> void:
	if visible: close_ui()
	else: open_ui()

func open_ui() -> void:
	visible = true; refresh()

func close_ui() -> void:
	visible = false; closed.emit()

func refresh() -> void:
	if _inv == null or not visible: return
	_refresh_inventory_grid(); _refresh_equipment(); _refresh_crafting()

func _refresh_inventory_grid() -> void:
	for ch: Node in _grid_inv.get_children(): _grid_inv.remove_child(ch); ch.queue_free()
	var gd: Node = get_node_or_null("/root/GameData")
	for i: int in range(InventoryComponent.SLOT_COUNT):
		var sl: Dictionary = _inv.slots[i]
		var iid: String = str(sl.get("id", ""))
		var qty: int = int(sl.get("qty", 0))
		var is_sel: bool = (i == _inv.selected_hotbar)
		var btn: InvSlotButton = InvSlotButton.new()
		btn.slot_index = i; btn.item_id = iid; btn.item_qty = qty
		btn.custom_minimum_size = Vector2(44, 44); btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_stylebox_override("normal", UIThemeV4.make_slot_box(is_sel, false))
		btn.add_theme_stylebox_override("hover", UIThemeV4.make_slot_box(is_sel, true))
		btn.add_theme_stylebox_override("pressed", UIThemeV4.make_slot_box(true, true))
		if not iid.is_empty() and qty > 0:
			var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
			var nm: String = ReforgeTinkerSystem.format_item_name(def, str(sl.get("prefix", "")))
			var inf_l: int = int(sl.get("infuse_lvl", 0))
			var inf_s: String = (" +%d" % inf_l) if inf_l > 0 else ""
			var d_txt: String = str(def.get("desc", ""))
			btn.tooltip_text = "%s%s (x%d)\n%s\nDrag & Drop to Move/Stack · Click to Equip or Swap" % [nm, inf_s, qty, d_txt]
			var tr: TextureRect = TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tr.offset_left = 5; tr.offset_top = 5; tr.offset_right = -5; tr.offset_bottom = -5
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var tex: Texture2D = gd.call("get_item_icon", iid) as Texture2D if gd != null else null
			tr.texture = tex; btn.preview_icon = tex; btn.add_child(tr)
			if inf_l > 0:
				var il: Label = Label.new(); il.mouse_filter = Control.MOUSE_FILTER_IGNORE; il.set_anchors_preset(Control.PRESET_TOP_RIGHT); il.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				il.offset_right = -2; il.offset_top = 1; il.text = "+%d" % inf_l; il.add_theme_font_size_override("font_size", 9); il.add_theme_color_override("font_color", Color(0.88, 0.72, 1.0)); btn.add_child(il)
			if qty > 1:
				var ql: Label = Label.new(); ql.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ql.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); ql.grow_horizontal = Control.GROW_DIRECTION_BEGIN; ql.grow_vertical = Control.GROW_DIRECTION_BEGIN
				ql.offset_right = -3; ql.offset_bottom = -1; ql.text = str(qty)
				ql.add_theme_font_size_override("font_size", 10); ql.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT)
				btn.add_child(ql)
		if i < 10:
			var kl: Label = Label.new(); kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kl.offset_left = 3; kl.offset_top = 1; kl.text = str((i + 1) % 10)
			kl.add_theme_font_size_override("font_size", 10); kl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72, 0.95)); btn.add_child(kl)
		var idx: int = i
		btn.pressed.connect(func() -> void: _on_slot_clicked(idx))
		btn.slot_dropped.connect(_on_slot_dropped)
		_grid_inv.add_child(btn)


func _on_slot_dropped(from_idx: int, to_idx: int) -> void:
	if _inv == null or from_idx == to_idx: return
	var src: Dictionary = _inv.slots[from_idx]
	var dst: Dictionary = _inv.slots[to_idx]
	var sid: String = str(src.get("id", ""))
	var did: String = str(dst.get("id", ""))
	var gd: Node = get_node_or_null("/root/GameData")
	if not sid.is_empty() and sid == did:
		var max_st: int = maxi(1, int((gd.call("get_item", sid) as Dictionary).get("max_stack", 99))) if gd != null else 99
		if max_st > 1 and int(dst.get("qty", 0)) < max_st:
			var move_n: int = mini(int(src.get("qty", 0)), max_st - int(dst.get("qty", 0)))
			dst["qty"] = int(dst.get("qty", 0)) + move_n
			var rem: int = int(src.get("qty", 0)) - move_n
			if rem <= 0: _inv.slots[from_idx] = {}
			else: src["qty"] = rem
			_emit_inv_and_refresh(); return
	var tmp: Dictionary = dst.duplicate(true)
	_inv.slots[to_idx] = src.duplicate(true)
	_inv.slots[from_idx] = tmp
	_emit_inv_and_refresh()


func _emit_inv_and_refresh() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"inventory_changed")
	refresh()


func _on_slot_clicked(slot_idx: int) -> void:
	if _inv == null: return
	var pre_id: String = str(_inv.slots[slot_idx].get("id", ""))
	if _inv.equip_from_slot(slot_idx):
		var gd: Node = get_node_or_null("/root/GameData")
		var def: Dictionary = gd.call("get_item", pre_id) as Dictionary if gd != null else {}
		var cid: String = str(def.get("cosmetic_id", ""))
		if not cid.is_empty() and _paper_doll != null:
			_paper_doll.equip_cosmetic("hat" if str(def.get("armor_slot", "body")) == "head" else "armor", cid)
		if _player != null: _player.emit_stats()
		refresh(); return
	if slot_idx < 10:
		_inv.select_hotbar(slot_idx); refresh(); return
	_on_slot_dropped(slot_idx, _inv.selected_hotbar)


func _refresh_equipment() -> void:
	var gd: Node = get_node_or_null("/root/GameData")
	var b: Dictionary = _inv.compute_stat_bonuses()
	var head_s: String = _item_name(gd, str(_inv.armor.get("head", "")))
	var body_s: String = _item_name(gd, str(_inv.armor.get("body", "")))
	var legs_s: String = _item_name(gd, str(_inv.armor.get("legs", "")))
	var acc_names: PackedStringArray = PackedStringArray()
	for a: String in _inv.accessories:
		if not a.is_empty(): acc_names.append(_item_name(gd, a))
	var acc_str: String = ", ".join(acc_names) if not acc_names.is_empty() else "None"
	var dye_lbl: String = (_paper_doll.active_dye_id if _paper_doll != null else "dye_guild_classic").replace("dye_", "").replace("_", " ").capitalize()
	var off_s: String = _item_name(gd, str(_inv.equip.get("offhand", "off_dash_feather")))
	var set_s: String = "  |  Set: %s (%s)" % [str(b.get("set_name", "")), str(b.get("set_desc", ""))] if not str(b.get("set_name", "")).is_empty() else ""
	_lbl_equip.text = "Head: %s | Body: %s | Legs: %s | Off-Hand [Space]: %s\nAccessories: %s\nBonuses: +%d DEF  +%d HP  +%d MP  +%d DMG  |  Dye: %s%s" % [
		head_s, body_s, legs_s, off_s, acc_str,
		int(b.get("defense", 0)), int(b.get("max_hp", 0)), int(b.get("max_mana", 0)), int(b.get("damage", 0)), dye_lbl, set_s
	]
	_lbl_gold.text = "Gold: %dg" % _inv.gold
	if _lbl_sel_info != null:
		var sl0: Dictionary = _inv.get_selected_slot(); var sid0: String = str(sl0.get("id", ""))
		var inf0: int = int(sl0.get("infuse_lvl", 0))
		var desc0: String = str((gd.call("get_item", sid0) as Dictionary).get("desc", "")) if (gd != null and not sid0.is_empty()) else ""
		_lbl_sel_info.text = ("Selected [%d]: %s%s — %s" % [(_inv.selected_hotbar + 1) % 10, _item_name(gd, sid0), (" +%d (%.0f%%)" % [inf0, StratumSaveManager.get_infusion_mult(sl0) * 100.0]) if inf0 > 0 else "", desc0]) if not sid0.is_empty() else "Selected: [Empty Slot]"


func _refresh_crafting() -> void:
	var prev_scroll: int = _craft_scroll.scroll_vertical if _craft_scroll != null else 0
	for ch: Node in _craft_list.get_children(): _craft_list.remove_child(ch); ch.queue_free()
	var stations: Array[String] = ["hand"]; var pooled_chests: Array[Array] = []
	if _chunk_mgr != null and _player != null:
		var pcell: Vector2i = _chunk_mgr.world_to_cell(_player.global_position)
		stations = _chunk_mgr.get_nearby_stations(pcell, 3)
		pooled_chests = QuickAssistSystem.get_nearby_chest_slots(_chest_storage, _chunk_mgr.active_floor, pcell, 10, 20)
	var pool_tag: String = ("  (+%d Linked Vault%s)" % [pooled_chests.size(), "" if pooled_chests.size() == 1 else "s"]) if not pooled_chests.is_empty() else ""
	_lbl_stations.text = "Stations: %s%s" % [", ".join(stations), pool_tag]
	var gd: Node = get_node_or_null("/root/GameData")
	for rec: Dictionary in CraftingSystem2D.get_available_recipes(stations):
		var can: bool = CraftingSystem2D.can_craft(_inv, rec, pooled_chests)
		var out_id: String = str(rec.get("output_id", "")); var out_qty: int = int(rec.get("output_qty", 1))
		var ing_parts: PackedStringArray = PackedStringArray()
		var ing: Dictionary = rec.get("ingredients", {}) as Dictionary
		for k_v: Variant in ing.keys(): ing_parts.append("%s  x%d" % [_item_name(gd, str(k_v)), int(ing[k_v])])
		var btn: Button = Button.new(); btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.custom_minimum_size = Vector2(0, 48); btn.disabled = not can
		UIThemeV4.style_button(btn, can)
		var out_desc: String = str((gd.call("get_item", out_id) as Dictionary).get("desc", "")) if gd != null else ""
		btn.tooltip_text = "%s\n%s" % [_item_name(gd, out_id), out_desc]
		var row: HBoxContainer = HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8; row.offset_right = -8; row.offset_top = 4; row.offset_bottom = -4; row.add_theme_constant_override("separation", 8); btn.add_child(row)
		var ic: TextureRect = TextureRect.new(); ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; ic.custom_minimum_size = Vector2(28, 28); ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if gd != null: ic.texture = gd.call("get_item_icon", out_id) as Texture2D
		row.add_child(ic)
		var lbl: Label = Label.new(); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE if can else Color(0.72, 0.67, 0.58, 0.92))
		lbl.text = "%s  x%d  [%s]\nNeeds: %s" % [_item_name(gd, out_id), out_qty, str(rec.get("station", "hand")), ", ".join(ing_parts)]; row.add_child(lbl)
		var rec_copy: Dictionary = rec
		btn.pressed.connect(func() -> void:
			if CraftingSystem2D.craft_recipe(_inv, rec_copy, pooled_chests): refresh()
		)
		_craft_list.add_child(btn)
	if _craft_scroll != null: _craft_scroll.set_deferred("scroll_vertical", prev_scroll)


func _item_name(gd: Node, item_id: String) -> String:
	if item_id.is_empty(): return "Empty"
	if gd == null: return item_id
	return str((gd.call("get_item", item_id) as Dictionary).get("name", item_id))


func _build_ui() -> void:
	_root = Control.new(); _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(_root)
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.color = UIThemeV4.BG_SCRIM; _root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER); panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.custom_minimum_size = Vector2(900, 430)
	panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel()); _root.add_child(panel)
	var main_vb: VBoxContainer = VBoxContainer.new(); main_vb.add_theme_constant_override("separation", 8); panel.add_child(main_vb)
	var hdr: HBoxContainer = HBoxContainer.new(); hdr.add_theme_constant_override("separation", 6); main_vb.add_child(hdr)
	var title: Label = Label.new(); title.text = "Satchel & Artisan Crafting  [Drag & Drop Enabled]"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title.add_theme_font_size_override("font_size", 16); title.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); hdr.add_child(title)
	_lbl_gold = Label.new(); _lbl_gold.add_theme_color_override("font_color", UIThemeV4.TEXT_GOLD); hdr.add_child(_lbl_gold)
	var btn_dye: Button = Button.new(); btn_dye.text = "Dye [F2]"; UIThemeV4.style_button(btn_dye)
	btn_dye.pressed.connect(func() -> void:
		if _paper_doll != null: _paper_doll.cycle_dye_palette(); refresh()
	)
	hdr.add_child(btn_dye)
	var btn_close: Button = Button.new(); btn_close.text = "Close [Esc]"; UIThemeV4.style_button(btn_close); btn_close.pressed.connect(close_ui); hdr.add_child(btn_close)
	_lbl_equip = Label.new(); _lbl_equip.add_theme_font_size_override("font_size", 12); _lbl_equip.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT); main_vb.add_child(_lbl_equip)
	var split: HBoxContainer = HBoxContainer.new(); split.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.add_theme_constant_override("separation", 14); main_vb.add_child(split)
	var left_vb: VBoxContainer = VBoxContainer.new(); left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left_vb.add_theme_constant_override("separation", 6); split.add_child(left_vb)
	var l_inv: Label = Label.new(); l_inv.text = "Backpack (40 Slots — Drag & Drop to Reorder/Stack)"; l_inv.add_theme_color_override("font_color", UIThemeV4.TEXT_MUTED); left_vb.add_child(l_inv)
	_grid_inv = GridContainer.new(); _grid_inv.columns = 10; _grid_inv.add_theme_constant_override("h_separation", 4); _grid_inv.add_theme_constant_override("v_separation", 4); left_vb.add_child(_grid_inv)
	_lbl_sel_info = Label.new(); _lbl_sel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_sel_info.add_theme_font_size_override("font_size", 11); _lbl_sel_info.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); left_vb.add_child(_lbl_sel_info)
	var util_row: HBoxContainer = HBoxContainer.new(); util_row.add_theme_constant_override("separation", 6); left_vb.add_child(util_row)
	var b_salv: Button = Button.new(); b_salv.text = "Salvage Selected -> Scrap"; UIThemeV4.style_button(b_salv)
	b_salv.pressed.connect(func() -> void:
		if _inv != null and bool(DurabilityScrapSystem.salvage_slot(_inv, _inv.selected_hotbar).get("ok", false)):
			var ads: Node = get_node_or_null("/root/AudioDirector")
			if ads != null: ads.call("play", "salvage_gear")
			refresh()
	)
	util_row.add_child(b_salv)
	var b_inf: Button = Button.new(); b_inf.text = "Infuse Selected (+14%)"; UIThemeV4.style_button(b_inf, true)
	b_inf.pressed.connect(func() -> void:
		if _inv != null and StratumSaveManager.infuse_slot(_inv, _inv.selected_hotbar):
			var adi: Node = get_node_or_null("/root/AudioDirector")
			if adi != null: adi.call("play", "infuse_gear")
			refresh()
	)
	util_row.add_child(b_inf)
	var b_deinf: Button = Button.new(); b_deinf.text = "De-Infuse (100% Refund)"; UIThemeV4.style_button(b_deinf)
	b_deinf.pressed.connect(func() -> void:
		if _inv != null and StratumSaveManager.deinfuse_slot(_inv, _inv.selected_hotbar) > 0: refresh()
	)
	util_row.add_child(b_deinf)
	var right_vb: VBoxContainer = VBoxContainer.new(); right_vb.custom_minimum_size = Vector2(360, 0); right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.add_child(right_vb)
	_lbl_stations = Label.new(); _lbl_stations.add_theme_color_override("font_color", UIThemeV4.TEXT_SAGE); right_vb.add_child(_lbl_stations)
	_craft_scroll = ScrollContainer.new(); _craft_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _craft_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; right_vb.add_child(_craft_scroll)
	_craft_list = VBoxContainer.new(); _craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _craft_list.add_theme_constant_override("separation", 4); _craft_scroll.add_child(_craft_list)
