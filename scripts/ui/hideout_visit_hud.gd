class_name HideoutVisitHud
extends CanvasLayer
## HideoutVisitHud — read-only Visit Mode banner, host TitleFrameBadge & C-key 4-emote Cozy Commendation picker (P3-T6).

var _visitor_ctrl: Node = null
var _focus_guard: FocusGuard = null
var _root_ctrl: Control = null
var _title_badge: TitleFrameBadge = null
var _lbl_banner: Label = null
var _lbl_commend_count: Label = null
var _lbl_status: Label = null
var _lbl_emote_bar: Label = null
var _lbl_hint: Label = null
var _picker_panel: PanelContainer = null
var _lbl_picker_title: Label = null
var _lbl_picker_hint: Label = null
var _picker_buttons: Array[Button] = []
var _host_info: Dictionary = {}
var _ui_built: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 22
	_ensure_ui()
	visible = false


func bind_controller(ctrl: Node) -> void:
	_visitor_ctrl = ctrl


func show_visit_hud(info: Dictionary) -> void:
	_ensure_ui()
	_host_info = info.duplicate(true)
	visible = true
	refresh_visit_hud()


func hide_visit_hud() -> void:
	close_commend_picker()
	visible = false


func refresh_visit_hud() -> void:
	_ensure_ui()
	_title_badge.set_badge(str(_host_info.get("display_name", "Archivist")), str(_host_info.get("title_key", "TITLE_NOVICE_ARCHIVIST")), str(_host_info.get("title_frame_id", TitleFrameBadge.DEFAULT_FRAME_ID)))
	_lbl_banner.text = HideoutPropBuilder.t(self, &"VISIT_HUD_BANNER", {
		"hideout": str(_host_info.get("hideout_name", HideoutSerializer.DEFAULT_HIDEOUT_NAME)),
		"host": str(_host_info.get("display_name", "Archivist")),
		"code": str(_host_info.get("share_code", "GNOL-ARCH-0001")),
		"w": int(_host_info.get("grid_width", 12)), "h": int(_host_info.get("grid_height", 12)),
	})
	var mode_lbl: String = HideoutPropBuilder.t(self, &"VISIT_MODE_OFFLINE" if bool(_host_info.get("is_offline", false)) else &"VISIT_MODE_LIVE")
	_lbl_commend_count.text = HideoutPropBuilder.t(self, &"VISIT_HUD_COMMEND_COUNT", {"count": int(_host_info.get("commendations_count", 0)), "mode": mode_lbl})
	var idx: int = int(_visitor_ctrl.get("selected_emote_idx")) if _visitor_ctrl != null else 0
	var emote_tag: String = AsyncClientHelper.VALID_EMOTES[clampi(idx, 0, AsyncClientHelper.VALID_EMOTES.size() - 1)]
	_lbl_emote_bar.text = HideoutPropBuilder.t(self, &"VISIT_HUD_EMOTE_BAR", {"index": idx + 1, "emote": HideoutPropBuilder.t(self, StringName("VISIT_EMOTE_" + emote_tag))})
	_lbl_hint.text = HideoutPropBuilder.t(self, &"VISIT_HUD_CONTROLS_HINT")


func set_status_text(text: String) -> void:
	_ensure_ui()
	_lbl_status.text = text


func open_commend_picker() -> void:
	_ensure_ui()
	if _visitor_ctrl == null or not bool(_visitor_ctrl.get("is_visiting")): return
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and not _picker_panel.visible: gs.call("push_modal", &"commend_picker")
	_lbl_picker_title.text = HideoutPropBuilder.t(self, &"VISIT_PICKER_TITLE")
	_lbl_picker_hint.text = HideoutPropBuilder.t(self, &"VISIT_PICKER_HINT")
	for i: int in range(AsyncClientHelper.VALID_EMOTES.size()):
		var tag: String = AsyncClientHelper.VALID_EMOTES[i]
		_picker_buttons[i].text = "[%d] %s — %s" % [i + 1, HideoutPropBuilder.t(self, StringName("VISIT_EMOTE_" + tag)), HideoutPropBuilder.t(self, StringName("VISIT_EMOTE_" + tag + "_DESC"))]
	_picker_buttons[4].text = HideoutPropBuilder.t(self, &"VISIT_BTN_LEAVE")
	_picker_panel.visible = true
	var sel: int = clampi(int(_visitor_ctrl.get("selected_emote_idx")), 0, 3)
	_focus_guard.set_active_focus_root(_picker_panel, _picker_buttons[sel])


func close_commend_picker() -> void:
	if _picker_panel == null or not _picker_panel.visible: return
	_picker_panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.call("get_top_modal") == &"commend_picker": gs.call("pop_modal", &"commend_picker")
	if _focus_guard != null: _focus_guard.clear_active_focus_root(_picker_panel)


func is_picker_open() -> bool: return _picker_panel != null and _picker_panel.visible
func get_banner_text() -> String: return _lbl_banner.text if _lbl_banner != null else ""
func get_commend_count_text() -> String: return _lbl_commend_count.text if _lbl_commend_count != null else ""
func get_emote_bar_text() -> String: return _lbl_emote_bar.text if _lbl_emote_bar != null else ""
func get_status_text() -> String: return _lbl_status.text if _lbl_status != null else ""
func get_title_badge() -> TitleFrameBadge: return _title_badge
func get_picker_buttons() -> Array[Button]: return _picker_buttons


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _visitor_ctrl == null or not bool(_visitor_ctrl.get("is_visiting")): return
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and bool(gs.call("is_paused")): return
	if is_picker_open():
		if event.is_action_pressed(&"action_pause", false):
			close_commend_picker(); _mark_handled(); return
		var pick_digit: int = _read_emote_digit(event)
		if pick_digit >= 0:
			_visitor_ctrl.call("select_emote", pick_digit)
			_picker_buttons[pick_digit].grab_focus()
			_mark_handled(); return
		if event.is_action_pressed(&"action_commend_hideout", false):
			_on_emote_pressed(int(_visitor_ctrl.get("selected_emote_idx")))
			_mark_handled(); return
		return
	if gs != null and bool(gs.call("has_open_modals")): return
	var digit: int = _read_emote_digit(event)
	if digit >= 0:
		_visitor_ctrl.call("select_emote", digit); _mark_handled(); return
	if event.is_action_pressed(&"action_commend_hideout", false):
		open_commend_picker(); _mark_handled()


func _on_emote_pressed(idx: int) -> void:
	if _visitor_ctrl == null: return
	var tag: String = str(_visitor_ctrl.call("select_emote", idx))
	close_commend_picker()
	_visitor_ctrl.call("send_commendation", tag)


func _on_leave_pressed() -> void:
	close_commend_picker()
	if _visitor_ctrl != null: _visitor_ctrl.call("exit_visit_mode", false)


func _read_emote_digit(event: InputEvent) -> int:
	if not (event is InputEventKey): return -1
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo: return -1
	var kc: int = int(ek.keycode)
	if kc >= KEY_1 and kc <= KEY_4: return kc - KEY_1
	return -1


func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	_focus_guard = get_node_or_null("FocusGuard") as FocusGuard
	if _focus_guard == null:
		_focus_guard = FocusGuard.new(); _focus_guard.name = "FocusGuard"
		_focus_guard.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(_focus_guard)
	_root_ctrl = Control.new()
	_root_ctrl.name = "VisitHudRoot"; _root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root_ctrl)

	var top_panel: PanelContainer = PanelContainer.new()
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.08, 0.08, 0.14, 0.90), Color(0.90, 0.75, 0.42, 0.88), 2, 12.0))
	_root_ctrl.add_child(top_panel)
	top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; top_panel.position += Vector2(0.0, 12.0)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; top_hbox.add_theme_constant_override("separation", 14)
	top_panel.add_child(top_hbox)
	_title_badge = TitleFrameBadge.new(); top_hbox.add_child(_title_badge)
	var top_vbox: VBoxContainer = VBoxContainer.new()
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; top_vbox.add_theme_constant_override("separation", 3)
	top_hbox.add_child(top_vbox)
	_lbl_banner = InventoryModalView.make_label(top_vbox, 14, Color(0.99, 0.90, 0.62))
	_lbl_commend_count = InventoryModalView.make_label(top_vbox, 13, Color(0.72, 0.94, 0.82))
	_lbl_status = InventoryModalView.make_label(top_vbox, 12, Color(0.98, 0.82, 0.48))

	var bot_panel: PanelContainer = PanelContainer.new()
	bot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_panel.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.08, 0.08, 0.14, 0.90), Color(0.42, 0.78, 0.88, 0.85), 1, 10.0))
	_root_ctrl.add_child(bot_panel)
	bot_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; bot_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bot_panel.position += Vector2(0.0, -78.0)
	var bot_vbox: VBoxContainer = VBoxContainer.new()
	bot_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; bot_vbox.add_theme_constant_override("separation", 3)
	bot_panel.add_child(bot_vbox)
	_lbl_emote_bar = InventoryModalView.make_label(bot_vbox, 13, Color(0.98, 0.88, 0.56), HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_hint = InventoryModalView.make_label(bot_vbox, 12, Color(0.84, 0.88, 0.94), HORIZONTAL_ALIGNMENT_CENTER)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT); center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(center)
	_picker_panel = PanelContainer.new()
	_picker_panel.visible = false; _picker_panel.custom_minimum_size = Vector2(560.0, 0.0)
	_picker_panel.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.10, 0.09, 0.16, 0.97), Color(0.95, 0.80, 0.44, 0.95), 2, 16.0))
	center.add_child(_picker_panel)
	var pvbox: VBoxContainer = VBoxContainer.new()
	pvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; pvbox.add_theme_constant_override("separation", 6)
	_picker_panel.add_child(pvbox)
	_lbl_picker_title = InventoryModalView.make_label(pvbox, 17, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	_picker_buttons.clear()
	for i: int in range(4):
		var btn: Button = InventoryModalView.create_slot_button("", false)
		btn.custom_minimum_size = Vector2(520.0, 38.0); btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_on_emote_pressed.bind(i)); pvbox.add_child(btn); _picker_buttons.append(btn)
	var btn_leave: Button = InventoryModalView.create_slot_button("", false)
	btn_leave.custom_minimum_size = Vector2(520.0, 38.0)
	btn_leave.pressed.connect(_on_leave_pressed); pvbox.add_child(btn_leave); _picker_buttons.append(btn_leave)
	FocusGuard.wire_vertical_focus_loop(_picker_buttons)
	_lbl_picker_hint = InventoryModalView.make_label(pvbox, 12, Color(0.76, 0.82, 0.90), HORIZONTAL_ALIGNMENT_CENTER)


func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
