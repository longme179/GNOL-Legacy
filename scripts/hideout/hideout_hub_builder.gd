class_name HideoutHubBuilder
extends RefCounted
## HideoutHubBuilder — spawns the Guild Hub Archive Portal & icon-enhanced quickbar (v3.3).

const QUICKBAR_ENTRIES: Array[Array] = [
	["craft", "[Z] Craft"],
	["farm", "[E] Farm"],
	["fish", "[F] Fish"],
	["bundles", "[O] Bundles"],
	["npcs", "[Y] NPCs"],
	["bestiary", "[N] Bestiary"],
	["lore", "[Q] Lore"],
	["build", "[B] Build"],
	["world", "[G] World"],
	["rift", "[R] Rift"],
	["guide", "[F1] Guide"],
]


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
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -10.0
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.07, 0.12, 0.84)
	st.border_color = Color(0.76, 0.62, 0.38, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	st.content_margin_left = 10.0; st.content_margin_right = 10.0
	st.content_margin_top = 5.0; st.content_margin_bottom = 5.0
	panel.add_theme_stylebox_override("panel", st)
	bar.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	for entry: Array in QUICKBAR_ENTRIES:
		UiIconHelper.make_icon_badge(row, StringName(str(entry[0])), str(entry[1]), 11, Color(0.95, 0.88, 0.68), 16.0)
	return bar
