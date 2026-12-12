class_name ItemCompareCard
extends PanelContainer
## ItemCompareCard — side-by-side Equipped vs Selected comparison highlighting newly unlocked Spatial Verbs (P2-T2).

var _lbl_equipped_title: Label = null
var _lbl_equipped_body: Label = null
var _lbl_candidate_title: Label = null
var _lbl_candidate_body: Label = null
var _lbl_new_verbs: Label = null
var _last_diff: Dictionary = {}
var _ui_built: bool = false


func _ready() -> void:
	_ensure_ui()


func set_comparison(candidate: ItemInstance, equipped: ItemInstance) -> void:
	_ensure_ui()
	_last_diff = InventoryState.compute_compare_diff(candidate, equipped)

	if equipped == null:
		_lbl_equipped_title.text = _t(&"COMPARE_EQUIPPED_HEADER", {"name": _t(&"COMPARE_SLOT_EMPTY")})
		_lbl_equipped_body.text = _t(&"COMPARE_SLOT_EMPTY")
	else:
		var eq_name: String = _item_display_name(equipped)
		_lbl_equipped_title.text = _t(&"COMPARE_EQUIPPED_HEADER", {"name": eq_name})
		_lbl_equipped_body.text = _format_item_details(equipped, {}, false)

	if candidate == null:
		_lbl_candidate_title.text = _t(&"COMPARE_CANDIDATE_HEADER", {"name": _t(&"COMPARE_NO_SELECTION")})
		_lbl_candidate_body.text = _t(&"COMPARE_NO_SELECTION")
		_lbl_new_verbs.text = _t(&"COMPARE_NO_NEW_VERBS")
		_lbl_new_verbs.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80))
		return

	var cand_name: String = _item_display_name(candidate)
	_lbl_candidate_title.text = _t(&"COMPARE_CANDIDATE_HEADER", {"name": cand_name})
	_lbl_candidate_body.text = _format_item_details(candidate, _last_diff, true)

	var new_verbs: Array[StringName] = get_newly_unlocked_verbs()
	if new_verbs.is_empty():
		_lbl_new_verbs.text = _t(&"COMPARE_NO_NEW_VERBS")
		_lbl_new_verbs.add_theme_color_override("font_color", Color(0.70, 0.74, 0.82))
	else:
		var verb_names: PackedStringArray = PackedStringArray()
		for v: StringName in new_verbs:
			verb_names.append(String(v))
		_lbl_new_verbs.text = _t(&"COMPARE_NEW_VERBS", {"verbs": ", ".join(verb_names)})
		_lbl_new_verbs.add_theme_color_override("font_color", Color(0.38, 0.98, 0.72))


func get_newly_unlocked_verbs() -> Array[StringName]:
	var raw: Variant = _last_diff.get("newly_unlocked_verbs", [])
	var out: Array[StringName] = []
	if raw is Array:
		for v: Variant in raw as Array:
			out.append(StringName(str(v)))
	return out


func get_comparison_summary() -> Dictionary:
	return _last_diff.duplicate(true)


func get_equipped_text() -> String:
	_ensure_ui()
	return _lbl_equipped_body.text


func get_candidate_text() -> String:
	_ensure_ui()
	return _lbl_candidate_body.text


func get_new_verbs_text() -> String:
	_ensure_ui()
	return _lbl_new_verbs.text


func _format_item_details(item: ItemInstance, diff: Dictionary, include_deltas: bool) -> String:
	var lines: PackedStringArray = PackedStringArray()
	if include_deltas and not diff.is_empty():
		lines.append(_t(&"COMPARE_STATS_DELTA", {
			"tier": item.tier,
			"rarity": String(item.rarity),
			"dmg": item.base_damage,
			"dmg_delta": _signed_int(int(diff.get("damage_delta", 0))),
			"element": String(item.element),
			"rmin": item.range_min,
			"rmax": item.range_max,
			"cd": item.cooldown_turns,
		}))
		if bool(diff.get("element_changed", false)):
			lines.append(_t(&"COMPARE_ELEMENT_CHANGE", {"element": String(item.element)}))
	else:
		lines.append(_t(&"COMPARE_STATS_LINE", {
			"tier": item.tier,
			"rarity": String(item.rarity),
			"dmg": item.base_damage,
			"element": String(item.element),
			"rmin": item.range_min,
			"rmax": item.range_max,
			"cd": item.cooldown_turns,
		}))

	lines.append(_t(&"COMPARE_SOCKETS_LINE", {
		"filled": item.socketed_runes.size(),
		"total": item.rune_socket_count,
	}))
	lines.append(_format_affixes_line(item))
	lines.append(_format_runes_line(item))
	var verbs: Array[StringName] = InventoryState.collect_spatial_verbs(item)
	var verb_strs: PackedStringArray = PackedStringArray()
	for v: StringName in verbs:
		verb_strs.append(String(v))
	lines.append(_t(&"COMPARE_VERBS_LINE", {"verbs": ", ".join(verb_strs) if not verb_strs.is_empty() else "-"}))
	return "\n".join(lines)


func _format_affixes_line(item: ItemInstance) -> String:
	if item.affixes.is_empty() and item.affix_ids.is_empty():
		return _t(&"COMPARE_AFFIXES_NONE")
	var names: PackedStringArray = PackedStringArray()
	for af: Dictionary in item.affixes:
		var nk: StringName = StringName(str(af.get("name_key", af.get("id", ""))))
		names.append(_t(nk) if nk != &"" else str(af.get("id", "")))
	if names.is_empty():
		for aid: StringName in item.affix_ids:
			names.append(String(aid))
	return _t(&"COMPARE_AFFIXES_LINE", {"affixes": ", ".join(names)})


func _format_runes_line(item: ItemInstance) -> String:
	if item.socketed_runes.is_empty():
		return _t(&"COMPARE_RUNES_NONE")
	var names: PackedStringArray = PackedStringArray()
	for rid: StringName in item.socketed_runes:
		var r_def: Dictionary = InventoryState.get_rune_def(rid)
		var nk: StringName = r_def.get("name_key", rid) as StringName
		names.append(_t(nk))
	return _t(&"COMPARE_RUNES_LINE", {"runes": ", ".join(names)})


func _item_display_name(item: ItemInstance) -> String:
	if item.name_key != &"":
		return _t(item.name_key)
	return String(item.base_item_id)


func _signed_int(val: int) -> String:
	if val > 0:
		return "+%d" % val
	return str(val)


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_box: StyleBoxFlat = StyleBoxFlat.new()
	panel_box.bg_color = Color(0.10, 0.09, 0.15, 0.96)
	panel_box.border_color = Color(0.72, 0.60, 0.36, 0.85)
	panel_box.set_border_width_all(1)
	panel_box.set_corner_radius_all(6)
	panel_box.content_margin_left = 12.0
	panel_box.content_margin_right = 12.0
	panel_box.content_margin_top = 10.0
	panel_box.content_margin_bottom = 10.0
	add_theme_stylebox_override("panel", panel_box)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 8)
	add_child(root_vbox)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_theme_constant_override("separation", 12)
	root_vbox.add_child(cols)

	var eq_col: VBoxContainer = _make_column(cols)
	_lbl_equipped_title = _make_label(eq_col, 14, Color(0.86, 0.84, 0.92))
	_lbl_equipped_body = _make_label(eq_col, 12, Color(0.76, 0.78, 0.86))

	var cand_col: VBoxContainer = _make_column(cols)
	_lbl_candidate_title = _make_label(cand_col, 14, Color(0.99, 0.90, 0.62))
	_lbl_candidate_body = _make_label(cand_col, 12, Color(0.92, 0.94, 0.98))

	_lbl_new_verbs = _make_label(root_vbox, 13, Color(0.38, 0.98, 0.72))


func _make_column(parent: HBoxContainer) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.13, 0.20, 0.92)
	style.border_color = Color(0.36, 0.34, 0.48, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)
	return col


func _make_label(parent: Container, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


func _t(key: StringName, params: Dictionary = {}) -> String:
	var helper: Node = get_node_or_null("/root/TranslationHelper") if is_inside_tree() else null
	if helper != null and helper.has_method("t"):
		return str(helper.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)
