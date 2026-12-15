class_name PauseModalView
extends RefCounted
## PauseModalView — shared StyleBox and icon-enhanced widget builders for PauseModal (v3.3).


static func make_modal_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.10, 0.16, 0.96)
	style.border_color = Color(0.85, 0.70, 0.42, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	return style


static func make_header_label(parent: Container, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl)
	return lbl


static func make_icon_header(parent: Container, icon_key: String, font_size: int, color: Color) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	UiIconHelper.add_icon(row, icon_key, 24.0)
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	row.add_child(lbl)
	return lbl


static func make_action_button(parent: Container, label_key: StringName, callback: Callable, icon_key: String = "") -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 32.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.text = TranslationHelper.t(label_key)
	btn.add_theme_font_size_override("font_size", 14)
	if not icon_key.is_empty():
		var tex: Texture2D = UiIconHelper.get_icon(icon_key)
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var normal_box: StyleBoxFlat = StyleBoxFlat.new()
	normal_box.bg_color = Color(0.18, 0.17, 0.25, 1.0)
	normal_box.border_color = Color(0.42, 0.38, 0.52, 1.0)
	normal_box.set_border_width_all(1)
	normal_box.set_corner_radius_all(5)

	var focus_box: StyleBoxFlat = StyleBoxFlat.new()
	focus_box.bg_color = Color(0.28, 0.24, 0.38, 1.0)
	focus_box.border_color = Color(0.98, 0.84, 0.46, 1.0)
	focus_box.set_border_width_all(2)
	focus_box.set_corner_radius_all(5)

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", normal_box)
	btn.add_theme_stylebox_override("focus", focus_box)
	btn.add_theme_stylebox_override("pressed", focus_box)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn
