class_name HallOfFameModalView
extends RefCounted
## HallOfFameModalView — UI builder, runner list formatting & 3D SubViewport PaperDollRig preview for HallOfFameModal (P3-T6).

const TAB_KEYS: Dictionary = {
	"DAILY_SEED": &"HOF_TAB_DAILY_SEED",
	"ENDLESS_RIFT": &"HOF_TAB_ENDLESS_RIFT",
	"RELIC_MASTERY": &"HOF_TAB_RELIC_MASTERY",
}


static func build_ui(modal: CanvasLayer, categories: Array[String], callbacks: Dictionary) -> Dictionary:
	modal.add_to_group(&"gnol_modals")
	var focus_guard: FocusGuard = modal.get_node_or_null("FocusGuard") as FocusGuard
	if focus_guard == null:
		focus_guard = FocusGuard.new(); focus_guard.name = "FocusGuard"
		focus_guard.process_mode = Node.PROCESS_MODE_ALWAYS; modal.add_child(focus_guard)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"; backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.04, 0.08, 0.84); backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT); center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(center)
	var panel_card: PanelContainer = PanelContainer.new()
	panel_card.custom_minimum_size = Vector2(1020.0, 600.0)
	panel_card.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.08, 0.08, 0.14, 0.97), Color(0.90, 0.75, 0.42, 0.94), 2, 16.0))
	center.add_child(panel_card)
	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; main_vbox.add_theme_constant_override("separation", 6)
	panel_card.add_child(main_vbox)
	var lbl_title: Label = InventoryModalView.make_label(main_vbox, 20, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_network: Label = InventoryModalView.make_label(main_vbox, 12, Color(0.58, 0.95, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; tab_bar.add_theme_constant_override("separation", 16)
	main_vbox.add_child(tab_bar)
	var tab_labels: Array[Label] = []
	for _cat: String in categories: tab_labels.append(InventoryModalView.make_label(tab_bar, 14, Color(0.75, 0.78, 0.86)))
	var split: HBoxContainer = HBoxContainer.new()
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE; split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14); main_vbox.add_child(split)
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE; left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL; left_col.add_theme_constant_override("separation", 6)
	split.add_child(left_col)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE; scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(670.0, 220.0); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(scroll)
	var list_vbox: VBoxContainer = VBoxContainer.new()
	list_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 4); scroll.add_child(list_vbox)
	var lbl_detail: Label = InventoryModalView.make_label(left_col, 12, Color(0.88, 0.90, 0.96))
	lbl_detail.custom_minimum_size = Vector2(650.0, 56.0)
	var code_input: LineEdit = LineEdit.new()
	code_input.name = "ShareCodeInput"; code_input.custom_minimum_size = Vector2(650.0, 34.0)
	code_input.max_length = 16; code_input.focus_mode = Control.FOCUS_NONE; code_input.mouse_filter = Control.MOUSE_FILTER_IGNORE
	code_input.placeholder_text = InventoryModalView.t(modal, &"HOF_CODE_PLACEHOLDER")
	left_col.add_child(code_input)
	var self_p: NodePath = code_input.get_path_to(code_input)
	code_input.focus_next = self_p; code_input.focus_previous = self_p
	code_input.focus_neighbor_top = self_p; code_input.focus_neighbor_bottom = self_p
	var sub_cb: Callable = callbacks.get("submit_code", Callable()) as Callable
	if sub_cb.is_valid(): code_input.text_submitted.connect(sub_cb)

	var act_grid: GridContainer = GridContainer.new()
	act_grid.columns = 3; act_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_grid.add_theme_constant_override("h_separation", 8); act_grid.add_theme_constant_override("v_separation", 6)
	left_col.add_child(act_grid)
	var btn_visit: Button = _make_act_btn(act_grid, callbacks.get("visit", Callable()) as Callable)
	var btn_code: Button = _make_act_btn(act_grid, callbacks.get("enter_code", Callable()) as Callable)
	var btn_publish: Button = _make_act_btn(act_grid, callbacks.get("publish", Callable()) as Callable)
	var btn_gallery: Button = _make_act_btn(act_grid, callbacks.get("gallery", Callable()) as Callable)
	var btn_refresh: Button = _make_act_btn(act_grid, callbacks.get("refresh", Callable()) as Callable)
	var btn_close: Button = _make_act_btn(act_grid, callbacks.get("close", Callable()) as Callable)
	var action_buttons: Array[Button] = [btn_visit, btn_code, btn_publish, btn_gallery, btn_refresh, btn_close]
	InventoryModalView.wire_grid_focus_neighbors(action_buttons, 3)

	var preview_col: VBoxContainer = _build_preview_column(split)
	var lbl_status: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.98, 0.84, 0.48))
	var lbl_hints: Label = InventoryModalView.make_label(main_vbox, 11, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	var sub_vp: SubViewport = preview_col.get_node("PreviewViewportWrap/PreviewSubViewport") as SubViewport
	return {
		"focus_guard": focus_guard, "backdrop": backdrop, "panel_card": panel_card,
		"lbl_title": lbl_title, "lbl_network": lbl_network, "tab_labels": tab_labels,
		"list_vbox": list_vbox, "lbl_detail": lbl_detail,
		"code_input": code_input, "action_buttons": action_buttons,
		"btn_visit": btn_visit, "btn_code": btn_code, "btn_publish": btn_publish,
		"btn_gallery": btn_gallery, "btn_refresh": btn_refresh, "btn_close": btn_close,
		"lbl_status": lbl_status, "lbl_hints": lbl_hints,
		"preview_rig": sub_vp.get_node("PreviewPaperDollRig") as PaperDollRig,
		"lbl_facing": preview_col.get_node("PreviewFacingLabel") as Label,
		"title_badge": preview_col.get_node("PreviewTitleBadge") as TitleFrameBadge,
	}


static func _build_preview_column(parent: HBoxContainer) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.custom_minimum_size = Vector2(270.0, 0.0)
	col.add_theme_constant_override("separation", 6); parent.add_child(col)
	var wrap: SubViewportContainer = SubViewportContainer.new()
	wrap.name = "PreviewViewportWrap"; wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.custom_minimum_size = Vector2(260.0, 270.0); wrap.stretch = true; col.add_child(wrap)
	var vp: SubViewport = SubViewport.new()
	vp.name = "PreviewSubViewport"; vp.size = Vector2i(260, 270); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE; wrap.add_child(vp)
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.10, 0.09, 0.15, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.95, 0.90, 0.82, 1.0)
	env.ambient_light_energy = 0.72; env_node.environment = env; vp.add_child(env_node)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, 25.0, 0.0); light.light_color = Color(1.0, 0.94, 0.84, 1.0)
	light.light_energy = 1.15; vp.add_child(light)
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0.0, 1.35, 3.6); cam.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	cam.fov = 30.0; cam.current = true; vp.add_child(cam)
	var rig: PaperDollRig = PaperDollRig.new()
	rig.name = "PreviewPaperDollRig"; rig.follow_global_events = false; vp.add_child(rig)
	var lbl_facing: Label = InventoryModalView.make_label(col, 12, Color(0.86, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	lbl_facing.name = "PreviewFacingLabel"
	var badge: TitleFrameBadge = TitleFrameBadge.new()
	badge.name = "PreviewTitleBadge"; col.add_child(badge)
	return col


static func populate_static_labels(modal: Node, ui: Dictionary, ac: Node, categories: Array[String], active_cat_idx: int, status_msg: String, editing_code: bool) -> void:
	var url: String = str(ac.get("base_url")).strip_edges() if ac != null else ""
	(ui["lbl_title"] as Label).text = InventoryModalView.t(modal, &"HOF_MODAL_TITLE")
	(ui["lbl_network"] as Label).text = InventoryModalView.t(modal, &"HOF_NET_OFFLINE" if url.is_empty() else &"HOF_NET_ONLINE", {"url": url})
	var tab_labels: Array = ui["tab_labels"] as Array
	for i: int in range(categories.size()):
		var lbl: Label = tab_labels[i] as Label
		var title: String = InventoryModalView.t(modal, TAB_KEYS[categories[i]] as StringName)
		lbl.text = "[%s]" % title if i == active_cat_idx else title
		InventoryModalView.style_tab_label(lbl, i == active_cat_idx)
	(ui["btn_visit"] as Button).text = InventoryModalView.t(modal, &"HOF_BTN_VISIT")
	(ui["btn_code"] as Button).text = InventoryModalView.t(modal, &"HOF_BTN_ENTER_CODE")
	(ui["btn_publish"] as Button).text = InventoryModalView.t(modal, &"HOF_BTN_PUBLISH")
	(ui["btn_gallery"] as Button).text = InventoryModalView.t(modal, &"HOF_BTN_GALLERY")
	(ui["btn_refresh"] as Button).text = InventoryModalView.t(modal, &"HOF_BTN_REFRESH")
	(ui["btn_close"] as Button).text = InventoryModalView.t(modal, &"HOF_BTN_CLOSE")
	(ui["lbl_status"] as Label).text = status_msg
	(ui["lbl_hints"] as Label).text = InventoryModalView.t(modal, &"HOF_CODE_INPUT_HINT" if editing_code else &"HOF_MODAL_CONTROLS_HINT")


static func rebuild_list(modal: Node, ui: Dictionary, entries: Array[Dictionary], on_focus: Callable, on_press: Callable) -> Array[Button]:
	var list_vbox: VBoxContainer = ui["list_vbox"] as VBoxContainer
	var btn_visit: Button = ui["btn_visit"] as Button
	for child: Node in list_vbox.get_children():
		list_vbox.remove_child(child)
		child.queue_free()
	var buttons: Array[Button] = []
	if entries.is_empty():
		var empty_btn: Button = InventoryModalView.create_slot_button(InventoryModalView.t(modal, &"HOF_EMPTY_LIST"), true)
		empty_btn.custom_minimum_size = Vector2(640.0, 38.0)
		list_vbox.add_child(empty_btn); link_action_left_to_entry(ui, null); return buttons
	for idx: int in range(entries.size()):
		var e: Dictionary = entries[idx]
		var raw_sc: Variant = e.get("share_code", null)
		var sc: String = str(raw_sc).strip_edges() if raw_sc is String else ""
		var badge: String = InventoryModalView.t(modal, &"HOF_ROW_SHARE_BADGE", {"code": sc}) if not sc.is_empty() else ""
		var row_txt: String = InventoryModalView.t(modal, &"HOF_ROW_ENTRY", {
			"rank": int(e.get("rank", idx + 1)), "name": str(e.get("display_name", "Archivist")),
			"score": int(e.get("score", 0)), "floors": int(e.get("floors_cleared", 0)),
			"turns": int(e.get("total_turns", 0)), "badge": badge,
		})
		var btn: Button = InventoryModalView.create_slot_button(row_txt, false)
		btn.custom_minimum_size = Vector2(640.0, 34.0); btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_entered.connect(on_focus.bind(idx)); btn.pressed.connect(on_press.bind(idx))
		list_vbox.add_child(btn); buttons.append(btn)
	FocusGuard.wire_vertical_focus_loop(buttons)
	for b: Button in buttons:
		b.focus_neighbor_right = b.get_path_to(btn_visit)
	link_action_left_to_entry(ui, buttons[0])
	return buttons


static func link_action_left_to_entry(ui: Dictionary, entry_btn: Button) -> void:
	var btn_visit: Button = ui.get("btn_visit", null) as Button
	var btn_gallery: Button = ui.get("btn_gallery", null) as Button
	if btn_visit == null or btn_gallery == null: return
	if entry_btn != null and is_instance_valid(entry_btn):
		btn_visit.focus_neighbor_left = btn_visit.get_path_to(entry_btn)
		btn_gallery.focus_neighbor_left = btn_gallery.get_path_to(entry_btn)
	else:
		var btn_close: Button = ui.get("btn_close", null) as Button
		var btn_publish: Button = ui.get("btn_publish", null) as Button
		if btn_close != null: btn_visit.focus_neighbor_left = btn_visit.get_path_to(btn_close)
		if btn_publish != null: btn_gallery.focus_neighbor_left = btn_gallery.get_path_to(btn_publish)


static func sync_preview(modal: Node, reg: ResourceRegistry, ui: Dictionary, entries: Array[Dictionary], selected_idx: int, facing_dir: Vector2i) -> void:
	var rig: PaperDollRig = ui.get("preview_rig", null) as PaperDollRig
	var badge: TitleFrameBadge = ui.get("title_badge", null) as TitleFrameBadge
	(ui["lbl_facing"] as Label).text = InventoryModalView.t(modal, &"HOF_PREVIEW_FACING", {"dir": GridCoords.facing_to_label(facing_dir)})
	if entries.is_empty():
		(ui["lbl_detail"] as Label).text = InventoryModalView.t(modal, &"HOF_EMPTY_LIST")
		return
	var e: Dictionary = entries[clampi(selected_idx, 0, entries.size() - 1)]
	var norm: Dictionary = HallOfFameStatueBuilder.apply_showcase_to_rig(rig, e, reg, facing_dir)
	if badge != null: badge.apply_showcase(norm, reg)
	var raw_sc: Variant = e.get("share_code", null)
	var sc: String = str(raw_sc).strip_edges() if raw_sc is String else ""
	var hdr: String = InventoryModalView.t(modal, &"HOF_DETAIL_HEADER", {"rank": int(e.get("rank", 1)), "name": str(norm["display_name"]), "outcome": str(e.get("outcome", "VICTORY"))})
	var stats: String = InventoryModalView.t(modal, &"HOF_DETAIL_STATS", {"score": int(e.get("score", 0)), "floors": int(e.get("floors_cleared", 0)), "turns": int(e.get("total_turns", 0)), "kills": int(e.get("environmental_kills", 0))})
	var hline: String = InventoryModalView.t(modal, &"HOF_DETAIL_HIDEOUT", {"code": sc}) if not sc.is_empty() else InventoryModalView.t(modal, &"HOF_DETAIL_NO_HIDEOUT")
	(ui["lbl_detail"] as Label).text = "%s\n%s\n%s" % [hdr, stats, hline]


static func _make_act_btn(parent: Container, on_press: Callable) -> Button:
	var btn: Button = InventoryModalView.create_slot_button("", false)
	btn.custom_minimum_size = Vector2(210.0, 34.0); btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_press.is_valid(): btn.pressed.connect(on_press)
	parent.add_child(btn); return btn


static func publish_local_hideout(gs: Node, ac: Node, reg: ResourceRegistry) -> bool:
	if ac == null: return false
	var mgr: HideoutGridManager = HideoutGridManager.new(reg)
	mgr.load_hideout(gs.get("meta_progression") as Dictionary if gs != null else {})
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, reg)
	if not str(ac.get("player_id")).is_empty(): showcase["player_id"] = str(ac.get("player_id"))
	ac.call("publish_hideout", HideoutSerializer.serialize_for_d1_put(mgr, showcase, reg))
	return true
