class_name HallOfFameModal
extends CanvasLayer
## HallOfFameModal — 100% keyboard-only Leaderboard, 3D Champion Preview, Share-Code Input & Hideout Publisher (P3-T6).

signal visit_requested(share_code: String, entry: Dictionary)
signal gallery_requested()

const MODAL_ID: StringName = &"hall_of_fame"
const GALLERY_SCENE: String = "res://scenes/main/hall_of_fame_gallery.tscn"
const MODE_HIDEOUT_BUILD: int = 2
const CATEGORIES: Array[String] = ["DAILY_SEED", "ENDLESS_RIFT", "RELIC_MASTERY"]
const ROTATE_DIRS: Array[Vector2i] = [GridCoords.DIR_SOUTH, GridCoords.DIR_WEST, GridCoords.DIR_NORTH, GridCoords.DIR_EAST]

var launch_on_visit: bool = true

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _code_input: LineEdit = null
var _entry_buttons: Array[Button] = []
var _action_buttons: Array[Button] = []
var _entries: Array[Dictionary] = []
var _active_cat_idx: int = 0
var _selected_idx: int = 0
var _rotate_idx: int = 0
var _editing_code: bool = false
var _status_msg: String = ""
var _ui_built: bool = false
var _async_wired: bool = false
var _registry: ResourceRegistry = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 28; _ensure_ui(); visible = false; _backdrop.visible = false

func _input(event: InputEvent) -> void:
	if not visible or not _editing_code: return
	var is_esc: bool = event.is_action_pressed(&"action_pause", false) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE)
	if is_esc: _cancel_code_edit(true); _mark_handled(); return
	if event is InputEventKey and (event as InputEventKey).pressed and ((event as InputEventKey).keycode == KEY_TAB or (event as InputEventKey).physical_keycode == KEY_TAB):
		_mark_handled()

func _unhandled_input(event: InputEvent) -> void:
	if _editing_code and visible:
		if event.is_action_pressed(&"action_pause", false): _cancel_code_edit(true); _mark_handled(); return
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ENTER or (event as InputEventKey).keycode == KEY_KP_ENTER):
			submit_share_code(); _mark_handled()
		return
	if event.is_action_pressed(&"action_hall_of_fame", false):
		var gs: Node = _al("GameState")
		if gs != null and (bool(gs.call("is_paused")) or int(gs.get("current_mode")) == MODE_HIDEOUT_BUILD): return
		if visible: close_modal(); _mark_handled()
		elif gs == null or not bool(gs.call("has_open_modals")): open_modal(); _mark_handled()
		return
	if not visible: return
	if event.is_action_pressed(&"action_pause", false):
		var gs: Node = _al("GameState")
		if gs == null or (not bool(gs.call("is_paused")) and gs.call("get_top_modal") == MODAL_ID): close_modal(); _mark_handled()
		return
	if event.is_action_pressed(&"ui_tab_prev", false): cycle_category(-1); _mark_handled()
	elif event.is_action_pressed(&"ui_tab_next", false): cycle_category(1); _mark_handled()
	elif event.is_action_pressed(&"action_socket_rune", false): rotate_preview(); _mark_handled()
	elif event.is_action_pressed(&"action_filter_inventory", false) or event.is_action_pressed(&"action_commend_hideout", false):
		begin_share_code_edit(); _mark_handled()

func open_modal() -> void:
	_ensure_ui(); _ensure_registry(); _wire_async_signals()
	var gs: Node = _al("GameState")
	if gs != null: gs.call("push_modal", MODAL_ID)
	visible = true; _backdrop.visible = true; _editing_code = false; _selected_idx = 0
	_code_input.focus_mode = Control.FOCUS_NONE; _request_category_entries(); refresh_view()

func close_modal() -> void:
	_cancel_code_edit(false)
	var gs: Node = _al("GameState")
	if gs != null: gs.call("pop_modal", MODAL_ID)
	visible = false
	if _backdrop != null: _backdrop.visible = false
	if _focus_guard != null and _panel_card != null: _focus_guard.clear_active_focus_root(_panel_card)

func cycle_category(delta: int) -> String:
	_active_cat_idx = posmod(_active_cat_idx + delta, CATEGORIES.size()); _selected_idx = 0
	_request_category_entries(); refresh_view(); return get_active_category()

func rotate_preview() -> Vector2i:
	_rotate_idx = (_rotate_idx + 1) % ROTATE_DIRS.size(); _ensure_ui(); _ensure_registry()
	HallOfFameModalView.sync_preview(self, _registry, _ui, _entries, _selected_idx, ROTATE_DIRS[_rotate_idx])
	return ROTATE_DIRS[_rotate_idx]

func begin_share_code_edit() -> void:
	_ensure_ui(); _editing_code = true; _code_input.focus_mode = Control.FOCUS_ALL; _code_input.grab_focus()
	_status_msg = InventoryModalView.t(self, &"HOF_CODE_INPUT_HINT")
	HallOfFameModalView.populate_static_labels(self, _ui, _al("AsyncClient"), CATEGORIES, _active_cat_idx, _status_msg, _editing_code)

func submit_share_code(code_override: String = "") -> bool:
	_ensure_ui()
	var raw: String = code_override.strip_edges() if not code_override.strip_edges().is_empty() else _code_input.text.strip_edges()
	var code: String = raw.to_upper(); _cancel_code_edit(false)
	if code.is_empty(): _status_msg = InventoryModalView.t(self, &"VISIT_ERR_INVALID_CODE", {"code": raw}); refresh_view(); return false
	_launch_visit(code, {}); return true

func visit_selected_entry() -> bool:
	if _entries.is_empty(): return false
	var e: Dictionary = _entries[clampi(_selected_idx, 0, _entries.size() - 1)]
	var raw_sc: Variant = e.get("share_code", null)
	var sc: String = str(raw_sc).strip_edges() if raw_sc is String else ""
	if sc.is_empty():
		var ac: Node = _al("AsyncClient")
		if ac != null and not str(ac.get("base_url")).strip_edges().is_empty():
			_status_msg = InventoryModalView.t(self, &"VISIT_ERR_NO_PUBLISHED_HIDEOUT")
			HallOfFameModalView.populate_static_labels(self, _ui, ac, CATEGORIES, _active_cat_idx, _status_msg, _editing_code); return false
		sc = AsyncVisitorController.SAMPLE_SHARE_CODE
	_launch_visit(sc, e); return true

func trigger_publish_hideout() -> void:
	_ensure_ui(); _ensure_registry(); _wire_async_signals()
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method("publish_hideout"):
		if bool(parent_node.call("publish_hideout")): _status_msg = InventoryModalView.t(self, &"HOF_STATUS_PUBLISHING")
		refresh_view(); return
	if HallOfFameModalView.publish_local_hideout(_al("GameState"), _al("AsyncClient"), _registry):
		_status_msg = InventoryModalView.t(self, &"HOF_STATUS_PUBLISHING"); refresh_view()

func trigger_open_gallery() -> void:
	gallery_requested.emit(); close_modal()
	if launch_on_visit and is_inside_tree() and get_tree() != null and get_tree().current_scene != null:
		get_tree().call_deferred("change_scene_to_file", GALLERY_SCENE)

func trigger_refresh() -> void: _request_category_entries(); refresh_view()

func refresh_view() -> void:
	_ensure_ui(); _ensure_registry()
	HallOfFameModalView.populate_static_labels(self, _ui, _al("AsyncClient"), CATEGORIES, _active_cat_idx, _status_msg, _editing_code)
	_entry_buttons = HallOfFameModalView.rebuild_list(self, _ui, _entries, _on_row_focused, _on_row_pressed)
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _entries.size() - 1))
	if not _entry_buttons.is_empty(): HallOfFameModalView.link_action_left_to_entry(_ui, _entry_buttons[_selected_idx])
	HallOfFameModalView.sync_preview(self, _registry, _ui, _entries, _selected_idx, ROTATE_DIRS[_rotate_idx])
	if visible and not _editing_code:
		_focus_guard.set_active_focus_root(_panel_card, _entry_buttons[_selected_idx] if not _entry_buttons.is_empty() else _action_buttons[0])


func is_modal_open() -> bool: return visible
func is_editing_share_code() -> bool: return _editing_code
func get_active_category() -> String: return CATEGORIES[_active_cat_idx]
func get_entries() -> Array[Dictionary]: return _entries.duplicate(true)
func get_selected_index() -> int: return _selected_idx
func get_preview_rig() -> PaperDollRig: _ensure_ui(); return _ui.get("preview_rig", null) as PaperDollRig
func get_title_badge() -> TitleFrameBadge: _ensure_ui(); return _ui.get("title_badge", null) as TitleFrameBadge
func get_focus_guard() -> FocusGuard: _ensure_ui(); return _focus_guard
func get_share_code_input() -> LineEdit: _ensure_ui(); return _code_input


func _request_category_entries() -> void:
	var cat: String = get_active_category()
	var ac: Node = _al("AsyncClient")
	var url: String = str(ac.get("base_url")).strip_edges() if ac != null else ""
	if ac != null and not url.is_empty():
		_status_msg = InventoryModalView.t(self, &"HOF_STATUS_LOADING", {"category": cat})
		ac.call("fetch_leaderboard", cat, "", 50)
	else:
		_entries = HallOfFameStatueBuilder.get_offline_champions(cat)
		_status_msg = InventoryModalView.t(self, &"HOF_STATUS_OFFLINE")


func _launch_visit(code: String, entry: Dictionary) -> void:
	visit_requested.emit(code, entry.duplicate(true)); close_modal()
	if launch_on_visit: AsyncVisitorController.queue_visit_and_enter(self, code, {}, GALLERY_SCENE)

func _on_leaderboard_received(cat: String, raw_entries: Array) -> void:
	if cat != get_active_category(): return
	_entries.clear()
	for raw: Variant in raw_entries:
		if raw is Dictionary: _entries.append((raw as Dictionary).duplicate(true))
	_selected_idx = 0
	var ac: Node = _al("AsyncClient")
	var url: String = str(ac.get("base_url")).strip_edges() if ac != null else ""
	if _entries.is_empty() and url.is_empty():
		_entries = HallOfFameStatueBuilder.get_offline_champions(cat); _status_msg = InventoryModalView.t(self, &"HOF_STATUS_OFFLINE")
	elif _entries.is_empty(): _status_msg = InventoryModalView.t(self, &"HOF_STATUS_EMPTY", {"category": cat})
	else: _status_msg = InventoryModalView.t(self, &"HOF_STATUS_LOADED", {"count": _entries.size(), "category": cat})
	if visible: refresh_view()

func _on_hideout_published(ok: bool, p_code: String) -> void:
	if ok: _status_msg = InventoryModalView.t(self, &"HIDEOUT_STATUS_PUBLISHED", {"code": p_code}); _request_category_entries()
	else:
		var ac: Node = _al("AsyncClient")
		var offline: bool = ac == null or str(ac.get("base_url")).strip_edges().is_empty()
		_status_msg = InventoryModalView.t(self, &"HIDEOUT_STATUS_PUBLISH_QUEUED" if offline else &"HIDEOUT_ERR_PUBLISH_FAILED", {"error": "NETWORK"})
	if visible: refresh_view()

func _cancel_code_edit(refresh_now: bool) -> void:
	_editing_code = false
	if _code_input != null: _code_input.focus_mode = Control.FOCUS_NONE
	if refresh_now and visible:
		_status_msg = InventoryModalView.t(self, &"HOF_STATUS_LOADED", {"count": _entries.size(), "category": get_active_category()})
		refresh_view()

func _on_row_focused(idx: int) -> void:
	_selected_idx = clampi(idx, 0, maxi(0, _entries.size() - 1)); _ensure_registry()
	if _selected_idx < _entry_buttons.size(): HallOfFameModalView.link_action_left_to_entry(_ui, _entry_buttons[_selected_idx])
	HallOfFameModalView.sync_preview(self, _registry, _ui, _entries, _selected_idx, ROTATE_DIRS[_rotate_idx])

func _on_row_pressed(idx: int) -> void:
	_selected_idx = clampi(idx, 0, maxi(0, _entries.size() - 1)); visit_selected_entry()

func _wire_async_signals() -> void:
	if _async_wired: return
	var ac: Node = _al("AsyncClient")
	if ac == null: return
	_async_wired = true; ac.connect(&"leaderboard_received", _on_leaderboard_received); ac.connect(&"hideout_published", _on_hideout_published)


func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	_ui = HallOfFameModalView.build_ui(self, CATEGORIES, {
		"visit": visit_selected_entry, "enter_code": begin_share_code_edit,
		"submit_code": submit_share_code, "publish": trigger_publish_hideout,
		"gallery": trigger_open_gallery, "refresh": trigger_refresh, "close": close_modal,
	})
	_focus_guard = _ui["focus_guard"] as FocusGuard; _backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer; _code_input = _ui["code_input"] as LineEdit
	_action_buttons = _ui["action_buttons"] as Array[Button]


func _ensure_registry() -> void:
	if _registry == null: _registry = ResourceRegistry.new(); _registry.load_all()
func _al(node_name: String) -> Node: return get_node_or_null("/root/" + node_name) if is_inside_tree() else null
func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
