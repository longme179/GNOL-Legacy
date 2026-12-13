class_name AsyncVisitorController
extends Node
## AsyncVisitorController — cross-scene Hideout Visit bridge, read-only layout loader & 1/day Cozy Commendation (P3-T6).

signal visit_state_changed(visiting: bool, info: Dictionary)
signal visit_status_changed(text: String)
signal commend_finished(ok: bool, share_code: String, emote_tag: String, count: int, newly_commended: bool)
signal hideout_published(ok: bool, share_code: String)

const SAMPLE_SHARE_CODE: String = "GNOL-ARCH-0001"
const PERSONAL_HIDEOUT_SCENE: String = "res://scenes/main/personal_hideout.tscn"
const GALLERY_SCENE: String = "res://scenes/main/hall_of_fame_gallery.tscn"
const VALID_EMOTES: Array[String] = AsyncClientHelper.VALID_EMOTES

static var _pending_visit: Dictionary = {}

var is_visiting: bool = false
var active_share_code: String = ""
var return_scene_path: String = ""
var is_offline_sample: bool = false
var host_info: Dictionary = {}
var selected_emote_idx: int = 0

var _hideout: Node = null
var _grid_manager: HideoutGridManager = null
var _registry: ResourceRegistry = null
var _visit_hud: CanvasLayer = null
var _async_wired: bool = false
var _last_status: String = ""


static func queue_visit(share_code_val: String, snapshot: Dictionary = {}, return_scene: String = GALLERY_SCENE) -> void:
	var code: String = share_code_val.strip_edges().to_upper()
	_pending_visit = {"share_code": code if not code.is_empty() else SAMPLE_SHARE_CODE, "snapshot": snapshot.duplicate(true), "return_scene": return_scene}


static func queue_visit_and_enter(ctx: Node, share_code_val: String, snapshot: Dictionary = {}, return_scene: String = GALLERY_SCENE) -> void:
	var code: String = share_code_val.strip_edges().to_upper()
	if code.is_empty(): code = SAMPLE_SHARE_CODE
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		var cur: Node = ctx.get_tree().current_scene
		if cur != null and cur.has_method("enter_visit_mode"):
			cur.call("enter_visit_mode", code, snapshot, return_scene)
			return
		queue_visit(code, snapshot, return_scene)
		ctx.get_tree().call_deferred("change_scene_to_file", PERSONAL_HIDEOUT_SCENE)
	else:
		queue_visit(code, snapshot, return_scene)


func setup(hideout: Node, mgr: HideoutGridManager, reg: ResourceRegistry, hud: CanvasLayer) -> void:
	_hideout = hideout; _grid_manager = mgr; _registry = reg; _visit_hud = hud
	if _visit_hud != null and _visit_hud.has_method("bind_controller"):
		_visit_hud.call("bind_controller", self)
	_wire_async_signals()


func try_boot_pending_visit() -> bool:
	if _pending_visit.is_empty(): return false
	var pv: Dictionary = _pending_visit.duplicate(true)
	_pending_visit.clear()
	enter_visit_mode(str(pv.get("share_code", SAMPLE_SHARE_CODE)), pv.get("snapshot", {}) as Dictionary, str(pv.get("return_scene", "")))
	return true


func enter_visit_mode(share_code_val: String, snapshot: Dictionary = {}, return_scene: String = "") -> void:
	_wire_async_signals()
	if _hideout != null and _hideout.has_method("exit_build_mode"):
		var gs: Node = HideoutPropBuilder.al(self, "GameState")
		if gs != null and int(gs.get("current_mode")) == 2: _hideout.call("exit_build_mode")
	var code: String = share_code_val.strip_edges().to_upper()
	if code.is_empty(): code = SAMPLE_SHARE_CODE
	if not return_scene.is_empty(): return_scene_path = return_scene
	if not snapshot.is_empty():
		_apply_snapshot(code, snapshot, false); return
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	var url: String = str(ac.get("base_url")).strip_edges() if ac != null else ""
	if code == SAMPLE_SHARE_CODE:
		_apply_snapshot(code, _load_default_snapshot(), true, HideoutPropBuilder.t(self, &"VISIT_STATUS_OFFLINE_SAMPLE", {"code": code}))
		return
	if ac == null or url.is_empty():
		_apply_snapshot(SAMPLE_SHARE_CODE, _load_default_snapshot(), true, HideoutPropBuilder.t(self, &"VISIT_ERR_OFFLINE"))
		return
	_set_status(HideoutPropBuilder.t(self, &"VISIT_STATUS_LOADING", {"code": code}))
	ac.call("fetch_hideout", code)


func exit_visit_mode(navigate_back: bool = false) -> void:
	is_visiting = false; active_share_code = ""; is_offline_sample = false; host_info.clear()
	if _visit_hud != null and _visit_hud.has_method("hide_visit_hud"): _visit_hud.call("hide_visit_hud")
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null: bus.emit_signal(&"hideout_visit_changed", false, "")
	visit_state_changed.emit(false, {})
	if navigate_back and not return_scene_path.is_empty() and return_scene_path != PERSONAL_HIDEOUT_SCENE and is_inside_tree() and get_tree() != null:
		var target: String = return_scene_path; return_scene_path = ""
		get_tree().call_deferred("change_scene_to_file", target)
		return
	return_scene_path = ""
	if _hideout != null and _hideout.has_method("reload_own_hideout"): _hideout.call("reload_own_hideout")


func select_emote(idx: int) -> String:
	selected_emote_idx = clampi(idx, 0, VALID_EMOTES.size() - 1)
	if _visit_hud != null and _visit_hud.has_method("refresh_visit_hud"): _visit_hud.call("refresh_visit_hud")
	return get_selected_emote()


func get_selected_emote() -> String: return VALID_EMOTES[clampi(selected_emote_idx, 0, VALID_EMOTES.size() - 1)]


func send_commendation(emote_override: String = "") -> bool:
	var emote_tag: String = AsyncClientHelper.normalize_emote_tag(emote_override) if not emote_override.is_empty() else get_selected_emote()
	var cur_count: int = int(host_info.get("commendations_count", 0))
	if not is_visiting or active_share_code.is_empty():
		commend_finished.emit(false, active_share_code, emote_tag, cur_count, false); return false
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	var own_pid: String = str(ac.get("player_id")) if ac != null else ""
	var own_code: String = str(ac.get("share_code")) if ac != null else ""
	if (not own_pid.is_empty() and own_pid == str(host_info.get("player_id", ""))) or (not own_code.is_empty() and own_code == active_share_code):
		_set_status(HideoutPropBuilder.t(self, &"VISIT_ERR_OWN_HIDEOUT"))
		commend_finished.emit(false, active_share_code, emote_tag, cur_count, false); return false
	if AsyncClientHelper.has_commended_today(active_share_code):
		_set_status(HideoutPropBuilder.t(self, &"VISIT_ERR_COMMEND_ALREADY_TODAY"))
		commend_finished.emit(false, active_share_code, emote_tag, cur_count, false); return false
	var url: String = str(ac.get("base_url")).strip_edges() if ac != null else ""
	if is_offline_sample or ac == null or url.is_empty():
		AsyncClientHelper.record_commendation_today(active_share_code, emote_tag)
		var next_cnt: int = cur_count + 1
		host_info["commendations_count"] = next_cnt
		var em_lbl: String = HideoutPropBuilder.t(self, StringName("VISIT_EMOTE_" + emote_tag))
		_set_status(HideoutPropBuilder.t(self, &"VISIT_STATUS_COMMEND_OK", {"emote": em_lbl, "code": active_share_code, "count": next_cnt}))
		if _visit_hud != null and _visit_hud.has_method("refresh_visit_hud"): _visit_hud.call("refresh_visit_hud")
		var bus: Node = HideoutPropBuilder.al(self, "EventBus")
		if bus != null: bus.emit_signal(&"hideout_commendation_sent", active_share_code, emote_tag, next_cnt)
		commend_finished.emit(true, active_share_code, emote_tag, next_cnt, true); return true
	ac.call("commend_hideout", active_share_code, emote_tag)
	return true


func publish_own_hideout() -> bool:
	_wire_async_signals()
	if is_visiting:
		notify_readonly_blocked(&"VISIT_ERR_BUILD_BLOCKED"); hideout_published.emit(false, ""); return false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	if _grid_manager == null or ac == null:
		hideout_published.emit(false, ""); return false
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, _registry)
	var pid: String = str(ac.get("player_id")).strip_edges()
	if not pid.is_empty(): showcase["player_id"] = pid
	_grid_manager.owner_showcase = showcase
	var d1_put: Dictionary = HideoutSerializer.serialize_for_d1_put(_grid_manager, showcase, _registry)
	var budget: Dictionary = HideoutSerializer.verify_byte_budget(d1_put)
	if not bool(budget.get("ok", false)):
		hideout_published.emit(false, ""); return false
	ac.call("publish_hideout", d1_put)
	return true


func notify_readonly_blocked(key: StringName = &"VISIT_ERR_BUILD_BLOCKED") -> void:
	_set_status(HideoutPropBuilder.t(self, key))


func get_last_status() -> String: return _last_status


func _apply_snapshot(code: String, snap: Dictionary, offline: bool, custom_status: String = "") -> void:
	is_visiting = true; active_share_code = code; is_offline_sample = offline
	var sc_norm: Dictionary = HallOfFameStatueBuilder.normalize_showcase({"showcase": snap.get("owner_showcase", {})})
	var gw: int = clampi(int(snap.get("grid_width", _extract_dim(snap.get("grid_size", [12, 12]), 0))), 8, 24)
	var gh: int = clampi(int(snap.get("grid_height", _extract_dim(snap.get("grid_size", [12, 12]), 1))), 8, 24)
	var hname: String = str(snap.get("hideout_name", HideoutSerializer.DEFAULT_HIDEOUT_NAME)).strip_edges()
	var raw_cnt: int = int(snap.get("commendations_count", (snap.get("owner_showcase", {}) as Dictionary).get("commendations_count", 0)))
	host_info = {
		"share_code": code, "player_id": str(snap.get("player_id", sc_norm.get("player_id", ""))),
		"display_name": str(snap.get("display_name", sc_norm.get("display_name", "Archivist"))),
		"title_key": str(snap.get("title_id", sc_norm.get("title_key", "TITLE_NOVICE_ARCHIVIST"))),
		"title_frame_id": str(sc_norm.get("title_frame_id", TitleFrameBadge.DEFAULT_FRAME_ID)),
		"hideout_name": hname if not hname.is_empty() else HideoutSerializer.DEFAULT_HIDEOUT_NAME,
		"grid_width": gw, "grid_height": gh, "commendations_count": maxi(0, raw_cnt), "is_offline": offline,
	}
	if _hideout != null and _hideout.has_method("apply_visited_layout"): _hideout.call("apply_visited_layout", snap)
	if _visit_hud != null and _visit_hud.has_method("show_visit_hud"): _visit_hud.call("show_visit_hud", host_info)
	var msg: String = custom_status if not custom_status.is_empty() else HideoutPropBuilder.t(self, &"VISIT_STATUS_LIVE_LOADED", {"hideout": host_info["hideout_name"], "code": code})
	_set_status(msg)
	var bus: Node = HideoutPropBuilder.al(self, "EventBus")
	if bus != null: bus.emit_signal(&"hideout_visit_changed", true, code)
	visit_state_changed.emit(true, host_info.duplicate(true))


func _on_hideout_received(p_code: String, snap: Dictionary) -> void:
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	if snap.is_empty():
		var err: String = str(ac.get("last_hideout_error")) if ac != null else "HIDEOUT_NOT_FOUND"
		var msg: String = HideoutPropBuilder.t(self, &"VISIT_ERR_INVALID_CODE", {"code": p_code}) if err == "INVALID_SHARE_CODE" else (HideoutPropBuilder.t(self, &"VISIT_ERR_NOT_FOUND", {"code": p_code}) if err == "HIDEOUT_NOT_FOUND" else HideoutPropBuilder.t(self, &"VISIT_ERR_NETWORK", {"error": err}))
		_set_status(msg); return
	_apply_snapshot(str(snap.get("share_code", p_code)).to_upper(), snap, false)


func _on_hideout_commended(ok: bool, p_code: String, newly_commended: bool, count: int) -> void:
	if not is_visiting or p_code != active_share_code: return
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	var emote_tag: String = get_selected_emote()
	var em_lbl: String = HideoutPropBuilder.t(self, StringName("VISIT_EMOTE_" + emote_tag))
	if ok:
		host_info["commendations_count"] = count
		var msg: String = HideoutPropBuilder.t(self, &"VISIT_STATUS_COMMEND_OK", {"emote": em_lbl, "code": p_code, "count": count}) if newly_commended else HideoutPropBuilder.t(self, &"VISIT_ERR_COMMEND_ALREADY_TODAY")
		_set_status(msg)
		if _visit_hud != null and _visit_hud.has_method("refresh_visit_hud"): _visit_hud.call("refresh_visit_hud")
		if newly_commended:
			var bus: Node = HideoutPropBuilder.al(self, "EventBus")
			if bus != null: bus.emit_signal(&"hideout_commendation_sent", p_code, emote_tag, count)
		commend_finished.emit(true, p_code, emote_tag, count, newly_commended)
	else:
		var err: String = str(ac.get("last_commend_error")) if ac != null else "NETWORK_ERROR"
		var msg: String = HideoutPropBuilder.t(self, &"VISIT_ERR_OWN_HIDEOUT") if err == "CANNOT_COMMEND_OWN_HIDEOUT" else (HideoutPropBuilder.t(self, &"VISIT_ERR_COMMEND_ALREADY_TODAY") if err == "ALREADY_COMMENDED_TODAY" else (HideoutPropBuilder.t(self, &"VISIT_STATUS_COMMEND_QUEUED", {"emote": em_lbl, "code": p_code}) if err == "OFFLINE_QUEUED" else HideoutPropBuilder.t(self, &"VISIT_ERR_NETWORK", {"error": err})))
		_set_status(msg); commend_finished.emit(false, p_code, emote_tag, int(host_info.get("commendations_count", 0)), false)


func _on_hideout_published(ok: bool, p_code: String) -> void:
	hideout_published.emit(ok, p_code)


func _wire_async_signals() -> void:
	if _async_wired: return
	var ac: Node = HideoutPropBuilder.al(self, "AsyncClient")
	if ac == null: return
	_async_wired = true
	ac.connect(&"hideout_received", _on_hideout_received)
	ac.connect(&"hideout_commended", _on_hideout_commended)
	ac.connect(&"hideout_published", _on_hideout_published)


func _set_status(msg: String) -> void:
	_last_status = msg
	if _visit_hud != null and _visit_hud.has_method("set_status_text"): _visit_hud.call("set_status_text", msg)
	visit_status_changed.emit(msg)


func _load_default_snapshot() -> Dictionary:
	return _registry.get_default_hideout() if _registry != null else HideoutGridIO.read_json_file(HideoutGridManager.DEFAULT_HIDEOUT_PATH)


func _extract_dim(arr: Variant, idx: int) -> int:
	return int((arr as Array)[idx]) if (arr is Array and (arr as Array).size() > idx) else 12
