class_name WardrobeModal
extends CanvasLayer
## WardrobeModal — 100% keyboard-only 9-slot Paper-Doll Wardrobe, 5 Presets & 4-Finish Dye Studio (P3-T2).

const MODAL_ID: StringName = &"wardrobe"
const TABS: Array[StringName] = [
	&"body", &"hair", &"hat", &"armor", &"cloak_wings", &"weapon", &"aura_vfx", &"pet", &"title_frame", &"dye_studio"
]
const FINISH_FILTERS: Array[StringName] = [&"all", &"matte", &"metallic", &"glow", &"celestial"]
const ROTATE_DIRS: Array[Vector2i] = [GridCoords.DIR_SOUTH, GridCoords.DIR_WEST, GridCoords.DIR_NORTH, GridCoords.DIR_EAST]

var _ui: Dictionary = {}
var _focus_guard: FocusGuard = null
var _backdrop: ColorRect = null
var _panel_card: PanelContainer = null
var _empty_btn: Button = null
var _preview_rig: PaperDollRig = null
var _title_badge: TitleFrameBadge = null
var _entry_buttons: Array[Button] = []
var _entries: Array[Dictionary] = []
var _active_tab_idx: int = 0
var _finish_idx: int = 0
var _dye_target_idx: int = 0
var _rotate_idx: int = 0
var _selected_idx: int = 0
var _status_msg: String = ""
var _ui_built: bool = false
var _registry: ResourceRegistry = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 26
	_ensure_ui()
	visible = false
	_backdrop.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"action_wardrobe", false):
		var gs: Node = _al("GameState")
		if gs != null and bool(gs.call("is_paused")): return
		if visible: close_modal(); _mark_handled()
		elif gs == null or not bool(gs.call("has_open_modals")): open_modal(); _mark_handled()
		return
	if not visible: return
	if event.is_action_pressed(&"action_pause", false):
		var gs: Node = _al("GameState")
		if gs == null or (not bool(gs.call("is_paused")) and gs.call("get_top_modal") == MODAL_ID):
			close_modal(); _mark_handled()
		return
	var preset_num: int = _read_preset_digit(event)
	if preset_num >= 0: select_preset(preset_num); _mark_handled(); return
	if event.is_action_pressed(&"ui_tab_prev", false): cycle_tab(-1)
	elif event.is_action_pressed(&"ui_tab_next", false): cycle_tab(1)
	elif event.is_action_pressed(&"action_filter_inventory", false): cycle_finish_filter()
	elif event.is_action_pressed(&"action_socket_rune", false): rotate_preview()
	elif event.is_action_pressed(&"action_drop_item", false): clear_current_selection()
	elif event.is_action_pressed(&"action_confirm", false): confirm_selection()
	else:
		var step: Vector2i = _read_browse_step(event)
		if step.y != 0: _move_selection(step.y)
		elif step.x != 0 and get_active_tab() == &"dye_studio": cycle_dye_target(step.x)
		else: return
	_mark_handled()

func open_modal() -> void:
	_ensure_ui(); _ensure_registry()
	var gs: Node = _al("GameState")
	if gs != null:
		TransmogProfile.ensure_in_meta(gs.get("meta_progression") as Dictionary)
		gs.call("push_modal", MODAL_ID)
	visible = true; _backdrop.visible = true; _selected_idx = 0
	_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_READY")
	refresh_view()

func close_modal() -> void:
	var gs: Node = _al("GameState")
	if gs != null: gs.call("pop_modal", MODAL_ID)
	visible = false
	if _backdrop != null: _backdrop.visible = false
	if _focus_guard != null and _panel_card != null: _focus_guard.clear_active_focus_root(_panel_card)

func select_preset(idx: int) -> Dictionary:
	var gs: Node = _al("GameState"); _ensure_registry()
	var showcase: Dictionary = TransmogProfile.set_active_preset(gs, idx, _registry)
	_persist_meta()
	_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_PRESET", {"preset": clampi(idx, 0, 4) + 1})
	_selected_idx = 0; refresh_view()
	return showcase

func cycle_tab(delta: int) -> void:
	_active_tab_idx = posmod(_active_tab_idx + delta, TABS.size())
	_selected_idx = 0; refresh_view()

func cycle_finish_filter() -> void:
	if get_active_tab() != &"dye_studio": _active_tab_idx = TABS.size() - 1
	_finish_idx = (_finish_idx + 1) % FINISH_FILTERS.size()
	_selected_idx = 0; refresh_view()

func cycle_dye_target(delta: int) -> void:
	_dye_target_idx = posmod(_dye_target_idx + delta, 1 + TransmogProfile.DYEABLE_SLOTS.size())
	refresh_view()

func rotate_preview() -> Vector2i:
	_rotate_idx = (_rotate_idx + 1) % ROTATE_DIRS.size()
	var dir: Vector2i = ROTATE_DIRS[_rotate_idx]
	if _preview_rig != null: _preview_rig.apply_facing(dir)
	if _ui.has("lbl_facing"):
		(_ui["lbl_facing"] as Label).text = InventoryModalView.t(self, &"WARDROBE_PREVIEW_FACING", {"dir": GridCoords.facing_to_label(dir)})
	return dir

func confirm_selection() -> bool:
	if _entries.is_empty(): return false
	_ensure_registry()
	var gs: Node = _al("GameState")
	var rec: Dictionary = _entries[clampi(_selected_idx, 0, _entries.size() - 1)]
	if not bool(rec.get("_unlocked", false)):
		_status_msg = InventoryModalView.t(self, &"WARDROBE_ERR_LOCKED", {"source": str(rec.get("unlock_source", "MASTERY"))})
		(_ui["lbl_status"] as Label).text = _status_msg; return false
	var rid: String = str(rec.get("id", ""))
	if get_active_tab() == &"dye_studio":
		var dname: String = InventoryModalView.t(self, StringName(str(rec.get("name_key", rid))))
		if _dye_target_idx == 0:
			TransmogProfile.set_global_dye(gs, rid, _registry, true)
			_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_DYE_GLOBAL", {"dye": dname})
		else:
			var dslot: StringName = TransmogProfile.DYEABLE_SLOTS[_dye_target_idx - 1]
			TransmogProfile.set_slot_dye(gs, dslot, rid, _registry)
			_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_DYE_SLOT", {"dye": dname, "slot": InventoryModalView.t(self, WardrobeModalView.SLOT_LABEL_KEYS[dslot] as StringName)})
	else:
		var slot: StringName = get_active_tab()
		TransmogProfile.set_slot_cosmetic(gs, slot, rid, _registry)
		var cname: String = InventoryModalView.t(self, StringName(str(rec.get("name_key", rid))))
		_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_EQUIPPED", {"name": cname, "slot": InventoryModalView.t(self, WardrobeModalView.SLOT_LABEL_KEYS[slot] as StringName)})
	_persist_meta(); refresh_view(); return true

func clear_current_selection() -> bool:
	var gs: Node = _al("GameState"); _ensure_registry()
	if get_active_tab() == &"dye_studio":
		if _dye_target_idx <= 0: return false
		var dslot: StringName = TransmogProfile.DYEABLE_SLOTS[_dye_target_idx - 1]
		if not TransmogProfile.clear_slot_dye(gs, dslot, _registry): return false
		_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_DYE_SLOT_CLEARED", {"slot": InventoryModalView.t(self, WardrobeModalView.SLOT_LABEL_KEYS[dslot] as StringName)})
	else:
		var slot: StringName = get_active_tab()
		if slot == &"body": return false
		TransmogProfile.set_slot_cosmetic(gs, slot, "", _registry)
		_status_msg = InventoryModalView.t(self, &"WARDROBE_STATUS_CLEARED", {"slot": InventoryModalView.t(self, WardrobeModalView.SLOT_LABEL_KEYS[slot] as StringName)})
	_persist_meta(); refresh_view(); return true

func refresh_view() -> void:
	_ensure_ui(); _ensure_registry()
	var gs: Node = _al("GameState")
	var preset: Dictionary = TransmogProfile.get_preset(gs)
	var gdye: String = str(preset.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID))
	var pal_def: Dictionary = _registry.get_dye_palette(gdye)
	(_ui["lbl_title"] as Label).text = InventoryModalView.t(self, &"WARDROBE_TITLE")
	(_ui["lbl_hints"] as Label).text = InventoryModalView.t(self, &"WARDROBE_CONTROLS_HINT")
	(_ui["lbl_preset"] as Label).text = InventoryModalView.t(self, &"WARDROBE_PRESET_BAR", {
		"active": TransmogProfile.get_active_preset_index(gs) + 1,
		"dye": InventoryModalView.t(self, StringName(str(pal_def.get("name_key", gdye)))),
		"overrides": (preset.get("slot_dyes", {}) as Dictionary).size(),
	})
	var tab_lbls: Array = _ui["tab_labels"] as Array
	for i: int in range(tab_lbls.size()):
		var lbl: Label = tab_lbls[i] as Label
		var txt: String = InventoryModalView.t(self, WardrobeModalView.SLOT_LABEL_KEYS[TABS[i]] as StringName)
		lbl.text = "[%s]" % txt if i == _active_tab_idx else txt
		InventoryModalView.style_tab_label(lbl, i == _active_tab_idx)
	(_ui["lbl_filter"] as Label).text = WardrobeModalView.format_filter_line(self, get_active_tab(), get_active_finish_filter(), get_dye_target_slot())
	var built: Dictionary = WardrobeModalView.build_entries(self, gs, _registry, get_active_tab(), get_active_finish_filter(), get_dye_target_slot(), preset)
	_entries = built["entries"] as Array[Dictionary]
	_selected_idx = clampi(_selected_idx, 0, maxi(0, _entries.size() - 1))
	_entry_buttons = WardrobeModalView.rebuild_list(self, _ui["list_vbox"] as VBoxContainer, _empty_btn, built["rows"] as Array[String], _on_entry_focused, _on_entry_pressed)
	(_ui["lbl_status"] as Label).text = _status_msg
	_restore_focus(); _refresh_detail_and_preview()

func is_modal_open() -> bool: return visible
func get_active_preset_index() -> int: return TransmogProfile.get_active_preset_index(_al("GameState"))
func get_active_tab() -> StringName: return TABS[_active_tab_idx]
func get_active_finish_filter() -> StringName: return FINISH_FILTERS[_finish_idx]
func get_dye_target_slot() -> StringName: return &"FULL_BODY" if _dye_target_idx == 0 else TransmogProfile.DYEABLE_SLOTS[_dye_target_idx - 1]
func get_preview_facing() -> Vector2i: return ROTATE_DIRS[_rotate_idx]
func get_preview_rig() -> PaperDollRig: return _preview_rig
func get_title_badge() -> TitleFrameBadge: return _title_badge
func get_focus_guard() -> FocusGuard: return _focus_guard
func get_status_text() -> String: return (_ui["lbl_status"] as Label).text if _ui.has("lbl_status") else _status_msg
func get_selected_entry_id() -> String: return "" if _entries.is_empty() else str(_entries[clampi(_selected_idx, 0, _entries.size() - 1)].get("id", ""))
func get_visible_entry_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in _entries: out.append(str(e.get("id", "")))
	return out

func _refresh_detail_and_preview() -> void:
	WardrobeModalView.sync_preview(self, _al("GameState"), _registry, _ui, get_active_tab(), get_dye_target_slot(), _entries, _selected_idx, ROTATE_DIRS[_rotate_idx])

func _move_selection(dy: int) -> void:
	if _entry_buttons.is_empty(): _restore_focus(); return
	_selected_idx = posmod(_selected_idx + dy, _entry_buttons.size())
	_restore_focus(); _refresh_detail_and_preview()

func _restore_focus() -> void:
	if not visible: return
	_focus_guard.set_active_focus_root(_panel_card, _empty_btn if _entry_buttons.is_empty() else _entry_buttons[clampi(_selected_idx, 0, _entry_buttons.size() - 1)])

func _read_preset_digit(event: InputEvent) -> int:
	if not (event is InputEventKey): return -1
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo: return -1
	for i: int in range(5):
		if kev.keycode == KEY_1 + i or kev.keycode == KEY_KP_1 + i: return i
	return -1

func _read_browse_step(event: InputEvent) -> Vector2i:
	var im: Node = _al("InputManager")
	var step: Vector2i = im.call("get_cardinal_step_from_event", event) as Vector2i if im != null and im.has_method("get_cardinal_step_from_event") else Vector2i.ZERO
	if step != Vector2i.ZERO: return step
	if event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_J: return Vector2i(0, 1)
		if kc == KEY_K: return Vector2i(0, -1)
	return Vector2i.ZERO

func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	_ui = WardrobeModalView.build_ui(self, TABS.size())
	_focus_guard = _ui["focus_guard"] as FocusGuard; _backdrop = _ui["backdrop"] as ColorRect
	_panel_card = _ui["panel_card"] as PanelContainer; _empty_btn = _ui["empty_btn"] as Button
	_preview_rig = _ui["preview_rig"] as PaperDollRig; _title_badge = _ui["title_badge"] as TitleFrameBadge

func _ensure_registry() -> void:
	if _registry == null: _registry = ResourceRegistry.new(); _registry.load_all()
func _persist_meta() -> void:
	var sm: Node = _al("SaveManager")
	if sm != null and sm.has_method("save_meta_progression"): sm.call("save_meta_progression")
func _exit_tree() -> void:
	if _empty_btn != null and is_instance_valid(_empty_btn) and _empty_btn.get_parent() == null: _empty_btn.queue_free()
func _on_entry_focused(idx: int) -> void: _selected_idx = idx; _refresh_detail_and_preview()
func _on_entry_pressed(idx: int) -> void: _selected_idx = idx; confirm_selection()
func _al(node_name: String) -> Node: return get_node_or_null("/root/" + node_name) if is_inside_tree() else null
func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
