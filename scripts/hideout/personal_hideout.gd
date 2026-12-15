class_name PersonalHideout
extends Node3D
## PersonalHideout — 12x12..24x24 Cozy Fantasy Personal Corner Hideout & HIDEOUT_BUILD scene controller (P3-T3).

const MODE_EXPLORATION: int = 0
const MODE_HIDEOUT_BUILD: int = 2
const PLAYER_ACTOR_ID: StringName = &"player"
const HOP_DURATION: float = 0.09
const HOP_HEIGHT: float = 0.08
const BUMP_DISTANCE: float = 0.14

var grid_manager: HideoutGridManager = null
var spawned_lights: Array[OmniLight3D] = []

var _registry: ResourceRegistry = null
var _floor_root: Node3D = null
var _props_root: Node3D = null
var _player_actor: Node3D = null
var _paper_doll_rig: PaperDollRig = null
var _pet_follower: PetFollower3D = null
var _build_cursor: HideoutBuildCursor = null
var _camera_rig: Node3D = null
var _hud_overlay: CanvasLayer = null
var _catalog_bar: HideoutCatalogBar = null
var _hall_modal: HallOfFameModal = null
var _visit_hud: HideoutVisitHud = null
var _visitor_ctrl: AsyncVisitorController = null
var _move_tween: Tween = null
var _bestiary_modal: BestiaryModal = null
var _hub_bar: CanvasLayer = null
var _living_hub: HideoutLivingGuildHub = null

func _ready() -> void:
	_registry = ResourceRegistry.new(); _registry.load_all()
	grid_manager = HideoutGridManager.new(_registry)
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	grid_manager.load_hideout(meta)
	_bind_nodes(); HideoutPropBuilder.prepare_hideout_entry(self)
	if _visitor_ctrl != null: _visitor_ctrl.setup(self, grid_manager, _registry, _visit_hud)
	var pcell: Vector2i = gs.get("player_cell") as Vector2i if gs != null else Vector2i(5, 5)
	if not grid_manager.is_cell_walkable(pcell):
		pcell = grid_manager.get_spawn_cell()
		if gs != null: gs.set("player_cell", pcell)
	if _player_actor != null: _player_actor.position = GridCoords.cell_to_world(pcell, 0.0)
	if _paper_doll_rig != null and gs != null: TransmogProfile.apply_to_rig(_paper_doll_rig, gs, _registry, _pet_follower)
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null: bus.emit_signal(&"game_mode_changed", MODE_EXPLORATION); bus.connect(&"actor_moved", _on_actor_moved)
	HideoutPropBuilder.build_floor_and_walls(_floor_root, grid_manager); _rebuild_props()
	apply_lighting_preset(&"dusk")
	if _build_cursor != null:
		_build_cursor.setup(grid_manager); _build_cursor.layout_changed.connect(_on_layout_changed)
		_build_cursor.cursor_updated.connect(_on_cursor_updated); _build_cursor.build_exit_requested.connect(exit_build_mode)
	if _visitor_ctrl != null: _visitor_ctrl.try_boot_pending_visit()
	if _camera_rig != null: _camera_rig.call("snap_to_target")
	if _hud_overlay != null: _hud_overlay.call("refresh_all")
	_setup_v2_hub_systems()
	_living_hub = HideoutLivingGuildHub.new(); _living_hub.name = "HideoutLivingGuildHub"; add_child(_living_hub); _living_hub.setup(self, _props_root)

func _input(event: InputEvent) -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and (bool(gs.call("is_paused")) or bool(gs.call("has_open_modals"))):
		return
	if _visit_hud != null and _visit_hud.is_picker_open():
		return
	if is_inspecting() and (event.is_action_pressed(&"action_confirm", false) or event.is_action_pressed(&"action_pause", false)):
		dismiss_inspection(); get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or bool(gs.call("is_paused")) or bool(gs.call("has_open_modals")) or int(gs.get("current_mode")) == MODE_HIDEOUT_BUILD: return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and not is_visiting():
		var kc: int = (event as InputEventKey).keycode
		if _living_hub != null and _living_hub.handle_shortcut(event, self):
			get_viewport().set_input_as_handled(); return
		if kc == KEY_N:
			open_bestiary(); get_viewport().set_input_as_handled(); return
		if kc == KEY_G:
			ArenaSessionBridge.mark_handled(self); launch_overworld_expedition(); return
		if kc == KEY_R:
			ArenaSessionBridge.mark_handled(self); launch_archive_rift(); return
	if event.is_action_pressed(&"action_hideout_build", false):
		if is_visiting(): _visitor_ctrl.notify_readonly_blocked(&"VISIT_ERR_BUILD_BLOCKED"); get_viewport().set_input_as_handled(); return
		enter_build_mode(); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed(&"action_hall_of_fame", false) and _hall_modal != null:
		_hall_modal.open_modal(); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed(&"action_stow_furniture", false) and is_visiting():
		_visitor_ctrl.exit_visit_mode(false); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed(&"action_cycle_dye", false): gs.call("cycle_dye_palette"); get_viewport().set_input_as_handled(); return
	var im: Node = HideoutPropBuilder.al(self, "InputManager")
	if event.is_action_pressed(&"action_toggle_preset", false) and im != null: im.call("toggle_preset"); get_viewport().set_input_as_handled(); return
	var sm: Node = HideoutPropBuilder.al(self, "SaveManager")
	if event.is_action_pressed(&"action_quick_save", false):
		if is_visiting(): _visitor_ctrl.notify_readonly_blocked(&"VISIT_ERR_SAVE_BLOCKED"); get_viewport().set_input_as_handled(); return
		if sm != null: sm.call("autosave_turn_snapshot")
		grid_manager.save_hideout(); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed(&"action_confirm", false) and not inspect_adjacent_fixture().is_empty(): get_viewport().set_input_as_handled(); return
	var tm: Node = HideoutPropBuilder.al(self, "TurnManager")
	if event.is_action_pressed(&"action_wait", false) and tm != null:
		tm.call("commit_player_turn", &"wait", {"facing": gs.get("player_facing")}); get_viewport().set_input_as_handled(); return
	var step: Vector2i = im.call("get_cardinal_step_from_event", event) as Vector2i if im != null else Vector2i.ZERO
	if step == Vector2i.ZERO: return
	dismiss_inspection(); get_viewport().set_input_as_handled()
	var target_cell: Vector2i = GridCoords.step_in_direction(gs.get("player_cell") as Vector2i, step, 1)
	if grid_manager.is_cell_walkable(target_cell) and tm != null:
		tm.call("commit_player_turn", &"move", {"actor_id": PLAYER_ACTOR_ID, "to_cell": target_cell, "facing": step})
	else: _play_blocked_bump(step)

func enter_build_mode() -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or int(gs.get("current_mode")) == MODE_HIDEOUT_BUILD: return
	dismiss_inspection(); gs.set("current_mode", MODE_HIDEOUT_BUILD); gs.set("mode_before_pause", MODE_HIDEOUT_BUILD)
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null: bus.emit_signal(&"game_mode_changed", MODE_HIDEOUT_BUILD)
	if _build_cursor != null: _build_cursor.activate(gs.get("player_cell") as Vector2i)
	if _hub_bar != null: _hub_bar.visible = false
	if _camera_rig != null and _build_cursor != null:
		_camera_rig.set("target_path", _camera_rig.get_path_to(_build_cursor)); _camera_rig.call("_resolve_target")
	_on_cursor_updated()

func exit_build_mode() -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or int(gs.get("current_mode")) != MODE_HIDEOUT_BUILD: return
	grid_manager.owner_showcase = TransmogProfile.build_showcase_payload(gs, _registry)
	grid_manager.save_hideout(); gs.set("current_mode", MODE_EXPLORATION); gs.set("mode_before_pause", MODE_EXPLORATION)
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null: bus.emit_signal(&"game_mode_changed", MODE_EXPLORATION)
	if _build_cursor != null: _build_cursor.deactivate()
	if _camera_rig != null and _player_actor != null:
		_camera_rig.set("target_path", _camera_rig.get_path_to(_player_actor)); _camera_rig.call("_resolve_target")
	if _catalog_bar != null: _catalog_bar.visible = false
	if _hub_bar != null: _hub_bar.visible = true
	if _hud_overlay != null: _hud_overlay.call("refresh_all")

func get_build_cursor() -> HideoutBuildCursor: return _build_cursor
func get_catalog_bar() -> HideoutCatalogBar: return _catalog_bar
func get_props_root() -> Node3D: return _props_root
func get_spawned_lights() -> Array[OmniLight3D]: return spawned_lights
func get_visitor_controller() -> AsyncVisitorController: return _visitor_ctrl
func get_visit_hud() -> HideoutVisitHud: return _visit_hud
func is_visiting() -> bool: return _visitor_ctrl != null and _visitor_ctrl.is_visiting
func enter_visit_mode(code: String, snap: Dictionary = {}, return_scene: String = "") -> void:
	if _visitor_ctrl != null: _visitor_ctrl.enter_visit_mode(code, snap, return_scene)
func exit_visit_mode(navigate_back: bool = false) -> void:
	if _visitor_ctrl != null: _visitor_ctrl.exit_visit_mode(navigate_back)
func publish_hideout() -> bool: return _visitor_ctrl != null and _visitor_ctrl.publish_own_hideout()
func is_inspecting() -> bool: return _catalog_bar != null and _catalog_bar.is_inspection_visible()
func apply_lighting_preset(preset_id: StringName = &"dusk") -> void:
	BiomeLightingDirector.ensure_dust_motes(self, Vector3(6.0, 1.4, 6.0))
	BiomeLightingDirector.apply_hideout_time_of_day(self, preset_id)

func apply_visited_layout(snap: Dictionary) -> void:
	grid_manager.apply_dict(snap); _refresh_world(grid_manager.get_doorway_cell(), GridCoords.DIR_NORTH)

func reload_own_hideout() -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	grid_manager.load_hideout(gs.get("meta_progression") as Dictionary if gs != null else {})
	_refresh_world(grid_manager.get_spawn_cell(), GridCoords.DIR_SOUTH)
	if _hud_overlay != null: _hud_overlay.call("refresh_all")

func _refresh_world(preferred: Vector2i, facing: Vector2i) -> void:
	dismiss_inspection(); HideoutPropBuilder.build_floor_and_walls(_floor_root, grid_manager); _rebuild_props()
	_relocate_player(preferred, facing)

func inspect_adjacent_fixture() -> String:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or _props_root == null: return ""
	var node: Node3D = HideoutPropBuilder.find_adjacent_fixture_node(_props_root, gs.get("player_cell") as Vector2i, gs.get("player_facing") as Vector2i)
	if node == null or not node.has_method("get_inspection_text"): return ""
	var text: String = str(node.call("get_inspection_text"))
	if _catalog_bar != null and not text.is_empty(): _catalog_bar.show_inspection(text)
	return text

func dismiss_inspection() -> void:
	if _catalog_bar != null: _catalog_bar.hide_inspection()

func _bind_nodes() -> void:
	_floor_root = get_node_or_null("FloorRoot") as Node3D; _props_root = get_node_or_null("PropsRoot") as Node3D
	_player_actor = get_node_or_null("PlayerActor") as Node3D; _paper_doll_rig = get_node_or_null("PlayerActor/PaperDollRig") as PaperDollRig
	_pet_follower = get_node_or_null("PlayerActor/PetFollower3D") as PetFollower3D; _build_cursor = get_node_or_null("HideoutBuildCursor") as HideoutBuildCursor
	_camera_rig = get_node_or_null("HD2DCameraRig") as Node3D; _hud_overlay = get_node_or_null("HUDOverlay") as CanvasLayer
	_catalog_bar = get_node_or_null("HideoutCatalogBar") as HideoutCatalogBar; _hall_modal = get_node_or_null("HallOfFameModal") as HallOfFameModal
	_visit_hud = get_node_or_null("HideoutVisitHud") as HideoutVisitHud; _visitor_ctrl = get_node_or_null("AsyncVisitorController") as AsyncVisitorController

func _relocate_player(preferred: Vector2i, facing: Vector2i) -> void:
	var cell: Vector2i = preferred if grid_manager.is_cell_walkable(preferred) else grid_manager.get_spawn_cell()
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null: gs.set("player_cell", cell); gs.set("player_facing", facing)
	if _player_actor != null: _player_actor.position = GridCoords.cell_to_world(cell, 0.0)
	if _paper_doll_rig != null: _paper_doll_rig.apply_facing(facing)
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null: bus.emit_signal(&"actor_moved", PLAYER_ACTOR_ID, cell, cell, facing)
	if _camera_rig != null: _camera_rig.call("snap_to_target")

func _rebuild_props() -> void: HideoutPropBuilder.rebuild_props(_props_root, grid_manager, _registry, spawned_lights)
func _on_layout_changed() -> void: _rebuild_props()
func _on_cursor_updated() -> void:
	if _catalog_bar != null: _catalog_bar.refresh_from_cursor(_build_cursor)

func _on_actor_moved(actor_id: StringName, _from: Vector2i, to_cell: Vector2i, _facing: Vector2i) -> void:
	if actor_id != PLAYER_ACTOR_ID or _player_actor == null: return
	var dest: Vector3 = GridCoords.cell_to_world(to_cell, 0.0)
	if not is_inside_tree() or DisplayServer.get_name() == "headless": _player_actor.position = dest; return
	if _move_tween != null and _move_tween.is_running(): _move_tween.kill()
	var mid: Vector3 = (_player_actor.position + dest) * 0.5 + Vector3(0.0, HOP_HEIGHT, 0.0)
	_move_tween = create_tween()
	_move_tween.tween_property(_player_actor, "position", mid, HOP_DURATION * 0.5)
	_move_tween.tween_property(_player_actor, "position", dest, HOP_DURATION * 0.5)

func _play_blocked_bump(step: Vector2i) -> void:
	if _paper_doll_rig != null: _paper_doll_rig.apply_facing(step)
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if not is_inside_tree() or _player_actor == null or gs == null or DisplayServer.get_name() == "headless": return
	var origin: Vector3 = GridCoords.cell_to_world(gs.get("player_cell") as Vector2i, 0.0)
	var nudge: Vector3 = origin + Vector3(float(step.x), 0.0, float(step.y)) * BUMP_DISTANCE
	if _move_tween != null and _move_tween.is_running(): _move_tween.kill()
	_move_tween = create_tween()
	_move_tween.tween_property(_player_actor, "position", nudge, 0.045)
	_move_tween.tween_property(_player_actor, "position", origin, 0.055)

func get_bestiary_modal() -> BestiaryModal: return _bestiary_modal
func open_bestiary() -> void:
	if _bestiary_modal == null: _setup_v2_hub_systems()
	if _bestiary_modal != null: _bestiary_modal.open_modal()
func _exit_tree() -> void:
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null and bus.is_connected(&"actor_moved", _on_actor_moved): bus.disconnect(&"actor_moved", _on_actor_moved)
func launch_overworld_expedition() -> void:
	ArenaSessionBridge.reset_scene_input_state(self)
	var sm: Node = HideoutPropBuilder.al(self, "SaveManager")
	if sm != null: sm.set("restored_from_disk", false)
	if is_inside_tree() and DisplayServer.get_name() != "headless": get_tree().call_deferred("change_scene_to_file", "res://scenes/main/overworld_expedition.tscn")
func launch_archive_rift() -> void:
	ArenaSessionBridge.reset_scene_input_state(self)
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	ArenaSessionBridge.reset_combat_session(gs, HideoutPropBuilder.al(self, "TurnManager"), HideoutPropBuilder.al(self, "SaveManager"))
	if gs != null: gs.set("current_turn", 0); gs.set("rift_floor", 1); gs.set("move_used_this_turn", false)
	if is_inside_tree() and DisplayServer.get_name() != "headless": get_tree().call_deferred("change_scene_to_file", "res://scenes/main/archive_rift_run.tscn")

func _setup_v2_hub_systems() -> void:
	if _bestiary_modal == null:
		_bestiary_modal = BestiaryModal.new()
		_bestiary_modal.name = "BestiaryModal"
		add_child(_bestiary_modal)
		_bestiary_modal.setup(_registry)
	HideoutHubBuilder.ensure_archive_portal(_props_root, grid_manager.grid_size.x)
	if _hub_bar == null:
		_hub_bar = HideoutHubBuilder.build_hub_quickbar(self)
