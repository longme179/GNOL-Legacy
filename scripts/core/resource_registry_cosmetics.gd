class_name ResourceRegistryCosmetics
extends RefCounted
## ResourceRegistryCosmetics — Phase 3 cosmetics & dye catalog loader/query helpers (P3-T1).

const COSMETICS_CATALOG_PATH: String = "res://data/cosmetics/cosmetics_catalog.json"
const DYE_PALETTES_CATALOG_PATH: String = "res://data/cosmetics/dye_palettes.json"
const FURNITURE_CATALOG_PATH: String = "res://data/hideout/furniture_catalog.json"
const VALID_SLOTS: Array[StringName] = [
	&"body",
	&"hair",
	&"hat",
	&"armor",
	&"cloak_wings",
	&"weapon",
	&"aura_vfx",
	&"pet",
	&"title_frame",
]
const PALETTE_PRESETS: Dictionary = {
	&"DYE_GUILD_CLASSIC": {"primary": Color("#3B5B8C"), "secondary": Color("#D9B36C"), "accent": Color("#C84B31"), "metallic": 0.10, "roughness": 0.82, "glow": 0.00},
	&"DYE_EMBER_GOLD": {"primary": Color("#9E2A2B"), "secondary": Color("#E09F3E"), "accent": Color("#FFF3B0"), "metallic": 0.65, "roughness": 0.32, "glow": 0.12},
	&"DYE_CELESTIAL_MINT": {"primary": Color("#4ECDC4"), "secondary": Color("#E8F8F5"), "accent": Color("#FFE66D"), "metallic": 0.25, "roughness": 0.40, "glow": 0.45},
	&"DYE_TWILIGHT_ARCHIVE": {"primary": Color("#4A306D"), "secondary": Color("#A188A6"), "accent": Color("#F4A261"), "metallic": 0.50, "roughness": 0.28, "glow": 0.65},
}


static func load_catalogs(registry: ResourceRegistry) -> bool:
	var ok: bool = true
	if FileAccess.file_exists(COSMETICS_CATALOG_PATH):
		ok = registry.load_cosmetics_json(COSMETICS_CATALOG_PATH) and ok
	if FileAccess.file_exists(DYE_PALETTES_CATALOG_PATH):
		ok = registry.load_cosmetics_json(DYE_PALETTES_CATALOG_PATH) and ok
	return ok


static func get_cosmetics_for_slot(cosmetics_by_id: Dictionary, slot: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var target_slot: String = String(slot)
	var ids: Array[String] = []
	for key: Variant in cosmetics_by_id.keys():
		ids.append(str(key))
	ids.sort()
	for cid: String in ids:
		var rec: Dictionary = cosmetics_by_id[cid] as Dictionary
		if str(rec.get("slot", "")) == target_slot:
			out.append(rec.duplicate(true))
	return out


static func get_all_cosmetics(cosmetics_by_id: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array[String] = []
	for key: Variant in cosmetics_by_id.keys():
		ids.append(str(key))
	ids.sort()
	for cid: String in ids:
		var rec: Dictionary = cosmetics_by_id[cid] as Dictionary
		out.append(rec.duplicate(true))
	return out


static func get_all_dye_palettes(dye_palettes_by_id: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array[String] = []
	for key: Variant in dye_palettes_by_id.keys():
		ids.append(str(key))
	ids.sort()
	for pid: String in ids:
		var rec: Dictionary = dye_palettes_by_id[pid] as Dictionary
		out.append(rec.duplicate(true))
	return out


static func get_dye_palettes_by_finish(dye_palettes_by_id: Dictionary, finish: String) -> Array[Dictionary]:
	var target_finish: String = finish.strip_edges().to_lower()
	if target_finish.is_empty() or target_finish == "all":
		return get_all_dye_palettes(dye_palettes_by_id)
	var out: Array[Dictionary] = []
	for rec: Dictionary in get_all_dye_palettes(dye_palettes_by_id):
		if str(rec.get("material_finish", "")).to_lower() == target_finish:
			out.append(rec)
	return out


static func apply_palette_uniforms(mat: ShaderMaterial, allow_dye: bool, palette: Dictionary) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("enable_dye", allow_dye)
	mat.set_shader_parameter("dye_primary", parse_color(palette.get("primary", palette.get("primary_hex", Color("#3B5B8C"))), Color("#3B5B8C")))
	mat.set_shader_parameter("dye_secondary", parse_color(palette.get("secondary", palette.get("secondary_hex", Color("#D9B36C"))), Color("#D9B36C")))
	mat.set_shader_parameter("dye_accent", parse_color(palette.get("accent", palette.get("accent_hex", Color("#C84B31"))), Color("#C84B31")))
	mat.set_shader_parameter("metallic_finish", float(palette.get("metallic", 0.10)))
	mat.set_shader_parameter("roughness_finish", float(palette.get("roughness", 0.82)))
	mat.set_shader_parameter("glow_strength", float(palette.get("glow", palette.get("glow_strength", 0.0))))


static func parse_color(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw as Color
	if raw is String:
		return Color.from_string(str(raw), fallback)
	return fallback


static func configure_layer_sprite(sprite: Sprite3D, z_offset: float, fallback_tex_path: String, dye_shader: Shader, allow_dye: bool) -> ShaderMaterial:
	sprite.position = Vector3(0.0, 0.0, z_offset)
	sprite.pixel_size = GridCoords.PIXEL_SIZE
	sprite.centered = true
	sprite.offset = Vector2(0.0, 32.0)
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.shaded = true
	if sprite.texture == null and not fallback_tex_path.is_empty():
		sprite.texture = load(fallback_tex_path) as Texture2D
	apply_sheet_dimensions(sprite, sprite.texture)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = dye_shader
	if sprite.texture != null:
		mat.set_shader_parameter("albedo_texture", sprite.texture)
	mat.set_shader_parameter("enable_dye", allow_dye)
	sprite.material_override = mat
	return mat


static func apply_sheet_dimensions(sprite: Sprite3D, tex: Texture2D) -> void:
	var is_sheet: bool = tex != null and tex.get_width() == 256 and tex.get_height() == 256
	sprite.hframes = 4 if is_sheet else 1
	sprite.vframes = 4 if is_sheet else 1


static func load_furniture_catalog(registry: ResourceRegistry) -> bool:
	if not FileAccess.file_exists(FURNITURE_CATALOG_PATH):
		return true
	var doc: Dictionary = registry._read_versioned_json(FURNITURE_CATALOG_PATH)
	if doc.is_empty():
		return false
	registry._index_records(doc.get("furniture", []), registry.furniture_by_id, FURNITURE_CATALOG_PATH, "furniture")
	for fid: Variant in registry.furniture_by_id.keys():
		var rec: Dictionary = registry.furniture_by_id[fid] as Dictionary
		var sc: String = str(rec.get("short_code", "")).strip_edges()
		if sc.is_empty():
			registry._record_error("Missing short_code on furniture '%s'." % str(fid))
		elif registry.furniture_by_short_code.has(sc):
			registry._record_error("Duplicate furniture short_code '%s'." % sc)
		else:
			registry.furniture_by_short_code[sc] = rec
	return true


static func get_all_furniture(furniture_by_id: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array[String] = []
	for key: Variant in furniture_by_id.keys():
		ids.append(str(key))
	ids.sort()
	for fid: String in ids:
		out.append((furniture_by_id[fid] as Dictionary).duplicate(true))
	return out


static func get_furniture_by_layer(furniture_by_id: Dictionary, layer: String) -> Array[Dictionary]:
	var target: String = layer.strip_edges()
	var out: Array[Dictionary] = []
	for rec: Dictionary in get_all_furniture(furniture_by_id):
		if str(rec.get("layer", "")) == target:
			out.append(rec)
	return out
