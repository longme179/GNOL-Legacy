class_name ChestShopUI
extends CanvasLayer
## ChestShopUI — Dual overlay for 20-slot Wooden Chest storage and Guild NPC Shops (v4.0).

signal closed()

var _inv: InventoryComponent = null
var _hub: ProgressionHub = null
var _paper_doll: PaperDoll2D = null
var _mode: StringName = &"NONE"
var _chest_key: String = ""
var _chest_slots: Array = []
var _shop_npc_id: String = ""
var _shop_items: Array = []
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _list_box: VBoxContainer = null
var _action_btn: Button = null
var _gift_btn: Button = null
var _reforge_btn: Button = null


func setup(inv: InventoryComponent, hub: ProgressionHub = null, doll: PaperDoll2D = null) -> void:
	_inv = inv
	_hub = hub
	_paper_doll = doll


func _ready() -> void:
	layer = 32
	_build_ui()
	visible = false
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect("open_chest_requested", _on_open_chest)
		eb.connect("open_shop_requested", _on_open_shop)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		if eb.is_connected("open_chest_requested", _on_open_chest): eb.disconnect("open_chest_requested", _on_open_chest)
		if eb.is_connected("open_shop_requested", _on_open_shop): eb.disconnect("open_shop_requested", _on_open_shop)


func close_ui() -> void:
	visible = false
	_mode = &"NONE"
	closed.emit()


func _on_open_chest(chest_key: String, chest_slots: Array) -> void:
	_mode = &"CHEST"; _chest_key = chest_key; _chest_slots = chest_slots; _shop_npc_id = ""
	var parts: PackedStringArray = chest_key.split(":")
	var fnum: int = int(parts[0].replace("f", "")) if parts.size() >= 1 else 0
	var loc_s: String = ("Surface (%s)" % parts[1]) if (fnum == 0 and parts.size() >= 2) else ("Mine F%d (%s)" % [fnum, parts[1] if parts.size() >= 2 else "0,0"])
	_title_lbl.text = "Wooden Chest — %s" % loc_s
	_action_btn.text = "Deposit Selected Hotbar Item"
	_gift_btn.visible = false; _reforge_btn.visible = false
	visible = true; _refresh()


func _on_open_shop(npc_id: String, npc_name: String, shop_items: Array) -> void:
	_mode = &"SHOP"; _shop_npc_id = npc_id; _shop_items = shop_items
	var hts: int = _hub.state.get_npc_hearts(npc_id) if _hub != null else 0
	var disc_tag: String = " [-15%]" if hts >= 3 else ""
	_title_lbl.text = "%s — Guild Shop (%d/10 Hearts)%s" % [npc_name, hts, disc_tag]
	_action_btn.text = "Sell Selected (50%)"
	_gift_btn.visible = (_hub != null)
	_reforge_btn.visible = (_hub != null and npc_id == "npc_smith_borin")
	visible = true; _refresh()


func _refresh() -> void:
	for ch: Node in _list_box.get_children():
		ch.queue_free()
	var gd: Node = get_node_or_null("/root/GameData")
	if _inv == null:
		return
	var sel: Dictionary = _inv.get_selected_slot()
	var sel_id: String = str(sel.get("id", ""))
	var sel_name: String = _item_name(gd, sel_id) if not sel_id.is_empty() else "None"
	_sub_lbl.text = "Gold: %dg  |  Selected Hotbar: %s (x%d)" % [_inv.gold, sel_name, int(sel.get("qty", 0))]

	if _mode == &"CHEST":
		for i: int in range(_chest_slots.size()):
			var sl: Dictionary = _chest_slots[i] as Dictionary
			var iid: String = str(sl.get("id", ""))
			var q: int = int(sl.get("qty", 0))
			if iid.is_empty() or q <= 0:
				continue
			var btn: Button = Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.text = "Take: %s  (x%d)" % [_item_name(gd, iid), q]
			if gd != null:
				btn.icon = gd.call("get_item_icon", iid) as Texture2D
				btn.expand_icon = true
			var idx: int = i
			btn.pressed.connect(func() -> void:
				var took: int = _inv.add_item(iid, q)
				if took >= q: _chest_slots[idx] = {}
				elif took > 0: _chest_slots[idx]["qty"] = q - took
				_refresh()
			)
			_list_box.add_child(btn)
	elif _mode == &"SHOP":
		var disc: float = _hub.quests.get_shop_discount_mult(_shop_npc_id) if _hub != null else 1.0
		for entry_v: Variant in _shop_items:
			var iid: String = str(entry_v)
			var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
			var price: int = maxi(4, int(roundf(float(maxi(5, int(def.get("value", 20)))) * disc)))
			var btn: Button = Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.disabled = _inv.gold < price
			btn.text = "Buy %s — %dg" % [_item_name(gd, iid), price]
			if gd != null:
				btn.icon = gd.call("get_item_icon", iid) as Texture2D
				btn.expand_icon = true
			btn.pressed.connect(func() -> void:
				if _inv.gold >= price and _inv.add_item(iid, 1) > 0:
					_inv.gold -= price
					var eb: Node = get_node_or_null("/root/EventBus")
					if eb != null: eb.emit_signal(&"inventory_changed")
					var ad: Node = get_node_or_null("/root/AudioDirector")
					if ad != null: ad.call("play_pickup")
					_refresh()
			)
			_list_box.add_child(btn)


func _on_primary_action() -> void:
	if _inv == null:
		return
	var sel: Dictionary = _inv.get_selected_slot()
	var iid: String = str(sel.get("id", ""))
	var q: int = int(sel.get("qty", 0))
	if iid.is_empty() or q <= 0:
		return
	if _mode == &"CHEST":
		var gd_c: Node = get_node_or_null("/root/GameData")
		var max_st: int = maxi(1, int((gd_c.call("get_item", iid) as Dictionary).get("max_stack", 99))) if gd_c != null else 99
		for i: int in range(_chest_slots.size()):
			var sl: Dictionary = _chest_slots[i] as Dictionary
			if str(sl.get("id", "")) == iid and int(sl.get("qty", 0)) < max_st:
				var add_n: int = mini(q, max_st - int(sl.get("qty", 0)))
				sl["qty"] = int(sl["qty"]) + add_n
				_inv.consume_selected(add_n)
				_refresh()
				return
		for i: int in range(_chest_slots.size()):
			var sl2: Dictionary = _chest_slots[i] as Dictionary
			if sl2.is_empty():
				_chest_slots[i] = {"id": iid, "qty": q}
				_inv.consume_selected(q)
				_refresh()
				return
	elif _mode == &"SHOP":
		var gd: Node = get_node_or_null("/root/GameData")
		var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
		var sell_val: int = maxi(2, int(int(def.get("value", 10)) / 2))
		if _inv.consume_selected(1):
			_inv.gold += sell_val
			var eb2: Node = get_node_or_null("/root/EventBus")
			if eb2 != null: eb2.emit_signal(&"inventory_changed")
			var ad: Node = get_node_or_null("/root/AudioDirector")
			if ad != null: ad.call("play_pickup")
			_refresh()


func _item_name(gd: Node, iid: String) -> String:
	if gd == null: return iid
	var d: Dictionary = gd.call("get_item", iid) as Dictionary
	return str(d.get("name", iid))


func _build_ui() -> void:
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.06, 0.62)
	root.add_child(dim)

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(600, 440)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.14, 0.96)
	sb.border_color = Color(0.84, 0.72, 0.44, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	hdr.add_child(_title_lbl)
	var btn_close: Button = Button.new()
	btn_close.text = "Close [Esc]"
	btn_close.pressed.connect(close_ui)
	hdr.add_child(btn_close)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	vb.add_child(_sub_lbl)

	var act_row: HBoxContainer = HBoxContainer.new(); act_row.add_theme_constant_override("separation", 6); vb.add_child(act_row)
	_action_btn = Button.new(); _action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _action_btn.pressed.connect(_on_primary_action); act_row.add_child(_action_btn)
	_gift_btn = Button.new(); _gift_btn.text = "Gift Selected (+Hearts)"; _gift_btn.visible = false
	_gift_btn.pressed.connect(func() -> void:
		if _hub != null and not _shop_npc_id.is_empty():
			var gr: Dictionary = _hub.quests.gift_selected_item(_shop_npc_id, _inv, _paper_doll)
			if not bool(gr.get("ok", false)):
				var eb: Node = get_node_or_null("/root/EventBus")
				if eb != null: eb.emit_signal(&"toast_requested", str(gr.get("reason", "Cannot gift")), Color(1.0, 0.58, 0.45))
			_refresh()
	)
	act_row.add_child(_gift_btn)
	_reforge_btn = Button.new(); _reforge_btn.text = "Reforge Selected"; _reforge_btn.visible = false
	_reforge_btn.pressed.connect(func() -> void:
		if _hub != null:
			var rr: Dictionary = ReforgeTinkerSystem.reforge_selected_slot(_inv, _hub.state)
			if not bool(rr.get("ok", false)):
				var eb: Node = get_node_or_null("/root/EventBus")
				if eb != null: eb.emit_signal(&"toast_requested", str(rr.get("reason", "Cannot reforge")), Color(1.0, 0.58, 0.45))
			_refresh()
	)
	act_row.add_child(_reforge_btn)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	sc.add_child(_list_box)
