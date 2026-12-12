class_name RelicPedestal3D
extends Node3D
## RelicPedestal3D — interactive Hideout plinth displaying a donated Archive relic + tier aura (P3-T4).

const DEFAULT_RELIC_SPRITE: String = "res://assets/sprites/sheets/spr_weapon_relic_staff.png"
const FALLBACK_PROP_SPRITE: String = "res://assets/sprites/props/prop_relic_bookshelf.png"
const BASE_SPRITE_Y: float = 0.48
const BOB_AMPLITUDE: float = 0.045
const BOB_SPEED: float = 2.4

const RARITY_COLORS: Dictionary = {
	"COMMON": Color("#B8B2A6"),
	"UNCOMMON": Color("#6BD488"),
	"RARE": Color("#5EC8FF"),
	"RELIC": Color("#FFBE48"),
	"MYTHIC": Color("#D88CFF"),
}

var pedestal_id: String = ""
var relic_id: String = ""
var displayed_item_id: String = ""
var displayed_tier: int = 1
var displayed_rarity: String = "COMMON"
var affix_ids: Array[String] = []
var facing_rot: int = 0
var grid_cell: Vector2i = Vector2i.ZERO
var _entry: Dictionary = {}
var _registry: ResourceRegistry = null
var _bob_phase: float = 0.0

var _plinth_mesh: MeshInstance3D = null
var _tier_halo: MeshInstance3D = null
var _relic_sprite: Sprite3D = null
var _aura_light: OmniLight3D = null


func _ready() -> void:
	_bind_visuals()


func _process(delta: float) -> void:
	if _relic_sprite == null or not _relic_sprite.visible or DisplayServer.get_name() == "headless":
		return
	_bob_phase += delta * BOB_SPEED
	_relic_sprite.position.y = BASE_SPRITE_Y + sin(_bob_phase) * BOB_AMPLITUDE


func configure(entry: Dictionary, registry: ResourceRegistry = null) -> void:
	_bind_visuals()
	_registry = registry if registry != null else _load_fallback_registry()
	_entry = entry.duplicate(true)
	pedestal_id = str(entry.get("pedestal_id", ""))
	grid_cell = Vector2i(int(entry.get("x", 0)), int(entry.get("z", 0)))
	facing_rot = HideoutGridManager.normalize_rot(int(entry.get("rot", 0)))
	relic_id = str(entry.get("relic_id", "")).strip_edges()
	displayed_item_id = str(entry.get("displayed_item_id", "")).strip_edges()
	var relic_rec: Dictionary = _resolve_relic_record()
	if displayed_item_id.is_empty() and not relic_rec.is_empty():
		displayed_item_id = str(relic_rec.get("item_id", "")).strip_edges()
	if relic_id.is_empty() and not relic_rec.is_empty():
		relic_id = str(relic_rec.get("id", "")).strip_edges()
	displayed_tier = maxi(1, int(entry.get("displayed_tier", relic_rec.get("min_tier", 1))))
	displayed_rarity = str(entry.get("displayed_rarity", "RELIC" if not relic_rec.is_empty() else "COMMON")).to_upper()
	affix_ids.clear()
	var raw_affixes: Variant = entry.get("affix_ids", [])
	if raw_affixes is Array:
		for af: Variant in raw_affixes as Array:
			var aid: String = str(af).strip_edges()
			if not aid.is_empty():
				affix_ids.append(aid)
	_apply_visual_state(relic_rec)


func is_empty_pedestal() -> bool:
	return displayed_item_id.is_empty() and relic_id.is_empty()


func get_cell() -> Vector2i:
	return grid_cell


func get_entry() -> Dictionary:
	return _entry.duplicate(true)


func get_aura_color() -> Color:
	if is_empty_pedestal():
		return Color(0.45, 0.42, 0.48)
	return RARITY_COLORS.get(displayed_rarity, RARITY_COLORS["RELIC"]) as Color


func get_relic_sprite() -> Sprite3D:
	_bind_visuals()
	return _relic_sprite


func get_aura_light() -> OmniLight3D:
	_bind_visuals()
	return _aura_light


func get_inspection_text() -> String:
	if is_empty_pedestal():
		return HideoutPropBuilder.t(self, &"PEDESTAL_EMPTY_INSPECT")
	var reg: ResourceRegistry = _registry if _registry != null else _load_fallback_registry()
	var item_def: Dictionary = reg.get_item(displayed_item_id)
	var relic_rec: Dictionary = _resolve_relic_record()
	var name_key: String = str(relic_rec.get("i18n_name_key", item_def.get("name_key", _entry.get("name_key", "FURNITURE_RELIC_PEDESTAL_NAME"))))
	var item_name: String = HideoutPropBuilder.t(self, StringName(name_key))
	var header: String = HideoutPropBuilder.t(self, &"PEDESTAL_INSPECT_HEADER", {
		"name": item_name,
		"tier": displayed_tier,
		"rarity": displayed_rarity,
	})
	var affix_line: String = _format_affixes_line(reg)
	var lore_key: String = str(relic_rec.get("i18n_lore_key", ""))
	if lore_key.is_empty() or not _has_i18n_key(lore_key):
		lore_key = str(item_def.get("desc_key", _entry.get("desc_key", "FURNITURE_RELIC_PEDESTAL_DESC")))
	var lore_text: String = HideoutPropBuilder.t(self, StringName(lore_key))
	return HideoutPropBuilder.t(self, &"PEDESTAL_INSPECT_BODY", {
		"header": header,
		"affixes": affix_line,
		"lore": lore_text,
	})


static func get_donated_relic_options(meta: Dictionary, registry: ResourceRegistry) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var donated: Variant = meta.get("donated_relic_ids", [])
	if not (donated is Array) or registry == null:
		return out
	for raw_id: Variant in donated as Array:
		var rid: String = str(raw_id).strip_edges()
		var rec: Dictionary = registry.get_relic(rid)
		if not rec.is_empty():
			out.append(rec)
	return out


func _apply_visual_state(relic_rec: Dictionary) -> void:
	if _plinth_mesh != null:
		_plinth_mesh.rotation_degrees.y = -float(facing_rot)
	var aura_col: Color = get_aura_color()
	var empty: bool = is_empty_pedestal()
	if _tier_halo != null:
		var mat: StandardMaterial3D = _tier_halo.material_override as StandardMaterial3D
		if mat == null:
			mat = StandardMaterial3D.new()
			_tier_halo.material_override = mat
		mat.albedo_color = aura_col
		mat.emission_enabled = not empty
		mat.emission = aura_col
		mat.emission_energy_multiplier = 0.8 + minf(1.4, float(displayed_tier) * 0.14)
	if _aura_light != null:
		_aura_light.light_color = aura_col
		_aura_light.light_energy = 0.18 if empty else (0.55 + minf(0.85, float(displayed_tier) * 0.08))
		_aura_light.omni_range = 1.8 if empty else 3.2
	if _relic_sprite != null:
		if empty:
			_relic_sprite.visible = false
		else:
			var tex_path: String = _resolve_sprite_path(relic_rec)
			var tex: Texture2D = load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null
			_relic_sprite.texture = tex
			ResourceRegistryCosmetics.apply_sheet_dimensions(_relic_sprite, tex)
			_relic_sprite.frame_coords = Vector2i.ZERO
			_relic_sprite.flip_h = (facing_rot == 180 or facing_rot == 270)
			_relic_sprite.position.y = BASE_SPRITE_Y
			_relic_sprite.visible = tex != null


func _resolve_sprite_path(relic_rec: Dictionary) -> String:
	if _registry != null and not displayed_item_id.is_empty():
		var item_def: Dictionary = _registry.get_item(displayed_item_id)
		var cvid: String = str(item_def.get("cosmetic_visual_id", "")).strip_edges()
		if not cvid.is_empty():
			var cdef: Dictionary = _registry.get_cosmetic(cvid)
			var sp: String = str(cdef.get("sprite_path", "")).strip_edges()
			if not sp.is_empty() and ResourceLoader.exists(sp):
				return sp
	var rec_sp: String = str(relic_rec.get("sprite_path", "")).strip_edges()
	if not rec_sp.is_empty() and ResourceLoader.exists(rec_sp):
		return rec_sp
	if ResourceLoader.exists(DEFAULT_RELIC_SPRITE):
		return DEFAULT_RELIC_SPRITE
	return FALLBACK_PROP_SPRITE


func _resolve_relic_record() -> Dictionary:
	if _registry == null:
		return {}
	if not relic_id.is_empty():
		var by_id: Dictionary = _registry.get_relic(relic_id)
		if not by_id.is_empty():
			return by_id
	if not displayed_item_id.is_empty():
		for rid: String in _registry.relic_order:
			var rec: Dictionary = _registry.get_relic(rid)
			if str(rec.get("item_id", "")) == displayed_item_id:
				return rec
	return {}


func _format_affixes_line(reg: ResourceRegistry) -> String:
	if affix_ids.is_empty():
		return HideoutPropBuilder.t(self, &"PEDESTAL_INSPECT_NO_AFFIXES")
	var names: PackedStringArray = PackedStringArray()
	for aid: String in affix_ids:
		var af_def: Dictionary = reg.get_affix(aid)
		var nk: String = str(af_def.get("name_key", ""))
		names.append(HideoutPropBuilder.t(self, StringName(nk)) if not nk.is_empty() else aid)
	return HideoutPropBuilder.t(self, &"PEDESTAL_INSPECT_AFFIXES", {"affixes": ", ".join(names)})


func _has_i18n_key(key: String) -> bool:
	var th: Node = HideoutPropBuilder.al(self, "TranslationHelper")
	return th != null and bool(th.call("has_key", StringName(key)))


func _load_fallback_registry() -> ResourceRegistry:
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	return reg


func _bind_visuals() -> void:
	_plinth_mesh = get_node_or_null("PlinthMesh") as MeshInstance3D
	_tier_halo = get_node_or_null("TierHalo") as MeshInstance3D
	_relic_sprite = get_node_or_null("RelicSprite") as Sprite3D
	_aura_light = get_node_or_null("AuraLight") as OmniLight3D
