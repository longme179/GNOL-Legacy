class_name RunesmithModal
extends CanvasLayer
## RunesmithModal — 100% keyboard-only Runesmith Workbench & Guild Hall Upgrades modal (P2-T6).

enum TransferStep { DONOR, AFFIX, TARGET }

const MODAL_ID: StringName = &"runesmith_workbench"
const SUB_AFFIX_ID: StringName = &"runesmith_affix_step"
const SUB_TARGET_ID: StringName = &"runesmith_target_step"
const TABS: Array[StringName] = [&"TRANSFER", &"UPGRADES"]
const TAB_KEYS: Array[StringName] = [&"RUNESMITH_TAB_TRANSFER", &"RUNESMITH_TAB_UPGRADES"]

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _empty_btn: Button = null
var _entry_buttons: Array[Button] = []
var _active_tab_idx: int = 0
var _transfer_step: int = TransferStep.DONOR
var _selected_idx: int = 0
var _selected_donor: ItemInstance = null
var _selected_affix_idx: int = -1
var _entries: Array[Dictionary] = []
var _status_msg: String = ""
var _ui_built: bool = false
var _guild_mgr: GuildHallManager = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 27
	_ensure_ui()
	_resolve_manager()
	var bus: Node = _al("EventBus")
	if bus != null:
		bus.connect("inventory_changed", _on_external_update)
		bus.connect("guild_station_upgraded", _on_external_update)
		bus.connect("affix_transferred", _on_external_update)
	visible = false
	_backdrop.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_runesmith", false):
		var gs: Node = _al("GameState")
		if gs != null and bool(gs.call("is_paused")):
			return
		if visible:
			close_modal(); _mark_handled()
		elif gs == null or not bool(gs.call("has_open_modals")):
			open_modal(); _mark_handled()
		return
	if not visible: return
	if event.is_action_pressed(&"action_pause", false):
		var gs: Node = _al("GameState")
		if gs == null or (not bool(gs.call("is_paused")) and gs.call("get_top_modal") in [MODAL_ID, SUB_AFFIX_ID, SUB_TARGET_ID]):
			_handle_escape_lifo(); _mark_handled()
		return
	if event.is_action_pressed(&"ui_tab_prev", false): cycle_tab(-1)
	elif event.is_action_pressed(&"ui_tab_next", false): cycle_tab(1)
	elif event.is_action_pressed(&"action_drop_item", false) and TABS[_active_tab_idx] == &"TRANSFER" and _transfer_step == TransferStep.DONOR:
		salvage_selected_item()
	elif event.is_action_pressed(&"action_confirm", false): confirm_selection()
	else:
		var step: Vector2i = _read_step(event)
		if step == Vector2i.ZERO: return
		_move_selection(step)
	_mark_handled()

func open_modal() -> void:
	_ensure_ui(); _resolve_manager()
	var gs: Node = _al("GameState")
	if gs != null: gs.call("push_modal", MODAL_ID)
	_transfer_step = TransferStep.DONOR; _selected_donor = null; _selected_affix_idx = -1; _selected_idx = 0
	visible = true; _backdrop.visible = true
	_status_msg = InventoryModalView.t(self, &"RUNESMITH_STATUS_READY")
	refresh_view()

func close_modal() -> void:
	_pop_sub_modals()
	var gs: Node = _al("GameState")
	if gs != null: gs.call("pop_modal", MODAL_ID)
	_transfer_step = TransferStep.DONOR; _selected_donor = null; _selected_affix_idx = -1
	visible = false
	if _backdrop != null: _backdrop.visible = false
	if _focus_guard != null and _panel_card != null: _focus_guard.clear_active_focus_root(_panel_card)

func cycle_tab(delta: int) -> void:
	_pop_sub_modals()
	_active_tab_idx = posmod(_active_tab_idx + delta, TABS.size())
	_transfer_step = TransferStep.DONOR; _selected_donor = null; _selected_affix_idx = -1; _selected_idx = 0
	refresh_view()

func confirm_selection() -> Dictionary:
	_resolve_manager()
	if _entries.is_empty(): return {"ok": false}
	var idx: int = clampi(_selected_idx, 0, _entries.size() - 1)
	if TABS[_active_tab_idx] == &"UPGRADES":
		var sid: StringName = _entries[idx]["station_id"] as StringName
		var res: Dictionary = _guild_mgr.upgrade_station(sid)
		if bool(res.get("ok", false)):
			var sname: String = InventoryModalView.t(self, (_guild_mgr.get_station_def(sid)["name_key"]) as StringName)
			_status_msg = InventoryModalView.t(self, &"GUILD_STATUS_UPGRADE_OK", {"station": sname, "level": int(res["new_level"])})
		else:
			_status_msg = InventoryModalView.t(self, StringName(str(res.get("reason", "GUILD_ERR_MAX_LEVEL"))))
		refresh_view(); return res
	return _confirm_transfer_step(idx)

func salvage_selected_item() -> Dictionary:
	_resolve_manager()
	if _entries.is_empty(): return {"ok": false}
	var res: Dictionary = _guild_mgr.salvage_item(_entries[clampi(_selected_idx, 0, _entries.size() - 1)].get("item") as ItemInstance)
	_status_msg = InventoryModalView.t(self, &"RUNESMITH_STATUS_SALVAGED", {"shards": int(res["shards"]), "gold": int(res["gold"])}) if bool(res.get("ok", false)) else InventoryModalView.t(self, StringName(str(res.get("reason", "RUNESMITH_ERR_NO_ITEM"))))
	refresh_view(); return res

func refresh_view() -> void:
	_ensure_ui(); _resolve_manager()
	(_ui["lbl_title"] as Label).text = InventoryModalView.t(self, &"RUNESMITH_TITLE")
	(_ui["lbl_hints"] as Label).text = InventoryModalView.t(self, &"RUNESMITH_CONTROLS_HINT")
	(_ui["lbl_summary"] as Label).text = InventoryModalView.t(self, &"GUILD_SUMMARY_BAR", {"shards": _guild_mgr.get_archive_shards(), "gold": _guild_mgr.get_guild_gold(), "fame": _guild_mgr.get_hideout_fame()})
	var tab_lbls: Array = _ui["tab_labels"] as Array
	for i: int in range(tab_lbls.size()):
		var lbl: Label = tab_lbls[i] as Label
		var tab_txt: String = InventoryModalView.t(self, TAB_KEYS[i])
		lbl.text = "[%s]" % tab_txt if i == _active_tab_idx else tab_txt
		InventoryModalView.style_tab_label(lbl, i == _active_tab_idx)
	var rows: Array[String] = _rebuild_entries_and_rows()
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _entries.size() - 1))
	_entry_buttons = RunesmithModalView.rebuild_list(self, _ui["list_vbox"] as VBoxContainer, _empty_btn, rows, _on_entry_focused, _on_entry_pressed)
	(_ui["lbl_status"] as Label).text = _status_msg
	_restore_focus(); _refresh_detail()

func is_modal_open() -> bool: return visible
func get_active_tab() -> StringName: return TABS[_active_tab_idx]
func get_transfer_step() -> int: return _transfer_step
func get_selected_index() -> int: return _selected_idx
func get_entry_buttons() -> Array[Button]: return _entry_buttons
func get_empty_button() -> Button: return _empty_btn
func get_focus_guard() -> FocusGuard: return _focus_guard
func get_status_text() -> String: return (_ui["lbl_status"] as Label).text if _ui.has("lbl_status") else _status_msg
func get_detail_state_text() -> String: return (_ui["lbl_detail_state"] as Label).text if _ui.has("lbl_detail_state") else ""
func get_selected_entry_id() -> String:
	if _entries.is_empty(): return ""
	var e: Dictionary = _entries[clampi(_selected_idx, 0, _entries.size() - 1)]
	return (e["item"] as ItemInstance).instance_id if e.has("item") else (str(e["id"]) if e.has("id") else str(e.get("station_id", "")))

func _confirm_transfer_step(idx: int) -> Dictionary:
	var gs: Node = _al("GameState")
	if _transfer_step == TransferStep.DONOR:
		_selected_donor = _entries[idx]["item"] as ItemInstance
		_transfer_step = TransferStep.AFFIX; _selected_idx = 0
		if gs != null: gs.call("push_modal", SUB_AFFIX_ID)
		_status_msg = InventoryModalView.t(self, &"RUNESMITH_STATUS_PICK_AFFIX", {"item": InventoryModalView.item_label(self, _selected_donor)})
		refresh_view(); return {"ok": true, "step": "AFFIX"}
	if _transfer_step == TransferStep.AFFIX:
		_selected_affix_idx = idx; _transfer_step = TransferStep.TARGET; _selected_idx = 0
		if gs != null: gs.call("push_modal", SUB_TARGET_ID)
		_status_msg = InventoryModalView.t(self, &"RUNESMITH_STATUS_PICK_TARGET")
		refresh_view(); return {"ok": true, "step": "TARGET"}
	var target: ItemInstance = _entries[idx]["item"] as ItemInstance
	var res: Dictionary = _guild_mgr.transfer_affix(_selected_donor, _selected_affix_idx, target)
	if bool(res.get("ok", false)):
		_status_msg = InventoryModalView.t(self, &"RUNESMITH_STATUS_TRANSFER_OK", {"target": InventoryModalView.item_label(self, target), "shards": int(res["cost_shards"])})
		_pop_sub_modals(); _transfer_step = TransferStep.DONOR; _selected_donor = null; _selected_affix_idx = -1; _selected_idx = 0
	else:
		_status_msg = InventoryModalView.t(self, StringName(str(res.get("reason", "RUNESMITH_ERR_INVALID_PAIR"))))
	refresh_view(); return res

func _handle_escape_lifo() -> void:
	var gs: Node = _al("GameState")
	var top: StringName = gs.call("get_top_modal") as StringName if gs != null else &""
	if TABS[_active_tab_idx] == &"TRANSFER" and (_transfer_step == TransferStep.TARGET or top == SUB_TARGET_ID):
		if gs != null: gs.call("pop_modal", SUB_TARGET_ID)
		_transfer_step = TransferStep.AFFIX; _selected_idx = maxi(0, _selected_affix_idx); refresh_view()
	elif TABS[_active_tab_idx] == &"TRANSFER" and (_transfer_step == TransferStep.AFFIX or top == SUB_AFFIX_ID):
		if gs != null: gs.call("pop_modal", SUB_AFFIX_ID)
		_transfer_step = TransferStep.DONOR; _selected_donor = null; _selected_idx = 0; refresh_view()
	else:
		close_modal()

func _rebuild_entries_and_rows() -> Array[String]:
	_entries.clear()
	var step_lbl: Label = _ui["lbl_step"] as Label
	if TABS[_active_tab_idx] == &"UPGRADES":
		step_lbl.text = InventoryModalView.t(self, &"GUILD_STEP_STATIONS")
		for sid: StringName in GuildHallManager.STATION_ORDER: _entries.append({"station_id": sid})
		return RunesmithModalView.build_station_rows(self, _guild_mgr, GuildHallManager.STATION_ORDER)
	var all_items: Array[Dictionary] = _guild_mgr.collect_craftable_items()
	if _transfer_step == TransferStep.DONOR:
		step_lbl.text = InventoryModalView.t(self, &"RUNESMITH_STEP_DONOR")
		for e: Dictionary in all_items:
			if not (e["item"] as ItemInstance).affixes.is_empty(): _entries.append(e)
		return RunesmithModalView.build_donor_rows(self, _entries)
	if _transfer_step == TransferStep.AFFIX:
		step_lbl.text = InventoryModalView.t(self, &"RUNESMITH_STEP_AFFIX")
		if _selected_donor != null:
			for af: Dictionary in _selected_donor.affixes: _entries.append(af)
		return RunesmithModalView.build_affix_rows(self, _selected_donor)
	step_lbl.text = InventoryModalView.t(self, &"RUNESMITH_STEP_TARGET")
	for e: Dictionary in all_items:
		if (e["item"] as ItemInstance) != _selected_donor: _entries.append(e)
	return RunesmithModalView.build_target_rows(self, _guild_mgr, _selected_donor, _selected_affix_idx, _entries)

func _refresh_detail() -> void:
	var sel: Dictionary = {} if _entries.is_empty() else _entries[clampi(_selected_idx, 0, _entries.size() - 1)]
	if TABS[_active_tab_idx] == &"UPGRADES":
		var gs: Node = _al("GameState")
		RunesmithModalView.render_station_detail(self, _ui, _guild_mgr, sel["station_id"] as StringName, str(gs.get("run_seed")) if gs != null else "GNOL-PHASE0-SEED")
	else:
		RunesmithModalView.render_transfer_detail(self, _ui, _guild_mgr, _transfer_step, _selected_donor, _selected_affix_idx, sel)

func _move_selection(step: Vector2i) -> void:
	if _entry_buttons.is_empty(): _restore_focus(); return
	_selected_idx = posmod(_selected_idx + (step.y if step.y != 0 else step.x), _entry_buttons.size())
	_restore_focus(); _refresh_detail()

func _restore_focus() -> void:
	if not visible: return
	_focus_guard.set_active_focus_root(_panel_card, _empty_btn if _entry_buttons.is_empty() else _entry_buttons[clampi(_selected_idx, 0, _entry_buttons.size() - 1)])

func _pop_sub_modals() -> void:
	var gs: Node = _al("GameState")
	if gs != null: gs.call("pop_modal", SUB_TARGET_ID); gs.call("pop_modal", SUB_AFFIX_ID)

func _resolve_manager() -> void:
	var sm: Node = _al("SaveManager")
	if sm != null and sm.has_method("get_guild_hall_manager"): _guild_mgr = sm.call("get_guild_hall_manager") as GuildHallManager
	if _guild_mgr == null:
		_guild_mgr = GuildHallManager.new()
		_guild_mgr.bind_context(_al("GameState"), sm, _al("EventBus"), _al("TranslationHelper"))

func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	_ui = RunesmithModalView.build_ui(self, TABS.size())
	_focus_guard = _ui["focus_guard"] as FocusGuard; _backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer; _empty_btn = _ui["empty_btn"] as Button

func _on_external_update(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	if visible: refresh_view()
func _exit_tree() -> void:
	if _empty_btn != null and is_instance_valid(_empty_btn) and _empty_btn.get_parent() == null: _empty_btn.queue_free()
func _on_entry_focused(idx: int) -> void: _selected_idx = idx; _refresh_detail()
func _on_entry_pressed(idx: int) -> void: _selected_idx = idx; confirm_selection()
func _al(node_name: String) -> Node: return get_node_or_null("/root/" + node_name) if is_inside_tree() else null
func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
func _read_step(event: InputEvent) -> Vector2i:
	var im: Node = _al("InputManager")
	return im.call("get_cardinal_step_from_event", event) as Vector2i if im != null and im.has_method("get_cardinal_step_from_event") else Vector2i.ZERO
