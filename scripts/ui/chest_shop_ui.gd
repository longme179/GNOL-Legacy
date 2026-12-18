class_name ChestShopUI
extends CanvasLayer
## ChestShopUI — Stratum Vault Chests, Guild NPC Shops, Lyra Dynamic Advisor & Fixed 24px Icon Rows (v4.8.0).

signal closed()

var _inv: InventoryComponent = null
var _hub: ProgressionHub = null
var _paper_doll: PaperDoll2D = null
var _chest_storage: ChestStorage2D = null
var _spawner: WorldSpawner2D = null
var _mode: StringName = &"NONE"
var _chest_key: String = ""
var _chest_slots: Array = []
var _shop_npc_id: String = ""
var _shop_items: Array = []
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _lyra_hint_lbl: Label = null
var _list_box: VBoxContainer = null
var _action_btn: Button = null
var _link_btn: Button = null
var _gift_btn: Button = null
var _reforge_btn: Button = null
var _hint_btn: Button = null


func setup(inv: InventoryComponent, hub: ProgressionHub = null, doll: PaperDoll2D = null, chests: ChestStorage2D = null, spawner: WorldSpawner2D = null) -> void:
	_inv = inv; _hub = hub; _paper_doll = doll; _chest_storage = chests; _spawner = spawner


func _ready() -> void:
	layer = 32; _build_ui(); visible = false
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"open_chest_requested", _on_open_chest)
		eb.connect(&"open_shop_requested", _on_open_shop)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		if eb.is_connected(&"open_chest_requested", _on_open_chest): eb.disconnect(&"open_chest_requested", _on_open_chest)
		if eb.is_connected(&"open_shop_requested", _on_open_shop): eb.disconnect(&"open_shop_requested", _on_open_shop)


func close_ui() -> void:
	visible = false; _mode = &"NONE"; closed.emit()


func _on_open_chest(chest_key: String, chest_slots: Array) -> void:
	_mode = &"CHEST"; _chest_key = chest_key; _chest_slots = chest_slots; _shop_npc_id = ""
	var parts: PackedStringArray = chest_key.split(":")
	var fnum: int = int(parts[0].replace("f", "")) if parts.size() >= 1 else 0
	var loc_s: String = ("Surface (%s)" % parts[1]) if (fnum == 0 and parts.size() >= 2) else ("Mine F%d (%s)" % [fnum, parts[1] if parts.size() >= 2 else "0,0"])
	_title_lbl.text = "Stratum Vault Chest — %s" % loc_s
	_action_btn.text = "Deposit Selected Hotbar Item"
	_link_btn.visible = (_chest_storage != null); _gift_btn.visible = false; _reforge_btn.visible = false; _hint_btn.visible = false
	_lyra_hint_lbl.visible = false; visible = true; _refresh()


func _on_open_shop(npc_id: String, npc_name: String, shop_items: Array) -> void:
	_mode = &"SHOP"; _shop_npc_id = npc_id; _shop_items = shop_items
	var hts: int = _hub.state.get_npc_hearts(npc_id) if _hub != null else 0
	var disc_tag: String = " [-15%]" if hts >= 3 else ""
	_title_lbl.text = "%s — Guild Shop (%d/10 Hearts)%s" % [npc_name, hts, disc_tag]
	_action_btn.text = "Sell Selected (50%)"; _link_btn.visible = false
	_gift_btn.visible = (_hub != null)
	_reforge_btn.visible = (_hub != null and npc_id == "npc_smith_borin")
	_hint_btn.visible = (_hub != null and npc_id == "npc_guide_lyra")
	_lyra_hint_lbl.visible = false; visible = true; _refresh()


func _refresh() -> void:
	for ch: Node in _list_box.get_children(): ch.queue_free()
	var gd: Node = get_node_or_null("/root/GameData")
	if _inv == null: return
	var sel: Dictionary = _inv.get_selected_slot(); var sel_id: String = str(sel.get("id", ""))
	var inf_lvl: int = int(sel.get("infuse_lvl", 0))
	var inf_s: String = (" +%d" % inf_lvl) if inf_lvl > 0 else ""
	var sel_name: String = (_item_name(gd, sel_id) + inf_s) if not sel_id.is_empty() else "None"
	_sub_lbl.text = "Gold: %dg  |  Selected Hotbar: %s (x%d)" % [_inv.gold, sel_name, int(sel.get("qty", 0))]
	if _mode == &"CHEST" and _chest_storage != null:
		var linked: bool = _chest_storage.is_chest_linked(_chest_key)
		_link_btn.text = "Crafting Pool: LINKED" if linked else "Crafting Pool: UNLINKED"
		UIThemeV4.style_button(_link_btn, linked)
	if _mode == &"CHEST":
		for i: int in range(_chest_slots.size()):
			var sl: Dictionary = _chest_slots[i] as Dictionary
			var iid: String = str(sl.get("id", "")); var q: int = int(sl.get("qty", 0))
			if iid.is_empty() or q <= 0: continue
			var idx: int = i
			_add_item_row(gd, iid, "Take: %s  (x%d)" % [_item_name(gd, iid), q], true, func() -> void:
				var took: int = _inv.add_item(iid, q)
				if took >= q: _chest_slots[idx] = {}
				elif took > 0: _chest_slots[idx]["qty"] = q - took
				_refresh()
			)
	elif _mode == &"SHOP":
		var disc: float = _hub.quests.get_shop_discount_mult(_shop_npc_id) if _hub != null else 1.0
		for entry_v: Variant in _shop_items:
			var iid: String = str(entry_v)
			var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
			var price: int = maxi(4, int(roundf(float(maxi(5, int(def.get("value", 20)))) * disc)))
			_add_item_row(gd, iid, "Buy %s — %dg" % [_item_name(gd, iid), price], _inv.gold >= price, func() -> void:
				if _inv.gold >= price and _inv.add_item(iid, 1) > 0:
					_inv.gold -= price
					var eb: Node = get_node_or_null("/root/EventBus")
					if eb != null: eb.emit_signal(&"inventory_changed")
					var ad: Node = get_node_or_null("/root/AudioDirector")
					if ad != null: ad.call("play", "coin_buy")
					_refresh()
			)


func _add_item_row(gd: Node, iid: String, label_text: String, enabled: bool, on_click: Callable) -> void:
	var btn: Button = Button.new(); btn.custom_minimum_size = Vector2(0, 34); btn.disabled = not enabled
	UIThemeV4.style_button(btn, enabled); btn.pressed.connect(on_click)
	var row_desc: String = str((gd.call("get_item", iid) as Dictionary).get("desc", "")) if gd != null else ""
	btn.tooltip_text = "%s\n%s" % [_item_name(gd, iid), row_desc]
	var hb: HBoxContainer = HBoxContainer.new(); hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8; hb.offset_right = -8; hb.add_theme_constant_override("separation", 8); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	var icon_r: TextureRect = TextureRect.new(); icon_r.custom_minimum_size = Vector2(24, 24)
	icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if gd != null: icon_r.texture = gd.call("get_item_icon", iid) as Texture2D
	hb.add_child(icon_r)
	var lbl: Label = Label.new(); lbl.text = label_text; lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT if enabled else UIThemeV4.TEXT_MUTED)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(lbl)
	_list_box.add_child(btn)


func _on_ask_lyra() -> void:
	if _inv == null or _hub == null: return
	var housed_n: int = _spawner.housed_npcs.size() if _spawner != null else 1
	var res: Dictionary = LyraGuidanceSystem.get_next_hint(_inv, _hub.state, housed_n)
	var full_s: String = "Lyra's Guidance — %s: %s" % [str(res.get("title", "Next Step")), str(res.get("hint", ""))]
	_lyra_hint_lbl.text = full_s; _lyra_hint_lbl.visible = true
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"toast_requested", full_s, UIThemeV4.TEXT_TITLE)


func _on_primary_action() -> void:
	if _inv == null: return
	var sel: Dictionary = _inv.get_selected_slot(); var iid: String = str(sel.get("id", "")); var q: int = int(sel.get("qty", 0))
	if iid.is_empty() or q <= 0: return
	if _mode == &"CHEST":
		var added: int = _chest_storage.insert_into_slots(_chest_slots, iid, q) if _chest_storage != null else 0
		if added > 0: _inv.consume_selected(added); _refresh()
	elif _mode == &"SHOP":
		var gd: Node = get_node_or_null("/root/GameData")
		var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
		var sell_val: int = maxi(2, int(int(def.get("value", 10)) / 2))
		if _inv.consume_selected(1):
			_inv.gold += sell_val
			var eb2: Node = get_node_or_null("/root/EventBus")
			if eb2 != null: eb2.emit_signal(&"inventory_changed")
			var ad: Node = get_node_or_null("/root/AudioDirector")
			if ad != null: ad.call("play", "coin_sell")
			_refresh()


func _item_name(gd: Node, iid: String) -> String:
	if gd == null: return iid
	return str((gd.call("get_item", iid) as Dictionary).get("name", iid))


func _build_ui() -> void:
	var root: Control = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim: ColorRect = ColorRect.new(); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dim.color = UIThemeV4.BG_SCRIM; root.add_child(dim)
	var panel: PanelContainer = PanelContainer.new(); panel.set_anchors_preset(Control.PRESET_CENTER); panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.custom_minimum_size = Vector2(640, 470)
	panel.add_theme_stylebox_override("panel", UIThemeV4.make_panel()); root.add_child(panel)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); panel.add_child(vb)
	var hdr: HBoxContainer = HBoxContainer.new(); vb.add_child(hdr)
	_title_lbl = Label.new(); _title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _title_lbl.add_theme_font_size_override("font_size", 16); _title_lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE); hdr.add_child(_title_lbl)
	var btn_close: Button = Button.new(); btn_close.text = "Close [Esc]"; UIThemeV4.style_button(btn_close); btn_close.pressed.connect(close_ui); hdr.add_child(btn_close)
	_sub_lbl = Label.new(); _sub_lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_PARCHMENT); vb.add_child(_sub_lbl)
	_lyra_hint_lbl = Label.new(); _lyra_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lyra_hint_lbl.visible = false
	_lyra_hint_lbl.add_theme_font_size_override("font_size", 12); _lyra_hint_lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_GOLD); vb.add_child(_lyra_hint_lbl)
	var act_row: HBoxContainer = HBoxContainer.new(); act_row.add_theme_constant_override("separation", 6); vb.add_child(act_row)
	_action_btn = Button.new(); _action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; UIThemeV4.style_button(_action_btn, true); _action_btn.pressed.connect(_on_primary_action); act_row.add_child(_action_btn)
	_hint_btn = Button.new(); _hint_btn.text = "Ask Lyra: What's Next?"; _hint_btn.visible = false; UIThemeV4.style_button(_hint_btn, true); _hint_btn.pressed.connect(_on_ask_lyra); act_row.add_child(_hint_btn)
	_link_btn = Button.new(); _link_btn.text = "Crafting Pool: LINKED"; _link_btn.visible = false
	_link_btn.pressed.connect(func() -> void:
		if _chest_storage != null and not _chest_key.is_empty():
			_chest_storage.set_chest_linked(_chest_key, not _chest_storage.is_chest_linked(_chest_key)); _refresh()
	)
	act_row.add_child(_link_btn)
	_gift_btn = Button.new(); _gift_btn.text = "Gift Selected (+Hearts)"; _gift_btn.visible = false; UIThemeV4.style_button(_gift_btn)
	_gift_btn.pressed.connect(func() -> void:
		if _hub != null and not _shop_npc_id.is_empty():
			var gr: Dictionary = _hub.quests.gift_selected_item(_shop_npc_id, _inv, _paper_doll)
			if not bool(gr.get("ok", false)):
				var eb: Node = get_node_or_null("/root/EventBus")
				if eb != null: eb.emit_signal(&"toast_requested", str(gr.get("reason", "Cannot gift")), UIThemeV4.TEXT_CRIMSON)
			_refresh()
	)
	act_row.add_child(_gift_btn)
	_reforge_btn = Button.new(); _reforge_btn.text = "Reforge Selected"; _reforge_btn.visible = false; UIThemeV4.style_button(_reforge_btn)
	_reforge_btn.pressed.connect(func() -> void:
		if _hub != null:
			var rr: Dictionary = ReforgeTinkerSystem.reforge_selected_slot(_inv, _hub.state)
			if not bool(rr.get("ok", false)):
				var eb: Node = get_node_or_null("/root/EventBus")
				if eb != null: eb.emit_signal(&"toast_requested", str(rr.get("reason", "Cannot reforge")), UIThemeV4.TEXT_CRIMSON)
			_refresh()
	)
	act_row.add_child(_reforge_btn)
	var sc: ScrollContainer = ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; vb.add_child(sc)
	_list_box = VBoxContainer.new(); _list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _list_box.add_theme_constant_override("separation", 4); sc.add_child(_list_box)
