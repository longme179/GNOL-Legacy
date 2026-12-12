extends Node
## GameState — single source of truth for the current run (Autoload #2).
##
## Pure data + tiny mutators. No rendering, no input polling, no file IO.
## Serialized by SaveManager through to_snapshot_dict() / apply_snapshot_dict().

enum Mode { EXPLORATION, TACTICAL_COMBAT, HIDEOUT_BUILD, PAUSED }

const SNAPSHOT_SCHEMA_VERSION: int = 1
const PLAYER_ACTOR_ID: StringName = &"player"
const DEFAULT_RUN_SEED: String = "GNOL-PHASE0-SEED"
const DEFAULT_PLAYER_CELL: Vector2i = Vector2i(5, 5)
const DEFAULT_PLAYER_FACING: Vector2i = Vector2i(0, 1)
const DYE_PALETTE_IDS: Array[StringName] = [&"DYE_GUILD_CLASSIC", &"DYE_EMBER_GOLD", &"DYE_CELESTIAL_MINT", &"DYE_TWILIGHT_ARCHIVE"]

var current_mode: Mode = Mode.EXPLORATION
var mode_before_pause: Mode = Mode.EXPLORATION
var run_seed: String = DEFAULT_RUN_SEED
var current_turn: int = 0
var player_cell: Vector2i = DEFAULT_PLAYER_CELL
var player_facing: Vector2i = DEFAULT_PLAYER_FACING
var active_dye_index: int = 0
var move_used_this_turn: bool = false
var combat_snapshot: Dictionary = {}
var rng_snapshot: Dictionary = {}


## Cycles active_dye_index through 0..3, emits EventBus.dye_palette_changed, returns the active key.
func cycle_dye_palette() -> StringName:
	active_dye_index = (active_dye_index + 1) % DYE_PALETTE_IDS.size()
	var palette_id: StringName = DYE_PALETTE_IDS[active_dye_index]
	EventBus.dye_palette_changed.emit(active_dye_index, palette_id)
	return palette_id


func get_active_dye_id() -> StringName:
	return DYE_PALETTE_IDS[clampi(active_dye_index, 0, DYE_PALETTE_IDS.size() - 1)]


## Enters/leaves Mode.PAUSED while remembering the gameplay mode to return to.
func set_paused_mode(paused: bool) -> void:
	if paused:
		if current_mode != Mode.PAUSED:
			mode_before_pause = current_mode
		current_mode = Mode.PAUSED
	elif current_mode == Mode.PAUSED:
		current_mode = mode_before_pause


func is_paused() -> bool:
	return current_mode == Mode.PAUSED


## Resets the run to a fresh deterministic start (used by "New Run" / Daily Seed).
func reset_run(seed_text: String = DEFAULT_RUN_SEED) -> void:
	current_mode = Mode.EXPLORATION
	mode_before_pause = Mode.EXPLORATION
	run_seed = seed_text
	current_turn = 0
	player_cell = DEFAULT_PLAYER_CELL
	player_facing = DEFAULT_PLAYER_FACING
	move_used_this_turn = false
	combat_snapshot = {}
	rng_snapshot = {}
	_broadcast_restored_state()


## JSON-safe snapshot (Vector2i -> [x, y]; a paused game is saved as its underlying mode).
func to_snapshot_dict() -> Dictionary:
	var saved_mode: Mode = mode_before_pause if current_mode == Mode.PAUSED else current_mode
	var snapshot: Dictionary = {
		"schema_version": SNAPSHOT_SCHEMA_VERSION,
		"run_seed": run_seed,
		"current_turn": current_turn,
		"mode": str(Mode.keys()[saved_mode]),
		"player_cell": [player_cell.x, player_cell.y],
		"player_facing": [player_facing.x, player_facing.y],
		"active_dye_index": active_dye_index,
		"move_used_this_turn": move_used_this_turn,
	}
	if not combat_snapshot.is_empty():
		snapshot["combat_snapshot"] = combat_snapshot.duplicate(true)
	if not rng_snapshot.is_empty():
		snapshot["rng_snapshot"] = rng_snapshot.duplicate(true)
	return snapshot


## Restores from a snapshot produced by to_snapshot_dict(). Tolerates JSON floats and missing keys.
func apply_snapshot_dict(data: Dictionary) -> void:
	if int(data.get("schema_version", 0)) != SNAPSHOT_SCHEMA_VERSION:
		push_warning("GameState: unsupported snapshot schema_version, ignoring snapshot.")
		return
	run_seed = str(data.get("run_seed", DEFAULT_RUN_SEED))
	current_turn = maxi(0, int(data.get("current_turn", 0)))
	var mode_name: String = str(data.get("mode", "EXPLORATION"))
	var mode_index: int = Mode.keys().find(mode_name)
	current_mode = Mode.EXPLORATION if mode_index < 0 or mode_index == Mode.PAUSED else mode_index as Mode
	mode_before_pause = current_mode
	player_cell = _read_vec2i(data.get("player_cell", null), DEFAULT_PLAYER_CELL)
	player_facing = _read_vec2i(data.get("player_facing", null), DEFAULT_PLAYER_FACING)
	if absi(player_facing.x) + absi(player_facing.y) != 1:
		player_facing = DEFAULT_PLAYER_FACING
	active_dye_index = posmod(int(data.get("active_dye_index", 0)), DYE_PALETTE_IDS.size())
	move_used_this_turn = bool(data.get("move_used_this_turn", false))
	var raw_combat: Variant = data.get("combat_snapshot", {})
	combat_snapshot = (raw_combat as Dictionary).duplicate(true) if raw_combat is Dictionary else {}
	var raw_rng: Variant = data.get("rng_snapshot", {})
	rng_snapshot = (raw_rng as Dictionary).duplicate(true) if raw_rng is Dictionary else {}
	_broadcast_restored_state()


func _broadcast_restored_state() -> void:
	EventBus.dye_palette_changed.emit(active_dye_index, get_active_dye_id())
	EventBus.actor_moved.emit(PLAYER_ACTOR_ID, player_cell, player_cell, player_facing)


func _read_vec2i(value: Variant, fallback: Vector2i) -> Vector2i:
	if value is Vector2i:
		return value as Vector2i
	if value is Array:
		var arr: Array = value as Array
		if arr.size() >= 2:
			return Vector2i(int(arr[0]), int(arr[1]))
	return fallback
