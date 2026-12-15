class_name UiIconHelper
extends RefCounted
## UiIconHelper — cached 32x32 pixel-art GUI icon loader & crisp TextureRect builder (v3.3.0).

const ICONS: Dictionary = {
	&"craft": "res://assets/sprites/icons/ico_ui_craft.png",
	&"bundles": "res://assets/sprites/icons/ico_ui_bundles.png",
	&"farm": "res://assets/sprites/icons/ico_ui_farm.png",
	&"fish": "res://assets/sprites/icons/ico_ui_fish.png",
	&"npcs": "res://assets/sprites/icons/ico_ui_npcs.png",
	&"lore": "res://assets/sprites/icons/ico_ui_lore.png",
	&"bestiary": "res://assets/sprites/icons/ico_ui_bestiary.png",
	&"build": "res://assets/sprites/icons/ico_ui_build.png",
	&"world": "res://assets/sprites/icons/ico_ui_world.png",
	&"rift": "res://assets/sprites/icons/ico_ui_rift.png",
	&"settings": "res://assets/sprites/icons/ico_ui_settings.png",
	&"guide": "res://assets/sprites/icons/ico_ui_guide.png",
	&"hp": "res://assets/sprites/icons/ico_ui_hp.png",
	&"gold": "res://assets/sprites/icons/ico_ui_gold.png",
	&"shard": "res://assets/sprites/icons/ico_ui_shard.png",
	&"move": "res://assets/sprites/icons/ico_ui_move.png",
}

static var _tex_cache: Dictionary = {}


static func get_tex(icon_key: StringName) -> Texture2D:
	if _tex_cache.has(icon_key):
		return _tex_cache[icon_key] as Texture2D
	var path: String = str(ICONS.get(icon_key, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_tex_cache[icon_key] = tex
	return tex


static func get_icon(icon_key: String) -> Texture2D:
	return get_tex(StringName(icon_key))


static func make_icon_rect(icon_key: StringName, px_size: float = 18.0) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = get_tex(icon_key)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.custom_minimum_size = Vector2(px_size, px_size)
	return tr


static func add_icon(parent: Container, icon_key: String, px_size: float = 18.0) -> TextureRect:
	var tr: TextureRect = make_icon_rect(StringName(icon_key), px_size)
	if tr.texture != null:
		parent.add_child(tr)
		return tr
	tr.free()
	return null


static func make_icon_badge(parent: Container, icon_key: StringName, text: String, font_size: int = 12, col: Color = Color(0.96, 0.88, 0.66), px_size: float = 16.0) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var tr: TextureRect = make_icon_rect(icon_key, px_size)
	if tr.texture != null:
		row.add_child(tr)
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	row.add_child(lbl)
	parent.add_child(row)
	return row
