class_name WardrobeModalView
extends RefCounted
## WardrobeModalView — UI builder, entry formatting & 3D PaperDollRig SubViewport helper (P3-T2).

const SLOT_LABEL_KEYS: Dictionary = {
	&"body": &"WARDROBE_SLOT_BODY", &"hair": &"WARDROBE_SLOT_HAIR", &"hat": &"WARDROBE_SLOT_HAT",
	&"armor": &"WARDROBE_SLOT_ARMOR", &"cloak_wings": &"WARDROBE_SLOT_CLOAK_WINGS", &"weapon": &"WARDROBE_SLOT_WEAPON",
	&"aura_vfx": &"WARDROBE_SLOT_AURA_VFX", &"pet": &"WARDROBE_SLOT_PET", &"title_frame": &"WARDROBE_SLOT_TITLE_FRAME",
	&"dye_studio": &"WARDROBE_SLOT_DYE_STUDIO",
}
const FINISH_KEYS: Dictionary = {
	&"all": &"WARDROBE_FINISH_ALL", &"matte": &"WARDROBE_FINISH_MATTE", &"metallic": &"WARDROBE_FINISH_METALLIC",
	&"glow": &"WARDROBE_FINISH_GLOW", &"celestial": &"WARDROBE_FINISH_CELESTIAL",
}


static func build_ui(modal: CanvasLayer, tab_count: int) -> Dictionary:
	modal.add_to_group(&"gnol_modals")
	var focus_guard: FocusGuard = modal.get_node_or_null("FocusGuard") as FocusGuard
	if focus_guard == null:
		focus_guard = FocusGuard.new(); focus_guard.name = "FocusGuard"; modal.add_child(focus_guard)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"; backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.04, 0.08, 0.82); backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT); center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(center)
	var panel_card: PanelContainer = PanelContainer.new()
	panel_card.custom_minimum_size = Vector2(840.0, 540.0)
	panel_card.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.09, 0.08, 0.14, 0.97), Color(0.84, 0.69, 0.40, 0.92), 2, 14.0))
	center.add_child(panel_card)
	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; main_vbox.add_theme_constant_override("separation", 6)
	panel_card.add_child(main_vbox)
	var lbl_title: Label = InventoryModalView.make_label(main_vbox, 20, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_preset: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.84, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER)
	var tab_bar: HFlowContainer = HFlowContainer.new()
	tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; tab_bar.add_theme_constant_override("h_separation", 12); tab_bar.add_theme_constant_override("v_separation", 4)
	main_vbox.add_child(tab_bar)
	var tab_labels: Array[Label] = []
	for _i: int in range(tab_count):
		var tl: Label = Label.new(); tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.add_theme_font_size_override("font_size", 12); tl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.86))
		tab_bar.add_child(tl); tab_labels.append(tl)
	var lbl_filter: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.68, 0.92, 0.82))
	var split: HBoxContainer = HBoxContainer.new()
	split.mouse_filter = Control.MOUSE_FILTER_IGNORE; split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14); main_vbox.add_child(split)
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE; left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL; left_col.add_theme_constant_override("separation", 6)
	split.add_child(left_col)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE; scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(520.0, 260.0); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(scroll)
	var list_vbox: VBoxContainer = VBoxContainer.new()
	list_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 4); scroll.add_child(list_vbox)
	var empty_btn: Button = InventoryModalView.create_slot_button("", true)
	empty_btn.custom_minimum_size = Vector2(490.0, 40.0); empty_btn.visible = false
	var lbl_detail: Label = InventoryModalView.make_label(left_col, 12, Color(0.88, 0.88, 0.94))
	lbl_detail.custom_minimum_size = Vector2(500.0, 62.0)
	var preview_col: VBoxContainer = _build_preview_column(split)
	var lbl_status: Label = InventoryModalView.make_label(main_vbox, 13, Color(0.98, 0.82, 0.48))
	var lbl_hints: Label = InventoryModalView.make_label(main_vbox, 11, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	var sub_vp: SubViewport = preview_col.get_node("PreviewViewportWrap/PreviewSubViewport") as SubViewport
	return {
		"focus_guard": focus_guard, "backdrop": backdrop, "panel_card": panel_card,
		"lbl_title": lbl_title, "lbl_preset": lbl_preset, "tab_labels": tab_labels,
		"lbl_filter": lbl_filter, "list_vbox": list_vbox, "empty_btn": empty_btn,
		"lbl_detail": lbl_detail, "lbl_status": lbl_status, "lbl_hints": lbl_hints,
		"preview_rig": sub_vp.get_node("PreviewPaperDollRig") as PaperDollRig,
		"lbl_facing": preview_col.get_node("PreviewFacingLabel") as Label,
		"title_badge": preview_col.get_node("PreviewTitleBadge") as TitleFrameBadge,
	}


static func _build_preview_column(parent: HBoxContainer) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.custom_minimum_size = Vector2(260.0, 0.0)
	col.add_theme_constant_override("separation", 6); parent.add_child(col)
	var wrap: SubViewportContainer = SubViewportContainer.new()
	wrap.name = "PreviewViewportWrap"; wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.custom_minimum_size = Vector2(240.0, 260.0); wrap.stretch = true; col.add_child(wrap)
	var vp: SubViewport = SubViewport.new()
	vp.name = "PreviewSubViewport"; vp.size = Vector2i(240, 260); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE; wrap.add_child(vp)
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.11, 0.10, 0.16, 1.0)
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


static func build_entries(modal: Node, gs: Node, reg: ResourceRegistry, tab: StringName, finish: StringName, dye_target: StringName, preset: Dictionary) -> Dictionary:
	var entries: Array[Dictionary] = []
	var rows: Array[String] = []
	if tab == &"dye_studio":
		var sd: Dictionary = preset.get("slot_dyes", {}) as Dictionary
		var active_dye: String = str(preset.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID)) if dye_target == &"FULL_BODY" else str(sd.get(String(dye_target), preset.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID)))
		for rec: Dictionary in reg.get_dye_palettes_by_finish(String(finish)):
			var did: String = str(rec.get("id", ""))
			var unl: bool = TransmogProfile.is_dye_unlocked(gs, did, reg)
			rec["_unlocked"] = unl; entries.append(rec)
			var tag: String = InventoryModalView.t(modal, &"WARDROBE_TAG_ACTIVE" if did == active_dye else (&"WARDROBE_TAG_UNLOCKED" if unl else &"WARDROBE_TAG_LOCKED"))
			rows.append(InventoryModalView.t(modal, &"WARDROBE_ENTRY_DYE", {"tag": tag, "name": InventoryModalView.t(modal, StringName(str(rec.get("name_key", did)))), "finish": str(rec.get("material_finish", "matte")).to_upper()}))
		return {"entries": entries, "rows": rows}
	var equipped_id: String = str((preset.get("cosmetics", {}) as Dictionary).get(String(tab), ""))
	for rec: Dictionary in reg.get_cosmetics_for_slot(tab):
		var cid: String = str(rec.get("id", ""))
		var unl: bool = TransmogProfile.is_cosmetic_unlocked(gs, cid, reg)
		rec["_unlocked"] = unl; entries.append(rec)
		var tag: String = InventoryModalView.t(modal, &"WARDROBE_TAG_EQUIPPED" if cid == equipped_id else (&"WARDROBE_TAG_UNLOCKED" if unl else &"WARDROBE_TAG_LOCKED"))
		rows.append(InventoryModalView.t(modal, &"WARDROBE_ENTRY_COSMETIC", {"tag": tag, "name": InventoryModalView.t(modal, StringName(str(rec.get("name_key", cid)))), "rarity": str(rec.get("rarity", "COMMON"))}))
	return {"entries": entries, "rows": rows}


static func format_detail(modal: Node, tab: StringName, rec: Dictionary) -> String:
	var rid: String = str(rec.get("id", ""))
	if tab == &"dye_studio":
		return InventoryModalView.t(modal, &"WARDROBE_DETAIL_DYE", {
			"name": InventoryModalView.t(modal, StringName(str(rec.get("name_key", rid)))),
			"finish": str(rec.get("material_finish", "matte")), "metallic": str(rec.get("metallic", 0.0)),
			"roughness": str(rec.get("roughness", 0.8)), "glow": str(rec.get("glow_strength", 0.0)),
			"source": UiTextFormatter.humanize_id(str(rec.get("unlock_source", "DEFAULT_STARTER"))), "desc": InventoryModalView.t(modal, StringName(str(rec.get("desc_key", "")))),
		})
	return InventoryModalView.t(modal, &"WARDROBE_DETAIL_COSMETIC", {
		"name": InventoryModalView.t(modal, StringName(str(rec.get("name_key", rid)))),
		"slot": String(tab).replace("_", " ").capitalize(), "rarity": str(rec.get("rarity", "COMMON")),
		"source": UiTextFormatter.humanize_id(str(rec.get("unlock_source", "DEFAULT_STARTER"))), "desc": InventoryModalView.t(modal, StringName(str(rec.get("desc_key", "")))),
	})


static func format_filter_line(modal: Node, tab: StringName, finish: StringName, dye_target: StringName) -> String:
	if tab == &"dye_studio":
		var ftxt: String = InventoryModalView.t(modal, FINISH_KEYS[finish] as StringName)
		var ttxt: String = InventoryModalView.t(modal, &"WARDROBE_DYE_TARGET_FULL") if dye_target == &"FULL_BODY" else InventoryModalView.t(modal, &"WARDROBE_DYE_TARGET_SLOT", {"slot": InventoryModalView.t(modal, SLOT_LABEL_KEYS[dye_target] as StringName)})
		return "%s  |  %s" % [ftxt, ttxt]
	return InventoryModalView.t(modal, SLOT_LABEL_KEYS[tab] as StringName)


static func sync_preview(modal: Node, gs: Node, reg: ResourceRegistry, ui: Dictionary, tab: StringName, dye_target: StringName, entries: Array[Dictionary], selected_idx: int, facing_dir: Vector2i) -> void:
	var preview_preset: Dictionary = TransmogProfile.get_preset(gs)
	if not entries.is_empty():
		var rec: Dictionary = entries[clampi(selected_idx, 0, entries.size() - 1)]
		var rid: String = str(rec.get("id", ""))
		if tab == &"dye_studio":
			if dye_target == &"FULL_BODY": preview_preset["global_dye_id"] = rid; preview_preset["slot_dyes"] = {}
			else: (preview_preset["slot_dyes"] as Dictionary)[String(dye_target)] = rid
		else:
			(preview_preset["cosmetics"] as Dictionary)[String(tab)] = rid
		(ui["lbl_detail"] as Label).text = format_detail(modal, tab, rec)
	else:
		(ui["lbl_detail"] as Label).text = "No cosmetics unlocked in this category yet."
	var rig: PaperDollRig = ui.get("preview_rig", null) as PaperDollRig
	if rig != null:
		TransmogProfile.apply_preset_to_rig(rig, preview_preset, reg)
		rig.apply_facing(facing_dir)
	if ui.has("lbl_facing"):
		(ui["lbl_facing"] as Label).text = InventoryModalView.t(modal, &"WARDROBE_PREVIEW_FACING", {"dir": GridCoords.facing_to_label(facing_dir)})
	var badge: TitleFrameBadge = ui.get("title_badge", null) as TitleFrameBadge
	if badge != null:
		var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, reg)
		showcase["title_frame_id"] = str((preview_preset.get("cosmetics", {}) as Dictionary).get("title_frame", ""))
		badge.apply_showcase(showcase, reg)


static func rebuild_list(modal: Node, list_vbox: VBoxContainer, empty_btn: Button, rows: Array[String], on_focus: Callable, on_press: Callable) -> Array[Button]:
	for child: Node in list_vbox.get_children():
		list_vbox.remove_child(child)
		if child != empty_btn: child.queue_free()
	var buttons: Array[Button] = []
	if rows.is_empty():
		empty_btn.text = InventoryModalView.t(modal, &"WARDROBE_EMPTY_LIST"); empty_btn.visible = true
		list_vbox.add_child(empty_btn); return buttons
	empty_btn.visible = false
	for idx: int in range(rows.size()):
		var btn: Button = InventoryModalView.create_slot_button(rows[idx], false)
		btn.custom_minimum_size = Vector2(0.0, 34.0); btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_entered.connect(on_focus.bind(idx)); btn.pressed.connect(on_press.bind(idx))
		list_vbox.add_child(btn); buttons.append(btn)
	FocusGuard.wire_vertical_focus_loop(buttons)
	return buttons
