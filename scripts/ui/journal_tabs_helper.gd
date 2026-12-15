class_name JournalTabsHelper
extends RefCounted
## JournalTabsHelper — Modular builders for Archive Bundles, Guild Quests/NPCs & Reforge/Tiers tabs in [J] Journal (v4.5.0).


static func build_bundles_tab(box: VBoxContainer, hub: ProgressionHub, inv: InventoryComponent, refresh_cb: Callable) -> void:
	var gd: Node = _gd()
	for bdef: Dictionary in hub.bundles.get_bundle_defs():
		var bid: String = str(bdef.get("id", ""))
		var done: bool = hub.bundles.is_completed(bid)
		var card: VBoxContainer = make_card(box, "%s  [%s]" % [str(bdef.get("name", bid)), "COMPLETED" if done else "IN PROGRESS"])
		add_line(card, "Reward: %s" % str(bdef.get("reward_text", "")), Color(0.64, 0.98, 0.72) if done else Color(0.98, 0.88, 0.58))
		var reqs: Dictionary = bdef.get("requirements", {}) as Dictionary
		var parts: PackedStringArray = PackedStringArray()
		for iid_v: Variant in reqs.keys():
			var iid: String = str(iid_v)
			var need: int = int(reqs[iid_v])
			var cur: int = need if done else hub.bundles.get_donated_qty(bid, iid)
			parts.append("%s %d/%d" % [_iname(gd, iid), cur, need])
		add_line(card, "Items: %s" % "  ·  ".join(parts), Color(0.84, 0.90, 0.96))
		if not done and inv != null:
			var btn: Button = Button.new()
			btn.text = "Donate Matching Items from Backpack"
			btn.custom_minimum_size = Vector2(0, 30)
			var bid_c: String = bid
			btn.pressed.connect(func() -> void:
				var res: Dictionary = hub.bundles.donate_for_bundle(bid_c, inv)
				if not bool(res.get("ok", false)):
					var eb: Node = _eb()
					if eb != null: eb.emit_signal(&"toast_requested", "Gather required items in your backpack to donate!", Color(1.0, 0.62, 0.48))
				refresh_cb.call()
			)
			card.add_child(btn)


static func build_guild_quests_tab(box: VBoxContainer, hub: ProgressionHub, inv: InventoryComponent, spawner: WorldSpawner2D, doll: PaperDoll2D, refresh_cb: Callable) -> void:
	var gd: Node = _gd()
	var qcard: VBoxContainer = make_card(box, "Daily Guild Board Quests (Day %d — Rotates Daily)" % hub.quests.current_day)
	for q: Dictionary in hub.quests.get_daily_quests():
		var qid: String = str(q.get("id", ""))
		var done: bool = hub.quests.is_quest_completed(qid)
		var req_id: String = str(q.get("req_item", ""))
		var req_qty: int = int(q.get("req_qty", 1))
		var have: int = inv.count_item(req_id) if inv != null else 0
		var row: HBoxContainer = HBoxContainer.new(); row.add_theme_constant_override("separation", 8); qcard.add_child(row)
		var l: Label = Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.text = "%s — Bring %s (%d/%d)  |  Reward: %dg + %d XP + 80 Hearts" % [str(q.get("title", qid)), _iname(gd, req_id), mini(have, req_qty), req_qty, int(q.get("reward_gold", 60)), int(q.get("reward_xp", 40))]
		l.add_theme_color_override("font_color", Color(0.62, 0.98, 0.72) if done else Color(0.92, 0.90, 0.84))
		row.add_child(l)
		var b: Button = Button.new(); b.custom_minimum_size = Vector2(118, 30)
		b.text = "Completed" if done else "Turn In"
		b.disabled = done or have < req_qty
		var qid_c: String = qid
		b.pressed.connect(func() -> void:
			hub.quests.turn_in_quest(qid_c, inv, hub.skills, doll)
			refresh_cb.call()
		)
		row.add_child(b)

	var ncard: VBoxContainer = make_card(box, "Guild Residents & Friendship (3H: -15% Shop  |  6H: Gift  |  10H: Exclusive Dye)")
	var npcs: Dictionary = gd.get("npcs_by_id") as Dictionary if gd != null else {}
	for nid_v: Variant in npcs.keys():
		var nid: String = str(nid_v)
		var nd: Dictionary = npcs[nid] as Dictionary
		var housed: bool = spawner != null and spawner.housed_npcs.has(nid)
		var hts: int = hub.state.get_npc_hearts(nid)
		var prof: Dictionary = hub.quests.get_npc_profile(nid)
		var loved_names: PackedStringArray = PackedStringArray()
		for lv_v: Variant in prof.get("loved", []) as Array:
			loved_names.append(_iname(gd, str(lv_v)))
		add_line(ncard, "%s (%s) — %s  |  %d/10 Hearts  |  Loves: %s" % [str(nd.get("name", nid)), str(nd.get("role", "Guild")), "HOUSED" if housed else "Needs Room [H]", hts, ", ".join(loved_names)], Color(0.72, 0.96, 0.78) if housed else Color(0.88, 0.82, 0.74))


static func build_reforge_tiers_tab(box: VBoxContainer, hub: ProgressionHub, inv: InventoryComponent, refresh_cb: Callable) -> void:
	var gd: Node = _gd()
	var rcard: VBoxContainer = make_card(box, "Class Armor Set Bonus, Reforging & Tinker's Bench")
	var aset: Dictionary = ReforgeTinkerSystem.evaluate_armor_set(inv)
	var set_txt: String = "Active Set Bonus: %s — %s" % [str(aset.get("name", "")), str(aset.get("desc", ""))] if not aset.is_empty() else "Active Set Bonus: None (Equip 2+ matching armor pieces: Copper, Iron, Frostglass, Emberite, or Astral)"
	add_line(rcard, set_txt, Color(0.66, 0.98, 0.76) if not aset.is_empty() else Color(0.84, 0.86, 0.92))
	if inv != null:
		var sel: Dictionary = inv.get_selected_slot()
		var sid: String = str(sel.get("id", ""))
		var sdef: Dictionary = gd.call("get_item", sid) as Dictionary if (gd != null and not sid.is_empty()) else {}
		var rbtn: Button = Button.new(); rbtn.custom_minimum_size = Vector2(0, 30)
		var can_rf: bool = not sid.is_empty() and ReforgeTinkerSystem.can_reforge_item(sdef)
		var cost: int = ReforgeTinkerSystem.get_reforge_cost(sdef, hub.state) if can_rf else 0
		rbtn.disabled = not can_rf or inv.gold < cost
		rbtn.text = ("Reforge %s (%dg)" % [ReforgeTinkerSystem.format_item_name(sdef, str(sel.get("prefix", ""))), cost]) if can_rf else "Select a Weapon, Tool or Accessory in Hotbar to Reforge"
		rbtn.pressed.connect(func() -> void:
			ReforgeTinkerSystem.reforge_selected_slot(inv, hub.state); refresh_cb.call()
		)
		rcard.add_child(rbtn)
		for combo: Dictionary in ReforgeTinkerSystem.get_tinker_combos():
			var cid: String = str(combo.get("id", ""))
			var ins: Array = combo.get("inputs", []) as Array
			var has_all: bool = true
			var in_names: PackedStringArray = PackedStringArray()
			for iv: Variant in ins:
				in_names.append(_iname(gd, str(iv)))
				if inv.count_item(str(iv)) < 1: has_all = false
			var tbtn: Button = Button.new(); tbtn.custom_minimum_size = Vector2(0, 28); tbtn.disabled = not has_all
			tbtn.text = "Tinker Combine: %s  (Needs: %s)" % [str(combo.get("name", cid)), " + ".join(in_names)]
			var cid_c: String = cid
			tbtn.pressed.connect(func() -> void:
				ReforgeTinkerSystem.try_tinker_combine(cid_c, inv); refresh_cb.call()
			)
			rcard.add_child(tbtn)

	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for t_v: Variant in pdata.get("tiers", []) as Array:
		var t: Dictionary = t_v as Dictionary
		var gboss: String = str(t.get("gate_boss", ""))
		var done: bool = gboss.is_empty() or hub.state.has_defeated_boss(gboss)
		var card: VBoxContainer = make_card(box, "%s  [%s]" % [str(t.get("name", "")), "CLEARED" if done else "ACTIVE / LOCKED"])
		add_line(card, "Zone: %s  |  Materials: %s  |  Station: %s" % [str(t.get("zone", "")), str(t.get("materials", "")), str(t.get("station", ""))], Color(0.86, 0.90, 0.96))
		add_line(card, "Unlocks: %s" % str(t.get("unlock_summary", "")), Color(0.68, 0.96, 0.74) if done else Color(0.96, 0.86, 0.58))


static func make_card(box: VBoxContainer, title_s: String) -> VBoxContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new(); sb.bg_color = Color(0.13, 0.12, 0.20, 0.95); sb.border_color = Color(0.46, 0.42, 0.58, 0.82); sb.set_border_width_all(1); sb.set_corner_radius_all(5); sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb); box.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 5); pc.add_child(vb)
	var l: Label = Label.new(); l.text = title_s; l.add_theme_font_size_override("font_size", 13); l.add_theme_color_override("font_color", Color(0.98, 0.88, 0.54)); vb.add_child(l)
	return vb


static func add_line(parent: VBoxContainer, txt: String, col: Color) -> void:
	var l: Label = Label.new(); l.text = txt; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_font_size_override("font_size", 12); l.add_theme_color_override("font_color", col); parent.add_child(l)


static func _iname(gd: Node, iid: String) -> String:
	if gd == null: return iid
	return str((gd.call("get_item", iid) as Dictionary).get("name", iid))


static func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


static func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
