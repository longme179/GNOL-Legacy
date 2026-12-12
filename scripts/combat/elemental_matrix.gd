class_name ElementalMatrix
extends RefCounted
## ElementalMatrix — deterministic 8x8 elemental & tactical tile rule API (P1-T3).

const FIRE: StringName = &"FIRE"
const LIGHTNING: StringName = &"LIGHTNING"
const FROST: StringName = &"FROST"
const WIND: StringName = &"WIND"
const PHYSICAL: StringName = &"PHYSICAL"
const WATER: StringName = &"WATER"
const OIL: StringName = &"OIL"
const ARCANE: StringName = &"ARCANE"

const ELEMENTS: Array[StringName] = [FIRE, LIGHTNING, FROST, WIND, PHYSICAL, WATER, OIL, ARCANE]


static func normalize_element(raw: StringName) -> StringName:
	var key: String = String(raw).strip_edges().to_upper()
	match key:
		"FIRE", "FLAME", "HEAT":
			return FIRE
		"LIGHTNING", "SHOCK", "STORM", "THUNDER":
			return LIGHTNING
		"FROST", "ICE", "COLD":
			return FROST
		"WIND", "FORCE", "GALE":
			return WIND
		"PHYSICAL", "PHYSICAL_IMPACT", "SLAM", "CRUSH":
			return PHYSICAL
		"WATER", "HYDRO", "WET":
			return WATER
		"OIL", "TAR":
			return OIL
		"ARCANE", "ARCANE_RESONANCE", "RESONANCE":
			return ARCANE
		_:
			return StringName(key)


static func resolve_tile_key(tile: TileState) -> StringName:
	if tile == null:
		return &""
	if tile.base_terrain == &"resonance_rune":
		return &"muted_rune" if tile.surface_state == &"muted_rune" else &"resonance_rune"
	if tile.surface_state != &"" and tile.surface_state != &"none":
		if tile.surface_state != &"smoke_cloud" and tile.surface_state != &"steam_mist":
			return tile.surface_state
	return tile.base_terrain


static func evaluate_tile(tile: TileState, element: StringName) -> Dictionary:
	return lookup_reaction(resolve_tile_key(tile), normalize_element(element))


static func lookup_reaction(tile_key: StringName, raw_element: StringName) -> Dictionary:
	var el: StringName = normalize_element(raw_element)
	var derived: Dictionary = ElementalMatrixRules.lookup_derived(tile_key, el)
	if not derived.is_empty():
		return derived
	match tile_key:
		&"shallow_water":
			return ElementalMatrixRules.water_rule(tile_key, el)
		&"moss_grass":
			return ElementalMatrixRules.grass_rule(tile_key, el)
		&"burning_ember":
			return ElementalMatrixRules.ember_rule(tile_key, el)
		&"oil_slick":
			return ElementalMatrixRules.oil_rule(tile_key, el)
		&"sheet_ice":
			return ElementalMatrixRules.ice_rule(tile_key, el)
		&"ruin_pillar":
			return ElementalMatrixRules.pillar_rule(tile_key, el)
		&"chasm_pit", &"deep_water":
			return ElementalMatrixRules.chasm_rule(tile_key, el)
		&"resonance_rune":
			return ElementalMatrixRules.rune_rule(tile_key, el)
		&"stone_floor", &"stone_bridge":
			return ElementalMatrixRules.floor_rule(tile_key, el)
		_:
			return ElementalMatrixRules.empty_rule(tile_key, el)


static func apply_to_tile(tile: TileState, spec: Dictionary) -> void:
	if tile == null or spec.is_empty():
		return
	var new_base: StringName = spec.get("new_base_terrain", &"") as StringName
	if new_base != &"":
		if not (tile.base_terrain == &"deep_water" and new_base == &"shallow_water"):
			tile.base_terrain = new_base
		if new_base == &"stone_floor":
			tile.structural_hp = 0
	if bool(spec.get("clear_surface", false)):
		tile.surface_state = &""
		tile.ttl = -1
	var new_surface: StringName = spec.get("new_surface", &"") as StringName
	if new_surface != &"":
		tile.surface_state = new_surface
		var new_ttl: int = int(spec.get("new_ttl", -2))
		if new_ttl >= -1:
			tile.ttl = new_ttl
	var gas: StringName = spec.get("gas_state", &"") as StringName
	if gas != &"":
		tile.gas_state = gas
		tile.smoke_ttl = maxi(1, int(spec.get("smoke_ttl", 1)))
	var rune_cd: int = int(spec.get("rune_cooldown", -1))
	if rune_cd >= 0:
		tile.rune_cooldown = rune_cd
		tile.rune_charge = 0
