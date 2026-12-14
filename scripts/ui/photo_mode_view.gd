class_name PhotoModeView
extends RefCounted
## PhotoModeView — UI builder, HUD hide/restore & headless-safe PNG capture helper for PhotoModeOverlay (P4-T5).

const PHOTOS_DIR: String = "user://photos"


static func build_ui(overlay: CanvasLayer) -> Dictionary:
	var root: Control = Control.new()
	root.name = "PhotoRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(root)

	var badge_panel: PanelContainer = _make_card(root, Vector2(18.0, 16.0), Control.PRESET_TOP_LEFT)
	var badge_vbox: VBoxContainer = _make_vbox(badge_panel)
	var lbl_badge: Label = _make_label(badge_vbox, 16, Color(0.99, 0.90, 0.62), HORIZONTAL_ALIGNMENT_LEFT)
	var lbl_framing: Label = _make_label(badge_vbox, 13, Color(0.84, 0.92, 0.96), HORIZONTAL_ALIGNMENT_LEFT)

	var hint_panel: PanelContainer = _make_card(root, Vector2(0.0, -16.0), Control.PRESET_CENTER_BOTTOM)
	hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var hint_vbox: VBoxContainer = _make_vbox(hint_panel)
	var lbl_hint: Label = _make_label(hint_vbox, 13, Color(0.94, 0.92, 0.86), HORIZONTAL_ALIGNMENT_CENTER)

	var toast_panel: PanelContainer = _make_card(root, Vector2(0.0, 16.0), Control.PRESET_CENTER_TOP)
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.visible = false
	var toast_vbox: VBoxContainer = _make_vbox(toast_panel)
	var lbl_toast_title: Label = _make_label(toast_vbox, 15, Color(0.99, 0.89, 0.48), HORIZONTAL_ALIGNMENT_CENTER)
	var lbl_toast_body: Label = _make_label(toast_vbox, 12, Color(0.86, 0.96, 0.88), HORIZONTAL_ALIGNMENT_CENTER)

	return {
		"root": root, "badge_panel": badge_panel, "lbl_badge": lbl_badge, "lbl_framing": lbl_framing,
		"hint_panel": hint_panel, "lbl_hint": lbl_hint, "toast_panel": toast_panel,
		"lbl_toast_title": lbl_toast_title, "lbl_toast_body": lbl_toast_body,
	}


static func can_open_photo_mode(overlay: CanvasLayer) -> bool:
	if overlay.visible:
		return false
	var gs: Node = ArenaSessionBridge.al(overlay, "GameState")
	if gs != null:
		if bool(gs.call("has_open_modals")):
			return false
		var cur_mode: int = int(gs.get("current_mode"))
		if cur_mode == 2 or (bool(gs.call("is_paused")) and int(gs.get("mode_before_pause")) == 2):
			return false
	var parent_node: Node = overlay.get_parent()
	if parent_node != null:
		var aim_val: Variant = parent_node.get("_aim_skill")
		if aim_val is StringName and (aim_val as StringName) != &"":
			return false
		var rift_hud: Node = parent_node.get_node_or_null("RiftRunHud")
		if rift_hud != null and rift_hud.has_method("is_waypoint_open") and bool(rift_hud.call("is_waypoint_open")):
			return false
		var visit_hud: Node = parent_node.get_node_or_null("HideoutVisitHud")
		if visit_hud != null and visit_hud.has_method("is_picker_open") and bool(visit_hud.call("is_picker_open")):
			return false
	return true


static func hide_scene_huds(overlay: CanvasLayer) -> Array[Dictionary]:
	var hidden: Array[Dictionary] = []
	var parent_node: Node = overlay.get_parent()
	if parent_node == null:
		return hidden
	for child: Node in parent_node.get_children():
		if child != overlay and child is CanvasLayer:
			var cl: CanvasLayer = child as CanvasLayer
			if cl.layer < 32:
				hidden.append({"node": cl, "was_visible": cl.visible})
				cl.visible = false
	return hidden


static func restore_scene_huds(hidden: Array[Dictionary]) -> void:
	for entry: Dictionary in hidden:
		var cl: CanvasLayer = entry.get("node", null) as CanvasLayer
		if cl != null and is_instance_valid(cl):
			cl.visible = bool(entry.get("was_visible", true))
	hidden.clear()


static func find_camera_rig(scene_root: Node) -> HD2DCameraRig:
	if scene_root == null:
		return null
	var direct: HD2DCameraRig = scene_root.get_node_or_null("HD2DCameraRig") as HD2DCameraRig
	if direct != null:
		return direct
	for child: Node in scene_root.get_children():
		if child is HD2DCameraRig:
			return child as HD2DCameraRig
	return null


static func read_preset_digit(event: InputEvent) -> int:
	if not (event is InputEventKey):
		return -1
	var ek: InputEventKey = event as InputEventKey
	if not ek.pressed or ek.echo:
		return -1
	var kc: int = ek.keycode if ek.keycode != KEY_NONE else ek.physical_keycode
	return kc - KEY_1 if (kc >= KEY_1 and kc <= KEY_4) else -1


static func is_text_input_focused(overlay: CanvasLayer) -> bool:
	var vp: Viewport = overlay.get_viewport()
	var focused: Control = vp.gui_get_focus_owner() if vp != null else null
	return focused is LineEdit or focused is TextEdit


static func capture_viewport_png(overlay: CanvasLayer, seq: int) -> Dictionary:
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(PHOTOS_DIR)
	if dir_err != OK and not DirAccess.dir_exists_absolute(PHOTOS_DIR):
		return {"ok": false, "path": "", "err": dir_err}
	var stamp: String = Time.get_datetime_string_from_system(false, false).replace("-", "").replace(":", "").replace("T", "_")
	var photo_path: String = "%s/gnol_photo_%s_%03d.png" % [PHOTOS_DIR, stamp, seq]
	var img: Image = null
	if DisplayServer.get_name() != "headless" and overlay != null and overlay.get_viewport() != null:
		var tex: ViewportTexture = overlay.get_viewport().get_texture()
		if tex != null:
			img = tex.get_image()
	if img == null or img.is_empty():
		img = Image.create_empty(320, 180, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.094, 0.078, 0.118, 1.0))
	var save_err: Error = img.save_png(photo_path)
	return {"ok": save_err == OK, "path": photo_path, "err": save_err}


static func _make_card(parent: Control, pos_offset: Vector2, anchor_preset: Control.LayoutPreset) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.14, 0.86); style.border_color = Color(0.84, 0.70, 0.42, 0.85)
	style.set_border_width_all(1); style.set_corner_radius_all(6)
	style.content_margin_left = 14.0; style.content_margin_right = 14.0
	style.content_margin_top = 8.0; style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style); parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(anchor_preset)
	panel.offset_left += pos_offset.x; panel.offset_right += pos_offset.x
	panel.offset_top += pos_offset.y; panel.offset_bottom += pos_offset.y
	return panel


static func _make_vbox(parent: Container) -> VBoxContainer:
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE; vbox.add_theme_constant_override("separation", 3)
	parent.add_child(vbox); return vbox


static func _make_label(parent: Container, font_size: int, color: Color, align: HorizontalAlignment) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size); lbl.add_theme_color_override("font_color", color)
	parent.add_child(lbl); return lbl
