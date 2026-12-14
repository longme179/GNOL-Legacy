class_name LootCelebrationBanner
extends CanvasLayer
## LootCelebrationBanner — Terraria/Soul Knight-inspired juicy loot & rare-drop toast banner (v2.0 / v3.1).

const RARITY_COLORS: Dictionary = {
	&"COMMON": Color(0.92, 0.90, 0.84),
	&"UNCOMMON": Color(0.46, 0.88, 0.56),
	&"RARE": Color(0.42, 0.74, 0.98),
	&"EPIC": Color(0.76, 0.52, 0.98),
	&"LEGENDARY": Color(1.0, 0.82, 0.32),
}

var _panel: PanelContainer = null
var _style: StyleBoxFlat = null
var _lbl_badges: Label = null
var _lbl_title: Label = null
var _lbl_sub: Label = null
var _hide_tween: Tween = null
var last_headline: String = ""
var last_badges: Array[String] = []


static func ensure_in_scene(parent: Node) -> LootCelebrationBanner:
	if parent == null:
		return null
	var existing: LootCelebrationBanner = parent.get_node_or_null("LootCelebrationBanner") as LootCelebrationBanner
	if existing != null:
		return existing
	var banner: LootCelebrationBanner = LootCelebrationBanner.new()
	banner.name = "LootCelebrationBanner"
	parent.add_child(banner)
	return banner


func _ready() -> void:
	layer = 30
	_build_ui()


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_left = -220.0
	_panel.offset_right = 220.0
	_panel.offset_top = 198.0
	_panel.custom_minimum_size = Vector2(440.0, 0.0)
	_panel.visible = false

	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.08, 0.06, 0.11, 0.92)
	_style.border_color = Color(1.0, 0.82, 0.32, 0.95)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(8)
	_style.set_content_margin_all(12.0)
	_panel.add_theme_stylebox_override("panel", _style)
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3)
	_panel.add_child(vbox)

	_lbl_badges = _make_lbl(vbox, 11, Color(1.0, 0.85, 0.42))
	_lbl_title = _make_lbl(vbox, 16, Color(0.98, 0.95, 0.88))
	_lbl_sub = _make_lbl(vbox, 12, Color(0.80, 0.86, 0.90))


func _make_lbl(parent: Container, fsize: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)
	return lbl


func show_loot_drop(title: String, subtitle: String, rarity: StringName = &"RARE", badges: Array[String] = []) -> void:
	_build_ui()
	last_headline = title
	last_badges = badges.duplicate()
	var accent: Color = RARITY_COLORS.get(rarity, RARITY_COLORS[&"RARE"]) as Color
	_style.border_color = accent
	_lbl_title.add_theme_color_override("font_color", accent)
	_lbl_badges.text = "  ".join(badges) if not badges.is_empty() else "[%s]" % String(rarity)
	_lbl_title.text = title
	_lbl_sub.text = subtitle
	_panel.visible = true
	_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if _hide_tween != null and _hide_tween.is_valid():
		_hide_tween.kill()
	_panel.scale = Vector2(0.90, 0.90)
	_hide_tween = create_tween()
	_hide_tween.tween_property(_panel, "scale", Vector2(1.03, 1.03), 0.14)
	_hide_tween.tween_property(_panel, "scale", Vector2.ONE, 0.10)
	_hide_tween.tween_interval(3.4)
	_hide_tween.tween_property(_panel, "modulate:a", 0.0, 0.45)
	_hide_tween.tween_callback(func() -> void:
		if _panel != null:
			_panel.visible = false
	)


func show_special_drops(drops: Array[Dictionary], floor_index: int) -> void:
	if drops.is_empty():
		return
	var badges: Array[String] = ["[RARE DROP]"]
	var names: Array[String] = []
	for d: Dictionary in drops:
		var iid: String = str(d.get("item_id", d.get("reward_type", "Relic")))
		var amt: int = maxi(1, int(d.get("amount", 1)))
		names.append("%s x%d" % [iid.replace("_", " ").capitalize(), amt])
		if bool(d.get("triggered_by_pity", false)) and not badges.has("[PITY GUARANTEED]"):
			badges.append("[PITY GUARANTEED]")
	var title: String = " + ".join(names.slice(0, 2))
	if names.size() > 2:
		title += " (+%d)" % (names.size() - 2)
	var rarity: StringName = &"LEGENDARY" if BossEncounterRules.is_boss_floor(floor_index) else &"EPIC"
	show_loot_drop(title, "Floor %d Special Bounty Claimed" % floor_index, rarity, badges)
