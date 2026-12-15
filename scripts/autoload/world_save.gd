extends Node
## WorldSave — Compact delta-based save/load system for GNOL Legacy v4.0 (Surface + Mine Floors + Player + Chests + Crops + NPCs).

const SAVE_PATH: String = "user://gnol_v4_world_save.json"

var active_seed: int = 20260401
var has_pending_load: bool = false
var cached_state: Dictionary = {}


func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func start_new_world(seed_val: int = 0) -> void:
	active_seed = seed_val if seed_val != 0 else int(Time.get_unix_time_from_system()) % 999999 + 1000
	has_pending_load = false
	cached_state = {}


func request_continue_world() -> bool:
	if not has_save_file():
		return false
	var loaded: Dictionary = load_world_dict()
	if loaded.is_empty():
		return false
	cached_state = loaded
	active_seed = int(loaded.get("world_seed", active_seed))
	has_pending_load = true
	return true


func save_world_dict(state: Dictionary) -> bool:
	var out: Dictionary = state.duplicate(true)
	out["schema_version"] = 4
	out["saved_at"] = Time.get_datetime_string_from_system()
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	cached_state = out
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"save_completed", "auto")
	return true


func load_world_dict() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed as Dictionary if parsed is Dictionary else {}


func consume_pending_state() -> Dictionary:
	if not has_pending_load:
		return {}
	has_pending_load = false
	return cached_state.duplicate(true)
