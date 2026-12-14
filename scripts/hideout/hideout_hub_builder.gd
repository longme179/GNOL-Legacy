class_name HideoutHubBuilder
extends RefCounted
## HideoutHubBuilder — spawns the v2/v3.1 Guild Hub Archive Portal & quickbar (keeps personal_hideout.gd <= 250 lines).


static func ensure_archive_portal(props_root: Node3D, room_width: int) -> void:
	if props_root == null or props_root.get_node_or_null("HubArchivePortal") != null:
		return
	var portal: Sprite3D = Sprite3D.new()
	portal.name = "HubArchivePortal"
	portal.texture = load("res://assets/sprites/environment/env_ruin_portal.png") as Texture2D
	portal.pixel_size = 0.03125
	portal.centered = false
	portal.offset = Vector2(-32.0, 0.0)
	portal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	portal.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	portal.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	portal.shaded = true
	portal.position = GridCoords.cell_to_world(Vector2i(room_width - 2, 1), 0.02)
	props_root.add_child(portal)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(0.68, 0.62, 1.0)
	glow.light_energy = 1.35
	glow.omni_range = 4.0
	glow.position = Vector3(0.0, 1.2, 0.25)
	portal.add_child(glow)


static func build_hub_quickbar(parent: Node) -> CanvasLayer:
	var bar: CanvasLayer = CanvasLayer.new()
	bar.name = "HubQuickBar"
	bar.layer = 10
	parent.add_child(bar)
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.position = Vector2(14.0, -46.0)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.08, 0.13, 0.86)
	st.border_color = Color(0.80, 0.64, 0.36, 0.78)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.set_content_margin_all(7.0)
	panel.add_theme_stylebox_override("panel", st)
	bar.add_child(panel)
	var lbl: Label = Label.new()
	lbl.text = "HUB: [C] Craft  [U] Bundles  [M] Farm  [F] Fish  [T] NPCs  [L] Lore  [N] Bestiary  [B] Build  [G] World  [R] Rift"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.88, 0.66))
	panel.add_child(lbl)
	return bar
