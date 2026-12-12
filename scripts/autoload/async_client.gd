extends Node
## AsyncClient — Cloudflare Workers + D1 REST client with offline fallback (Autoload #7).
##
## Game never blocks on network calls:
## - Single-player exploration, tactical combat, and hideout building work 100% offline.
## - When base_url is unconfigured or offline, fetch_daily_seed() falls back to UTC date seed
##   ("GNOL-DAILY-YYYY-MM-DD") and write payloads queue to user://saves/async_queue.json (< 4 KB).

signal daily_seed_received(seed_string: String, is_offline_fallback: bool)
signal run_submitted(ok: bool, response: Dictionary)
signal leaderboard_received(category: String, entries: Array)
signal hideout_received(share_code: String, snapshot: Dictionary)
signal hideout_published(ok: bool, share_code: String)

const IDENTITY_PATH: String = "user://saves/player_identity.json"
const OFFLINE_QUEUE_PATH: String = "user://saves/async_queue.json"
const MAX_PAYLOAD_BYTES: int = 4096
const MAX_QUEUE_ENTRIES: int = 16
const REQUEST_TIMEOUT_SEC: float = 8.0

var base_url: String = ""
var player_id: String = ""
var device_token: String = ""
var offline_queue: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_or_create_identity()
	_load_offline_queue()


func configure_endpoint(endpoint_url: String) -> void:
	base_url = endpoint_url.rstrip("/")


func get_offline_daily_seed() -> String:
	var utc_date: String = Time.get_date_string_from_system(true)
	return "GNOL-DAILY-%s" % utc_date


func fetch_daily_seed() -> void:
	if base_url.is_empty():
		daily_seed_received.emit(get_offline_daily_seed(), true)
		return
	_send_json_request(HTTPClient.Method.METHOD_GET, "/api/v1/daily", {}, &"daily_seed", {})


func register_player(display_name: String = "Archivist") -> void:
	var body: Dictionary = {
		"player_id": player_id,
		"display_name": display_name.left(24),
	}
	if base_url.is_empty():
		_enqueue_offline("POST", "/api/v1/players/register", body)
		return
	_send_json_request(HTTPClient.Method.METHOD_POST, "/api/v1/players/register", body, &"register", {})


func submit_run(payload: Dictionary) -> void:
	if not _check_payload_budget(payload):
		run_submitted.emit(false, {"error": "payload_too_large"})
		return
	if base_url.is_empty():
		_enqueue_offline("POST", "/api/v1/runs/submit", payload)
		run_submitted.emit(false, {"queued_offline": true})
		return
	_send_json_request(HTTPClient.Method.METHOD_POST, "/api/v1/runs/submit", payload, &"submit_run", {})


func fetch_leaderboard(category: String = "DAILY_SEED") -> void:
	var clean_cat: String = category.uri_encode()
	if base_url.is_empty():
		leaderboard_received.emit(category, [])
		return
	var path: String = "/api/v1/leaderboard?category=%s" % clean_cat
	_send_json_request(HTTPClient.Method.METHOD_GET, path, {}, &"leaderboard", {"category": category})


func fetch_hideout(share_code: String) -> void:
	var clean_code: String = share_code.strip_edges().uri_encode()
	if base_url.is_empty() or clean_code.is_empty():
		hideout_received.emit(share_code, {})
		return
	var path: String = "/api/v1/hideout/%s" % clean_code
	_send_json_request(HTTPClient.Method.METHOD_GET, path, {}, &"fetch_hideout", {"share_code": share_code})


func publish_hideout(snapshot: Dictionary) -> void:
	if not _check_payload_budget(snapshot):
		hideout_published.emit(false, "")
		return
	if base_url.is_empty():
		_enqueue_offline("PUT", "/api/v1/hideout", snapshot)
		hideout_published.emit(false, "")
		return
	_send_json_request(HTTPClient.Method.METHOD_PUT, "/api/v1/hideout", snapshot, &"publish_hideout", {})


func commend_hideout(share_code: String) -> void:
	var clean_code: String = share_code.strip_edges().uri_encode()
	if base_url.is_empty() or clean_code.is_empty():
		return
	var path: String = "/api/v1/hideout/%s/commend" % clean_code
	_send_json_request(HTTPClient.Method.METHOD_POST, path, {"player_id": player_id}, &"commend", {})


func _check_payload_budget(payload: Dictionary) -> bool:
	var raw_len: int = JSON.stringify(payload).to_utf8_buffer().size()
	if raw_len > MAX_PAYLOAD_BYTES:
		push_warning("AsyncClient: payload (%d B) exceeds 4096 B D1 budget." % raw_len)
		return false
	return true


func _build_headers() -> PackedStringArray:
	return PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"X-Player-Id: %s" % player_id,
		"Authorization: Bearer %s" % device_token,
	])


func _send_json_request(
	method: HTTPClient.Method,
	path: String,
	body_dict: Dictionary,
	tag: StringName,
	meta: Dictionary
) -> void:
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = REQUEST_TIMEOUT_SEC
	add_child(req)
	req.request_completed.connect(_on_request_completed.bind(req, tag, path, method, body_dict, meta))
	var body_str: String = "" if method == HTTPClient.Method.METHOD_GET else JSON.stringify(body_dict)
	var err: Error = req.request(base_url + path, _build_headers(), method, body_str)
	if err != OK:
		req.queue_free()
		_handle_failure(tag, path, method, body_dict, meta)


func _on_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	req: HTTPRequest,
	tag: StringName,
	path: String,
	method: HTTPClient.Method,
	req_body: Dictionary,
	meta: Dictionary
) -> void:
	req.queue_free()
	var ok_http: bool = result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300
	if not ok_http:
		_handle_failure(tag, path, method, req_body, meta)
		return
	var parsed: Dictionary = _parse_json_object(body.get_string_from_utf8())
	match tag:
		&"daily_seed":
			var seed_val: String = str(parsed.get("seed_string", parsed.get("seed", get_offline_daily_seed())))
			daily_seed_received.emit(seed_val, false)
		&"submit_run":
			run_submitted.emit(true, parsed)
		&"leaderboard":
			var entries: Variant = parsed.get("entries", [])
			var arr: Array = entries as Array if entries is Array else []
			leaderboard_received.emit(str(meta.get("category", "DAILY_SEED")), arr)
		&"fetch_hideout":
			hideout_received.emit(str(meta.get("share_code", "")), parsed)
		&"publish_hideout":
			hideout_published.emit(true, str(parsed.get("share_code", "")))


func _handle_failure(
	tag: StringName,
	path: String,
	method: HTTPClient.Method,
	req_body: Dictionary,
	meta: Dictionary
) -> void:
	if method == HTTPClient.Method.METHOD_POST or method == HTTPClient.Method.METHOD_PUT:
		var verb: String = "PUT" if method == HTTPClient.Method.METHOD_PUT else "POST"
		_enqueue_offline(verb, path, req_body)
	match tag:
		&"daily_seed":
			daily_seed_received.emit(get_offline_daily_seed(), true)
		&"submit_run":
			run_submitted.emit(false, {"queued_offline": true})
		&"leaderboard":
			leaderboard_received.emit(str(meta.get("category", "DAILY_SEED")), [])
		&"fetch_hideout":
			hideout_received.emit(str(meta.get("share_code", "")), {})
		&"publish_hideout":
			hideout_published.emit(false, "")


func _parse_json_object(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var json: JSON = JSON.new()
	if json.parse(text) == OK and json.data is Dictionary:
		return json.data as Dictionary
	return {}


func _load_or_create_identity() -> void:
	if FileAccess.file_exists(IDENTITY_PATH):
		var saved: Dictionary = _parse_json_object(FileAccess.get_file_as_string(IDENTITY_PATH))
		player_id = str(saved.get("player_id", ""))
		device_token = str(saved.get("device_token", ""))
	if player_id.is_empty() or device_token.is_empty():
		var crypto: Crypto = Crypto.new()
		player_id = "plr_" + crypto.generate_random_bytes(8).hex_encode()
		device_token = crypto.generate_random_bytes(24).hex_encode()
		var file: FileAccess = FileAccess.open(IDENTITY_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"player_id": player_id, "device_token": device_token}, "\t"))
			file.close()


func _enqueue_offline(verb: String, path: String, payload: Dictionary) -> void:
	if offline_queue.size() >= MAX_QUEUE_ENTRIES:
		offline_queue.pop_front()
	offline_queue.append({
		"method": verb,
		"path": path,
		"payload": payload,
		"queued_unix": int(Time.get_unix_time_from_system()),
	})
	var file: FileAccess = FileAccess.open(OFFLINE_QUEUE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"items": offline_queue}, "\t"))
		file.close()


func _load_offline_queue() -> void:
	if not FileAccess.file_exists(OFFLINE_QUEUE_PATH):
		return
	var data: Dictionary = _parse_json_object(FileAccess.get_file_as_string(OFFLINE_QUEUE_PATH))
	var items: Variant = data.get("items", [])
	if items is Array:
		for entry: Variant in items as Array:
			if entry is Dictionary:
				offline_queue.append(entry as Dictionary)
