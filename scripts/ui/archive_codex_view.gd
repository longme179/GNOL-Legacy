class_name ArchiveCodexView
extends RefCounted
## ArchiveCodexView — UI builder, row rendering & localized detail formatter for ArchiveCodexModal (P2-T5).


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
	backdrop.color = Color(0.04, 0.04, 0.08, 0.82)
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

	var split: HBoxContainer = HBoxContainer.new()
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_theme_constant_override("separation", 14)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(split)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430.0, 340.0)
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_child(scroll)

	var list_vbox: VBoxContainer = VBoxContainer.new()
	list_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.add_theme_constant_override("separation", 6)
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_vbox)

	var empty_btn: Button = InventoryModalView.create_slot_button("", true)
	empty_btn.custom_minimum_size = Vector2(410.0, 44.0)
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
		"list_vbox": list_vbox, "empty_btn": empty_btn, "lbl_detail_title": lbl_detail_title,
		"lbl_detail_body": lbl_detail_body, "lbl_detail_state": lbl_detail_state,
		"lbl_status": lbl_status, "lbl_hints": lbl_hints,
	}


static func t(ctx: Node, key: StringName, params: Dictionary = {}) -> String:
	return InventoryModalView.t(ctx, key, params)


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
		empty_btn.text = t(modal, &"ARCHIVE_EMPTY_LIST")
		empty_btn.visible = true
		list_vbox.add_child(empty_btn)
		return buttons
	empty_btn.visible = false
	for i: int in range(rows.size()):
		var btn: Button = InventoryModalView.create_slot_button(rows[i], false)
		btn.custom_minimum_size = Vector2(410.0, 42.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_entered.connect(on_focus.bind(i))
		btn.pressed.connect(on_press.bind(i))
		list_vbox.add_child(btn)
		buttons.append(btn)
	FocusGuard.wire_vertical_focus_loop(buttons)
	return buttons


static func build_relic_rows(modal: Node, archive_mgr: RelicArchiveManager, gs: Node, relics: Array[Dictionary]) -> Array[String]:
	var rows: Array[String] = []
	for entry: Dictionary in relics:
		var rid: String = str(entry.get("id", ""))
		var name_str: String = t(modal, StringName(str(entry.get("i18n_name_key", rid))))
		var biome_str: String = _biome_label(modal, archive_mgr.registry, str(entry.get("biome_id", "")))
		var row_key: StringName = &"ARCHIVE_RELIC_ROW_LOCKED"
		if archive_mgr.is_relic_donated(rid, gs):
			row_key = &"ARCHIVE_RELIC_ROW_DONATED"
		elif archive_mgr.can_donate_relic(rid, gs):
			row_key = &"ARCHIVE_RELIC_ROW_READY"
		rows.append(t(modal, row_key, {"name": name_str, "biome": biome_str}))
	return rows


static func build_mastery_rows(modal: Node, tracker: MasteryTracker, quests: Array[Dictionary]) -> Array[String]:
	var rows: Array[String] = []
	for q: Dictionary in quests:
		var qid: String = str(q.get("id", ""))
		var ckey: String = str(q.get("stat_counter_key", ""))
		var cnt: int = tracker.get_counter(ckey)
		var ms_arr: Array = q.get("milestones", []) as Array
		var claimed: int = 0
		var next_target: int = -1
		for ms_v: Variant in ms_arr:
			var ms: Dictionary = ms_v as Dictionary
			var tier_idx: int = int(ms.get("tier_index", 1))
			var target: int = int(ms.get("target_count", 1))
			if tracker.is_milestone_claimed(qid, tier_idx):
				claimed += 1
			elif next_target < 0 or target < next_target:
				next_target = target
		if claimed == ms_arr.size() and not ms_arr.is_empty():
			next_target = int((ms_arr[ms_arr.size() - 1] as Dictionary).get("target_count", 1))
		elif next_target < 0:
			next_target = 1
		rows.append(t(modal, &"ARCHIVE_MASTERY_ROW", {
			"claimed": claimed, "total_ms": ms_arr.size(),
			"name": t(modal, StringName(str(q.get("i18n_name_key", qid)))),
			"count": cnt, "next_target": next_target,
		}))
	return rows


static func render_relic_detail(modal: Node, ui: Dictionary, archive_mgr: RelicArchiveManager, gs: Node, entry: Dictionary) -> void:
	if entry.is_empty():
		(ui["lbl_detail_title"] as Label).text = t(modal, &"ARCHIVE_EMPTY_LIST")
		(ui["lbl_detail_body"] as Label).text = ""
		(ui["lbl_detail_state"] as Label).text = ""
		return
	var reg: ResourceRegistry = archive_mgr.registry
	var rid: String = str(entry.get("id", ""))
	(ui["lbl_detail_title"] as Label).text = t(modal, StringName(str(entry.get("i18n_name_key", rid))))
	var item_def: Dictionary = reg.get_item(str(entry.get("item_id", "")))
	var item_name: String = t(modal, StringName(str(item_def.get("name_key", entry.get("item_id", "")))))
	var cos_id: String = str(entry.get("reward_cosmetic_id", ""))
	var dye_id: String = str(entry.get("reward_dye_id", ""))
	var exp_id: String = str(entry.get("hideout_expansion_id", ""))
	var none_str: String = t(modal, &"ARCHIVE_REWARD_NONE")
	(ui["lbl_detail_body"] as Label).text = t(modal, &"ARCHIVE_RELIC_DETAIL", {
		"desc": t(modal, StringName(str(entry.get("i18n_desc_key", "")))),
		"lore": t(modal, StringName(str(entry.get("i18n_lore_key", entry.get("i18n_desc_key", ""))))),
		"item": item_name,
		"biome": _biome_label(modal, reg, str(entry.get("biome_id", ""))),
		"fame": int(entry.get("fame_reward", 0)),
		"cosmetic": MetaProgressionState.format_reward_label(reg, null, "COSMETIC", cos_id, 0) if not cos_id.is_empty() else none_str,
		"dye": MetaProgressionState.format_reward_label(reg, null, "DYE_PALETTE", dye_id, 0) if not dye_id.is_empty() else none_str,
		"expansion": MetaProgressionState.format_reward_label(reg, null, "HIDEOUT_EXPANSION", exp_id, 0) if not exp_id.is_empty() else none_str,
	})
	var state_lbl: Label = ui["lbl_detail_state"] as Label
	if archive_mgr.is_relic_donated(rid, gs):
		state_lbl.text = t(modal, &"ARCHIVE_RELIC_STATUS_DONATED")
	else:
		var match_info: Dictionary = archive_mgr.find_donatable_item_for_relic(rid, gs)
		if not match_info.is_empty():
			var src_key: StringName = &"ARCHIVE_SOURCE_INVENTORY" if str(match_info.get("source", "")) == "inventory" else &"ARCHIVE_SOURCE_STASH"
			state_lbl.text = t(modal, &"ARCHIVE_RELIC_STATUS_READY", {"source": t(modal, src_key)})
		else:
			state_lbl.text = t(modal, &"ARCHIVE_RELIC_STATUS_MISSING", {"item": item_name})


static func render_mastery_detail(modal: Node, ui: Dictionary, tracker: MasteryTracker, q: Dictionary) -> void:
	if q.is_empty():
		(ui["lbl_detail_title"] as Label).text = t(modal, &"ARCHIVE_EMPTY_LIST")
		(ui["lbl_detail_body"] as Label).text = ""
		(ui["lbl_detail_state"] as Label).text = ""
		return
	var qid: String = str(q.get("id", ""))
	var cnt: int = tracker.get_counter(str(q.get("stat_counter_key", "")))
	(ui["lbl_detail_title"] as Label).text = t(modal, StringName(str(q.get("i18n_name_key", qid))))
	var ms_lines: PackedStringArray = PackedStringArray()
	for ms_v: Variant in q.get("milestones", []) as Array:
		var ms: Dictionary = ms_v as Dictionary
		var tier_idx: int = int(ms.get("tier_index", 1))
		var target: int = int(ms.get("target_count", 1))
		var reward_str: String = MetaProgressionState.format_reward_label(
			tracker.registry, null, str(ms.get("reward_type", "")), str(ms.get("reward_id", "")), int(ms.get("fame", 0))
		)
		var line_key: StringName = &"ARCHIVE_MILESTONE_LINE_DONE" if tracker.is_milestone_claimed(qid, tier_idx) else &"ARCHIVE_MILESTONE_LINE_TODO"
		ms_lines.append(t(modal, line_key, {"tier": tier_idx, "count": mini(cnt, target), "target": target, "reward": reward_str, "fame": int(ms.get("fame", 0))}))
	(ui["lbl_detail_body"] as Label).text = t(modal, &"ARCHIVE_MASTERY_DETAIL", {
		"desc": t(modal, StringName(str(q.get("i18n_desc_key", "")))),
		"category": str(q.get("category", "")),
		"count": cnt,
		"milestones": "\n".join(ms_lines),
	})
	(ui["lbl_detail_state"] as Label).text = ""


static func build_tab_data(modal: Node, tab_id: StringName, archive_mgr: RelicArchiveManager, tracker: MasteryTracker, gs: Node) -> Dictionary:
	if tab_id == &"RELICS":
		var entries: Array[Dictionary] = archive_mgr.get_all_relics()
		return {"entries": entries, "rows": build_relic_rows(modal, archive_mgr, gs, entries)}
	if tab_id == &"MASTERY":
		var q_entries: Array[Dictionary] = tracker.get_all_quests()
		return {"entries": q_entries, "rows": build_mastery_rows(modal, tracker, q_entries)}
	return ArchiveCodexLoreView.build_tab_data(modal, archive_mgr.registry, tab_id)

static func render_tab_detail(modal: Node, ui: Dictionary, tab_id: StringName, archive_mgr: RelicArchiveManager, tracker: MasteryTracker, gs: Node, entry: Dictionary) -> void:
	if tab_id == &"RELICS": render_relic_detail(modal, ui, archive_mgr, gs, entry)
	elif tab_id == &"MASTERY": render_mastery_detail(modal, ui, tracker, entry)
	else: ArchiveCodexLoreView.render_detail(modal, ui, archive_mgr.registry, tab_id, entry)

static func _biome_label(modal: Node, reg: ResourceRegistry, biome_id: String) -> String:
	if reg == null or biome_id.is_empty(): return biome_id
	return t(modal, StringName(str(reg.get_biome(biome_id).get("i18n_name_key", biome_id))))
