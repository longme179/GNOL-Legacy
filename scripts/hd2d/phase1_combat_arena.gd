class_name Phase1CombatArena
extends Node3D
## Phase1CombatArena — 12x12 keyboard-only tactical combat arena controller (P1-T6).

const ENEMY_SCENE_PATH: String = "res://scenes/actors/enemy_actor.tscn"

var _enemy_defs: Dictionary = {}
var _enemy_scene: PackedScene = null
var _enemy_nodes: Dictionary = {}
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _tiles_root: Node3D = null
var _actors_root: Node3D = null
var _player_actor: Node3D = null
var _telegraph_overlay: TelegraphOverlay3D = null
var _tactical_cursor: TacticalCursorController = null
var _tween_director: CombatTweenDirector = null
var _readout_bar: TelegraphReadoutBar = null
var _hud_overlay: Node = null
var _combat_hud: ArenaCombatHud = null
var _local_pipe: CombatTurnPipeline = null
var _local_turn: int = 0
var _local_move_used: bool = false
var _aim_skill: StringName = &""
var _aim_cell: Vector2i = Vector2i.ZERO
var _battle_outcome: StringName = &""
var _status_message: String = ""


func _ready() -> void:
	var registry: ResourceRegistry = ResourceRegistry.new()
	registry.load_all()
	_enemy_defs = registry.enemies_by_id
	_enemy_scene = load(ENEMY_SCENE_PATH) as PackedScene
	_tiles_root = get_node_or_null("ArenaTiles") as Node3D
	_actors_root = get_node_or_null("ArenaActors") as Node3D
	_player_actor = get_node_or_null("PlayerActor") as Node3D
	_telegraph_overlay = get_node_or_null("TelegraphOverlay3D") as TelegraphOverlay3D
	_tactical_cursor = get_node_or_null("TacticalCursorController") as TacticalCursorController
	_tween_director = get_node_or_null("CombatTweenDirector") as CombatTweenDirector
	_combat_hud = get_node_or_null("ArenaCombatHUD") as ArenaCombatHud
	_readout_bar = get_node_or_null("ArenaCombatHUD/TelegraphReadoutBar") as TelegraphReadoutBar
	_hud_overlay = get_node_or_null("HUDOverlay")
	var bus: Node = ArenaSessionBridge.al(self, "EventBus")
	if bus != null:
		bus.connect("combat_turn_resolved", _on_combat_turn_resolved)
		bus.connect("actor_moved", _on_actor_moved)
		bus.connect("tactical_target_changed", _on_tactical_target_changed)
	elif not InputMap.has_action(&"move_north"):
		ArenaSessionBridge.register_fallback_input_map(&"STANDARD_WASD")
	ArenaSessionBridge.prepare_fresh_combat_scene(self)
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	var has_snap: bool = gs != null and not (gs.get("combat_snapshot") as Dictionary).is_empty()
	var run_ended: bool = tm != null and bool(tm.get("run_ended"))
	if not run_ended and has_snap and ((tm != null and tm.get("active_pipeline") != null) or int(gs.get("current_mode")) == 1):
		restore_from_snapshot()
	else:
		reset_battle(str(gs.get("run_seed")) if gs != null else "GNOL-PHASE0-SEED")


func reset_battle(seed_text: String = "") -> void:
	_battle_outcome = &""
	_aim_skill = &""
	_status_message = ""
	_local_turn = 0
	_local_move_used = false
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var use_seed: String = seed_text if not seed_text.is_empty() else (str(gs.get("run_seed")) if gs != null else "GNOL-PHASE0-SEED")
	if gs != null:
		gs.call("reset_run", use_seed)
	_local_pipe = ArenaWaveBuilder.build_initial_pipeline(use_seed, _enemy_defs)
	if _local_pipe != null: _local_pipe.origin_scene = &"phase1_combat_arena"
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	if tm != null:
		tm.call("start_tactical_combat", _local_pipe, &"phase1_combat_arena")
	_sync_all_visuals(false)


func restore_from_snapshot(snapshot_dict: Dictionary = {}) -> void:
	var restored: Dictionary = ArenaSessionBridge.apply_snapshot_to_session(self, snapshot_dict, _enemy_defs)
	_local_pipe = restored.get("pipe", null) as CombatTurnPipeline
	_local_turn = int(restored.get("turn", 0))
	_local_move_used = bool(restored.get("move_used", false))
	var pipe: CombatTurnPipeline = get_pipeline()
	if pipe == null:
		reset_battle()
		return
	pipe.enemy_defs = _enemy_defs
	_aim_skill = &""
	_apply_battle_eval(false)
	_status_message = ArenaSessionBridge.t(self, &"ARENA_RESTORED", {"wave": pipe.wave_index, "turn": get_turn_count()})
	_sync_all_visuals(false)


func export_snapshot() -> Dictionary: return ArenaSessionBridge.export_snapshot(self, get_pipeline(), _local_turn, _local_move_used)
func get_wave_index() -> int: return get_pipeline().wave_index if get_pipeline() != null else 1
func get_battle_outcome() -> StringName: return _battle_outcome
func get_turn_count() -> int: return ArenaSessionBridge.get_turn(self, _local_turn)


func get_pipeline() -> CombatTurnPipeline:
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	return (tm.get("active_pipeline") as CombatTurnPipeline) if tm != null else _local_pipe


func execute_skill_at(skill_id: StringName, target_cell: Vector2i, dir: Vector2i = Vector2i.ZERO) -> bool:
	var pipe: CombatTurnPipeline = get_pipeline()
	if pipe == null or _battle_outcome != &"":
		return false
	if not PlayerSkillKit.can_cast(pipe.grid, pipe.actors, pipe.get_player(), skill_id, target_cell):
		var sk_name: String = ArenaSessionBridge.t(self, PlayerSkillKit.get_skill_def(skill_id).get("name_key", &"SKILL_1_NAME") as StringName)
		_status_message = ArenaSessionBridge.t(self, &"SKILL_INVALID_TARGET", {"skill": sk_name, "x": target_cell.x, "z": target_cell.y})
		_refresh_ui()
		return false
	_aim_skill = &""
	_commit_turn(&"skill", PlayerSkillKit.build_pipeline_action(skill_id, target_cell, dir))
	return true


func _unhandled_input(event: InputEvent) -> void:
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null and (bool(gs.call("is_paused")) or bool(gs.call("has_open_modals"))):
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and _tween_director != null and _tween_director.is_animating():
		_tween_director.skip_all()
	var g_res: Dictionary = ArenaSessionBridge.handle_global_actions(self, event, _aim_skill)
	if bool(g_res.get("handled", false)):
		if bool(g_res.get("clear_aim", false)):
			_aim_skill = &""
			_status_message = ""
			_refresh_ui()
		ArenaSessionBridge.mark_handled(self)
		return
	if _battle_outcome != &"" or get_pipeline() == null: return
	for sid: StringName in PlayerSkillKit.SKILL_ORDER:
		if ArenaSessionBridge.matches_action(event, sid):
			_handle_skill_key(sid)
			ArenaSessionBridge.mark_handled(self)
			return
	if _aim_skill != &"" and ArenaSessionBridge.matches_action(event, &"action_confirm"):
		execute_skill_at(_aim_skill, _aim_cell)
		ArenaSessionBridge.mark_handled(self)
		return
	if _aim_skill == &"" and ArenaSessionBridge.matches_action(event, &"action_wait"):
		var player: CombatActorState = get_pipeline().get_player()
		_commit_turn(&"wait", {"facing": player.facing if player != null else GridCoords.DIR_EAST})
		ArenaSessionBridge.mark_handled(self)
		return
	var step: Vector2i = ArenaSessionBridge.read_cardinal_step(self, event)
	if step != Vector2i.ZERO:
		ArenaSessionBridge.mark_handled(self)
		_handle_cardinal_input(step)

func _handle_skill_key(skill_id: StringName) -> void:
	if _aim_skill == skill_id:
		execute_skill_at(_aim_skill, _aim_cell)
		return
	var pipe: CombatTurnPipeline = get_pipeline()
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	if pipe == null or player == null: return
	_aim_skill = skill_id
	var focused_id: StringName = _tactical_cursor.get_focused_actor_id() if _tactical_cursor != null else &""
	_aim_cell = ArenaCombatHud.pick_initial_aim_cell(pipe, player, skill_id, focused_id)
	_refresh_ui()

func _handle_cardinal_input(step: Vector2i) -> void:
	var pipe: CombatTurnPipeline = get_pipeline()
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	if pipe == null or player == null: return
	if _aim_skill != &"":
		var cand: Vector2i = _aim_cell + step
		if pipe.grid.in_bounds(cand) and GridCoords.manhattan_distance(player.cell, cand) <= int(PlayerSkillKit.get_skill_def(_aim_skill).get("range", 1)):
			_aim_cell = cand
			_refresh_ui()
		return
	var moved: bool = false
	if not ArenaSessionBridge.is_move_used(self, _local_move_used):
		var prev_cell: Vector2i = player.cell
		_commit_turn(&"move", {"to_cell": player.cell + step, "facing": step})
		moved = player.cell != prev_cell
	if not moved:
		player.facing = step
		if _player_actor != null and _tween_director != null:
			_tween_director.play_slam_shake(_player_actor, Vector3(float(step.x), 0.0, float(step.y)), 0.08)
	_refresh_ui()


func _commit_turn(action_type: StringName, payload: Dictionary) -> void:
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	if tm != null:
		tm.call("commit_player_turn", action_type, payload)
		return
	var res: Dictionary = ArenaSessionBridge.commit_local_turn(get_pipeline(), _local_turn, _local_move_used, action_type, payload)
	_local_turn = int(res["turn"])
	_local_move_used = bool(res["move_used"])
	if bool(res.get("resolved", false)):
		_on_combat_turn_resolved(res.get("report", {}) as Dictionary)
	else:
		_refresh_ui()


func _on_combat_turn_resolved(_report: Dictionary) -> void:
	_apply_battle_eval(true)
	_sync_all_visuals(true)


func _apply_battle_eval(allow_wave_advance: bool) -> void:
	var pipe: CombatTurnPipeline = get_pipeline()
	var res: Dictionary = ArenaWaveBuilder.evaluate_battle_state(pipe, _enemy_defs, allow_wave_advance)
	_battle_outcome = res.get("outcome", &"") as StringName
	if bool(res.get("wave_spawned", false)):
		var gs: Node = ArenaSessionBridge.al(self, "GameState")
		var sm: Node = ArenaSessionBridge.al(self, "SaveManager")
		if gs != null: gs.set("combat_snapshot", pipe.to_dict())
		if sm != null: sm.call("autosave_turn_snapshot")
		_status_message = ArenaSessionBridge.t(self, &"WAVE_CLEARED_SPAWN", {"wave": pipe.wave_index})
	elif _battle_outcome == &"VICTORY":
		_status_message = ArenaSessionBridge.t(self, &"ARENA_VICTORY", {"turn": get_turn_count()})
	elif _battle_outcome == &"DEFEAT":
		_status_message = ArenaSessionBridge.t(self, &"ARENA_DEFEAT", {"turn": get_turn_count()})


func _on_actor_moved(actor_id: StringName, from_cell: Vector2i, to_cell: Vector2i, _facing: Vector2i) -> void:
	if actor_id == &"player" and _player_actor != null and _tween_director != null:
		_tween_director.play_hop(_player_actor, GridCoords.cell_to_world(from_cell), GridCoords.cell_to_world(to_cell))
	_refresh_ui()


func _on_tactical_target_changed(actor_id: StringName, _readout: Dictionary) -> void:
	var pipe: CombatTurnPipeline = get_pipeline()
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	var actor: CombatActorState = DisplacementHazards.lookup_actor(pipe.actors, actor_id) if pipe != null else null
	if _aim_skill != &"" and player != null and actor != null and actor.alive and GridCoords.manhattan_distance(player.cell, actor.cell) <= int(PlayerSkillKit.get_skill_def(_aim_skill).get("range", 1)):
		_aim_cell = actor.cell
		_refresh_ui()


func _sync_all_visuals(animate_player: bool) -> void:
	ArenaSessionBridge.sync_visuals(get_pipeline(), _tiles_root, _actors_root, _player_actor, _enemy_scene, _enemy_defs, _enemy_nodes, _tex_cache, _mat_cache, _telegraph_overlay, _tactical_cursor, _readout_bar, _tween_director, animate_player)
	_refresh_ui()


func _refresh_ui() -> void:
	if _combat_hud != null:
		_combat_hud.update_aim_cursor(self, get_pipeline(), _aim_skill, _aim_cell)
		_combat_hud.refresh(get_pipeline(), _aim_skill, _aim_cell, _status_message, ArenaSessionBridge.is_move_used(self, _local_move_used))
	if _hud_overlay != null and _hud_overlay.has_method("refresh_all"):
		_hud_overlay.call("refresh_all")
