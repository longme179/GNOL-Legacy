class_name ArchiveCodexModal
extends CanvasLayer
## ArchiveCodexModal — 100% keyboard-only Relic Archive & Mastery Codex modal (P2-T5).

const MODAL_ID: StringName = &"archive_codex"
const TABS: Array[StringName] = [&"RELICS", &"MASTERY"]
const TAB_KEYS: Array[StringName] = [&"ARCHIVE_TAB_RELICS", &"ARCHIVE_TAB_MASTERY"]

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _entry_buttons: Array[Button] = []
var _empty_btn: Button = null
var _active_tab_idx: int = 0
var _selected_idx: int = 0
var _entries: Array[Dictionary] = []
var _status_msg: String = ""
var _ui_built: bool = false
var _archive_mgr: RelicArchiveManager = null
var _mastery_tracker: MasteryTracker = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 26
	_ensure_ui()
	_resolve_managers()
	var bus: Node = _al("EventBus")
	if bus != null:
		bus.connect("relic_donated", _on_progression_updated)
		bus.connect("mastery_milestone_unlocked", _on_progression_updated)
	visible = false
	_backdrop.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_codex", false):
		var gs: Node = _al("GameState")
		if gs != null and bool(gs.call("is_paused")):
			return
		if visible:
			close_modal()
			_mark_handled()
		elif gs == null or not bool(gs.call("has_open_modals")):
			open_modal()
			_mark_handled()
		return
	if not visible:
		return
	if event.is_action_pressed(&"action_pause", false):
		var gs: Node = _al("GameState")
		if gs == null or (not bool(gs.call("is_paused")) and gs.call("get_top_modal") == MODAL_ID):
			close_modal()
			_mark_handled()
		return
	if event.is_action_pressed(&"ui_tab_prev", false):
		cycle_tab(-1)
	elif event.is_action_pressed(&"ui_tab_next", false):
		cycle_tab(1)
	elif event.is_action_pressed(&"action_confirm", false):
		if TABS[_active_tab_idx] == &"RELICS":
			donate_selected_relic()
	else:
		var step: Vector2i = _read_step(event)
		if step == Vector2i.ZERO:
			return
		_move_selection(step)
	_mark_handled()


func open_modal() -> void:
	_ensure_ui()
	_resolve_managers()
	var gs: Node = _al("GameState")
	if gs != null:
		gs.call("push_modal", MODAL_ID)
	visible = true
	_backdrop.visible = true
	_status_msg = ArchiveCodexView.t(self, &"ARCHIVE_STATUS_READY")
	refresh_view()

func close_modal() -> void:
	var gs: Node = _al("GameState")
	if gs != null:
		gs.call("pop_modal", MODAL_ID)
	visible = false
	if _backdrop != null:
		_backdrop.visible = false
	if _focus_guard != null and _panel_card != null:
		_focus_guard.clear_active_focus_root(_panel_card)

func cycle_tab(delta: int) -> void:
	_active_tab_idx = posmod(_active_tab_idx + delta, TABS.size())
	_selected_idx = 0
	var bus: Node = _al("EventBus")
	if bus != null: bus.emit_signal(&"sfx_requested", &"page_flip")
	refresh_view()


func donate_selected_relic() -> Dictionary:
	if TABS[_active_tab_idx] != &"RELICS" or _entries.is_empty():
		return {"ok": false}
	_resolve_managers()
	var entry: Dictionary = _entries[clampi(_selected_idx, 0, _entries.size() - 1)]
	var rid: String = str(entry.get("id", ""))
	var gs: Node = _al("GameState")
	var sm: Node = _al("SaveManager")
	var bus: Node = _al("EventBus")
	var th: Node = _al("TranslationHelper")
	var res: Dictionary = _archive_mgr.donate_relic(rid, gs, sm, bus, th)
	var relic_name: String = ArchiveCodexView.t(self, StringName(str(entry.get("i18n_name_key", rid))))
	if bool(res.get("ok", false)):
		_status_msg = ArchiveCodexView.t(self, &"ARCHIVE_STATUS_DONATE_OK", {"relic": relic_name, "fame": int((res["rewards"] as Dictionary).get("fame", 0))})
	elif str(res.get("reason", "")) == "ALREADY_DONATED":
		_status_msg = ArchiveCodexView.t(self, &"ARCHIVE_STATUS_DONATE_ALREADY", {"relic": relic_name})
	else:
		var item_def: Dictionary = _archive_mgr.registry.get_item(str(entry.get("item_id", "")))
		var item_name: String = ArchiveCodexView.t(self, StringName(str(item_def.get("name_key", entry.get("item_id", "")))))
		_status_msg = ArchiveCodexView.t(self, &"ARCHIVE_STATUS_DONATE_MISSING", {"item": item_name})
	refresh_view()
	return res


func refresh_view() -> void:
	_ensure_ui()
	_resolve_managers()
	var gs: Node = _al("GameState")
	var meta: Dictionary = _archive_mgr.get_meta_dict(gs)
	(_ui["lbl_title"] as Label).text = ArchiveCodexView.t(self, &"ARCHIVE_CODEX_TITLE")
	(_ui["lbl_hints"] as Label).text = ArchiveCodexView.t(self, &"ARCHIVE_CONTROLS_HINT")
	(_ui["lbl_summary"] as Label).text = ArchiveCodexView.t(self, &"ARCHIVE_META_SUMMARY", {
		"fame": int(meta.get("hideout_fame", 0)),
		"donated": (meta.get("donated_relic_ids", []) as Array).size(),
		"total_relics": _archive_mgr.relic_order.size(),
		"cosmetics": (meta.get("unlocked_cosmetic_ids", []) as Array).size(),
		"dyes": (meta.get("unlocked_dye_ids", []) as Array).size(),
	})
	var tab_lbls: Array = _ui["tab_labels"] as Array
	for i: int in range(tab_lbls.size()):
		var lbl: Label = tab_lbls[i] as Label
		var tab_txt: String = ArchiveCodexView.t(self, TAB_KEYS[i])
		lbl.text = "[%s]" % tab_txt if i == _active_tab_idx else tab_txt
		InventoryModalView.style_tab_label(lbl, i == _active_tab_idx)

	var rows: Array[String] = []
	if TABS[_active_tab_idx] == &"RELICS":
		_entries = _archive_mgr.get_all_relics()
		rows = ArchiveCodexView.build_relic_rows(self, _archive_mgr, gs, _entries)
	else:
		_entries = _mastery_tracker.get_all_quests()
		rows = ArchiveCodexView.build_mastery_rows(self, _mastery_tracker, _entries)
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _entries.size() - 1))
	_entry_buttons = ArchiveCodexView.rebuild_list(self, _ui["list_vbox"] as VBoxContainer, _empty_btn, rows, _on_entry_focused, _on_entry_pressed)
	(_ui["lbl_status"] as Label).text = _status_msg
	_restore_focus()
	_refresh_detail()


func is_modal_open() -> bool: return visible
func get_active_tab() -> StringName: return TABS[_active_tab_idx]
func get_selected_index() -> int: return _selected_idx
func get_selected_entry_id() -> String: return "" if _entries.is_empty() else str(_entries[clampi(_selected_idx, 0, _entries.size() - 1)].get("id", ""))
func get_entry_buttons() -> Array[Button]: return _entry_buttons
func get_focus_guard() -> FocusGuard: return _focus_guard
func get_empty_button() -> Button: return _empty_btn
func get_status_text() -> String: return (_ui["lbl_status"] as Label).text if _ui.has("lbl_status") else _status_msg
func get_summary_text() -> String: return (_ui["lbl_summary"] as Label).text if _ui.has("lbl_summary") else ""
func get_detail_text() -> String: return (_ui["lbl_detail_body"] as Label).text if _ui.has("lbl_detail_body") else ""


func _move_selection(step: Vector2i) -> void:
	if _entry_buttons.is_empty():
		_restore_focus()
		return
	var delta: int = step.y if step.y != 0 else step.x
	_selected_idx = posmod(_selected_idx + delta, _entry_buttons.size())
	_restore_focus()
	_refresh_detail()

func _restore_focus() -> void:
	if not visible:
		return
	var target: Control = _empty_btn if _entry_buttons.is_empty() else _entry_buttons[clampi(_selected_idx, 0, _entry_buttons.size() - 1)]
	_focus_guard.set_active_focus_root(_panel_card, target)

func _refresh_detail() -> void:
	var selected: Dictionary = {} if _entries.is_empty() else _entries[clampi(_selected_idx, 0, _entries.size() - 1)]
	if TABS[_active_tab_idx] == &"RELICS":
		ArchiveCodexView.render_relic_detail(self, _ui, _archive_mgr, _al("GameState"), selected)
	else:
		ArchiveCodexView.render_mastery_detail(self, _ui, _mastery_tracker, selected)

func _resolve_managers() -> void:
	var sm: Node = _al("SaveManager")
	if sm != null and sm.has_method("get_relic_archive_manager"):
		_archive_mgr = sm.call("get_relic_archive_manager") as RelicArchiveManager
		_mastery_tracker = sm.call("get_mastery_tracker") as MasteryTracker
	if _archive_mgr == null:
		_archive_mgr = RelicArchiveManager.new()
		_archive_mgr.bind_context(_al("GameState"), sm, _al("EventBus"), _al("TranslationHelper"))
	if _mastery_tracker == null:
		_mastery_tracker = MasteryTracker.new(_archive_mgr.registry)
		_mastery_tracker.bind_context(_al("GameState"), sm, _al("EventBus"), _al("TranslationHelper"))


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	_ui = ArchiveCodexView.build_ui(self, TABS.size())
	_focus_guard = _ui["focus_guard"] as FocusGuard
	_backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer
	_empty_btn = _ui["empty_btn"] as Button


func _on_progression_updated(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void:
	if visible:
		refresh_view()


func _exit_tree() -> void:
	if _empty_btn != null and is_instance_valid(_empty_btn) and _empty_btn.get_parent() == null:
		_empty_btn.queue_free()


func _on_entry_focused(idx: int) -> void:
	_selected_idx = idx
	_refresh_detail()


func _on_entry_pressed(idx: int) -> void:
	_selected_idx = idx
	if TABS[_active_tab_idx] == &"RELICS":
		donate_selected_relic()


func _al(node_name: String) -> Node:
	return get_node_or_null("/root/" + node_name) if is_inside_tree() else null


func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null:
		get_viewport().set_input_as_handled()


func _read_step(event: InputEvent) -> Vector2i:
	var im: Node = _al("InputManager")
	return im.call("get_cardinal_step_from_event", event) as Vector2i if im != null and im.has_method("get_cardinal_step_from_event") else Vector2i.ZERO
