extends Node
## SaveManager — atomic, turn-by-turn persistence (Autoload #5).
##
## Guarantee: the player may Alt-Tab, close the tab, or kill the process at ANY moment and
## lose at most the turn currently being resolved.
##   1. Serialize GameState (+ InputManager preset) to JSON.
##   2. Write user://saves/autosave.tmp, flush, close.
##   3. DirAccess.rename_absolute(tmp -> autosave.json)  (atomic on POSIX/NTFS).
##   4. Fallback (Web IDBFS / rename refused): overwrite autosave.json directly, delete tmp.
##   5. EventBus.autosave_completed(turn, iso_time).
## On boot (_ready) the latest snapshot is restored into GameState before the main scene loads.

const SAVE_DIR: String = "user://saves"
const AUTOSAVE_TMP: String = "user://saves/autosave.tmp"
const AUTOSAVE_PATH: String = "user://saves/autosave.json"
const META_TMP: String = "user://saves/profile_meta.tmp"
const META_PATH: String = "user://saves/profile_meta.json"
const SAVE_FORMAT: int = 1
const AUTO_RESUME_ON_BOOT: bool = true

var last_save_iso: String = ""
var last_saved_turn: int = -1
var restored_from_disk: bool = false
var relic_archive_manager: RelicArchiveManager = null
var mastery_tracker: MasteryTracker = null
var guild_hall_manager: GuildHallManager = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_save_dir()
	load_meta_progression()
	_init_progression_trackers()
	if AUTO_RESUME_ON_BOOT:
		var snapshot: Dictionary = load_latest_snapshot()
		if not snapshot.is_empty():
			apply_snapshot(snapshot)
			restored_from_disk = true


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			autosave_turn_snapshot()


## Atomic write: .tmp -> rename. Returns true when autosave.json holds the current snapshot.
func autosave_turn_snapshot() -> bool:
	var tm: Node = get_node_or_null("/root/TurnManager") if is_inside_tree() else null
	if tm != null and bool(tm.get("run_ended")):
		return false
	if not _ensure_save_dir():
		return false
	var json_text: String = JSON.stringify(build_snapshot(), "\t")
	if not _write_text(AUTOSAVE_TMP, json_text):
		return false
	var err: Error = DirAccess.rename_absolute(AUTOSAVE_TMP, AUTOSAVE_PATH)
	if err != OK:
		# Web (IndexedDB-backed user://) or a locked target: overwrite in place, then drop the tmp.
		if not _write_text(AUTOSAVE_PATH, json_text):
			return false
		DirAccess.remove_absolute(AUTOSAVE_TMP)
	last_saved_turn = GameState.current_turn
	last_save_iso = Time.get_datetime_string_from_system(false, false)
	EventBus.autosave_completed.emit(last_saved_turn, last_save_iso)
	return true


## Latest valid snapshot: autosave.json first, then an orphaned autosave.tmp. Empty if none.
func load_latest_snapshot() -> Dictionary:
	var primary: Dictionary = _read_snapshot(AUTOSAVE_PATH)
	var orphan: Dictionary = _read_snapshot(AUTOSAVE_TMP)
	if primary.is_empty():
		return orphan
	if not orphan.is_empty() and int(orphan.get("current_turn", -1)) > int(primary.get("current_turn", -1)):
		return orphan # crash happened between tmp write and rename
	return primary


func has_snapshot() -> bool:
	return FileAccess.file_exists(AUTOSAVE_PATH) or FileAccess.file_exists(AUTOSAVE_TMP)


func build_snapshot() -> Dictionary:
	if TurnManager.active_pipeline != null:
		GameState.combat_snapshot = TurnManager.active_pipeline.to_dict()
		GameState.rng_snapshot = TurnManager.active_pipeline.rng.export_stream_states()
		GameState.move_used_this_turn = TurnManager.move_used_this_turn
	var snapshot: Dictionary = GameState.to_snapshot_dict()
	snapshot["save_format"] = SAVE_FORMAT
	snapshot["input_preset"] = String(InputManager.current_preset)
	snapshot["saved_at_unix"] = int(Time.get_unix_time_from_system())
	snapshot["engine_version"] = str(Engine.get_version_info().get("string", ""))
	return snapshot


func apply_snapshot(snapshot: Dictionary) -> void:
	GameState.apply_snapshot_dict(snapshot)
	if not GameState.combat_snapshot.is_empty() and GameState.current_mode == GameState.Mode.TACTICAL_COMBAT:
		TurnManager.restore_from_game_state()
	var preset: StringName = StringName(str(snapshot.get("input_preset", InputManager.PRESET_STANDARD)))
	if preset != InputManager.current_preset:
		InputManager.set_preset(preset)


## Wipes the active run autosave (New Run / Daily Seed / Finish / Abandon). Permanent progress stays in profile_meta.json.
func delete_run_snapshot() -> void:
	clear_active_run_autosave()


func clear_active_run_autosave() -> void:
	for path: String in [AUTOSAVE_PATH, AUTOSAVE_TMP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	last_saved_turn = -1
	last_save_iso = ""
	restored_from_disk = false


func finish_or_abandon_run(completed: bool = false, next_seed: String = GameState.DEFAULT_RUN_SEED) -> Dictionary:
	TurnManager.end_tactical_combat()
	if completed and not GameState.rift_pending_loot.is_empty():
		var seen: Dictionary = {}
		for st: ItemInstance in GameState.banked_loot_stash:
			if st != null:
				seen[st.instance_id] = true
		for p: ItemInstance in GameState.rift_pending_loot:
			if p != null and not seen.has(p.instance_id):
				GameState.banked_loot_stash.append(p)
				seen[p.instance_id] = true
		GameState.rift_pending_loot.clear()
	var meta_saved: bool = save_meta_progression()
	clear_active_run_autosave()
	GameState.reset_run(next_seed)
	EventBus.run_finished_or_abandoned.emit(completed)
	return {"ok": true, "completed": completed, "meta_saved": meta_saved, "autosave_exists": has_snapshot()}


func save_meta_progression() -> bool:
	if not _ensure_save_dir():
		return false
	MetaProgressionState.sync_stash_to_meta(GameState.meta_progression, GameState.banked_loot_stash)
	var payload: Dictionary = MetaProgressionState.serialize_meta(GameState.meta_progression)
	var json_text: String = JSON.stringify(payload, "\t")
	if not _write_text(META_TMP, json_text):
		return false
	var err: Error = DirAccess.rename_absolute(META_TMP, META_PATH)
	if err != OK:
		if not _write_text(META_PATH, json_text):
			return false
		DirAccess.remove_absolute(META_TMP)
	return true


func load_meta_progression() -> Dictionary:
	var raw: Dictionary = _read_meta_file(META_PATH)
	if raw.is_empty():
		raw = _read_meta_file(META_TMP)
	var restored: Dictionary = MetaProgressionState.deserialize_meta(raw)
	GameState.meta_progression = restored
	GameState.banked_loot_stash = MetaProgressionState.extract_stash_from_meta(restored)
	return restored


func delete_meta_progression() -> void:
	for path: String in [META_PATH, META_TMP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	GameState.meta_progression = MetaProgressionState.ensure_defaults({})
	GameState.banked_loot_stash.clear()


func get_relic_archive_manager() -> RelicArchiveManager:
	_init_progression_trackers()
	return relic_archive_manager


func get_mastery_tracker() -> MasteryTracker:
	_init_progression_trackers()
	return mastery_tracker


func get_guild_hall_manager() -> GuildHallManager:
	_init_progression_trackers()
	return guild_hall_manager


func _init_progression_trackers() -> void:
	if relic_archive_manager == null:
		relic_archive_manager = RelicArchiveManager.new()
		relic_archive_manager.bind_context(GameState, self, EventBus)
	if mastery_tracker == null:
		mastery_tracker = MasteryTracker.new()
		mastery_tracker.bind_context(GameState, self, EventBus)
		mastery_tracker.connect_event_bus(EventBus)
	if guild_hall_manager == null:
		guild_hall_manager = GuildHallManager.new(relic_archive_manager.registry)
		guild_hall_manager.bind_context(GameState, self, EventBus)


func _read_meta_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	return (parsed as Dictionary) if parsed is Dictionary else {}


func _ensure_save_dir() -> bool:
	if DirAccess.dir_exists_absolute(SAVE_DIR):
		return true
	var err: Error = DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if err != OK:
		push_error("SaveManager: cannot create %s (error %d)." % [SAVE_DIR, err])
		return false
	return true


func _write_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: cannot open %s (error %d)." % [path, FileAccess.get_open_error()])
		return false
	file.store_string(text)
	file.flush()
	file.close()
	return true


func _read_snapshot(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_warning("SaveManager: corrupt snapshot %s (line %d): %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data as Dictionary
	if int(data.get("save_format", 0)) != SAVE_FORMAT:
		return {}
	return data
