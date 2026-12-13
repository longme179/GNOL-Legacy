extends Node
## TurnManager — deterministic turn pipeline + pause authority (Autoload #4).
##
## Phase 0 pipeline (expanded in Phase 1 to the 6-step order in docs/01_GDD_CORE.md):
##   1. GameState.current_turn += 1          -> EventBus.turn_started(turn)
##   2. Apply player action to GameState     -> EventBus.actor_moved (move/face)
##   3. (Phase 1+) displacement, tile chains, enemy intents, next telegraphs
##   4. EventBus.turn_ended(turn)            -> SaveManager.autosave_turn_snapshot()
##
## Payload contract for commit_player_turn():
##   &"move": {"actor_id": &"player", "to_cell": Vector2i, "facing": Vector2i}
##   &"wait": {"facing": Vector2i}   (facing optional)
##   any other action_type: stored in last_action_* only (Phase 1 skill hooks).

const ACTION_MOVE: StringName = &"move"
const ACTION_WAIT: StringName = &"wait"

var last_action_type: StringName = &""
var last_action_payload: Dictionary = {}
var active_pipeline: CombatTurnPipeline = null
var move_used_this_turn: bool = false
var last_turn_report: Dictionary = {}
var _is_committing: bool = false
var _skip_post_turn_autosave: bool = false
var run_ended: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.item_equipped.connect(_on_item_equipped)
	EventBus.affix_transferred.connect(_on_affix_transferred)


func sync_equipped_affixes() -> void:
	if active_pipeline != null:
		active_pipeline.set_equipped_items(GameState.get_equipped_items_array())


func start_tactical_combat(pipeline: CombatTurnPipeline, origin_scene: StringName = &"") -> void:
	run_ended = false
	active_pipeline = pipeline
	if active_pipeline != null and origin_scene != &"":
		active_pipeline.origin_scene = origin_scene
	move_used_this_turn = false
	GameState.move_used_this_turn = false
	last_turn_report = {}
	GameState.current_mode = GameState.Mode.TACTICAL_COMBAT
	GameState.mode_before_pause = GameState.Mode.TACTICAL_COMBAT
	EventBus.game_mode_changed.emit(int(GameState.current_mode))
	if active_pipeline != null:
		sync_equipped_affixes()
		_sync_game_state_from_pipeline()
		GameState.combat_snapshot = active_pipeline.to_dict()
		GameState.rng_snapshot = active_pipeline.rng.export_stream_states()


func end_tactical_combat() -> void:
	run_ended = false
	active_pipeline = null
	move_used_this_turn = false
	GameState.move_used_this_turn = false
	last_turn_report = {}
	GameState.combat_snapshot = {}
	GameState.rng_snapshot = {}
	GameState.current_mode = GameState.Mode.EXPLORATION
	GameState.mode_before_pause = GameState.Mode.EXPLORATION
	EventBus.game_mode_changed.emit(int(GameState.current_mode))


func restore_from_game_state(enemy_defs: Dictionary = {}) -> bool:
	if GameState.combat_snapshot.is_empty():
		return false
	run_ended = false
	active_pipeline = CombatTurnPipeline.from_dict(GameState.combat_snapshot, enemy_defs)
	move_used_this_turn = GameState.move_used_this_turn
	sync_equipped_affixes()
	_sync_game_state_from_pipeline()
	return true


## Resolves one full player turn, then atomically auto-saves.
## In TACTICAL_COMBAT: 1 Move (free step before action) + 1 Main Action (skill/wait commits 6-step pipeline).
func commit_player_turn(action_type: StringName, payload: Dictionary = {}) -> void:
	if _is_committing:
		push_warning("TurnManager: re-entrant commit_player_turn('%s') ignored." % action_type)
		return
	if GameState.is_paused():
		return
	if _in_tactical_combat():
		_commit_tactical_turn(action_type, payload)
		return
	_is_committing = true
	GameState.current_turn += 1
	var turn_index: int = GameState.current_turn
	last_action_type = action_type
	last_action_payload = payload.duplicate(true)
	EventBus.turn_started.emit(turn_index)
	_apply_player_action(action_type, payload)
	EventBus.turn_ended.emit(turn_index)
	SaveManager.autosave_turn_snapshot()
	_is_committing = false


## Single authority for pausing: tree pause + GameState mode + EventBus broadcast.
func set_paused(paused: bool) -> void:
	var tree: SceneTree = get_tree()
	var changed: bool = tree.paused != paused or GameState.is_paused() != paused
	tree.paused = paused
	GameState.set_paused_mode(paused)
	if not changed:
		return
	if paused:
		SaveManager.autosave_turn_snapshot() # "safe to step away" guarantee
	EventBus.pause_toggled.emit(paused)


func toggle_pause() -> bool:
	var next_paused: bool = not get_tree().paused
	set_paused(next_paused)
	return next_paused


func is_resolving_turn() -> bool:
	return _is_committing


func suppress_next_autosave() -> void:
	_skip_post_turn_autosave = true


func mark_run_ended() -> void:
	run_ended = true


func set_run_active(active: bool = true) -> void:
	run_ended = not active


func _apply_player_action(action_type: StringName, payload: Dictionary) -> void:
	var from_cell: Vector2i = GameState.player_cell
	var facing: Vector2i = _read_facing(payload, GameState.player_facing)
	var to_cell: Vector2i = from_cell
	if action_type == ACTION_MOVE and payload.has("to_cell"):
		var requested: Variant = payload["to_cell"]
		if requested is Vector2i:
			to_cell = requested as Vector2i
	var actor_id: StringName = StringName(str(payload.get("actor_id", GameState.PLAYER_ACTOR_ID)))
	var facing_changed: bool = facing != GameState.player_facing
	GameState.player_cell = to_cell
	GameState.player_facing = facing
	if to_cell != from_cell or facing_changed:
		EventBus.actor_moved.emit(actor_id, from_cell, to_cell, facing)


func _read_facing(payload: Dictionary, fallback: Vector2i) -> Vector2i:
	var value: Variant = payload.get("facing", fallback)
	if value is Vector2i:
		var dir: Vector2i = value as Vector2i
		if absi(dir.x) + absi(dir.y) == 1:
			return dir
	return fallback


func _in_tactical_combat() -> bool:
	return GameState.current_mode == GameState.Mode.TACTICAL_COMBAT and active_pipeline != null


func _commit_tactical_turn(action_type: StringName, payload: Dictionary) -> void:
	if action_type == ACTION_MOVE and not bool(payload.get("commit_full_turn", false)):
		if move_used_this_turn:
			return
		var prev_cell: Vector2i = GameState.player_cell
		if active_pipeline.apply_player_free_move(payload):
			move_used_this_turn = true
			GameState.move_used_this_turn = true
			_sync_game_state_from_pipeline(prev_cell)
		return

	_is_committing = true
	GameState.current_turn += 1
	var turn_index: int = GameState.current_turn
	last_action_type = action_type
	last_action_payload = payload.duplicate(true)
	EventBus.turn_started.emit(turn_index)

	var equipped_items: Array[ItemInstance] = GameState.get_equipped_items_array()
	active_pipeline.set_equipped_items(equipped_items)
	var action_dict: Dictionary = payload.duplicate(true)
	action_dict["type"] = String(action_type)
	if not action_dict.has("equipped_items"):
		action_dict["equipped_items"] = equipped_items
	var prev_cell: Vector2i = GameState.player_cell
	last_turn_report = active_pipeline.execute_turn(turn_index, action_dict)
	_sync_game_state_from_pipeline(prev_cell)
	GameState.combat_snapshot = active_pipeline.to_dict()
	GameState.rng_snapshot = active_pipeline.rng.export_stream_states()
	move_used_this_turn = false
	GameState.move_used_this_turn = false

	_skip_post_turn_autosave = false
	EventBus.combat_turn_resolved.emit(last_turn_report)
	EventBus.turn_ended.emit(turn_index)
	if _skip_post_turn_autosave:
		_skip_post_turn_autosave = false
	else:
		SaveManager.autosave_turn_snapshot()
	_is_committing = false


func _sync_game_state_from_pipeline(prev_cell: Vector2i = GameState.player_cell) -> void:
	if active_pipeline == null:
		return
	var player: CombatActorState = active_pipeline.get_player()
	if player == null:
		return
	var facing_changed: bool = player.facing != GameState.player_facing
	GameState.player_cell = player.cell
	GameState.player_facing = player.facing
	if player.cell != prev_cell or facing_changed:
		EventBus.actor_moved.emit(GameState.PLAYER_ACTOR_ID, prev_cell, player.cell, player.facing)


func _on_item_equipped(_slot: StringName, _item_id: String) -> void:
	sync_equipped_affixes()


func _on_affix_transferred(_donor_id: String, _target_id: String, _affix_id: StringName) -> void:
	sync_equipped_affixes()
