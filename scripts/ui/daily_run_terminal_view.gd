class_name DailyRunTerminalView
extends RefCounted
## DailyRunTerminalView — UI builder & localized formatters for DailyRunTerminalModal (P3-T5).


static func build_ui(modal: CanvasLayer, callbacks: Dictionary) -> Dictionary:
	modal.add_to_group(&"gnol_modals")
	var focus_guard: FocusGuard = modal.get_node_or_null("FocusGuard") as FocusGuard
	if focus_guard == null:
		focus_guard = FocusGuard.new(); focus_guard.name = "FocusGuard"
		focus_guard.process_mode = Node.PROCESS_MODE_ALWAYS; modal.add_child(focus_guard)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"; backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.04, 0.07, 0.84); backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT); center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(center)
	var panel_card: PanelContainer = PanelContainer.new()
	panel_card.custom_minimum_size = Vector2(780.0, 520.0)
	panel_card.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.08, 0.09, 0.15, 0.97), Color(0.45, 0.82, 0.94, 0.92), 2, 18.0))
	center.add_child(panel_card)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; vbox.add_theme_constant_override("separation", 8)
	panel_card.add_child(vbox)
	var lbl_title: Label = InventoryModalView.make_label(vbox, 21, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_network: Label = InventoryModalView.make_label(vbox, 13, Color(0.58, 0.95, 0.78), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_seed_meta: Label = InventoryModalView.make_label(vbox, 13, Color(0.88, 0.92, 0.98))
	var lbl_seed_str: Label = InventoryModalView.make_label(vbox, 14, Color(0.98, 0.86, 0.48))
	var lbl_modifiers: Label = InventoryModalView.make_label(vbox, 13, Color(0.80, 0.88, 0.98))
	var lbl_identity: Label = InventoryModalView.make_label(vbox, 13, Color(0.86, 0.82, 0.98))
	var lbl_queue: Label = InventoryModalView.make_label(vbox, 13, Color(0.76, 0.92, 0.86))
	var recovery_input: LineEdit = LineEdit.new()
	recovery_input.name = "RecoveryCodeInput"; recovery_input.custom_minimum_size = Vector2(720.0, 34.0)
	recovery_input.max_length = 32; recovery_input.focus_mode = Control.FOCUS_NONE
	recovery_input.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recovery_input.placeholder_text = InventoryModalView.t(modal, &"DAILY_RECOVERY_PLACEHOLDER")
	vbox.add_child(recovery_input)
	var self_path: NodePath = recovery_input.get_path_to(recovery_input)
	recovery_input.focus_next = self_path; recovery_input.focus_previous = self_path
	recovery_input.focus_neighbor_top = self_path; recovery_input.focus_neighbor_bottom = self_path
	var submit_cb: Callable = callbacks.get("submit_recovery", Callable()) as Callable
	if submit_cb.is_valid(): recovery_input.text_submitted.connect(submit_cb)
	var btn_box: VBoxContainer = VBoxContainer.new()
	btn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn_box.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_box)
	var btn_start: Button = _make_action_btn(btn_box, callbacks.get("start", Callable()) as Callable)
	var btn_refresh: Button = _make_action_btn(btn_box, callbacks.get("refresh", Callable()) as Callable)
	var btn_claim: Button = _make_action_btn(btn_box, callbacks.get("claim", Callable()) as Callable)
	var btn_flush: Button = _make_action_btn(btn_box, callbacks.get("flush", Callable()) as Callable)
	var btn_close: Button = _make_action_btn(btn_box, callbacks.get("close", Callable()) as Callable)
	var buttons: Array[Button] = [btn_start, btn_refresh, btn_claim, btn_flush, btn_close]
	FocusGuard.wire_vertical_focus_loop(buttons)
	var lbl_status: Label = InventoryModalView.make_label(vbox, 13, Color(0.98, 0.84, 0.46))
	var lbl_hints: Label = InventoryModalView.make_label(vbox, 12, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	return {
		"focus_guard": focus_guard, "backdrop": backdrop, "panel_card": panel_card,
		"lbl_title": lbl_title, "lbl_network": lbl_network, "lbl_seed_meta": lbl_seed_meta,
		"lbl_seed_str": lbl_seed_str, "lbl_modifiers": lbl_modifiers, "lbl_identity": lbl_identity,
		"lbl_queue": lbl_queue, "recovery_input": recovery_input,
		"btn_start": btn_start, "btn_refresh": btn_refresh, "btn_claim": btn_claim,
		"btn_flush": btn_flush, "btn_close": btn_close, "buttons": buttons,
		"lbl_status": lbl_status, "lbl_hints": lbl_hints,
	}


static func populate_labels(modal: Node, ui: Dictionary, ac: Node, daily_info: Dictionary, status_msg: String, editing_recovery: bool) -> void:
	var base_url: String = str(ac.get("base_url")) if ac != null else ""
	var pid: String = str(ac.get("player_id")) if ac != null else "plr_offline"
	var rec_code: String = str(ac.get("recovery_code")) if ac != null else ""
	var q_size: int = (ac.get("offline_queue") as Array).size() if ac != null else 0
	var utc_date: String = str(daily_info.get("seed_date", Time.get_date_string_from_system(true)))
	(ui["lbl_title"] as Label).text = InventoryModalView.t(modal, &"DAILY_TERMINAL_TITLE")
	(ui["lbl_network"] as Label).text = InventoryModalView.t(modal, &"DAILY_NET_OFFLINE" if base_url.is_empty() else &"DAILY_NET_ONLINE", {"url": base_url})
	(ui["lbl_seed_meta"] as Label).text = InventoryModalView.t(modal, &"DAILY_SEED_DATE_LINE", {"date": utc_date, "version": str(daily_info.get("ruleset_version", "v1.0.0")), "floors": int(daily_info.get("target_floors", 5))})
	(ui["lbl_seed_str"] as Label).text = InventoryModalView.t(modal, &"DAILY_SEED_STRING_LINE", {"seed": str(daily_info.get("seed_string", ""))})
	(ui["lbl_modifiers"] as Label).text = InventoryModalView.t(modal, &"DAILY_MODIFIERS_LINE", {"modifiers": format_modifiers(modal, daily_info.get("modifier_tags", []))})
	var rec_label: String = rec_code if not rec_code.is_empty() else InventoryModalView.t(modal, &"DAILY_RECOVERY_UNSET")
	(ui["lbl_identity"] as Label).text = InventoryModalView.t(modal, &"DAILY_IDENTITY_LINE", {"player_id": pid, "recovery_code": rec_label})
	(ui["lbl_queue"] as Label).text = InventoryModalView.t(modal, &"DAILY_QUEUE_STATUS", {"count": q_size})
	(ui["btn_start"] as Button).text = InventoryModalView.t(modal, &"DAILY_BTN_START_RUN")
	(ui["btn_refresh"] as Button).text = InventoryModalView.t(modal, &"DAILY_BTN_REFRESH")
	(ui["btn_claim"] as Button).text = InventoryModalView.t(modal, &"DAILY_BTN_CLAIM_RECOVERY")
	(ui["btn_flush"] as Button).text = InventoryModalView.t(modal, &"DAILY_BTN_FLUSH_QUEUE", {"count": q_size})
	(ui["btn_close"] as Button).text = InventoryModalView.t(modal, &"DAILY_BTN_CLOSE")
	(ui["lbl_status"] as Label).text = status_msg
	(ui["lbl_hints"] as Label).text = InventoryModalView.t(modal, &"DAILY_TERMINAL_EDIT_HINT" if editing_recovery else &"DAILY_TERMINAL_CONTROLS_HINT")


static func _make_action_btn(parent: VBoxContainer, on_press: Callable) -> Button:
	var btn: Button = InventoryModalView.create_slot_button("", false)
	btn.custom_minimum_size = Vector2(720.0, 38.0)
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_press.is_valid(): btn.pressed.connect(on_press)
	parent.add_child(btn)
	return btn


static func format_modifiers(modal: Node, raw_tags: Variant) -> String:
	if not (raw_tags is Array) or (raw_tags as Array).is_empty(): return "-"
	var names: Array[String] = []
	for tag_v: Variant in raw_tags as Array:
		var clean: String = str(tag_v).strip_edges().to_upper()
		if clean.is_empty(): continue
		var key: StringName = StringName("MODIFIER_" + clean)
		var translated: String = InventoryModalView.t(modal, key)
		names.append(translated if translated != String(key) else clean)
	return ", ".join(names)
