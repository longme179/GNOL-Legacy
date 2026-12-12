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
var _is_committing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Resolves one full player turn, then atomically auto-saves.
func commit_player_turn(action_type: StringName, payload: Dictionary = {}) -> void:
	if _is_committing:
		push_warning("TurnManager: re-entrant commit_player_turn('%s') ignored." % action_type)
		return
	if GameState.is_paused():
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
