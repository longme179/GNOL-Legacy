class_name DailyRunTerminalModal
extends CanvasLayer
## DailyRunTerminalModal — 100% keyboard-only UTC Daily Seed Terminal & Recovery Modal (P3-T5).

signal daily_run_launch_requested(seed_string: String, daily_info: Dictionary)

const MODAL_ID: StringName = &"daily_terminal"
const RIFT_SCENE_PATH: String = "res://scenes/main/archive_rift_run.tscn"
const MODE_HIDEOUT_BUILD: int = 2

var launch_on_start: bool = true

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _recovery_input: LineEdit = null
var _buttons: Array[Button] = []
var _daily_info: Dictionary = {}
var _status_msg: String = ""
var _editing_recovery: bool = false
var _ui_built: bool = false
var _async_wired: bool = false
var _register_in_flight: bool = false
var _registry: ResourceRegistry = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 27
	_ensure_ui()
	visible = false
	_backdrop.visible = false
	_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_READY")


func _input(event: InputEvent) -> void:
	if not visible or not _editing_recovery: return
	var is_esc: bool = event.is_action_pressed(&"action_pause", false)
	if not is_esc and event is InputEventKey:
		var ek: InputEventKey = event as InputEventKey
		is_esc = ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE
	if is_esc:
		_cancel_recovery_edit(true); _mark_handled(); return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and (kev.keycode == KEY_TAB or kev.physical_keycode == KEY_TAB):
			_mark_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _editing_recovery and visible:
		_handle_recovery_edit_input(event); return
	if event.is_action_pressed(&"action_daily_terminal", false):
		var gs: Node = _al("GameState")
		if gs != null and (bool(gs.call("is_paused")) or int(gs.get("current_mode")) == MODE_HIDEOUT_BUILD): return
		if visible: close_modal(); _mark_handled()
		elif gs == null or not bool(gs.call("has_open_modals")): open_modal(); _mark_handled()
		return
	if not visible: return
	if event.is_action_pressed(&"action_pause", false):
		var gs: Node = _al("GameState")
		if gs == null or (not bool(gs.call("is_paused")) and gs.call("get_top_modal") == MODAL_ID):
			close_modal(); _mark_handled()


func open_modal() -> void:
	_ensure_ui(); _wire_async_signals()
	var gs: Node = _al("GameState")
	if gs != null: gs.call("push_modal", MODAL_ID)
	visible = true; _backdrop.visible = true; _editing_recovery = false
	_recovery_input.focus_mode = Control.FOCUS_NONE
	var ac: Node = _al("AsyncClient")
	if ac != null:
		var cached: Variant = ac.get("last_daily_payload")
		_daily_info = (cached as Dictionary).duplicate(true) if (cached is Dictionary and not (cached as Dictionary).is_empty()) else AsyncClientHelper.build_offline_daily_payload(Time.get_date_string_from_system(true))
		_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_FETCHING")
		_ensure_registered(ac)
		ac.call("fetch_daily_seed")
	else:
		_daily_info = AsyncClientHelper.build_offline_daily_payload(Time.get_date_string_from_system(true))
		_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_READY")
	refresh_view()
	_focus_guard.set_active_focus_root(_panel_card, _buttons[0])


func close_modal() -> void:
	_cancel_recovery_edit(false)
	var gs: Node = _al("GameState")
	if gs != null: gs.call("pop_modal", MODAL_ID)
	visible = false
	if _backdrop != null: _backdrop.visible = false
	if _focus_guard != null and _panel_card != null: _focus_guard.clear_active_focus_root(_panel_card)


func refresh_view() -> void:
	_ensure_ui()
	if _daily_info.is_empty(): _daily_info = AsyncClientHelper.build_offline_daily_payload(Time.get_date_string_from_system(true))
	DailyRunTerminalView.populate_labels(self, _ui, _al("AsyncClient"), _daily_info, _status_msg, _editing_recovery)


func begin_recovery_edit() -> void:
	_ensure_ui(); _editing_recovery = true
	_recovery_input.focus_mode = Control.FOCUS_ALL; _recovery_input.grab_focus()
	_status_msg = InventoryModalView.t(self, &"DAILY_TERMINAL_EDIT_HINT"); refresh_view()


func submit_recovery_claim(code_override: String = "") -> void:
	_ensure_ui(); _wire_async_signals()
	var code: String = code_override.strip_edges() if not code_override.strip_edges().is_empty() else _recovery_input.text.strip_edges()
	_cancel_recovery_edit(false)
	if code.is_empty(): _status_msg = InventoryModalView.t(self, &"DAILY_STATUS_RECOVERY_EMPTY"); refresh_view(); return
	var ac: Node = _al("AsyncClient")
	if ac == null or str(ac.get("base_url")).is_empty():
		_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_RECOVERY_OFFLINE"); refresh_view(); return
	_ensure_registry()
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(_al("GameState"), _registry)
	ac.call("register_player", str(showcase.get("display_name", "Archivist")), str(showcase.get("title_key", "TITLE_NOVICE_ARCHIVIST")), showcase, code)
	refresh_view()


func trigger_start_daily_run() -> void:
	_ensure_ui(); _wire_async_signals(); _ensure_registered(_al("AsyncClient"))
	var state: Dictionary = DailyRunSession.start_daily_run(_al("GameState"), _daily_info, _al("SaveManager"))
	var seed_str: String = str(state.get("seed_string", ""))
	_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_RUN_LAUNCHING", {"seed": seed_str})
	daily_run_launch_requested.emit(seed_str, _daily_info.duplicate(true))
	close_modal()
	if launch_on_start and is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().call_deferred("change_scene_to_file", RIFT_SCENE_PATH)


func trigger_refresh_and_sync() -> void:
	_ensure_ui(); _wire_async_signals()
	var ac: Node = _al("AsyncClient")
	if ac == null: return
	_ensure_registry()
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(_al("GameState"), _registry)
	ac.call("register_player", str(showcase.get("display_name", "Archivist")), str(showcase.get("title_key", "TITLE_NOVICE_ARCHIVIST")), showcase, "")
	ac.call("fetch_daily_seed")
	_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_FETCHING"); refresh_view()


func trigger_flush_queue() -> void:
	var ac: Node = _al("AsyncClient")
	if ac != null: ac.call("flush_offline_queue")
	refresh_view()


func is_modal_open() -> bool: return visible
func is_editing_recovery() -> bool: return _editing_recovery
func get_focus_guard() -> FocusGuard: return _focus_guard
func get_status_text() -> String: return (_ui["lbl_status"] as Label).text if _ui.has("lbl_status") else _status_msg
func get_action_buttons() -> Array[Button]: return _buttons
func get_recovery_input() -> LineEdit: return _recovery_input
func get_daily_info() -> Dictionary: return _daily_info.duplicate(true)


func _handle_recovery_edit_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_pause", false):
		_cancel_recovery_edit(true); _mark_handled(); return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER):
			submit_recovery_claim(); _mark_handled()


func _cancel_recovery_edit(refresh_now: bool) -> void:
	_editing_recovery = false
	if _recovery_input != null: _recovery_input.focus_mode = Control.FOCUS_NONE
	if visible and _focus_guard != null and _panel_card != null and _buttons.size() >= 3:
		_focus_guard.set_active_focus_root(_panel_card, _buttons[2])
	if refresh_now: _status_msg = InventoryModalView.t(self, &"DAILY_STATUS_READY"); refresh_view()


func _on_daily_challenge_received(payload: Dictionary, is_offline: bool) -> void:
	_daily_info = payload.duplicate(true)
	var utc_date: String = str(_daily_info.get("seed_date", Time.get_date_string_from_system(true)))
	_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_SEED_OFFLINE" if is_offline else &"DAILY_STATUS_SEED_ONLINE", {"date": utc_date})
	if visible: refresh_view()


func _on_player_registered(ok: bool, resp: Dictionary) -> void:
	_register_in_flight = false
	if ok:
		var ac: Node = _al("AsyncClient")
		var code: String = str(resp.get("recovery_code", ac.get("recovery_code") if ac != null else ""))
		_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_RECOVER_OK") if bool(resp.get("recovered", false)) else InventoryModalView.t(self, &"DAILY_STATUS_REGISTER_OK", {"code": code})
	else:
		_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_REGISTER_ERR", {"error": str(resp.get("error", "OFFLINE"))})
	if visible: refresh_view()


func _on_queue_flushed(flushed: int, remaining: int) -> void:
	_status_msg = InventoryModalView.t(self, &"DAILY_STATUS_QUEUE_FLUSHED", {"flushed": flushed, "remaining": remaining})
	if visible: refresh_view()


func _wire_async_signals() -> void:
	if _async_wired: return
	var ac: Node = _al("AsyncClient")
	if ac == null: return
	_async_wired = true
	ac.connect(&"daily_challenge_received", _on_daily_challenge_received)
	ac.connect(&"player_registered", _on_player_registered)
	ac.connect(&"offline_queue_flushed", _on_queue_flushed)


func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	_ui = DailyRunTerminalView.build_ui(self, {
		"start": trigger_start_daily_run, "refresh": trigger_refresh_and_sync,
		"claim": begin_recovery_edit, "submit_recovery": submit_recovery_claim,
		"flush": trigger_flush_queue, "close": close_modal,
	})
	_focus_guard = _ui["focus_guard"] as FocusGuard; _backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer; _recovery_input = _ui["recovery_input"] as LineEdit
	_buttons = _ui["buttons"] as Array[Button]


func _ensure_registered(ac: Node) -> void:
	if ac == null or _register_in_flight: return
	var url: String = str(ac.get("base_url")).strip_edges()
	var rec: String = str(ac.get("recovery_code")).strip_edges()
	if url.is_empty() or not rec.is_empty(): return
	_ensure_registry(); _register_in_flight = true
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(_al("GameState"), _registry)
	ac.call("register_player", str(showcase.get("display_name", "Archivist")), str(showcase.get("title_key", "TITLE_NOVICE_ARCHIVIST")), showcase, "")


func _ensure_registry() -> void:
	if _registry == null: _registry = ResourceRegistry.new(); _registry.load_all()
func _al(node_name: String) -> Node: return get_node_or_null("/root/" + node_name) if is_inside_tree() else null
func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
