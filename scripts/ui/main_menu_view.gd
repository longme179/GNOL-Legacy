class_name MainMenuView
extends RefCounted
## MainMenuView — cozy Guild Archive UI layout, StyleBoxes, preview & refresh helpers for MainMenu (P4-T5).


static func build_ui(menu: Control, focus_guard: FocusGuard) -> Dictionary:
	var bg: ColorRect = ColorRect.new()
	bg.name = "Backdrop"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.10, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(bg)

	if ResourceLoader.exists("res://assets/backgrounds/bg_guild_hideout_dusk.png"):
		var bg_art: TextureRect = TextureRect.new()
		bg_art.name = "MenuBackdropArt"
		bg_art.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_art.texture = load("res://assets/backgrounds/bg_guild_hideout_dusk.png") as Texture2D
		bg_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_art.modulate = Color(0.56, 0.52, 0.62, 1.0)
		bg_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.add_child(bg_art)

	var center: CenterContainer = CenterContainer.new()
	center.name = "CenterWrap"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.name = "MainCard"
	card.custom_minimum_size = Vector2(820.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_card_style())
	center.add_child(card)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 24)
	card.add_child(hbox)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	hbox.add_child(left_col)

	var lbl_title: Label = _make_label(left_col, 26, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_LEFT)
	var lbl_sub: Label = _make_label(left_col, 13, Color(0.80, 0.84, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	var lbl_save: Label = _make_label(left_col, 12, Color(0.70, 0.90, 0.78), HORIZONTAL_ALIGNMENT_LEFT)

	var menu_box: VBoxContainer = VBoxContainer.new()
	menu_box.name = "MenuButtons"
	menu_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_box.add_theme_constant_override("separation", 7)
	left_col.add_child(menu_box)

	var settings_box: VBoxContainer = VBoxContainer.new()
	settings_box.name = "SettingsBox"
	settings_box.visible = false
	settings_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_box.add_theme_constant_override("separation", 7)
	left_col.add_child(settings_box)

	var lbl_settings_title: Label = _make_label(settings_box, 18, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_LEFT)
	var lbl_hint: Label = _make_label(left_col, 12, Color(0.75, 0.78, 0.86), HORIZONTAL_ALIGNMENT_LEFT)
	lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var preview_col: VBoxContainer = _build_preview_column(hbox)
	var sub_vp: SubViewport = preview_col.get_node("PreviewWrap/PreviewSubViewport") as SubViewport
	return {
		"focus_guard": focus_guard, "card": card, "lbl_title": lbl_title, "lbl_sub": lbl_sub,
		"lbl_save": lbl_save, "menu_box": menu_box, "settings_box": settings_box,
		"lbl_settings_title": lbl_settings_title, "lbl_hint": lbl_hint,
		"preview_rig": sub_vp.get_node("PreviewPaperDollRig") as PaperDollRig,
		"title_badge": preview_col.get_node("PreviewTitleBadge") as TitleFrameBadge,
	}


static func make_menu_button(parent: Container, key: StringName, callback: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 36.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.text = TranslationHelper.t(key)
	btn.add_theme_font_size_override("font_size", 15)

	var normal_box: StyleBoxFlat = _make_btn_box(Color(0.16, 0.15, 0.23, 1.0), Color(0.42, 0.38, 0.52, 1.0), 1)
	var focus_box: StyleBoxFlat = _make_btn_box(Color(0.28, 0.24, 0.38, 1.0), Color(0.98, 0.84, 0.46, 1.0), 2)
	var disabled_box: StyleBoxFlat = _make_btn_box(Color(0.12, 0.11, 0.16, 0.65), Color(0.28, 0.26, 0.34, 0.6), 1)
	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", normal_box)
	btn.add_theme_stylebox_override("focus", focus_box)
	btn.add_theme_stylebox_override("pressed", focus_box)
	btn.add_theme_stylebox_override("disabled", disabled_box)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn


static func refresh_texts(menu: Control, ui: Dictionary, btns: Dictionary) -> void:
	var sm: Node = ArenaSessionBridge.al(menu, "SaveManager")
	var gs: Node = ArenaSessionBridge.al(menu, "GameState")
	var im: Node = ArenaSessionBridge.al(menu, "InputManager")
	var ad: Node = ArenaSessionBridge.al(menu, "AudioDirector")

	(ui["lbl_title"] as Label).text = ArenaSessionBridge.t(menu, &"MENU_TITLE")
	(ui["lbl_sub"] as Label).text = ArenaSessionBridge.t(menu, &"MENU_SUBTITLE")
	(ui["lbl_settings_title"] as Label).text = ArenaSessionBridge.t(menu, &"MENU_SETTINGS_TITLE")
	(ui["lbl_hint"] as Label).text = ArenaSessionBridge.t(menu, &"MENU_CONTROLS_HINT")

	var btn_cont: Button = btns["continue"] as Button
	var has_save: bool = sm != null and bool(sm.call("has_snapshot"))
	var snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary if has_save else {}
	has_save = has_save and not snap.is_empty()
	btn_cont.disabled = not has_save
	btn_cont.focus_mode = Control.FOCUS_ALL if has_save else Control.FOCUS_NONE
	if has_save:
		var turn_num: int = int(snap.get("current_turn", 0))
		btn_cont.text = ArenaSessionBridge.t(menu, &"MENU_BTN_CONTINUE_INFO", {"info": "Turn %d | %s" % [turn_num, str(snap.get("run_seed", ""))]})
		(ui["lbl_save"] as Label).text = UiTextFormatter.format_save_label(turn_num, str(snap.get("saved_at_iso", "")))
	else:
		btn_cont.text = ArenaSessionBridge.t(menu, &"MENU_BTN_CONTINUE")
		(ui["lbl_save"] as Label).text = ArenaSessionBridge.t(menu, &"MENU_STATUS_NO_SAVE")

	(btns["new_expedition"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_BTN_NEW_EXPEDITION")
	(btns["hideout"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_BTN_HIDEOUT")
	(btns["archive_rift"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_BTN_ARCHIVE_RIFT")
	(btns["settings"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_BTN_SETTINGS")
	(btns["quit"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_BTN_QUIT")

	var is_web: bool = OS.has_feature("web")
	var btn_quit: Button = btns["quit"] as Button
	btn_quit.disabled = is_web
	btn_quit.focus_mode = Control.FOCUS_NONE if is_web else Control.FOCUS_ALL

	var main_btns: Array[Button] = []
	if has_save: main_btns.append(btn_cont)
	main_btns.append(btns["new_expedition"] as Button)
	main_btns.append(btns["hideout"] as Button)
	main_btns.append(btns["archive_rift"] as Button)
	main_btns.append(btns["settings"] as Button)
	if not is_web: main_btns.append(btn_quit)
	FocusGuard.wire_vertical_focus_loop(main_btns)

	var muted: bool = bool(ad.call("is_muted")) if ad != null else GameSettings.is_muted(gs)
	(btns["set_mute"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_SET_MUTE_ON" if muted else &"MENU_SET_MUTE_OFF")
	(btns["set_bgm"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_SET_BGM_FMT", {"pct": roundi(GameSettings.get_bgm_volume(gs) * 100.0)})
	(btns["set_sfx"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_SET_SFX_FMT", {"pct": roundi(GameSettings.get_sfx_volume(gs) * 100.0)})
	(btns["set_shake"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_SET_SHAKE_ON" if GameSettings.is_screen_shake_enabled(gs) else &"MENU_SET_SHAKE_OFF")
	var preset_key: StringName = im.call("get_preset_title_key") as StringName if im != null else &"HUD_PRESET_WASD"
	(btns["set_preset"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_SET_PRESET_FMT", {"preset": ArenaSessionBridge.t(menu, preset_key)})
	(btns["set_back"] as Button).text = ArenaSessionBridge.t(menu, &"MENU_SET_BACK")


static func sync_preview(ui: Dictionary, menu: Control, registry: ResourceRegistry) -> ResourceRegistry:
	var reg: ResourceRegistry = registry
	if reg == null:
		reg = ResourceRegistry.new()
		reg.load_all()
	var gs: Node = ArenaSessionBridge.al(menu, "GameState")
	var rig: PaperDollRig = ui.get("preview_rig", null) as PaperDollRig
	if rig != null and gs != null:
		TransmogProfile.apply_to_rig(rig, gs, reg, null)
	var badge: TitleFrameBadge = ui.get("title_badge", null) as TitleFrameBadge
	if badge != null and gs != null:
		badge.apply_showcase(TransmogProfile.build_showcase_payload(gs, reg), reg)
	return reg


static func _make_btn_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = bg; box.border_color = border
	box.set_border_width_all(bw); box.set_corner_radius_all(5)
	box.content_margin_left = 14.0; box.content_margin_right = 14.0
	return box


static func _make_card_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.10, 0.16, 0.96)
	style.border_color = Color(0.85, 0.70, 0.42, 0.92)
	style.set_border_width_all(2); style.set_corner_radius_all(10)
	style.content_margin_left = 24.0; style.content_margin_right = 24.0
	style.content_margin_top = 18.0; style.content_margin_bottom = 18.0
	return style


static func _make_label(parent: Container, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


static func _build_preview_column(parent: HBoxContainer) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.custom_minimum_size = Vector2(260.0, 0.0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER; col.add_theme_constant_override("separation", 8)
	parent.add_child(col)
	var wrap: SubViewportContainer = SubViewportContainer.new()
	wrap.name = "PreviewWrap"; wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.custom_minimum_size = Vector2(240.0, 260.0); wrap.stretch = true; col.add_child(wrap)
	var vp: SubViewport = SubViewport.new()
	vp.name = "PreviewSubViewport"; vp.size = Vector2i(240, 260); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE; wrap.add_child(vp)
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.11, 0.10, 0.16, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.95, 0.90, 0.82, 1.0)
	env.ambient_light_energy = 0.75; env_node.environment = env; vp.add_child(env_node)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, 25.0, 0.0); light.light_color = Color(1.0, 0.94, 0.84, 1.0)
	light.light_energy = 1.15; vp.add_child(light)
	var cam: Camera3D = Camera3D.new()
	cam.position = Vector3(0.0, 1.35, 3.6); cam.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	cam.fov = 30.0; cam.current = true; vp.add_child(cam)
	var rig: PaperDollRig = PaperDollRig.new()
	rig.name = "PreviewPaperDollRig"; rig.follow_global_events = false; vp.add_child(rig)
	var badge: TitleFrameBadge = TitleFrameBadge.new()
	badge.name = "PreviewTitleBadge"; col.add_child(badge)
	return col
