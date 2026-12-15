class_name TelegraphReadoutBar
extends PanelContainer
## TelegraphReadoutBar — Day-1 localized zero-mouse causal telegraph readout panel (P1-T5).

var last_readout: Dictionary = {}

var _ui_built: bool = false
var _lbl_header: Label = null
var _lbl_detail: Label = null
var _lbl_prediction: Label = null
var _lbl_hint: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_ui()
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.has_signal("tactical_target_changed"):
		bus.connect("tactical_target_changed", _on_tactical_target_changed)
	clear_readout()


func clear_readout() -> void:
	_ensure_ui()
	last_readout = {}
	_lbl_header.text = _t(&"READOUT_EMPTY")
	_lbl_detail.text = ""
	_lbl_prediction.text = ""
	_lbl_hint.text = _t(&"READOUT_TAB_HINT")
	visible = false


func update_readout(data: Dictionary) -> void:
	_ensure_ui()
	if data.is_empty() or str(data.get("actor_id", "")).is_empty():
		clear_readout()
		return
	visible = true
	last_readout = data.duplicate(true)

	var enemy_key: StringName = StringName(str(data.get("enemy_name_key", "ENEMY_RUIN_BEETLE_NAME")))
	var intent_key: StringName = StringName(str(data.get("intent_name_key", "")))
	var family_str: String = str(data.get("intent_family", "MELEE_CLEAVE"))
	var lock_str: String = str(data.get("lock_mode", "ACTOR_RELATIVE"))
	var dir_key: StringName = StringName("COMBAT_DIR_" + _facing_to_suffix(data.get("facing", Vector2i(0, 1))))

	var enemy_name: String = _t(enemy_key)
	var intent_name: String = _t(intent_key) if intent_key != &"" else family_str
	var family_name: String = _t(StringName("TELEGRAPH_FAMILY_" + family_str))
	var lock_name: String = _t(StringName("TELEGRAPH_LOCK_" + lock_str))
	var dir_name: String = _t(dir_key)

	_lbl_header.text = _t(&"READOUT_HEADER", {
		"index": int(data.get("index", 1)),
		"total": int(data.get("total", 1)),
		"enemy": enemy_name,
		"hp": int(data.get("hp", 0)),
		"max_hp": int(data.get("max_hp", 0)),
		"family": family_name,
		"lock_mode": lock_name,
	})
	_lbl_detail.text = _t(&"READOUT_INTENT_DETAIL", {
		"intent": intent_name,
		"damage": int(data.get("damage", 0)),
		"push": int(data.get("push_distance", 0)),
		"dir": dir_name,
	})
	if bool(data.get("staggered", false)):
		_lbl_prediction.text = _t(&"READOUT_STAGGERED")
	elif bool(data.get("slam_risk", false)):
		var slam_xy: Vector2i = _parse_xy(data.get("slam_cell", Vector2i.ZERO))
		_lbl_prediction.text = _t(&"READOUT_SLAM_RISK", {"x": slam_xy.x, "z": slam_xy.y})
	else:
		_lbl_prediction.text = _t(&"READOUT_NO_SLAM")
	_lbl_hint.text = _t(&"READOUT_TAB_HINT")


func get_display_text() -> String:
	_ensure_ui()
	var parts: PackedStringArray = PackedStringArray()
	for lbl: Label in [_lbl_header, _lbl_detail, _lbl_prediction]:
		if lbl != null and not lbl.text.is_empty():
			parts.append(lbl.text)
	return "\n".join(parts)


func _on_tactical_target_changed(_actor_id: StringName, readout_data: Dictionary) -> void:
	update_readout(readout_data)


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.13, 0.90)
	style.border_color = Color(0.84, 0.68, 0.36, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", style)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	add_child(vbox)

	_lbl_header = _make_label(vbox, 14, Color(0.99, 0.89, 0.62))
	_lbl_detail = _make_label(vbox, 13, Color(0.92, 0.94, 0.98))
	_lbl_prediction = _make_label(vbox, 13, Color(0.98, 0.66, 0.42))
	_lbl_hint = _make_label(vbox, 11, Color(0.70, 0.76, 0.84))


func _make_label(parent: Container, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


func _t(key: StringName, params: Dictionary = {}) -> String:
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		var helper: Node = tree.root.get_node_or_null("TranslationHelper") if tree != null and tree.root != null else null
		if helper != null and helper.has_method("t"):
			return str(helper.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)


func _facing_to_suffix(raw: Variant) -> String:
	var v: Vector2i = _parse_xy(raw)
	if v.y < 0:
		return "NORTH"
	if v.y > 0:
		return "SOUTH"
	if v.x < 0:
		return "WEST"
	if v.x > 0:
		return "EAST"
	return "SOUTH"


func _parse_xy(raw: Variant) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 2:
			return Vector2i(int(arr[0]), int(arr[1]))
	return Vector2i.ZERO

func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.is_connected(&"tactical_target_changed", _on_tactical_target_changed): bus.disconnect(&"tactical_target_changed", _on_tactical_target_changed)
