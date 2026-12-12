class_name TitleFrameBadge
extends PanelContainer
## TitleFrameBadge — UI badge displaying cosmetic slot #9 (title_frame) + localized title + name (P3-T1).

const DEFAULT_FRAME_ID: String = "cosmetic_frame_guild_oak"
const DEFAULT_FRAME_TEX: String = "res://assets/sprites/frames/frame_guild_oak.png"
const DEFAULT_BORDER_COLOR: Color = Color("#D9B36C")

var _frame_icon: TextureRect = null
var _lbl_name: Label = null
var _lbl_title: Label = null
var _panel_style: StyleBoxFlat = null
var _frame_id: String = DEFAULT_FRAME_ID
var _cached_registry: ResourceRegistry = null


func _ready() -> void:
	_ensure_built()


func set_badge(display_name: String, title_key: String, title_frame_id: String = DEFAULT_FRAME_ID, registry: ResourceRegistry = null) -> void:
	_ensure_built()
	var reg: ResourceRegistry = _get_registry(registry)
	var clean_name: String = display_name.strip_edges()
	_lbl_name.text = clean_name if not clean_name.is_empty() else _t(&"UI_UNKNOWN_ARCHIVIST")

	var clean_title_key: String = title_key.strip_edges()
	if clean_title_key.is_empty():
		_lbl_title.text = _t(&"TITLE_FRAME_DEFAULT_TITLE")
	else:
		_lbl_title.text = _t(StringName(clean_title_key))

	var resolved_frame_id: String = title_frame_id.strip_edges()
	if resolved_frame_id.is_empty():
		resolved_frame_id = DEFAULT_FRAME_ID
	_frame_id = resolved_frame_id

	var cdef: Dictionary = reg.get_cosmetic(resolved_frame_id)
	var tex_path: String = str(cdef.get("sprite_path", DEFAULT_FRAME_TEX))
	if tex_path.is_empty() or not ResourceLoader.exists(tex_path):
		tex_path = DEFAULT_FRAME_TEX
	_frame_icon.texture = load(tex_path) as Texture2D

	var accent_hex: String = str(cdef.get("accent_hex", ""))
	_panel_style.border_color = Color.from_string(accent_hex, DEFAULT_BORDER_COLOR) if not accent_hex.is_empty() else DEFAULT_BORDER_COLOR


func apply_showcase(showcase: Dictionary, registry: ResourceRegistry = null) -> void:
	var name_val: String = str(showcase.get("display_name", ""))
	var title_val: String = str(showcase.get("title_key", ""))
	var frame_val: String = str(showcase.get("title_frame_id", ""))
	if frame_val.is_empty():
		var eq: Variant = showcase.get("equipped_cosmetics", {})
		if eq is Dictionary:
			frame_val = str((eq as Dictionary).get("title_frame", ""))
	set_badge(name_val, title_val, frame_val, registry)


func get_rendered_summary() -> Dictionary:
	_ensure_built()
	return {
		"display_name": _lbl_name.text,
		"title_text": _lbl_title.text,
		"frame_id": _frame_id,
		"has_texture": _frame_icon.texture != null,
	}


func _ensure_built() -> void:
	if _frame_icon != null:
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.11, 0.09, 0.16, 0.90)
	_panel_style.border_color = DEFAULT_BORDER_COLOR
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(6)
	_panel_style.content_margin_left = 10.0
	_panel_style.content_margin_right = 12.0
	_panel_style.content_margin_top = 6.0
	_panel_style.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", _panel_style)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	add_child(hbox)

	_frame_icon = TextureRect.new()
	_frame_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_icon.custom_minimum_size = Vector2(32.0, 32.0)
	_frame_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frame_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hbox.add_child(_frame_icon)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 1)
	hbox.add_child(vbox)

	_lbl_name = Label.new()
	_lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_name.add_theme_font_size_override("font_size", 15)
	_lbl_name.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	vbox.add_child(_lbl_name)

	_lbl_title = Label.new()
	_lbl_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_title.add_theme_font_size_override("font_size", 12)
	_lbl_title.add_theme_color_override("font_color", Color(0.84, 0.78, 0.62))
	vbox.add_child(_lbl_title)


func _t(key: StringName) -> String:
	var th: Node = get_node_or_null("/root/TranslationHelper")
	if th != null and th.has_method("t"):
		return str(th.call("t", key))
	return TranslationServer.translate(key)


func _get_registry(explicit: ResourceRegistry) -> ResourceRegistry:
	if explicit != null:
		return explicit
	if _cached_registry == null:
		_cached_registry = ResourceRegistry.new()
		_cached_registry.load_all()
	return _cached_registry
