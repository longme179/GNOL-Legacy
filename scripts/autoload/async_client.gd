extends Node
## AsyncClient — Cloudflare Workers + D1 REST client with offline fallback (Autoload #7).

signal daily_seed_received(seed_string: String, is_offline_fallback: bool)
signal daily_challenge_received(payload: Dictionary, is_offline_fallback: bool)
signal player_registered(ok: bool, response: Dictionary)
signal run_submitted(ok: bool, response: Dictionary)
signal leaderboard_received(category: String, entries: Array)
signal hideout_received(share_code: String, snapshot: Dictionary)
signal hideout_published(ok: bool, share_code: String)
signal hideout_commended(ok: bool, share_code: String, newly_commended: bool, count: int)
signal offline_queue_flushed(flushed_count: int, remaining_count: int)

const MAX_PAYLOAD_BYTES: int = AsyncClientHelper.MAX_BLOB_BYTES
const REQUEST_TIMEOUT_SEC: float = 8.0

var base_url: String = ""
var player_id: String = ""
var device_token: String = ""
var recovery_code: String = ""
var share_code: String = ""
var last_daily_payload: Dictionary = {}
var last_leaderboard_error: String = ""
var last_hideout_error: String = ""
var last_commend_error: String = ""
var offline_queue: Array[Dictionary] = []
var _flushing_queue: bool = false
var _flush_success_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reload_identity_from_disk()
	offline_queue = AsyncClientHelper.load_offline_queue()


func configure_endpoint(endpoint_url: String) -> void: base_url = endpoint_url.strip_edges().rstrip("/")
func get_offline_daily_seed() -> String: return "GNOL-DAILY-%s" % Time.get_date_string_from_system(true)
func get_identity_summary() -> Dictionary:
	return {"player_id": player_id, "device_token": device_token, "recovery_code": recovery_code, "share_code": share_code}


func fetch_daily_seed() -> void:
	if base_url.is_empty(): _emit_offline_daily(); return
	_send_json_request(HTTPClient.Method.METHOD_GET, "/api/v1/daily", {}, &"daily_seed", {})


func register_player(display_name: String = "Archivist", title_id: String = "TITLE_NOVICE_ARCHIVIST", showcase: Dictionary = {}, claim_recovery_code: String = "") -> void:
	var body: Dictionary = AsyncClientHelper.build_register_body(player_id, display_name, title_id, showcase, claim_recovery_code)
	if not AsyncClientHelper.check_payload_budget(body): player_registered.emit(false, {"error": "payload_too_large"}); return
	if base_url.is_empty():
		if body.has("claim_recovery_code"): player_registered.emit(false, {"error": "OFFLINE_RECOVERY_REQUIRES_NETWORK"}); return
		AsyncClientHelper.enqueue_item(offline_queue, "POST", "/api/v1/players/register", body, &"register", _flushing_queue)
		player_registered.emit(false, {"queued_offline": true}); return
	_send_json_request(HTTPClient.Method.METHOD_POST, "/api/v1/players/register", body, &"register", {})


func submit_run(payload: Dictionary) -> void:
	if not AsyncClientHelper.check_payload_budget(payload): run_submitted.emit(false, {"error": "payload_too_large"}); return
	if base_url.is_empty():
		AsyncClientHelper.enqueue_item(offline_queue, "POST", "/api/v1/runs/submit", payload, &"submit_run", _flushing_queue)
		run_submitted.emit(false, {"queued_offline": true}); return
	_send_json_request(HTTPClient.Method.METHOD_POST, "/api/v1/runs/submit", payload, &"submit_run", {})


func fetch_leaderboard(category: String = "DAILY_SEED", seed_date: String = "", limit: int = 50) -> void:
	if base_url.is_empty(): last_leaderboard_error = "OFFLINE"; leaderboard_received.emit(category, []); return
	last_leaderboard_error = ""
	var path: String = "/api/v1/leaderboard?category=%s&limit=%d" % [category.uri_encode(), clampi(limit, 1, 100)]
	if not seed_date.strip_edges().is_empty(): path += "&seed_date=%s" % seed_date.strip_edges().uri_encode()
	_send_json_request(HTTPClient.Method.METHOD_GET, path, {}, &"leaderboard", {"category": category})


func fetch_hideout(p_share_code: String) -> void:
	var norm_code: String = p_share_code.strip_edges().to_upper()
	if base_url.is_empty(): last_hideout_error = "OFFLINE"; hideout_received.emit(norm_code, {}); return
	if norm_code.is_empty(): last_hideout_error = "INVALID_SHARE_CODE"; hideout_received.emit(norm_code, {}); return
	last_hideout_error = ""
	_send_json_request(HTTPClient.Method.METHOD_GET, "/api/v1/hideout/%s" % norm_code.uri_encode(), {}, &"fetch_hideout", {"share_code": norm_code})


func publish_hideout(snapshot: Dictionary) -> void:
	if not AsyncClientHelper.check_payload_budget(snapshot): hideout_published.emit(false, ""); return
	if base_url.is_empty():
		AsyncClientHelper.enqueue_item(offline_queue, "PUT", "/api/v1/hideout", snapshot, &"publish_hideout", _flushing_queue)
		hideout_published.emit(false, ""); return
	_send_json_request(HTTPClient.Method.METHOD_PUT, "/api/v1/hideout", snapshot, &"publish_hideout", {})


func commend_hideout(p_share_code: String, emote_tag: String = "COZY_TEA") -> void:
	var norm_code: String = p_share_code.strip_edges().to_upper()
	var norm_emote: String = AsyncClientHelper.normalize_emote_tag(emote_tag)
	if norm_code.is_empty(): last_commend_error = "INVALID_SHARE_CODE"; hideout_commended.emit(false, norm_code, false, 0); return
	if not share_code.is_empty() and norm_code == share_code: last_commend_error = "CANNOT_COMMEND_OWN_HIDEOUT"; hideout_commended.emit(false, norm_code, false, 0); return
	if AsyncClientHelper.has_commended_today(norm_code): last_commend_error = "ALREADY_COMMENDED_TODAY"; hideout_commended.emit(false, norm_code, false, 0); return
	var path: String = "/api/v1/hideout/%s/commend" % norm_code.uri_encode()
	var body: Dictionary = AsyncClientHelper.build_commend_body(player_id, norm_emote)
	if base_url.is_empty():
		AsyncClientHelper.record_commendation_today(norm_code, norm_emote)
		if not _has_queued_commend(path):
			AsyncClientHelper.enqueue_item(offline_queue, "POST", path, body, &"commend", _flushing_queue)
		last_commend_error = "OFFLINE_QUEUED"; hideout_commended.emit(false, norm_code, false, 0); return
	last_commend_error = ""
	_send_json_request(HTTPClient.Method.METHOD_POST, path, body, &"commend", {"share_code": norm_code, "emote_tag": norm_emote})


func flush_offline_queue() -> int:
	if _flushing_queue: return 0
	if base_url.is_empty() or offline_queue.is_empty(): offline_queue_flushed.emit(0, offline_queue.size()); return 0
	_flushing_queue = true; _flush_success_count = 0
	var initial_size: int = offline_queue.size()
	_dispatch_next_queued_item()
	return initial_size


func _dispatch_next_queued_item() -> void:
	if base_url.is_empty() or offline_queue.is_empty():
		_flushing_queue = false; offline_queue_flushed.emit(_flush_success_count, offline_queue.size()); return
	var entry: Dictionary = offline_queue[0]
	var method: HTTPClient.Method = HTTPClient.Method.METHOD_PUT if str(entry.get("method", "POST")).to_upper() == "PUT" else HTTPClient.Method.METHOD_POST
	var path: String = str(entry.get("path", ""))
	var tag: StringName = StringName(str(entry.get("tag", AsyncClientHelper.infer_tag_from_path(path))))
	_send_json_request(method, path, entry.get("payload", {}) as Dictionary, tag, {"from_flush": true, "share_code": AsyncClientHelper.infer_share_code_from_path(path)})


func _send_json_request(method: HTTPClient.Method, path: String, body_dict: Dictionary, tag: StringName, meta: Dictionary) -> void:
	var req: HTTPRequest = HTTPRequest.new()
	req.timeout = REQUEST_TIMEOUT_SEC
	add_child(req)
	req.request_completed.connect(_on_request_completed.bind(req, tag, path, method, body_dict, meta))
	var body_str: String = "" if method == HTTPClient.Method.METHOD_GET else JSON.stringify(body_dict)
	if req.request(base_url + path, AsyncClientHelper.build_headers(player_id, device_token), method, body_str) != OK:
		req.queue_free()
		_handle_failure(HTTPRequest.RESULT_CANT_CONNECT, 0, "", tag, path, method, body_dict, meta)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, req: HTTPRequest, tag: StringName, path: String, method: HTTPClient.Method, req_body: Dictionary, meta: Dictionary) -> void:
	req.queue_free()
	var body_text: String = body.get_string_from_utf8()
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_handle_failure(result, response_code, body_text, tag, path, method, req_body, meta); return
	_apply_success(tag, AsyncClientHelper.parse_json_object(body_text), req_body, meta)
	if bool(meta.get("from_flush", false)):
		if not offline_queue.is_empty(): offline_queue.pop_front(); AsyncClientHelper.save_offline_queue(offline_queue)
		_flush_success_count += 1; _dispatch_next_queued_item()


func _apply_success(tag: StringName, parsed: Dictionary, req_body: Dictionary, meta: Dictionary) -> void:
	match tag:
		&"daily_seed":
			last_daily_payload = AsyncClientHelper.normalize_daily_payload(parsed, Time.get_date_string_from_system(true), false)
			daily_seed_received.emit(str(last_daily_payload["seed_string"]), false)
			daily_challenge_received.emit(last_daily_payload.duplicate(true), false)
		&"register":
			AsyncClientHelper.apply_register_response(self, parsed, req_body)
			player_registered.emit(true, parsed)
		&"submit_run": run_submitted.emit(true, parsed)
		&"leaderboard":
			last_leaderboard_error = ""
			var entries: Variant = parsed.get("entries", [])
			leaderboard_received.emit(str(meta.get("category", "DAILY_SEED")), entries as Array if entries is Array else [])
		&"fetch_hideout":
			last_hideout_error = ""
			hideout_received.emit(str(meta.get("share_code", "")), parsed)
		&"publish_hideout":
			var sc: String = str(parsed.get("share_code", ""))
			if not sc.is_empty(): share_code = sc; AsyncClientHelper.save_identity(get_identity_summary())
			hideout_published.emit(true, sc)
		&"commend":
			last_commend_error = ""
			var sc: String = str(parsed.get("share_code", meta.get("share_code", "")))
			var emote_used: String = str(parsed.get("emote_tag", req_body.get("emote_tag", "COZY_TEA")))
			AsyncClientHelper.record_commendation_today(sc, emote_used, str(parsed.get("commended_utc_date", "")))
			hideout_commended.emit(true, sc, bool(parsed.get("newly_commended", false)), int(parsed.get("commendations_count", 0)))


func _handle_failure(result: int, response_code: int, body_text: String, tag: StringName, path: String, method: HTTPClient.Method, req_body: Dictionary, meta: Dictionary) -> void:
	var err_resp: Dictionary = AsyncClientHelper.parse_json_object(body_text)
	err_resp["http_status"] = response_code
	var is_recovery_claim: bool = req_body.has("claim_recovery_code")
	var retryable: bool = not is_recovery_claim and AsyncClientHelper.should_requeue_failure(result, response_code, method)
	var from_flush: bool = bool(meta.get("from_flush", false))
	err_resp["queued_offline"] = retryable
	if not from_flush and retryable:
		if tag != &"commend" or not _has_queued_commend(path):
			AsyncClientHelper.enqueue_item(offline_queue, "PUT" if method == HTTPClient.Method.METHOD_PUT else "POST", path, req_body, tag, _flushing_queue)
	var err_code: String = str(err_resp.get("error", "NETWORK_ERROR"))
	if tag == &"commend" and not from_flush and retryable:
		var sc: String = str(meta.get("share_code", ""))
		AsyncClientHelper.record_commendation_today(sc, str(meta.get("emote_tag", req_body.get("emote_tag", "COZY_TEA"))))
		err_code = "OFFLINE_QUEUED"
	match tag:
		&"daily_seed": _emit_offline_daily()
		&"register": player_registered.emit(false, err_resp)
		&"submit_run": run_submitted.emit(false, err_resp)
		&"leaderboard": last_leaderboard_error = err_code; leaderboard_received.emit(str(meta.get("category", "DAILY_SEED")), [])
		&"fetch_hideout": last_hideout_error = err_code; hideout_received.emit(str(meta.get("share_code", "")), {})
		&"publish_hideout": hideout_published.emit(false, "")
		&"commend": last_commend_error = err_code; hideout_commended.emit(false, str(meta.get("share_code", "")), false, 0)
	if from_flush:
		if not retryable and not offline_queue.is_empty():
			offline_queue.pop_front(); AsyncClientHelper.save_offline_queue(offline_queue); _dispatch_next_queued_item()
		else:
			_flushing_queue = false; offline_queue_flushed.emit(_flush_success_count, offline_queue.size())


func _emit_offline_daily() -> void:
	last_daily_payload = AsyncClientHelper.build_offline_daily_payload(Time.get_date_string_from_system(true))
	daily_seed_received.emit(str(last_daily_payload["seed_string"]), true)
	daily_challenge_received.emit(last_daily_payload.duplicate(true), true)


func _reload_identity_from_disk() -> void:
	var id_dict: Dictionary = AsyncClientHelper.load_or_create_identity()
	player_id = str(id_dict.get("player_id", "")); device_token = str(id_dict.get("device_token", ""))
	recovery_code = str(id_dict.get("recovery_code", "")); share_code = str(id_dict.get("share_code", ""))


func _has_queued_commend(path: String) -> bool:
	for entry: Dictionary in offline_queue:
		if str(entry.get("tag", "")) == "commend" and str(entry.get("path", "")) == path: return true
	return false
