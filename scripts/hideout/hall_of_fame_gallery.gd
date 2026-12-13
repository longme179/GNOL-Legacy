class_name HallOfFameGallery
extends Node3D
## HallOfFameGallery — 3D Guild Hall showcasing Top-3 PaperDollRig champion statues & Hideout Visit launch (P3-T6).

signal statues_updated(champions: Array[Dictionary])
signal statue_inspected(slot: int, entry: Dictionary)
signal visit_launched(share_code: String, entry: Dictionary)

const PLAYER_ACTOR_ID: StringName = &"player"
const PERSONAL_HIDEOUT_SCENE: String = "res://scenes/main/personal_hideout.tscn"
const GALLERY_SCENE: String = "res://scenes/main/hall_of_fame_gallery.tscn"
const HOP_DURATION: float = 0.09
const HOP_HEIGHT: float = 0.08

var launch_on_visit: bool = true

var _registry: ResourceRegistry = null
var _floor_root: Node3D = null
var _statues_root: Node3D = null
var _player_actor: Node3D = null
var _paper_doll_rig: PaperDollRig = null
var _pet_follower: PetFollower3D = null
var _camera_rig: Node3D = null
var _hud_overlay: CanvasLayer = null
var _hall_modal: HallOfFameModal = null
var _banner_layer: CanvasLayer = null
var _lbl_banner_slots: Label = null
var _inspect_panel: PanelContainer = null
var _lbl_inspect_body: Label = null
var _plinths: Array[Dictionary] = []
var _inspected_slot: int = 0
var _move_tween: Tween = null


func _ready() -> void:
	HideoutPropBuilder.prepare_hideout_entry(self)
	_registry = ResourceRegistry.new(); _registry.load_all()
	_bind_nodes(); _build_banner_ui()
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null:
		gs.set("player_cell", HallOfFameStatueBuilder.SPAWN_CELL)
		gs.set("player_facing", GridCoords.DIR_NORTH)
	if _player_actor != null:
		_player_actor.position = GridCoords.cell_to_world(HallOfFameStatueBuilder.SPAWN_CELL, 0.0)
	if _paper_doll_rig != null and gs != null:
		TransmogProfile.apply_to_rig(_paper_doll_rig, gs, _registry, _pet_follower)
		_paper_doll_rig.apply_facing(GridCoords.DIR_NORTH)
	HallOfFameStatueBuilder.build_guild_floor(_floor_root)
	_plinths = HallOfFameStatueBuilder.build_statue_plinths(_statues_root)
	BiomeLightingDirector.ensure_dust_motes(self, Vector3(6.0, 1.4, 6.0))
	BiomeLightingDirector.apply_preset(self, &"guild_library")
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null:
		bus.emit_signal(&"game_mode_changed", 0)
		bus.connect(&"actor_moved", _on_actor_moved)
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	if ac != null and not str(ac.get("base_url")).strip_edges().is_empty():
		ac.connect(&"leaderboard_received", _on_leaderboard_received)
		apply_leaderboard_entries([], true)
		ac.call("fetch_leaderboard", "DAILY_SEED", "", 10)
	else:
		apply_leaderboard_entries([], true)
	if _camera_rig != null: _camera_rig.call("snap_to_target")
	if _hud_overlay != null: _hud_overlay.call("refresh_all")


func _input(event: InputEvent) -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and (bool(gs.call("is_paused")) or bool(gs.call("has_open_modals"))):
		return
	if _inspected_slot > 0 and event.is_action_pressed(&"action_pause", false):
		dismiss_inspection(); _mark_handled()


func _unhandled_input(event: InputEvent) -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or bool(gs.call("is_paused")) or bool(gs.call("has_open_modals")): return
	if event.is_action_pressed(&"action_hall_of_fame", false) and _hall_modal != null:
		_hall_modal.open_modal(); _mark_handled(); return
	if event.is_action_pressed(&"action_commend_hideout", false) and _hall_modal != null:
		_hall_modal.open_modal(); _hall_modal.begin_share_code_edit(); _mark_handled(); return
	if event.is_action_pressed(&"action_runesmith", false) or event.is_action_pressed(&"action_stow_furniture", false):
		return_to_personal_hideout(); _mark_handled(); return
	var digit: int = _read_plinth_digit(event)
	if digit > 0:
		inspect_slot(digit); _mark_handled(); return
	if event.is_action_pressed(&"action_confirm", false):
		if _inspected_slot > 0: visit_inspected_statue(); _mark_handled(); return
		if not inspect_adjacent_statue().is_empty(): _mark_handled(); return
		if (gs.get("player_cell") as Vector2i) == HallOfFameStatueBuilder.RETURN_PORTAL_CELL:
			return_to_personal_hideout(); _mark_handled(); return
	var im: Node = HideoutPropBuilder.al(self, "InputManager")
	var step: Vector2i = im.call("get_cardinal_step_from_event", event) as Vector2i if im != null else Vector2i.ZERO
	if step == Vector2i.ZERO: return
	dismiss_inspection(); _mark_handled()
	var target: Vector2i = GridCoords.step_in_direction(gs.get("player_cell") as Vector2i, step, 1)
	var tm: Node = HideoutPropBuilder.al(self, "TurnManager")
	if is_cell_walkable(target) and tm != null:
		tm.call("commit_player_turn", &"move", {"actor_id": PLAYER_ACTOR_ID, "to_cell": target, "facing": step})
		if target == HallOfFameStatueBuilder.RETURN_PORTAL_CELL: return_to_personal_hideout()
	elif _paper_doll_rig != null:
		_paper_doll_rig.apply_facing(step)


func apply_leaderboard_entries(entries: Array, use_offline_fallback: bool = false, category: String = "DAILY_SEED") -> Array[Dictionary]:
	var champions: Array[Dictionary] = HallOfFameStatueBuilder.apply_entries_to_plinths(_plinths, entries, _registry, use_offline_fallback, category)
	_refresh_banner_slots()
	statues_updated.emit(champions)
	return champions


func is_cell_walkable(cell: Vector2i) -> bool:
	if not GridCoords.is_within_bounds(cell, HallOfFameStatueBuilder.GRID_SIZE): return false
	for p: Dictionary in _plinths:
		if (p["cell"] as Vector2i) == cell: return false
	return true


func inspect_slot(slot: int) -> Dictionary:
	if slot < 1 or slot > _plinths.size(): return {}
	var p: Dictionary = _plinths[slot - 1]
	var entry: Dictionary = p.get("entry", {}) as Dictionary
	_inspected_slot = slot
	var text: String = HallOfFameStatueBuilder.format_statue_inspection(self, entry, slot)
	if _lbl_inspect_body != null and _inspect_panel != null:
		_lbl_inspect_body.text = text; _inspect_panel.visible = true
	statue_inspected.emit(slot, entry.duplicate(true))
	return entry.duplicate(true)


func inspect_adjacent_statue() -> Dictionary:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null: return {}
	var pcell: Vector2i = gs.get("player_cell") as Vector2i
	var facing: Vector2i = gs.get("player_facing") as Vector2i
	var candidates: Array[Vector2i] = [pcell + facing]
	for d: Vector2i in GridCoords.CARDINAL_DIRS:
		if not candidates.has(pcell + d): candidates.append(pcell + d)
	for c: Vector2i in candidates:
		for p: Dictionary in _plinths:
			if (p["cell"] as Vector2i) == c:
				return inspect_slot(int(p["slot"]))
	return {}


func dismiss_inspection() -> void:
	_inspected_slot = 0
	if _inspect_panel != null: _inspect_panel.visible = false


func visit_inspected_statue() -> bool:
	if _inspected_slot < 1 or _inspected_slot > _plinths.size(): return false
	var entry: Dictionary = _plinths[_inspected_slot - 1].get("entry", {}) as Dictionary
	if entry.is_empty(): return false
	var raw_sc: Variant = entry.get("share_code", null)
	var sc: String = str(raw_sc).strip_edges() if raw_sc is String else ""
	if sc.is_empty():
		var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
		if ac != null and not str(ac.get("base_url")).strip_edges().is_empty():
			if _lbl_inspect_body != null: _lbl_inspect_body.text = HideoutPropBuilder.t(self, &"VISIT_ERR_NO_PUBLISHED_HIDEOUT")
			return false
		sc = AsyncVisitorController.SAMPLE_SHARE_CODE
	dismiss_inspection()
	visit_launched.emit(sc, entry.duplicate(true))
	if launch_on_visit: AsyncVisitorController.queue_visit_and_enter(self, sc, {}, GALLERY_SCENE)
	return true


func return_to_personal_hideout() -> void:
	if launch_on_visit and is_inside_tree() and get_tree() != null:
		get_tree().call_deferred("change_scene_to_file", PERSONAL_HIDEOUT_SCENE)


func get_plinths() -> Array[Dictionary]: return _plinths
func get_inspected_slot() -> int: return _inspected_slot
func get_inspection_text() -> String: return _lbl_inspect_body.text if (_inspect_panel != null and _inspect_panel.visible) else ""
func is_inspecting() -> bool: return _inspected_slot > 0


func _on_leaderboard_received(category: String, entries: Array) -> void:
	if category == "DAILY_SEED":
		apply_leaderboard_entries(entries, false, category)


func _on_actor_moved(actor_id: StringName, _from: Vector2i, to_cell: Vector2i, _facing: Vector2i) -> void:
	if actor_id != PLAYER_ACTOR_ID or _player_actor == null: return
	var dest: Vector3 = GridCoords.cell_to_world(to_cell, 0.0)
	if not is_inside_tree() or DisplayServer.get_name() == "headless": _player_actor.position = dest; return
	if _move_tween != null and _move_tween.is_running(): _move_tween.kill()
	var mid: Vector3 = (_player_actor.position + dest) * 0.5 + Vector3(0.0, HOP_HEIGHT, 0.0)
	_move_tween = create_tween()
	_move_tween.tween_property(_player_actor, "position", mid, HOP_DURATION * 0.5)
	_move_tween.tween_property(_player_actor, "position", dest, HOP_DURATION * 0.5)


func _bind_nodes() -> void:
	_floor_root = get_node_or_null("FloorRoot") as Node3D
	_statues_root = get_node_or_null("StatuesRoot") as Node3D
	_player_actor = get_node_or_null("PlayerActor") as Node3D
	_paper_doll_rig = get_node_or_null("PlayerActor/PaperDollRig") as PaperDollRig
	_pet_follower = get_node_or_null("PlayerActor/PetFollower3D") as PetFollower3D
	_camera_rig = get_node_or_null("HD2DCameraRig") as Node3D
	_hud_overlay = get_node_or_null("HUDOverlay") as CanvasLayer
	_hall_modal = get_node_or_null("HallOfFameModal") as HallOfFameModal


func _build_banner_ui() -> void:
	_banner_layer = CanvasLayer.new(); _banner_layer.name = "GuildGalleryBanner"; _banner_layer.layer = 18; add_child(_banner_layer)
	var root_ctrl: Control = Control.new(); root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE; _banner_layer.add_child(root_ctrl)
	var top_p: PanelContainer = PanelContainer.new(); top_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_p.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.08, 0.08, 0.14, 0.88), Color(0.90, 0.75, 0.42, 0.85), 2, 10.0))
	root_ctrl.add_child(top_p); top_p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_p.grow_horizontal = Control.GROW_DIRECTION_BOTH; top_p.position += Vector2(0.0, 12.0)
	var tv: VBoxContainer = VBoxContainer.new(); tv.mouse_filter = Control.MOUSE_FILTER_IGNORE; tv.add_theme_constant_override("separation", 3); top_p.add_child(tv)
	InventoryModalView.make_label(tv, 16, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER).text = HideoutPropBuilder.t(self, &"HALL_GALLERY_TITLE")
	_lbl_banner_slots = InventoryModalView.make_label(tv, 12, Color(0.84, 0.92, 0.96), HORIZONTAL_ALIGNMENT_CENTER)
	InventoryModalView.make_label(tv, 11, Color(0.76, 0.80, 0.88), HORIZONTAL_ALIGNMENT_CENTER).text = HideoutPropBuilder.t(self, &"HALL_GALLERY_HINT")
	_inspect_panel = PanelContainer.new(); _inspect_panel.visible = false; _inspect_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_panel.add_theme_stylebox_override("panel", InventoryModalView.make_panel_style(Color(0.09, 0.09, 0.15, 0.95), Color(0.45, 0.88, 0.82, 0.92), 2, 14.0))
	root_ctrl.add_child(_inspect_panel); _inspect_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_inspect_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; _inspect_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_inspect_panel.position += Vector2(0.0, -80.0)
	_lbl_inspect_body = InventoryModalView.make_label(_inspect_panel, 13, Color(0.96, 0.95, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
	_refresh_banner_slots()


func _refresh_banner_slots() -> void:
	if _lbl_banner_slots == null: return
	var parts: PackedStringArray = PackedStringArray()
	for p: Dictionary in _plinths:
		var slot: int = int(p["slot"]); var entry: Dictionary = p.get("entry", {}) as Dictionary
		parts.append(HideoutPropBuilder.t(self, &"HALL_STATUE_PLINTH_LABEL", {"slot": slot, "name": "---" if entry.is_empty() else str(entry.get("display_name", "Archivist"))}))
	_lbl_banner_slots.text = HideoutPropBuilder.t(self, &"HALL_GALLERY_BANNER_ROW", {"slots": "  |  ".join(parts)})


func _read_plinth_digit(event: InputEvent) -> int:
	if not (event is InputEventKey): return 0
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo: return 0
	var kc: int = int(ek.keycode)
	return (kc - KEY_1 + 1) if (kc >= KEY_1 and kc <= KEY_3) else 0


func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null: get_viewport().set_input_as_handled()
