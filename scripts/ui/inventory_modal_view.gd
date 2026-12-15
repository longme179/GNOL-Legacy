class_name InventoryModalView
extends RefCounted
## InventoryModalView — UI builder, layout & grid rendering helper for InventoryModal (P2-T2).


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
	backdrop.color = Color(0.04, 0.04, 0.07, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(center)
	var panel_card: PanelContainer = PanelContainer.new()
	panel_card.custom_minimum_size = Vector2(960.0, 560.0)
	panel_card.add_theme_stylebox_override("panel", make_panel_style(Color(0.09, 0.08, 0.14, 0.97), Color(0.84, 0.69, 0.40, 0.92), 2, 18.0))
	center.add_child(panel_card)
	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 8)
	panel_card.add_child(main_vbox)
	var lbl_title: Label = make_label(main_vbox, 20, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_equipped: Label = make_label(main_vbox, 12, Color(0.82, 0.88, 0.95))
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 14)
	main_vbox.add_child(top_bar)
	var tab_labels: Array[Label] = []
	for _i: int in range(tab_count):
		tab_labels.append(make_label(top_bar, 14, Color(0.75, 0.78, 0.86)))
	var lbl_filter: Label = make_label(top_bar, 13, Color(0.68, 0.92, 0.82))
	var lbl_rune_pouch: Label = make_label(main_vbox, 12, Color(0.88, 0.78, 0.98))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760.0, 210.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)
	var grid_container: GridContainer = GridContainer.new()
	grid_container.columns = 3
	grid_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_container.add_theme_constant_override("h_separation", 8)
	grid_container.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid_container)
	var empty_btn: Button = create_slot_button("", true)
	empty_btn.visible = false
	var compare_card: ItemCompareCard = ItemCompareCard.new()
	main_vbox.add_child(compare_card)
	var lbl_status: Label = make_label(main_vbox, 13, Color(0.98, 0.82, 0.48))
	var lbl_hints: Label = make_label(main_vbox, 12, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	var rune_panel: PanelContainer = PanelContainer.new()
	rune_panel.visible = false
	rune_panel.add_theme_stylebox_override("panel", make_panel_style(Color(0.12, 0.10, 0.20, 0.98), Color(0.45, 0.92, 0.82, 0.95), 2, 14.0))
	center.add_child(rune_panel)
	var rune_vbox: VBoxContainer = VBoxContainer.new()
	rune_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rune_vbox.add_theme_constant_override("separation", 6)
	rune_panel.add_child(rune_vbox)
	make_label(rune_vbox, 16, Color(0.50, 0.96, 0.84), HORIZONTAL_ALIGNMENT_CENTER).text = t(modal, &"RUNE_PICKER_TITLE")
	make_label(rune_vbox, 12, Color(0.82, 0.84, 0.92), HORIZONTAL_ALIGNMENT_CENTER).text = t(modal, &"RUNE_PICKER_HINT")
	return {
		"focus_guard": focus_guard, "backdrop": backdrop, "panel_card": panel_card,
		"lbl_title": lbl_title, "lbl_equipped": lbl_equipped, "tab_labels": tab_labels,
		"lbl_filter": lbl_filter, "lbl_rune_pouch": lbl_rune_pouch, "grid_container": grid_container,
		"empty_btn": empty_btn, "compare_card": compare_card, "lbl_status": lbl_status,
		"lbl_hints": lbl_hints, "rune_panel": rune_panel, "rune_vbox": rune_vbox,
	}


static func rebuild_item_grid(
	modal: Node, grid_container: GridContainer, empty_btn: Button, items: Array[ItemInstance],
	cols: int, on_focus: Callable, on_press: Callable
) -> Array[Button]:
	for child: Node in grid_container.get_children():
		grid_container.remove_child(child)
		if child != empty_btn:
			child.queue_free()
	var buttons: Array[Button] = []
	if items.is_empty():
		empty_btn.text = t(modal, &"INV_EMPTY_LIST")
		empty_btn.visible = true
		grid_container.add_child(empty_btn)
		return buttons
	empty_btn.visible = false
	for idx: int in range(items.size()):
		var item: ItemInstance = items[idx]
		var label_txt: String = t(modal, &"INV_ITEM_CELL", {
			"name": item_label(modal, item), "tier": item.tier, "rarity": String(item.rarity),
			"slot": String(item.equip_slot), "filled": item.socketed_runes.size(), "total": item.rune_socket_count,
		})
		var btn: Button = create_slot_button(label_txt, false)
		btn.focus_entered.connect(on_focus.bind(idx))
		btn.pressed.connect(on_press.bind(idx))
		grid_container.add_child(btn)
		buttons.append(btn)
	wire_grid_focus_neighbors(buttons, cols)
	return buttons


static func build_rune_buttons(
	modal: Node, rune_vbox: VBoxContainer, gs: Node, runes: Array[StringName],
	on_focus: Callable, on_press: Callable
) -> Array[Button]:
	for child: Node in rune_vbox.get_children():
		if child is Button:
			rune_vbox.remove_child(child)
			child.queue_free()
	var buttons: Array[Button] = []
	for idx: int in range(runes.size()):
		var rid: StringName = runes[idx]
		var r_def: Dictionary = InventoryState.get_rune_def(rid)
		var cnt: int = int(gs.call("get_rune_count", rid)) if gs != null else 0
		var txt: String = t(modal, &"RUNE_OPTION_LABEL", {
			"name": t(modal, r_def.get("name_key", rid) as StringName),
			"verb": String(r_def.get("spatial_verb", "")),
			"count": cnt,
		})
		var btn: Button = create_slot_button(txt, false)
		btn.custom_minimum_size = Vector2(360.0, 42.0)
		btn.focus_entered.connect(on_focus.bind(idx))
		btn.pressed.connect(on_press.bind(idx))
		rune_vbox.add_child(btn)
		buttons.append(btn)
	FocusGuard.wire_vertical_focus_loop(buttons)
	return buttons


static func make_panel_style(bg: Color, border: Color, border_w: int = 2, pad: float = 16.0) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_w)
	style.set_corner_radius_all(8)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad * 0.75
	style.content_margin_bottom = pad * 0.75
	return style


static func make_button_styles(btn: Button, bg: Color, border: Color, focus_bg: Color, focus_border: Color) -> void:
	var normal_box: StyleBoxFlat = make_panel_style(bg, border, 1, 8.0)
	normal_box.set_corner_radius_all(5)
	var focus_box: StyleBoxFlat = make_panel_style(focus_bg, focus_border, 2, 8.0)
	focus_box.set_corner_radius_all(5)
	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", normal_box)
	btn.add_theme_stylebox_override("focus", focus_box)
	btn.add_theme_stylebox_override("pressed", focus_box)


static func make_label(parent: Container, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = align
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


static func style_tab_label(lbl: Label, active: bool) -> void:
	lbl.add_theme_color_override("font_color", Color(0.99, 0.89, 0.52) if active else Color(0.68, 0.72, 0.82))


static func create_slot_button(text: String, is_empty_placeholder: bool = false) -> Button:
	var btn: Button = Button.new()
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.custom_minimum_size = Vector2(210.0, 56.0)
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.text = text
	btn.add_theme_font_size_override("font_size", 12)
	var normal_bg: Color = Color(0.14, 0.13, 0.19, 1.0) if is_empty_placeholder else Color(0.18, 0.17, 0.26, 1.0)
	make_button_styles(btn, normal_bg, Color(0.38, 0.36, 0.50, 1.0), Color(0.27, 0.24, 0.40, 1.0), Color(0.98, 0.84, 0.46, 1.0))
	return btn


static func wire_grid_focus_neighbors(buttons: Array[Button], cols: int) -> void:
	var count: int = buttons.size()
	if count == 0:
		return
	var eff_cols: int = maxi(1, cols)
	for idx: int in range(count):
		var btn: Button = buttons[idx]
		btn.focus_mode = Control.FOCUS_ALL
		var left_idx: int = (idx - 1 + count) % count
		var right_idx: int = (idx + 1) % count
		var up_idx: int = idx - eff_cols
		if up_idx < 0:
			up_idx = idx
			while up_idx + eff_cols < count:
				up_idx += eff_cols
		var down_idx: int = idx + eff_cols
		if down_idx >= count:
			down_idx = idx % eff_cols
		btn.focus_neighbor_left = btn.get_path_to(buttons[left_idx])
		btn.focus_neighbor_right = btn.get_path_to(buttons[right_idx])
		btn.focus_neighbor_top = btn.get_path_to(buttons[up_idx])
		btn.focus_neighbor_bottom = btn.get_path_to(buttons[down_idx])
		btn.focus_previous = btn.get_path_to(buttons[left_idx])
		btn.focus_next = btn.get_path_to(buttons[right_idx])


static func clear_focus_roots(fg: FocusGuard, rune_panel: Control, panel_card: Control) -> void:
	if fg == null:
		return
	if rune_panel != null:
		fg.clear_active_focus_root(rune_panel)
	if panel_card != null:
		fg.clear_active_focus_root(panel_card)


static func item_label(ctx: Node, item: ItemInstance) -> String:
	return t(ctx, item.name_key) if item.name_key != &"" else String(item.base_item_id)


static func t(ctx: Node, key: StringName, params: Dictionary = {}) -> String:
	var helper: Node = ctx.get_node_or_null("/root/TranslationHelper") if ctx != null and ctx.is_inside_tree() else null
	if helper != null and helper.has_method("t"):
		return str(helper.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)
