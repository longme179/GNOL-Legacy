class_name RunesmithModalView
extends RefCounted
## RunesmithModalView — UI builder, row rendering & detail formatter for RunesmithModal (P2-T6).


static func build_ui(modal: CanvasLayer, tab_count: int) -> Dictionary:
	modal.add_to_group(&"gnol_modals")
	var focus_guard: FocusGuard = modal.get_node_or_null("FocusGuard") as FocusGuard
	if focus_guard == null:
		focus_guard = FocusGuard.new()
		focus_guard.name = "FocusGuard"
		modal.add_child(focus_guard)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.04, 0.08, 0.84)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(center)

	var panel_card: PanelContainer = PanelContainer.new()
	panel_card.custom_minimum_size = Vector2(960.0, 560.0)
	panel_card.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.09, 0.08, 0.14, 0.97), Color(0.84, 0.69, 0.40, 0.92), 2, 18.0))
	center.add_child(panel_card)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 8)
	panel_card.add_child(main_vbox)

	var lbl_title: Label = InventoryModalView.make_label(main_vbox, 20, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_summary: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.76, 0.92, 0.84), HORIZONTAL_ALIGNMENT_CENTER)
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_bar.add_theme_constant_override("separation", 18)
	main_vbox.add_child(tab_bar)
	var tab_labels: Array[Label] = []
	for _i: int in range(tab_count):
		tab_labels.append(InventoryModalView.make_label(tab_bar, 15, Color(0.75, 0.78, 0.86)))
	var lbl_step: Label = InventoryModalView.make_label(tab_bar, 13, Color(0.68, 0.92, 0.82))

	var split: HBoxContainer = HBoxContainer.new()
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_theme_constant_override("separation", 14)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(split)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440.0, 330.0)
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_child(scroll)

	var list_vbox: VBoxContainer = VBoxContainer.new()
	list_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_theme_constant_override("separation", 6)
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_vbox)

	var empty_btn: Button = InventoryModalView.create_slot_button("", true)
	empty_btn.custom_minimum_size = Vector2(420.0, 44.0)
	empty_btn.visible = false

	var detail_panel: PanelContainer = PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.13, 0.12, 0.20, 0.96), Color(0.45, 0.42, 0.60, 0.85), 1, 14.0))
	split.add_child(detail_panel)

	var detail_vbox: VBoxContainer = VBoxContainer.new()
	detail_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_vbox.add_theme_constant_override("separation", 8)
	detail_panel.add_child(detail_vbox)
	var lbl_detail_title: Label = InventoryModalView.make_label(detail_vbox, 17, Color(0.99, 0.89, 0.56))
	var lbl_detail_body: Label = InventoryModalView.make_label(detail_vbox, 13, Color(0.88, 0.90, 0.95))
	var lbl_detail_state: Label = InventoryModalView.make_label(detail_vbox, 13, Color(0.56, 0.94, 0.78))

	var lbl_status: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.98, 0.82, 0.48))
	var lbl_hints: Label = InventoryModalView.make_label(main_vbox, 12, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	return {
		"focus_guard": focus_guard, "backdrop": backdrop, "panel_card": panel_card,
		"lbl_title": lbl_title, "lbl_summary": lbl_summary, "tab_labels": tab_labels,
		"lbl_step": lbl_step, "list_vbox": list_vbox, "empty_btn": empty_btn,
		"lbl_detail_title": lbl_detail_title, "lbl_detail_body": lbl_detail_body,
		"lbl_detail_state": lbl_detail_state, "lbl_status": lbl_status, "lbl_hints": lbl_hints,
	}


static func rebuild_list(
	modal: Node, list_vbox: VBoxContainer, empty_btn: Button, rows: Array[String],
	on_focus: Callable, on_press: Callable
) -> Array[Button]:
	for child: Node in list_vbox.get_children():
		list_vbox.remove_child(child)
		if child != empty_btn:
			child.queue_free()
	var buttons: Array[Button] = []
	if rows.is_empty():
		empty_btn.text = InventoryModalView.t(modal, &"RUNESMITH_EMPTY_LIST")
		empty_btn.visible = true
		list_vbox.add_child(empty_btn)
		return buttons
	empty_btn.visible = false
	for i: int in range(rows.size()):
		var btn: Button = InventoryModalView.create_slot_button(rows[i], false)
		btn.custom_minimum_size = Vector2(420.0, 42.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_entered.connect(on_focus.bind(i))
		btn.pressed.connect(on_press.bind(i))
		list_vbox.add_child(btn)
		buttons.append(btn)
	FocusGuard.wire_vertical_focus_loop(buttons)
	return buttons


static func build_donor_rows(modal: Node, entries: Array[Dictionary]) -> Array[String]:
	var rows: Array[String] = []
	for e: Dictionary in entries:
		var it: ItemInstance = e["item"] as ItemInstance
		rows.append(InventoryModalView.t(modal, &"RUNESMITH_ITEM_ROW", {
			"name": InventoryModalView.item_label(modal, it),
			"tier": it.tier, "slot": String(it.equip_slot),
			"affixes": it.affixes.size(), "source": str(e.get("source", "")),
		}))
	return rows


static func build_affix_rows(modal: Node, donor: ItemInstance) -> Array[String]:
	var rows: Array[String] = []
	if donor == null:
		return rows
	for af: Dictionary in donor.affixes:
		var nk: StringName = StringName(str(af.get("name_key", af.get("id", ""))))
		rows.append(InventoryModalView.t(modal, &"RUNESMITH_AFFIX_ROW", {
			"name": InventoryModalView.t(modal, nk),
			"pool": str(af.get("pool", "A")),
		}))
	return rows


static func build_target_rows(modal: Node, mgr: GuildHallManager, donor: ItemInstance, affix_idx: int, targets: Array[Dictionary]) -> Array[String]:
	var rows: Array[String] = []
	for e: Dictionary in targets:
		var it: ItemInstance = e["item"] as ItemInstance
		var chk: Dictionary = mgr.can_transfer_affix(donor, affix_idx, it, true)
		var tag_key: StringName = &"RUNESMITH_TAG_COMPATIBLE" if bool(chk.get("ok", false)) else &"RUNESMITH_TAG_BLOCKED"
		rows.append(InventoryModalView.t(modal, &"RUNESMITH_TARGET_ROW", {
			"tag": InventoryModalView.t(modal, tag_key),
			"name": InventoryModalView.item_label(modal, it),
			"tier": it.tier, "slot": String(it.equip_slot),
			"affixes": it.affixes.size(),
		}))
	return rows


static func build_station_rows(modal: Node, mgr: GuildHallManager, station_ids: Array[StringName]) -> Array[String]:
	var rows: Array[String] = []
	for sid: StringName in station_ids:
		var def: Dictionary = mgr.get_station_def(sid)
		rows.append(InventoryModalView.t(modal, &"GUILD_STATION_ROW", {
			"name": InventoryModalView.t(modal, def.get("name_key", sid) as StringName),
			"level": mgr.get_station_level(sid),
			"max": GuildHallManager.MAX_STATION_LEVEL,
		}))
	return rows


static func render_transfer_detail(
	modal: Node, ui: Dictionary, mgr: GuildHallManager, step: int,
	donor: ItemInstance, affix_idx: int, selected: Dictionary
) -> void:
	var t_lbl: Label = ui["lbl_detail_title"] as Label
	var b_lbl: Label = ui["lbl_detail_body"] as Label
	var s_lbl: Label = ui["lbl_detail_state"] as Label
	if selected.is_empty():
		t_lbl.text = InventoryModalView.t(modal, &"RUNESMITH_EMPTY_LIST")
		b_lbl.text = ""
		s_lbl.text = ""
		return
	if step == 1:
		var af: Dictionary = selected
		t_lbl.text = InventoryModalView.t(modal, StringName(str(af.get("name_key", af.get("id", "")))))
		b_lbl.text = InventoryModalView.t(modal, StringName(str(af.get("desc_key", ""))))
		s_lbl.text = InventoryModalView.t(modal, &"RUNESMITH_TRANSFER_COST", {"shards": mgr.get_transfer_shard_cost()})
		return
	var it: ItemInstance = selected.get("item") as ItemInstance
	t_lbl.text = InventoryModalView.item_label(modal, it)
	var af_names: PackedStringArray = PackedStringArray()
	for af_d: Dictionary in it.affixes:
		af_names.append(InventoryModalView.t(modal, StringName(str(af_d.get("name_key", af_d.get("id", ""))))))
	var af_str: String = ", ".join(af_names) if not af_names.is_empty() else InventoryModalView.t(modal, &"COMPARE_AFFIXES_NONE")
	b_lbl.text = InventoryModalView.t(modal, &"RUNESMITH_ITEM_DETAIL", {
		"tier": it.tier, "rarity": String(it.rarity), "slot": String(it.equip_slot),
		"cat": String(it.category), "dmg": it.base_damage, "count": it.affixes.size(), "affixes": af_str,
	})
	if step == 0:
		var gain: Dictionary = mgr.get_salvage_yield(it)
		s_lbl.text = InventoryModalView.t(modal, &"RUNESMITH_SALVAGE_HINT", {"shards": int(gain["shards"]), "gold": int(gain["gold"])})
	else:
		var chk: Dictionary = mgr.can_transfer_affix(donor, affix_idx, it, true)
		if bool(chk.get("ok", false)):
			s_lbl.text = InventoryModalView.t(modal, &"RUNESMITH_COMPAT_OK", {"shards": int(chk["cost_shards"])})
		else:
			s_lbl.text = InventoryModalView.t(modal, StringName(str(chk.get("reason", "RUNESMITH_ERR_INVALID_PAIR"))))


static func render_station_detail(modal: Node, ui: Dictionary, mgr: GuildHallManager, sid: StringName, run_seed: String) -> void:
	var def: Dictionary = mgr.get_station_def(sid)
	(ui["lbl_detail_title"] as Label).text = InventoryModalView.t(modal, def.get("name_key", sid) as StringName)
	var lvl: int = mgr.get_station_level(sid)
	var extra: String = ""
	if sid == GuildHallManager.STATION_ASTROLABE:
		var fc: Array[Dictionary] = mgr.forecast_overworld_chunks(run_seed, Vector2i.ZERO)
		var lines: PackedStringArray = PackedStringArray()
		for i: int in range(mini(4, fc.size())):
			var c: Vector2i = fc[i]["chunk"] as Vector2i
			lines.append("(%d,%d): %s" % [c.x, c.y, InventoryModalView.t(modal, StringName(str(fc[i]["name_key"])))])
		extra = InventoryModalView.t(modal, &"GUILD_ASTROLABE_PREVIEW", {"forecast": ", ".join(lines) if not lines.is_empty() else InventoryModalView.t(modal, &"GUILD_PREVIEW_LOCKED")})
	elif sid == GuildHallManager.STATION_RUNESMITH:
		extra = InventoryModalView.t(modal, &"GUILD_RUNESMITH_PREVIEW", {"cost": mgr.get_transfer_shard_cost(), "bonus": lvl * 2})
	else:
		var opts: Array[Dictionary] = mgr.get_quartermaster_loadout_options()
		var names: PackedStringArray = PackedStringArray()
		for o: Dictionary in opts:
			names.append(InventoryModalView.t(modal, StringName(str(o.get("name_key", "")))))
		extra = InventoryModalView.t(modal, &"GUILD_QUARTERMASTER_PREVIEW", {"items": ", ".join(names)})
	(ui["lbl_detail_body"] as Label).text = "%s\n\n%s" % [InventoryModalView.t(modal, def.get("desc_key", sid) as StringName), extra]
	var cost: Dictionary = mgr.get_next_upgrade_cost(sid)
	if cost.is_empty():
		(ui["lbl_detail_state"] as Label).text = InventoryModalView.t(modal, &"GUILD_STATION_MAXED")
	else:
		(ui["lbl_detail_state"] as Label).text = InventoryModalView.t(modal, &"GUILD_STATION_COST", {
			"next_lvl": lvl + 1, "shards": int(cost["shards"]), "gold": int(cost["gold"]), "fame": int(cost["fame"])
		})
