class_name PrestigeSelectorModal
extends CanvasLayer
## PrestigeSelectorModal — 100% keyboard-only Archive Resonance Heat 0..10 selector modal (P4-T4).

signal heat_applied(heat_level: int)

const MODAL_ID: StringName = &"prestige_selector"
const MODE_HIDEOUT_BUILD: int = 2

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _row_buttons: Array[Button] = []
var _selected_heat: int = 0
var _status_msg: String = ""
var _ui_built: bool = false
var _registry: ResourceRegistry = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 27
	_ensure_ui()
	visible = false
	_backdrop.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_prestige", false):
		var gs: Node = _al("GameState")
		if gs != null and (bool(gs.call("is_paused")) or int(gs.get("current_mode")) == MODE_HIDEOUT_BUILD):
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
	if event.is_action_pressed(&"action_catalog_prev", false):
		step_selection(-1)
		_mark_handled()
		return
	if event.is_action_pressed(&"action_catalog_next", false):
		step_selection(1)
		_mark_handled()
		return
	if event.is_action_pressed(&"action_confirm", false):
		confirm_selection()
		_mark_handled()
		return
	var dy: int = _read_vertical_step(event)
	if dy != 0:
		step_selection(dy)
		_mark_handled()


func open_modal() -> void:
	_ensure_ui()
	_ensure_registry()
	var gs: Node = _al("GameState")
	if gs != null:
		ResonancePrestigeModifier.ensure_in_meta(gs.get("meta_progression") as Dictionary)
		gs.call("push_modal", MODAL_ID)
	_selected_heat = ResonancePrestigeModifier.get_active_heat(gs)
	_status_msg = InventoryModalView.t(self, &"PRESTIGE_STATUS_READY")
	visible = true
	_backdrop.visible = true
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


func select_heat(heat: int) -> void:
	_ensure_ui()
	_ensure_registry()
	_selected_heat = clampi(heat, ResonancePrestigeModifier.MIN_HEAT, ResonancePrestigeModifier.MAX_HEAT)
	PrestigeSelectorModalView.refresh_detail(self, _ui, _registry, _selected_heat)
	_restore_focus()


func step_selection(delta: int) -> void:
	var count: int = _row_buttons.size()
	if count <= 0:
		return
	select_heat(posmod(_selected_heat + delta, count))


func confirm_selection() -> bool:
	_ensure_ui()
	_ensure_registry()
	var gs: Node = _al("GameState")
	var sm: Node = _al("SaveManager")
	var bus: Node = _al("EventBus")
	var max_unlocked: int = ResonancePrestigeModifier.get_highest_unlocked_heat(gs)
	if _selected_heat > max_unlocked:
		_status_msg = InventoryModalView.t(self, &"PRESTIGE_STATUS_LOCKED", {
			"heat": _selected_heat,
			"req": maxi(1, _selected_heat - 1),
		})
		PrestigeSelectorModalView.refresh_labels(self, _ui, gs, _registry, _selected_heat, _status_msg)
		_restore_focus()
		return false
	var applied: int = ResonancePrestigeModifier.set_active_heat(gs, _selected_heat, sm, bus, _registry)
	_selected_heat = applied
	_status_msg = InventoryModalView.t(self, &"PRESTIGE_STATUS_APPLIED", {"heat": applied})
	PrestigeSelectorModalView.refresh_labels(self, _ui, gs, _registry, _selected_heat, _status_msg)
	_restore_focus()
	heat_applied.emit(applied)
	return true


func refresh_view() -> void:
	_ensure_ui()
	_ensure_registry()
	PrestigeSelectorModalView.refresh_labels(self, _ui, _al("GameState"), _registry, _selected_heat, _status_msg)
	_restore_focus()


func is_modal_open() -> bool:
	return visible


func get_selected_heat() -> int:
	return _selected_heat


func get_active_heat() -> int:
	return ResonancePrestigeModifier.get_active_heat(_al("GameState"))


func get_focus_guard() -> FocusGuard:
	_ensure_ui()
	return _focus_guard


func get_row_buttons() -> Array[Button]:
	_ensure_ui()
	return _row_buttons


func get_status_text() -> String:
	_ensure_ui()
	return (_ui["lbl_status"] as Label).text if _ui.has("lbl_status") else _status_msg


func _restore_focus() -> void:
	if not visible or _row_buttons.is_empty():
		return
	var target: Button = _row_buttons[clampi(_selected_heat, 0, _row_buttons.size() - 1)]
	_focus_guard.set_active_focus_root(_panel_card, target)


func _on_row_focused(heat: int) -> void:
	_selected_heat = clampi(heat, ResonancePrestigeModifier.MIN_HEAT, ResonancePrestigeModifier.MAX_HEAT)
	_ensure_registry()
	PrestigeSelectorModalView.refresh_detail(self, _ui, _registry, _selected_heat)


func _on_row_pressed(heat: int) -> void:
	_selected_heat = clampi(heat, ResonancePrestigeModifier.MIN_HEAT, ResonancePrestigeModifier.MAX_HEAT)
	confirm_selection()


func _read_vertical_step(event: InputEvent) -> int:
	var im: Node = _al("InputManager")
	if im != null and im.has_method("get_cardinal_step_from_event"):
		var step: Vector2i = im.call("get_cardinal_step_from_event", event) as Vector2i
		if step.y != 0:
			return step.y
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_UP or kev.keycode == KEY_W or kev.keycode == KEY_K:
				return -1
			if kev.keycode == KEY_DOWN or kev.keycode == KEY_S or kev.keycode == KEY_J:
				return 1
	return 0


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	_ui = PrestigeSelectorModalView.build_ui(self, _on_row_focused, _on_row_pressed)
	_focus_guard = _ui["focus_guard"] as FocusGuard
	_backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer
	_row_buttons = _ui["row_buttons"] as Array[Button]


func _ensure_registry() -> void:
	if _registry == null:
		_registry = ResourceRegistry.new()
		_registry.load_all()


func _al(node_name: String) -> Node:
	return get_node_or_null("/root/" + node_name) if is_inside_tree() else null


func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null:
		get_viewport().set_input_as_handled()
