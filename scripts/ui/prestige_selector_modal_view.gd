class_name PrestigeSelectorModalView
extends RefCounted
## PrestigeSelectorModalView — UI builder & layout helper for PrestigeSelectorModal (P4-T4).


static func build_ui(modal: CanvasLayer, on_focus: Callable, on_press: Callable) -> Dictionary:
	modal.add_to_group(&"gnol_modals")
	var focus_guard: FocusGuard = modal.get_node_or_null("FocusGuard") as FocusGuard
	if focus_guard == null:
		focus_guard = FocusGuard.new()
		focus_guard.name = "FocusGuard"
		focus_guard.process_mode = Node.PROCESS_MODE_ALWAYS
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
	panel_card.custom_minimum_size = Vector2(920.0, 500.0)
	panel_card.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.09, 0.08, 0.14, 0.97), Color(0.90, 0.72, 0.42, 0.94), 2, 14.0))
	center.add_child(panel_card)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 6)
	panel_card.add_child(main_vbox)

	var lbl_title: Label = InventoryModalView.make_label(main_vbox, 19, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_summary: Label = InventoryModalView.make_label(main_vbox, 12, Color(0.74, 0.92, 0.86), HORIZONTAL_ALIGNMENT_CENTER)

	var split: HBoxContainer = HBoxContainer.new()
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	main_vbox.add_child(split)

	var list_vbox: VBoxContainer = VBoxContainer.new()
	list_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vbox.custom_minimum_size = Vector2(360.0, 0.0)
	list_vbox.add_theme_constant_override("separation", 2)
	split.add_child(list_vbox)

	var row_buttons: Array[Button] = []
	for h: int in range(ResonancePrestigeModifier.MIN_HEAT, ResonancePrestigeModifier.MAX_HEAT + 1):
		var btn: Button = InventoryModalView.create_slot_button("", false)
		btn.name = "HeatBtn_%d" % h
		btn.custom_minimum_size = Vector2(360.0, 28.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		btn.focus_entered.connect(on_focus.bind(h))
		btn.pressed.connect(on_press.bind(h))
		list_vbox.add_child(btn)
		row_buttons.append(btn)
	FocusGuard.wire_vertical_focus_loop(row_buttons)

	var detail_vbox: VBoxContainer = VBoxContainer.new()
	detail_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_vbox.add_theme_constant_override("separation", 8)
	split.add_child(detail_vbox)

	var lbl_detail_header: Label = InventoryModalView.make_label(detail_vbox, 15, Color(0.99, 0.88, 0.56))
	var lbl_detail_rules: Label = InventoryModalView.make_label(detail_vbox, 12, Color(0.88, 0.90, 0.96))
	lbl_detail_rules.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lbl_detail_reward: Label = InventoryModalView.make_label(detail_vbox, 13, Color(0.76, 0.96, 0.80))

	var lbl_status: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.98, 0.82, 0.48), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_hints: Label = InventoryModalView.make_label(main_vbox, 11, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER)

	return {
		"focus_guard": focus_guard,
		"backdrop": backdrop,
		"panel_card": panel_card,
		"row_buttons": row_buttons,
		"lbl_title": lbl_title,
		"lbl_summary": lbl_summary,
		"lbl_detail_header": lbl_detail_header,
		"lbl_detail_rules": lbl_detail_rules,
		"lbl_detail_reward": lbl_detail_reward,
		"lbl_status": lbl_status,
		"lbl_hints": lbl_hints,
	}


static func refresh_labels(
	modal: Node,
	ui: Dictionary,
	gs: Variant,
	reg: ResourceRegistry,
	selected_heat: int,
	status_msg: String
) -> void:
	var active_heat: int = ResonancePrestigeModifier.get_active_heat(gs)
	var unlocked_heat: int = ResonancePrestigeModifier.get_highest_unlocked_heat(gs)
	var cleared_heat: int = ResonancePrestigeModifier.get_cleared_max_heat(gs)
	var active_mythic: int = ResonancePrestigeModifier.get_mythic_weight_bonus(active_heat, reg)

	(ui["lbl_title"] as Label).text = InventoryModalView.t(modal, &"PRESTIGE_MODAL_TITLE")
	(ui["lbl_summary"] as Label).text = InventoryModalView.t(modal, &"PRESTIGE_ACTIVE_SUMMARY", {
		"active": active_heat,
		"unlocked": unlocked_heat,
		"cleared": cleared_heat,
		"mythic": active_mythic,
	})
	(ui["lbl_status"] as Label).text = status_msg
	(ui["lbl_hints"] as Label).text = InventoryModalView.t(modal, &"PRESTIGE_MODAL_CONTROLS_HINT")

	var row_buttons: Array = ui["row_buttons"] as Array
	for h: int in range(row_buttons.size()):
		var btn: Button = row_buttons[h] as Button
		var td: Dictionary = ResonancePrestigeModifier.get_tier_for_heat(h, reg)
		var nk: StringName = StringName(str(td.get("name_key", "PRESTIGE_HEAT_%d_NAME" % h)))
		var tag_key: StringName = &"PRESTIGE_TAG_LOCKED"
		if h == active_heat:
			tag_key = &"PRESTIGE_TAG_ACTIVE"
		elif h > 0 and h <= cleared_heat:
			tag_key = &"PRESTIGE_TAG_CLEARED"
		elif h <= unlocked_heat:
			tag_key = &"PRESTIGE_TAG_UNLOCKED"
		btn.text = InventoryModalView.t(modal, &"PRESTIGE_ROW_FMT", {
			"tag": InventoryModalView.t(modal, tag_key),
			"heat": h,
			"name": InventoryModalView.t(modal, nk),
		})
		var text_col: Color = Color(0.99, 0.90, 0.56) if h == active_heat else (Color(0.88, 0.92, 0.98) if h <= unlocked_heat else Color(0.56, 0.58, 0.66))
		btn.add_theme_color_override("font_color", text_col)
		btn.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.68))

	refresh_detail(modal, ui, reg, selected_heat)


static func refresh_detail(modal: Node, ui: Dictionary, reg: ResourceRegistry, selected_heat: int) -> void:
	var h: int = clampi(selected_heat, ResonancePrestigeModifier.MIN_HEAT, ResonancePrestigeModifier.MAX_HEAT)
	var td: Dictionary = ResonancePrestigeModifier.get_tier_for_heat(h, reg)
	var nk: StringName = StringName(str(td.get("name_key", "PRESTIGE_HEAT_%d_NAME" % h)))
	var mythic: int = ResonancePrestigeModifier.get_mythic_weight_bonus(h, reg)
	(ui["lbl_detail_header"] as Label).text = InventoryModalView.t(modal, &"PRESTIGE_DETAIL_HEADER", {
		"heat": h,
		"name": InventoryModalView.t(modal, nk),
		"mythic": mythic,
	})
	var rules_text: String = ResonancePrestigeRules.format_cumulative_rules(modal, h, reg)
	(ui["lbl_detail_rules"] as Label).text = InventoryModalView.t(modal, &"PRESTIGE_DETAIL_MODIFIERS", {
		"heat": h,
		"rules": rules_text,
	})
	var reward_txt: String = _format_tier_rewards(modal, td, reg)
	(ui["lbl_detail_reward"] as Label).text = InventoryModalView.t(modal, &"PRESTIGE_DETAIL_REWARD", {
		"reward": reward_txt,
	})


static func _format_tier_rewards(modal: Node, tier: Dictionary, reg: ResourceRegistry) -> String:
	var raw_rews: Variant = tier.get("rewards", [])
	if not (raw_rews is Array) or (raw_rews as Array).is_empty():
		return InventoryModalView.t(modal, &"PRESTIGE_DETAIL_REWARD_NONE")
	var th: Node = modal.get_node_or_null("/root/TranslationHelper") if modal != null and modal.is_inside_tree() else null
	var parts: PackedStringArray = PackedStringArray()
	for rew_v: Variant in raw_rews as Array:
		if not (rew_v is Dictionary):
			continue
		var rew: Dictionary = rew_v as Dictionary
		var rtype: String = str(rew.get("reward_type", ""))
		var rid: String = str(rew.get("reward_id", ""))
		var fame: int = int(rew.get("fame", 0))
		parts.append(MetaProgressionState.format_reward_label(reg, th, rtype, rid, fame))
	return ", ".join(parts) if not parts.is_empty() else InventoryModalView.t(modal, &"PRESTIGE_DETAIL_REWARD_NONE")
