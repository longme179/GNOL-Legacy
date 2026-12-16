class_name InventoryCraftUI
extends CanvasLayer
## InventoryCraftUI — Terraria-style 40-slot Inventory, Equipment, Dye & Proximity Crafting UI (v4.0).

signal closed()

var _root: Control = null
var _grid_inv: GridContainer = null
var _craft_list: VBoxContainer = null
var _lbl_stations: Label = null
var _lbl_equip: Label = null
var _lbl_gold: Label = null
var _inv: InventoryComponent = null
var _paper_doll: PaperDoll2D = null
var _chunk_mgr: ChunkManager2D = null
var _chest_storage: ChestStorage2D = null
var _player: PlayerController2D = null

func setup(player: PlayerController2D, chunk_mgr: ChunkManager2D, chest_storage: ChestStorage2D = null) -> void:
	_player = player
	_inv = player.inventory if player != null else null
	_paper_doll = player.paper_doll if player != null else null
	_chunk_mgr = chunk_mgr
	_chest_storage = chest_storage

func _ready() -> void:
	layer = 30
	_build_ui()
	visible = false

func toggle_open() -> void:
	if visible:
		close_ui()
	else:
		open_ui()

func open_ui() -> void:
	visible = true
	refresh()

func close_ui() -> void:
	visible = false
	closed.emit()

func refresh() -> void:
	if _inv == null or not visible:
		return
	_refresh_inventory_grid()
	_refresh_equipment()
	_refresh_crafting()

func _refresh_inventory_grid() -> void:
	for ch: Node in _grid_inv.get_children():
		ch.queue_free()
	var gd: Node = get_node_or_null("/root/GameData")
	for i: int in range(InventoryComponent.SLOT_COUNT):
		var sl: Dictionary = _inv.slots[i]
		var iid: String = str(sl.get("id", ""))
		var qty: int = int(sl.get("qty", 0))
		var is_sel: bool = (i == _inv.selected_hotbar)
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(44, 44)
		btn.focus_mode = Control.FOCUS_NONE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.22, 0.19, 0.32, 0.96) if is_sel else Color(0.13, 0.12, 0.19, 0.92)
		sb.border_color = Color(0.98, 0.84, 0.42, 1.0) if is_sel else Color(0.42, 0.38, 0.52, 0.82)
		sb.set_border_width_all(2 if is_sel else 1); sb.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", sb)
		var sb_h: StyleBoxFlat = sb.duplicate() as StyleBoxFlat; sb_h.border_color = Color(0.96, 0.88, 0.58, 1.0)
		btn.add_theme_stylebox_override("hover", sb_h)
		if not iid.is_empty() and qty > 0:
			var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
			var nm: String = ReforgeTinkerSystem.format_item_name(def, str(sl.get("prefix", "")))
			btn.tooltip_text = "%s (x%d)\nLeft-Click: Equip or Swap with Hotbar" % [nm, qty]
			var tr: TextureRect = TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tr.offset_left = 5; tr.offset_top = 5; tr.offset_right = -5; tr.offset_bottom = -5
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if gd != null: tr.texture = gd.call("get_item_icon", iid) as Texture2D
			btn.add_child(tr)
			if qty > 1:
				var ql: Label = Label.new(); ql.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ql.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); ql.grow_horizontal = Control.GROW_DIRECTION_BEGIN; ql.grow_vertical = Control.GROW_DIRECTION_BEGIN
				ql.offset_right = -3; ql.offset_bottom = -1; ql.text = str(qty)
				ql.add_theme_font_size_override("font_size", 10); ql.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))
				btn.add_child(ql)
		if i < 10:
			var kl: Label = Label.new(); kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kl.offset_left = 3; kl.offset_top = 1; kl.text = str((i + 1) % 10)
			kl.add_theme_font_size_override("font_size", 9); kl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.82))
			btn.add_child(kl)
		var idx: int = i
		btn.pressed.connect(func() -> void: _on_slot_clicked(idx))
		_grid_inv.add_child(btn)

func _on_slot_clicked(slot_idx: int) -> void:
	if _inv == null:
		return
	var pre_id: String = str(_inv.slots[slot_idx].get("id", ""))
	if _inv.equip_from_slot(slot_idx):
		var gd: Node = get_node_or_null("/root/GameData")
		var def: Dictionary = gd.call("get_item", pre_id) as Dictionary if gd != null else {}
		var cid: String = str(def.get("cosmetic_id", ""))
		if not cid.is_empty() and _paper_doll != null:
			_paper_doll.equip_cosmetic("hat" if str(def.get("armor_slot", "body")) == "head" else "armor", cid)
		if _player != null: _player.emit_stats()
		refresh(); return
	# Swap with currently selected hotbar slot
	var hb: int = _inv.selected_hotbar
	if slot_idx != hb:
		var tmp: Dictionary = _inv.slots[hb].duplicate(true)
		_inv.slots[hb] = _inv.slots[slot_idx].duplicate(true)
		_inv.slots[slot_idx] = tmp
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null:
			eb.emit_signal("inventory_changed")
	refresh()

func _refresh_equipment() -> void:
	var gd: Node = get_node_or_null("/root/GameData")
	var b: Dictionary = _inv.compute_stat_bonuses()
	var head_s: String = _item_name(gd, str(_inv.armor.get("head", "")))
	var body_s: String = _item_name(gd, str(_inv.armor.get("body", "")))
	var legs_s: String = _item_name(gd, str(_inv.armor.get("legs", "")))
	var acc_names: PackedStringArray = PackedStringArray()
	for a: String in _inv.accessories:
		if not a.is_empty():
			acc_names.append(_item_name(gd, a))
	var acc_str: String = ", ".join(acc_names) if not acc_names.is_empty() else "None"
	var dye_id: String = _paper_doll.active_dye_id if _paper_doll != null else "dye_guild_classic"
	var dye_lbl: String = dye_id.replace("dye_", "").replace("_", " ").capitalize()
	var off_s: String = _item_name(gd, str(_inv.equip.get("offhand", "off_dash_feather")))
	var set_s: String = "  |  Set: %s (%s)" % [str(b.get("set_name", "")), str(b.get("set_desc", ""))] if not str(b.get("set_name", "")).is_empty() else ""
	_lbl_equip.text = "Head: %s | Body: %s | Legs: %s | Off-Hand [Space]: %s\nAccessories: %s\nBonuses: +%d DEF  +%d HP  +%d MP  +%d DMG  |  Dye: %s%s" % [
		head_s, body_s, legs_s, off_s, acc_str,
		int(b.get("defense", 0)), int(b.get("max_hp", 0)), int(b.get("max_mana", 0)), int(b.get("damage", 0)), dye_lbl, set_s
	]
	_lbl_gold.text = "Gold: %dg" % _inv.gold

func _refresh_crafting() -> void:
	for ch: Node in _craft_list.get_children():
		ch.queue_free()
	var stations: Array[String] = ["hand"]
	var pooled_chests: Array[Array] = []
	if _chunk_mgr != null and _player != null:
		var pcell: Vector2i = _chunk_mgr.world_to_cell(_player.global_position)
		stations = _chunk_mgr.get_nearby_stations(pcell, 3)
		pooled_chests = QuickAssistSystem.get_nearby_chest_slots(_chest_storage, _chunk_mgr.active_floor, pcell, 10, 20)
	var pool_tag: String = ("  (+%d Nearby Chest%s Pooled)" % [pooled_chests.size(), "" if pooled_chests.size() == 1 else "s"]) if not pooled_chests.is_empty() else ""
	_lbl_stations.text = "Nearby Stations: %s%s" % [", ".join(stations), pool_tag]
	var recipes: Array[Dictionary] = CraftingSystem2D.get_available_recipes(stations)
	var gd: Node = get_node_or_null("/root/GameData")
	for rec: Dictionary in recipes:
		var can: bool = CraftingSystem2D.can_craft(_inv, rec, pooled_chests)
		var out_id: String = str(rec.get("output_id", ""))
		var out_qty: int = int(rec.get("output_qty", 1))
		var ing_parts: PackedStringArray = PackedStringArray()
		var ing: Dictionary = rec.get("ingredients", {}) as Dictionary
		for k_v: Variant in ing.keys():
			ing_parts.append("%s x%d" % [_item_name(gd, str(k_v)), int(ing[k_v])])
		var btn: Button = Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not can
		btn.text = "%s x%d [%s]\nNeeds: %s" % [_item_name(gd, out_id), out_qty, str(rec.get("station", "hand")), ", ".join(ing_parts)]
		btn.add_theme_font_size_override("font_size", 11)
		if gd != null:
			btn.icon = gd.call("get_item_icon", out_id) as Texture2D
			btn.expand_icon = true
		var rec_copy: Dictionary = rec
		btn.pressed.connect(func() -> void:
			if CraftingSystem2D.craft_recipe(_inv, rec_copy, pooled_chests):
				refresh()
		)
		_craft_list.add_child(btn)

func _item_name(gd: Node, item_id: String) -> String:
	if item_id.is_empty():
		return "Empty"
	if gd == null:
		return item_id
	var d: Dictionary = gd.call("get_item", item_id) as Dictionary
	return str(d.get("name", item_id))

func _build_ui() -> void:
	_root = Control.new(); _root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(_root)
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.03, 0.03, 0.06, 0.72); _root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER); panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.custom_minimum_size = Vector2(880, 500)
	var sb: StyleBoxFlat = StyleBoxFlat.new(); sb.bg_color = Color(0.09, 0.08, 0.14, 0.96); sb.border_color = Color(0.84, 0.72, 0.44, 0.95); sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(12); panel.add_theme_stylebox_override("panel", sb); _root.add_child(panel)
	var main_vb: VBoxContainer = VBoxContainer.new(); main_vb.add_theme_constant_override("separation", 8); panel.add_child(main_vb)
	var hdr: HBoxContainer = HBoxContainer.new(); main_vb.add_child(hdr)
	var title: Label = Label.new(); title.text = "Inventory & Proximity Crafting  [I / Tab to Close]"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title.add_theme_font_size_override("font_size", 16); title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56)); hdr.add_child(title)
	_lbl_gold = Label.new(); _lbl_gold.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36)); hdr.add_child(_lbl_gold)
	var btn_dye: Button = Button.new(); btn_dye.text = "Cycle Dye [F2]"
	btn_dye.pressed.connect(func() -> void:
		if _paper_doll != null:
			_paper_doll.cycle_dye_palette(); refresh()
	)
	hdr.add_child(btn_dye)
	var btn_close: Button = Button.new(); btn_close.text = "Close"; btn_close.pressed.connect(close_ui); hdr.add_child(btn_close)
	_lbl_equip = Label.new(); _lbl_equip.add_theme_font_size_override("font_size", 12); _lbl_equip.add_theme_color_override("font_color", Color(0.84, 0.92, 0.98)); main_vb.add_child(_lbl_equip)
	var split: HBoxContainer = HBoxContainer.new(); split.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.add_theme_constant_override("separation", 14); main_vb.add_child(split)
	var left_vb: VBoxContainer = VBoxContainer.new(); left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; split.add_child(left_vb)
	var l_inv: Label = Label.new(); l_inv.text = "Backpack (40 Slots — Row 1 is Hotbar)"; left_vb.add_child(l_inv)
	_grid_inv = GridContainer.new(); _grid_inv.columns = 10; _grid_inv.add_theme_constant_override("h_separation", 4); _grid_inv.add_theme_constant_override("v_separation", 4); left_vb.add_child(_grid_inv)
	var right_vb: VBoxContainer = VBoxContainer.new(); right_vb.custom_minimum_size = Vector2(360, 0); right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.add_child(right_vb)
	_lbl_stations = Label.new(); _lbl_stations.add_theme_color_override("font_color", Color(0.68, 0.95, 0.72)); right_vb.add_child(_lbl_stations)
	var sc: ScrollContainer = ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; right_vb.add_child(sc)
	_craft_list = VBoxContainer.new(); _craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _craft_list.add_theme_constant_override("separation", 4); sc.add_child(_craft_list)
