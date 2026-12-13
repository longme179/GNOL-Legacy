class_name InventoryModal
extends CanvasLayer
## InventoryModal — 100% keyboard-only inventory, Spatial-Verb compare & Resonance Rune sockets (P2-T2).

const GRID_COLS: int = 3
const MODAL_ID: StringName = &"inventory"
const RUNE_MODAL_ID: StringName = &"rune_picker"
const TABS: Array[StringName] = [&"ALL", &"weapon", &"offhand", &"cloak", &"trinket"]
const TAB_KEYS: Array[StringName] = [&"INV_TAB_ALL", &"INV_TAB_WEAPON", &"INV_TAB_OFFHAND", &"INV_TAB_CLOAK", &"INV_TAB_TRINKET"]
const FILTERS: Array[StringName] = [&"ALL", &"SOCKETABLE", &"RELIC_MYTHIC"]
const FILTER_KEYS: Array[StringName] = [&"INV_FILTER_ALL", &"INV_FILTER_SOCKETABLE", &"INV_FILTER_RELIC_MYTHIC"]

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _item_buttons: Array[Button] = []
var _empty_slot_btn: Button = null
var _compare_card: ItemCompareCard = null
var _rune_picker_panel: PanelContainer = null
var _rune_buttons: Array[Button] = []
var _visible_items: Array[ItemInstance] = []
var _active_tab_idx: int = 0
var _active_filter_idx: int = 0
var _selected_idx: int = 0
var _selected_rune_idx: int = 0
var _rune_picker_open: bool = false
var _available_runes: Array[StringName] = []
var _status_msg: String = ""
var _ui_built: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 25
	_ensure_ui()
	var bus: Node = _al("EventBus")
	if bus != null:
		bus.connect("inventory_changed", _on_inventory_changed)
	visible = false
	_backdrop.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_inventory", false):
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
		if gs == null or (not bool(gs.call("is_paused")) and gs.call("get_top_modal") in [MODAL_ID, RUNE_MODAL_ID]):
			_handle_escape_lifo()
			_mark_handled()
		return
	if _rune_picker_open:
		_handle_rune_picker_input(event)
		return
	if event.is_action_pressed(&"ui_tab_prev", false): cycle_tab(-1)
	elif event.is_action_pressed(&"ui_tab_next", false): cycle_tab(1)
	elif event.is_action_pressed(&"action_filter_inventory", false): cycle_filter()
	elif event.is_action_pressed(&"action_socket_rune", false): try_open_rune_picker()
	elif event.is_action_pressed(&"action_drop_item", false): drop_selected_item()
	elif event.is_action_pressed(&"action_confirm", false): equip_selected_item()
	else:
		var step: Vector2i = _read_step(event)
		if step == Vector2i.ZERO:
			return
		_move_grid_selection(step)
	_mark_handled()

func open_modal() -> void:
	_ensure_ui()
	var gs: Node = _al("GameState")
	if gs != null:
		gs.call("push_modal", MODAL_ID)
	visible = true
	_backdrop.visible = true
	_rune_picker_open = false
	_rune_picker_panel.visible = false
	_status_msg = InventoryModalView.t(self, &"INV_STATUS_READY")
	refresh_view()

func close_modal() -> void:
	_rune_picker_open = false
	if _rune_picker_panel != null:
		_rune_picker_panel.visible = false
	var gs: Node = _al("GameState")
	if gs != null:
		gs.call("pop_modal", RUNE_MODAL_ID)
		gs.call("pop_modal", MODAL_ID)
	visible = false
	if _backdrop != null:
		_backdrop.visible = false
	if _focus_guard != null:
		InventoryModalView.clear_focus_roots(_focus_guard, _rune_picker_panel, _panel_card)

func cycle_tab(delta: int) -> void:
	_active_tab_idx = posmod(_active_tab_idx + delta, TABS.size())
	_selected_idx = 0
	refresh_view()

func cycle_filter() -> void:
	_active_filter_idx = (_active_filter_idx + 1) % FILTERS.size()
	_selected_idx = 0
	_status_msg = InventoryModalView.t(self, &"INV_STATUS_FILTERED", {"filter": InventoryModalView.t(self, FILTER_KEYS[_active_filter_idx])})
	refresh_view()

func equip_selected_item() -> bool:
	var item: ItemInstance = get_selected_item()
	var gs: Node = _al("GameState")
	if item == null or gs == null or not bool(gs.call("equip_inventory_item", item.instance_id)):
		return false
	_status_msg = InventoryModalView.t(self, &"INV_STATUS_EQUIPPED", {"item": InventoryModalView.item_label(self, item)})
	refresh_view()
	return true

func drop_selected_item() -> bool:
	var item: ItemInstance = get_selected_item()
	var gs: Node = _al("GameState")
	if item == null or gs == null or not bool(gs.call("drop_inventory_item", item.instance_id)):
		return false
	_status_msg = InventoryModalView.t(self, &"INV_STATUS_DROPPED", {"item": InventoryModalView.item_label(self, item)})
	refresh_view()
	return true

func try_open_rune_picker() -> bool:
	var item: ItemInstance = get_selected_item()
	if item == null: return _set_status_err(&"RUNE_ERR_NO_ITEM")
	if item.tier < 3 or item.rune_socket_count <= 0: return _set_status_err(&"RUNE_ERR_TIER_TOO_LOW")
	if not item.can_socket_rune(): return _set_status_err(&"RUNE_ERR_SOCKETS_FULL")
	var gs: Node = _al("GameState")
	_available_runes = InventoryModalLogic.collect_available_runes(gs)
	if _available_runes.is_empty(): return _set_status_err(&"RUNE_ERR_NONE_AVAILABLE")
	_rune_picker_open = true
	_selected_rune_idx = 0
	if gs != null: gs.call("push_modal", RUNE_MODAL_ID)
	_rune_buttons = InventoryModalView.build_rune_buttons(self, _ui["rune_vbox"] as VBoxContainer, gs, _available_runes, _on_rune_btn_focused, _on_rune_btn_pressed)
	_rune_picker_panel.visible = true
	_focus_guard.set_active_focus_root(_rune_picker_panel, _rune_buttons[0])
	return true

func refresh_view() -> void:
	_ensure_ui()
	InventoryModalLogic.refresh_headers(self, _ui, _al("GameState"), TAB_KEYS, _active_tab_idx, FILTER_KEYS[_active_filter_idx], _status_msg)
	_visible_items = InventoryModalLogic.filter_items(_al("GameState"), TABS[_active_tab_idx], FILTERS[_active_filter_idx])
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _visible_items.size() - 1))
	_item_buttons = InventoryModalView.rebuild_item_grid(self, _ui["grid_container"] as GridContainer, _empty_slot_btn, _visible_items, GRID_COLS, _on_item_btn_focused, _on_item_btn_pressed)
	_restore_grid_focus()
	_refresh_compare()

func is_modal_open() -> bool: return visible
func is_rune_picker_open() -> bool: return _rune_picker_open
func get_active_tab() -> StringName: return TABS[_active_tab_idx]
func get_active_filter() -> StringName: return FILTERS[_active_filter_idx]
func get_status_text() -> String: return (_ui["lbl_status"] as Label).text if _ui.has("lbl_status") else _status_msg
func get_compare_card() -> ItemCompareCard: return _compare_card
func get_focus_guard() -> FocusGuard: return _focus_guard
func get_empty_slot_button() -> Button: return _empty_slot_btn
func get_selected_item() -> ItemInstance: return null if _visible_items.is_empty() else _visible_items[clampi(_selected_idx, 0, _visible_items.size() - 1)]
func get_visible_item_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for it: ItemInstance in _visible_items: ids.append(it.instance_id)
	return ids

func _set_status_err(key: StringName) -> bool:
	_status_msg = InventoryModalView.t(self, key)
	(_ui["lbl_status"] as Label).text = _status_msg
	return false

func _handle_escape_lifo() -> void:
	var gs: Node = _al("GameState")
	if _rune_picker_open or (gs != null and gs.call("get_top_modal") == RUNE_MODAL_ID): _close_rune_picker()
	else: close_modal()

func _close_rune_picker() -> void:
	_rune_picker_open = false
	_rune_picker_panel.visible = false
	var gs: Node = _al("GameState")
	if gs != null: gs.call("pop_modal", RUNE_MODAL_ID)
	_restore_grid_focus()

func _handle_rune_picker_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_confirm", false) or event.is_action_pressed(&"action_socket_rune", false):
		_confirm_selected_rune()
	else:
		var step: Vector2i = _read_step(event)
		if step.y == 0 or _rune_buttons.is_empty(): return
		_selected_rune_idx = posmod(_selected_rune_idx + step.y, _rune_buttons.size())
		_focus_guard.set_active_focus_root(_rune_picker_panel, _rune_buttons[_selected_rune_idx])
	_mark_handled()

func _confirm_selected_rune() -> void:
	var item: ItemInstance = get_selected_item()
	if item != null and not _available_runes.is_empty():
		var rid: StringName = _available_runes[clampi(_selected_rune_idx, 0, _available_runes.size() - 1)]
		var gs: Node = _al("GameState")
		if gs != null and bool(gs.call("socket_rune_on_item", item.instance_id, rid)):
			var r_def: Dictionary = InventoryState.get_rune_def(rid)
			_status_msg = InventoryModalView.t(self, &"INV_STATUS_SOCKETED", {"rune": InventoryModalView.t(self, r_def.get("name_key", rid) as StringName), "item": InventoryModalView.item_label(self, item)})
	_close_rune_picker()
	refresh_view()

func _move_grid_selection(step: Vector2i) -> void:
	if not _item_buttons.is_empty():
		_selected_idx = InventoryModalLogic.step_grid_index(_selected_idx, _item_buttons.size(), GRID_COLS, step)
		_refresh_compare()
	_restore_grid_focus()

func _restore_grid_focus() -> void:
	if not visible or _rune_picker_open: return
	_focus_guard.set_active_focus_root(_panel_card, _empty_slot_btn if _item_buttons.is_empty() else _item_buttons[clampi(_selected_idx, 0, _item_buttons.size() - 1)])

func _refresh_compare() -> void:
	var candidate: ItemInstance = get_selected_item()
	var gs: Node = _al("GameState")
	_compare_card.set_comparison(candidate, gs.call("get_equipped_item", candidate.equip_slot) as ItemInstance if candidate != null and gs != null else null)

func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	_ui = InventoryModalView.build_ui(self, TABS.size())
	_focus_guard = _ui["focus_guard"] as FocusGuard
	_backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer
	_empty_slot_btn = _ui["empty_btn"] as Button
	_compare_card = _ui["compare_card"] as ItemCompareCard
	_rune_picker_panel = _ui["rune_panel"] as PanelContainer

func _on_inventory_changed() -> void:
	if visible: refresh_view()
func _exit_tree() -> void:
	if _empty_slot_btn != null and is_instance_valid(_empty_slot_btn) and _empty_slot_btn.get_parent() == null:
		_empty_slot_btn.queue_free()
func _on_item_btn_focused(idx: int) -> void: _selected_idx = idx; _refresh_compare()
func _on_item_btn_pressed(idx: int) -> void: _selected_idx = idx; equip_selected_item()
func _on_rune_btn_focused(idx: int) -> void: _selected_rune_idx = idx
func _on_rune_btn_pressed(idx: int) -> void: _selected_rune_idx = idx; _confirm_selected_rune()
func _al(node_name: String) -> Node: return get_node_or_null("/root/" + node_name) if is_inside_tree() else null
func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
func _read_step(event: InputEvent) -> Vector2i:
	var im: Node = _al("InputManager")
	return im.call("get_cardinal_step_from_event", event) as Vector2i if im != null and im.has_method("get_cardinal_step_from_event") else Vector2i.ZERO
