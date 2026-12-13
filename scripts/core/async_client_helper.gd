class_name AsyncClientHelper
extends RefCounted
## AsyncClientHelper — atomic identity/queue persistence, payload builders & retry logic (P3-T5).

const SAVE_DIR: String = "user://saves"
const IDENTITY_PATH: String = "user://saves/player_identity.json"
const IDENTITY_TMP_PATH: String = "user://saves/player_identity.tmp"
const OFFLINE_QUEUE_PATH: String = "user://saves/async_queue.json"
const OFFLINE_QUEUE_TMP_PATH: String = "user://saves/async_queue.tmp"
const COMMEND_PATH: String = "user://saves/commendations.json"
const COMMEND_TMP_PATH: String = "user://saves/commendations.tmp"
const MAX_BLOB_BYTES: int = 4096
const MAX_QUEUE_ENTRIES: int = 16
const VALID_EMOTES: Array[String] = ["COZY_TEA", "MASTER_TACTICIAN", "FASHION_ICON", "RELIC_CURATOR"]


static func ensure_save_dir() -> bool:
	if DirAccess.dir_exists_absolute(SAVE_DIR): return true
	var err: Error = DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if err != OK:
		push_error("AsyncClientHelper: cannot create %s (error %d)." % [SAVE_DIR, err])
		return false
	return true


static func atomic_write_json(path: String, tmp_path: String, data: Variant) -> bool:
	if not ensure_save_dir(): return false
	var json_text: String = JSON.stringify(data, "\t")
	if not _write_text(tmp_path, json_text): return false
	if DirAccess.rename_absolute(tmp_path, path) != OK:
		if not _write_text(path, json_text): return false
		DirAccess.remove_absolute(tmp_path)
	SaveWebSync.sync_to_idbfs()
	return true


static func _write_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("AsyncClientHelper: cannot open %s (error %d)." % [path, FileAccess.get_open_error()])
		return false
	file.store_string(text); file.flush(); file.close()
	return true


static func parse_json_object(text: String) -> Dictionary:
	if text.is_empty(): return {}
	var json: JSON = JSON.new()
	return (json.data as Dictionary) if (json.parse(text) == OK and json.data is Dictionary) else {}


static func load_or_create_identity() -> Dictionary:
	var saved: Dictionary = parse_json_object(FileAccess.get_file_as_string(IDENTITY_PATH)) if FileAccess.file_exists(IDENTITY_PATH) else {}
	if saved.is_empty() and FileAccess.file_exists(IDENTITY_TMP_PATH):
		saved = parse_json_object(FileAccess.get_file_as_string(IDENTITY_TMP_PATH))
	var pid: String = str(saved.get("player_id", "")).strip_edges()
	var tok: String = str(saved.get("device_token", saved.get("auth_token", ""))).strip_edges()
	var needs_save: bool = pid.is_empty() or tok.length() < 32
	if needs_save:
		var crypto: Crypto = Crypto.new()
		if pid.is_empty(): pid = "plr_" + crypto.generate_random_bytes(8).hex_encode()
		if tok.length() < 32: tok = crypto.generate_random_bytes(32).hex_encode()
	var out: Dictionary = {
		"player_id": pid,
		"device_token": tok,
		"recovery_code": str(saved.get("recovery_code", "")).strip_edges(),
		"share_code": str(saved.get("share_code", "")).strip_edges(),
	}
	if needs_save: save_identity(out)
	return out


static func save_identity(identity: Dictionary) -> bool:
	return atomic_write_json(IDENTITY_PATH, IDENTITY_TMP_PATH, {
		"player_id": str(identity.get("player_id", "")),
		"device_token": str(identity.get("device_token", "")),
		"recovery_code": str(identity.get("recovery_code", "")),
		"share_code": str(identity.get("share_code", "")),
	})


static func load_offline_queue() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var data: Dictionary = parse_json_object(FileAccess.get_file_as_string(OFFLINE_QUEUE_PATH)) if FileAccess.file_exists(OFFLINE_QUEUE_PATH) else {}
	if data.is_empty() and FileAccess.file_exists(OFFLINE_QUEUE_TMP_PATH):
		data = parse_json_object(FileAccess.get_file_as_string(OFFLINE_QUEUE_TMP_PATH))
	var items: Variant = data.get("items", [])
	if items is Array:
		for entry: Variant in items as Array:
			if entry is Dictionary:
				var d: Dictionary = entry as Dictionary
				if d.get("payload") is Dictionary and d.get("path") is String:
					out.append(d.duplicate(true))
	return out


static func save_offline_queue(queue: Array[Dictionary]) -> bool:
	return atomic_write_json(OFFLINE_QUEUE_PATH, OFFLINE_QUEUE_TMP_PATH, {"items": queue})


static func enqueue_item(queue: Array[Dictionary], verb: String, path: String, payload: Dictionary, tag: StringName, preserve_head: bool = false) -> void:
	while queue.size() >= MAX_QUEUE_ENTRIES:
		if preserve_head and queue.size() > 1: queue.remove_at(1)
		else: queue.pop_front()
	queue.append({"method": verb, "path": path, "payload": payload.duplicate(true), "tag": String(tag), "queued_unix": int(Time.get_unix_time_from_system())})
	save_offline_queue(queue)


static func check_payload_budget(payload: Dictionary, max_bytes: int = MAX_BLOB_BYTES) -> bool:
	var raw_len: int = JSON.stringify(payload).to_utf8_buffer().size()
	if raw_len > max_bytes:
		push_warning("AsyncClient: payload (%d B) exceeds %d B D1 budget." % [raw_len, max_bytes])
		return false
	return true


static func build_headers(player_id: String, device_token: String) -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/json", "Accept: application/json",
		"X-Player-Id: %s" % player_id, "Authorization: Bearer %s" % device_token,
	])


static func build_register_body(player_id: String, display_name: String, title_id: String, showcase: Dictionary, claim_recovery_code: String) -> Dictionary:
	var clean_name: String = display_name.strip_edges().left(24)
	if clean_name.length() < 2: clean_name = "Archivist"
	var clean_title: String = title_id.strip_edges().left(64)
	if clean_title.is_empty(): clean_title = "TITLE_NOVICE_ARCHIVIST"
	var body: Dictionary = {"player_id": player_id, "display_name": clean_name, "title_id": clean_title, "showcase": showcase.duplicate(true) if not showcase.is_empty() else {}}
	var clean_claim: String = claim_recovery_code.strip_edges()
	if not clean_claim.is_empty(): body["claim_recovery_code"] = clean_claim
	return body


static func build_commend_body(player_id: String, emote_tag: String) -> Dictionary:
	var clean_emote: String = emote_tag.strip_edges()
	return {"voter_player_id": player_id, "emote_tag": clean_emote if not clean_emote.is_empty() else "COZY_TEA"}


static func build_offline_daily_payload(utc_date: String) -> Dictionary:
	return {
		"ok": true, "seed_date": utc_date, "seed_string": "GNOL-DAILY-%s" % utc_date,
		"ruleset_version": "v1.0.0", "modifier_tags": ["CONDUCTIVE_RAIN", "CRACKED_PILLARS"],
		"target_floors": 5, "min_possible_turns": 18, "max_turn_budget": 600, "is_offline_fallback": true,
	}


static func normalize_daily_payload(parsed: Dictionary, utc_date: String, is_offline: bool) -> Dictionary:
	var fb: Dictionary = build_offline_daily_payload(utc_date)
	var mods: Array[String] = []
	var raw_mods: Variant = parsed.get("modifier_tags", fb["modifier_tags"])
	if raw_mods is Array:
		for m: Variant in raw_mods as Array:
			var s: String = str(m).strip_edges()
			if not s.is_empty(): mods.append(s)
	if mods.is_empty(): mods = ["CONDUCTIVE_RAIN", "CRACKED_PILLARS"]
	return {
		"ok": true, "seed_date": str(parsed.get("seed_date", fb["seed_date"])),
		"seed_string": str(parsed.get("seed_string", parsed.get("seed", fb["seed_string"]))),
		"ruleset_version": str(parsed.get("ruleset_version", fb["ruleset_version"])),
		"modifier_tags": mods, "target_floors": maxi(1, int(parsed.get("target_floors", fb["target_floors"]))),
		"min_possible_turns": maxi(1, int(parsed.get("min_possible_turns", fb["min_possible_turns"]))),
		"max_turn_budget": maxi(18, int(parsed.get("max_turn_budget", fb["max_turn_budget"]))),
		"is_offline_fallback": is_offline,
	}


static func apply_register_response(ac: Node, parsed: Dictionary, req_body: Dictionary) -> void:
	var recovered_pid: String = str(parsed.get("player_id", "")).strip_edges()
	if bool(parsed.get("recovered", false)) and not recovered_pid.is_empty():
		ac.set("player_id", recovered_pid)
	if parsed.has("recovery_code") and not str(parsed["recovery_code"]).is_empty():
		ac.set("recovery_code", str(parsed["recovery_code"]))
	if parsed.has("device_token") and not str(parsed["device_token"]).is_empty():
		ac.set("device_token", str(parsed["device_token"]))
	if bool(parsed.get("recovered", false)) and req_body.has("claim_recovery_code"):
		ac.set("recovery_code", str(req_body["claim_recovery_code"]).strip_edges())
	save_identity(ac.call("get_identity_summary") as Dictionary)


static func infer_tag_from_path(path: String) -> String:
	if path.ends_with("/players/register"): return "register"
	if path.ends_with("/runs/submit"): return "submit_run"
	if path.ends_with("/hideout"): return "publish_hideout"
	if path.ends_with("/commend"): return "commend"
	return "submit_run"


static func should_requeue_failure(result: int, response_code: int, method: HTTPClient.Method) -> bool:
	if method != HTTPClient.Method.METHOD_POST and method != HTTPClient.Method.METHOD_PUT: return false
	if response_code >= 400 and response_code < 500 and response_code != 429: return false
	return result != HTTPRequest.RESULT_SUCCESS or response_code == 0 or response_code == 429 or response_code >= 500


static func normalize_emote_tag(emote_tag: String) -> String:
	var clean: String = emote_tag.strip_edges().to_upper()
	return clean if VALID_EMOTES.has(clean) else "COZY_TEA"


static func infer_share_code_from_path(path: String) -> String:
	var parts: PackedStringArray = path.split("/", false)
	for i: int in range(parts.size()):
		if parts[i] == "hideout" and i + 1 < parts.size():
			var candidate: String = parts[i + 1].strip_edges().to_upper()
			if candidate.begins_with("GNOL-"): return candidate
	return ""


static func load_commendation_history() -> Dictionary:
	var data: Dictionary = parse_json_object(FileAccess.get_file_as_string(COMMEND_PATH)) if FileAccess.file_exists(COMMEND_PATH) else {}
	if data.is_empty() and FileAccess.file_exists(COMMEND_TMP_PATH):
		data = parse_json_object(FileAccess.get_file_as_string(COMMEND_TMP_PATH))
	var out: Dictionary = {}
	for k: Variant in data.keys():
		var code: String = str(k).strip_edges().to_upper()
		if not code.is_empty() and data[k] is Dictionary:
			out[code] = (data[k] as Dictionary).duplicate(true)
	return out


static func has_commended_today(share_code_val: String, utc_date: String = "") -> bool:
	var code: String = share_code_val.strip_edges().to_upper()
	if code.is_empty(): return false
	var today: String = utc_date.strip_edges() if not utc_date.strip_edges().is_empty() else Time.get_date_string_from_system(true)
	var hist: Dictionary = load_commendation_history()
	var rec: Variant = hist.get(code, null)
	return rec is Dictionary and str((rec as Dictionary).get("date", "")) == today


static func record_commendation_today(share_code_val: String, emote_tag: String, utc_date: String = "") -> void:
	var code: String = share_code_val.strip_edges().to_upper()
	if code.is_empty(): return
	var today: String = utc_date.strip_edges() if not utc_date.strip_edges().is_empty() else Time.get_date_string_from_system(true)
	var hist: Dictionary = load_commendation_history()
	var now_unix: int = int(Time.get_unix_time_from_system())
	var pruned: Dictionary = {}
	for k: Variant in hist.keys():
		var rec: Dictionary = hist[k] as Dictionary
		var age_sec: int = now_unix - int(rec.get("ts", now_unix))
		if age_sec <= 7 * 86400: pruned[str(k)] = rec
	pruned[code] = {"date": today, "emote": normalize_emote_tag(emote_tag), "ts": now_unix}
	atomic_write_json(COMMEND_PATH, COMMEND_TMP_PATH, pruned)
