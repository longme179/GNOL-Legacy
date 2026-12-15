class_name PhotoModeOverlay
extends CanvasLayer
## PhotoModeOverlay — Offline keyboard-only Photo Mode (KEY_F12 + PauseModal) (P4-T5).

const PHOTO_MODAL_ID: StringName = &"photo_mode"
const ZOOM_MIN: float = 0.55
const ZOOM_MAX: float = 1.60
const ZOOM_STEP: float = 0.10
const PAN_STEP: float = 0.50
const PAN_LIMIT: float = 8.0
const ANGLE_PRESETS: Array[Dictionary] = [
	{"key": &"PHOTO_ANGLE_1", "pitch": -38.0, "yaw": 0.0},
	{"key": &"PHOTO_ANGLE_2", "pitch": -20.0, "yaw": 0.0},
	{"key": &"PHOTO_ANGLE_3", "pitch": -58.0, "yaw": 0.0},
	{"key": &"PHOTO_ANGLE_4", "pitch": -28.0, "yaw": 18.0},
]

var _ui: Dictionary = {}
var _hidden_layers: Array[Dictionary] = []
var _camera_rig: HD2DCameraRig = null
var _pan: Vector3 = Vector3.ZERO
var _zoom: float = 1.0
var _angle_idx: int = 0
var _hints_visible: bool = true
var _capture_seq: int = 0
var _is_capturing: bool = false
var _toast_timer: float = 0.0
var _last_saved_path: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 32
	visible = false
	add_to_group(&"gnol_modals")
	_ui = PhotoModeView.build_ui(self)
	_refresh_labels()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _ui.has("toast_panel"):
			(_ui["toast_panel"] as PanelContainer).visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		if not PhotoModeView.is_text_input_focused(self) and event.is_action_pressed(&"action_photo_mode", false):
			if open_photo_mode():
				ArenaSessionBridge.mark_handled(self)
		return
	if _is_capturing:
		ArenaSessionBridge.mark_handled(self)
		return
	if event.is_action_pressed(&"action_pause", false) or event.is_action_pressed(&"action_photo_mode", false):
		close_photo_mode()
		ArenaSessionBridge.mark_handled(self)
		return
	if event.is_action_pressed(&"target_next", false) or event.is_action_pressed(&"action_filter_inventory", false):
		toggle_hints()
		ArenaSessionBridge.mark_handled(self)
		return
	if event.is_action_pressed(&"action_rotate_furniture", false):
		reset_framing()
		ArenaSessionBridge.mark_handled(self)
		return
	if event.is_action_pressed(&"action_confirm", false) or event.is_action_pressed(&"action_wait", false):
		capture_photo()
		ArenaSessionBridge.mark_handled(self)
		return
	if event.is_action_pressed(&"ui_tab_prev", false) or event.is_action_pressed(&"action_catalog_prev", false):
		step_zoom(-ZOOM_STEP)
		ArenaSessionBridge.mark_handled(self)
		return
	if event.is_action_pressed(&"ui_tab_next", false) or event.is_action_pressed(&"action_catalog_next", false):
		step_zoom(ZOOM_STEP)
		ArenaSessionBridge.mark_handled(self)
		return
	var preset_idx: int = PhotoModeView.read_preset_digit(event)
	if preset_idx >= 0:
		set_angle_preset(preset_idx)
		ArenaSessionBridge.mark_handled(self)
		return
	var step: Vector2i = ArenaSessionBridge.read_cardinal_step(self, event)
	if step != Vector2i.ZERO:
		pan_step(step)
		ArenaSessionBridge.mark_handled(self)


func can_open_photo_mode() -> bool:
	return PhotoModeView.can_open_photo_mode(self)


func open_photo_mode() -> bool:
	if not can_open_photo_mode():
		return false
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null and bool(gs.call("is_paused")):
		var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
		if tm != null and tm.has_method("set_paused"):
			tm.call("set_paused", false)
	_hidden_layers = PhotoModeView.hide_scene_huds(self)
	if gs != null:
		gs.call("push_modal", PHOTO_MODAL_ID)
	_camera_rig = PhotoModeView.find_camera_rig(get_parent())
	_pan = Vector3.ZERO
	_zoom = 1.0
	_angle_idx = 0
	_hints_visible = true
	_toast_timer = 0.0
	(_ui["toast_panel"] as PanelContainer).visible = false
	visible = true
	_apply_hint_visibility()
	_apply_camera_framing()
	return true


func close_photo_mode() -> void:
	if not visible:
		return
	PhotoModeView.restore_scene_huds(_hidden_layers)
	if _camera_rig != null:
		_camera_rig.reset_photo_framing()
	visible = false
	_is_capturing = false
	(_ui["toast_panel"] as PanelContainer).visible = false
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null:
		gs.call("pop_modal", PHOTO_MODAL_ID)


func close_modal() -> void:
	close_photo_mode()


func toggle_hints() -> void:
	_hints_visible = not _hints_visible
	_apply_hint_visibility()


func pan_step(step: Vector2i) -> void:
	_pan.x = clampf(_pan.x + float(step.x) * PAN_STEP, -PAN_LIMIT, PAN_LIMIT)
	_pan.z = clampf(_pan.z + float(step.y) * PAN_STEP, -PAN_LIMIT, PAN_LIMIT)
	_apply_camera_framing()


func step_zoom(delta_zoom: float) -> void:
	_zoom = snappedf(clampf(_zoom + delta_zoom, ZOOM_MIN, ZOOM_MAX), 0.01)
	_apply_camera_framing()


func set_angle_preset(idx: int) -> void:
	_angle_idx = clampi(idx, 0, ANGLE_PRESETS.size() - 1)
	_apply_camera_framing()


func reset_framing() -> void:
	_pan = Vector3.ZERO
	_zoom = 1.0
	_angle_idx = 0
	_apply_camera_framing()


func capture_photo() -> void:
	if _is_capturing or not visible:
		return
	_is_capturing = true
	(_ui["badge_panel"] as PanelContainer).visible = false
	(_ui["hint_panel"] as PanelContainer).visible = false
	(_ui["toast_panel"] as PanelContainer).visible = false
	if is_inside_tree() and get_tree() != null:
		await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
	if not is_inside_tree(): return
	_capture_seq += 1
	var res: Dictionary = PhotoModeView.capture_viewport_png(self, _capture_seq)
	_is_capturing = false
	if visible:
		_apply_hint_visibility()
		var toast_panel: PanelContainer = _ui["toast_panel"] as PanelContainer
		var lbl_title: Label = _ui["lbl_toast_title"] as Label
		var lbl_body: Label = _ui["lbl_toast_body"] as Label
		if bool(res.get("ok", false)):
			_last_saved_path = str(res.get("path", ""))
			lbl_title.text = ArenaSessionBridge.t(self, &"PHOTO_SAVED_TITLE")
			lbl_body.text = ArenaSessionBridge.t(self, &"PHOTO_SAVED_BODY", {"path": _last_saved_path})
		else:
			lbl_title.text = ArenaSessionBridge.t(self, &"PHOTO_MODE_BADGE")
			lbl_body.text = ArenaSessionBridge.t(self, &"PHOTO_SAVE_FAILED")
		toast_panel.visible = true
		_toast_timer = 3.5


func are_hints_visible() -> bool:
	return _hints_visible


func get_last_saved_path() -> String:
	return _last_saved_path


func get_hidden_layer_count() -> int:
	return _hidden_layers.size()


func _apply_hint_visibility() -> void:
	(_ui["badge_panel"] as PanelContainer).visible = _hints_visible
	(_ui["hint_panel"] as PanelContainer).visible = _hints_visible


func _apply_camera_framing() -> void:
	var preset: Dictionary = ANGLE_PRESETS[_angle_idx]
	if _camera_rig != null:
		_camera_rig.set_photo_framing(true, _pan, _zoom, float(preset["pitch"]), float(preset["yaw"]))
	_refresh_labels()


func _refresh_labels() -> void:
	var preset: Dictionary = ANGLE_PRESETS[_angle_idx]
	(_ui["lbl_badge"] as Label).text = ArenaSessionBridge.t(self, &"PHOTO_MODE_BADGE")
	(_ui["lbl_framing"] as Label).text = ArenaSessionBridge.t(self, &"PHOTO_PRESET_LABEL", {
		"preset": ArenaSessionBridge.t(self, preset["key"] as StringName),
		"zoom": "%.2f" % _zoom,
	})
	(_ui["lbl_hint"] as Label).text = ArenaSessionBridge.t(self, &"PHOTO_HINT_BAR")
