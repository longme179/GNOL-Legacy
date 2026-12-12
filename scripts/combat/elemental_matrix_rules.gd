class_name ElementalMatrixRules
extends RefCounted
## ElementalMatrixRules — 8x8 elemental & derived surface rule tables (P1-T3).

const FIRE: StringName = &"FIRE"
const LIGHTNING: StringName = &"LIGHTNING"
const FROST: StringName = &"FROST"
const WIND: StringName = &"WIND"
const PHYSICAL: StringName = &"PHYSICAL"
const WATER: StringName = &"WATER"
const OIL: StringName = &"OIL"
const ARCANE: StringName = &"ARCANE"


static func lookup_derived(tile_key: StringName, el: StringName) -> Dictionary:
	match tile_key:
		&"oil_slicked_water":
			if el == FIRE:
				return _r(tile_key, el, true, &"", &"burning_ember", 2, &"", 0, &"OIL_IGNITION", 1, FIRE)
			if el == LIGHTNING:
				return _r(tile_key, el, true, &"", &"", -2, &"", 0, &"FLOOD_LIGHTNING", 1, LIGHTNING, &"shocked", false, false, 0, 0, 0, -1, false, FIRE)
			if el == FROST:
				return _r(tile_key, el, true, &"", &"slick_black_ice", -1, &"", 0, &"", 0, &"", &"oiled")
			return water_rule(tile_key, el)
		&"dry_grass":
			if el == FIRE or el == LIGHTNING:
				return _r(tile_key, el, true, &"", &"burning_ember", 2, &"smoke_cloud", 2, &"", 1 if el == FIRE else 0, el)
			return grass_rule(tile_key, el)
		&"frosted_grass":
			if el == FIRE:
				return _r(tile_key, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"wet", true)
			return grass_rule(tile_key, el)
		&"hardened_tar":
			if el == FIRE:
				return _r(tile_key, el, true, &"", &"burning_ember", 2, &"", 0, &"OIL_IGNITION", 1, FIRE)
			return oil_rule(tile_key, el)
		&"alchemical_flux":
			var base_oil: Dictionary = oil_rule(tile_key, el)
			base_oil["bonus_ring"] = 1
			base_oil["clear_surface"] = true
			return base_oil
		&"reinforced_permafrost", &"slick_black_ice", &"mirror_ice":
			return ice_rule(tile_key, el)
		&"brittle_frost":
			if el == PHYSICAL:
				return _r(tile_key, el, true, &"stone_floor", &"", -2, &"", 0, &"ICE_SHARD_BURST", 1, FROST, &"staggered", true, true, 1)
			return pillar_rule(tile_key, el)
		&"oiled_pillar":
			if el == FIRE:
				return _r(tile_key, el, true, &"", &"superheated_pillar", -1, &"", 0, &"", 1, FIRE)
			return pillar_rule(tile_key, el)
		&"superheated_pillar", &"active_obelisk":
			return pillar_rule(tile_key, el)
		&"fragile_ice_bridge":
			if el == FIRE or el == PHYSICAL:
				return _r(tile_key, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"wet" if el == FIRE else &"", true)
			return chasm_rule(tile_key, el)
		&"aether_bridge", &"thermal_updraft":
			return chasm_rule(tile_key, el)
		&"muted_rune":
			if el == FIRE or el == WATER:
				return _r(tile_key, el, true, &"", &"", -2, &"", 0, &"", 1 if el == FIRE else 0, el, &"", true)
			return _r(tile_key, el, false)
		_:
			return {}


static func water_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"stone_floor", &"", -2, &"steam_mist", 1, &"", 1, FIRE, &"", true)
		LIGHTNING: return _r(tk, el, true, &"", &"", -2, &"", 0, &"FLOOD_LIGHTNING", 1, LIGHTNING, &"shocked")
		FROST: return _r(tk, el, true, &"", &"sheet_ice", -1, &"", 0, &"", 0, &"", &"rooted")
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"WATER_RIPPLE", 0, &"", &"wet")
		PHYSICAL: return _r(tk, el, true, &"", &"", -2, &"", 0, &"WATER_SPLASH", 0, &"", &"wet")
		WATER: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"wet")
		OIL: return _r(tk, el, true, &"", &"oil_slicked_water", -1)
		ARCANE: return _r(tk, el, true, &"", &"", -2, &"", 0, &"ARCANE_WATER_PULSE")
		_: return _r(tk, el, false)


static func grass_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"", &"burning_ember", 2, &"smoke_cloud", 2, &"", 1, FIRE)
		LIGHTNING: return _r(tk, el, true, &"", &"dry_grass", -1)
		FROST: return _r(tk, el, true, &"", &"frosted_grass", 2)
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"", false, false, 0, 0, 1)
		PHYSICAL: return _r(tk, el, true, &"stone_floor", &"", -2, &"", 0, &"", 0, &"", &"", true)
		WATER: return _r(tk, el, true, &"", &"lush_sanctuary_grass", 2)
		OIL: return _r(tk, el, true, &"", &"oil_slick", -1)
		ARCANE: return _r(tk, el, true, &"", &"luminous_moss", 3)
		_: return _r(tk, el, false)


static func ember_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"", &"burning_ember", 3, &"", 0, &"", 1, FIRE)
		LIGHTNING: return _r(tk, el, true, &"", &"", -2, &"", 0, &"EMBER_OVERLOAD", 1, LIGHTNING, &"", true)
		FROST: return _r(tk, el, true, &"", &"", -2, &"steam_mist", 1, &"", 0, &"", &"", true)
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"FIRESTORM_SPREAD")
		PHYSICAL: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 1, FIRE)
		WATER: return _r(tk, el, true, &"", &"", -2, &"steam_mist", 1, &"", 0, &"", &"", true)
		OIL: return _r(tk, el, true, &"", &"burning_ember", 3, &"", 0, &"", 2, FIRE)
		ARCANE: return _r(tk, el, true, &"", &"astral_flame", 2, &"", 0, &"", 2, ARCANE)
		_: return _r(tk, el, false)


static func oil_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"", &"burning_ember", 2, &"", 0, &"OIL_IGNITION", 1, FIRE)
		LIGHTNING: return _r(tk, el, true, &"", &"burning_ember", 2, &"", 0, &"", 1, FIRE)
		FROST: return _r(tk, el, true, &"", &"hardened_tar", 2)
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"OIL_SHIFT")
		PHYSICAL: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"oiled")
		WATER: return _r(tk, el, true, &"shallow_water", &"", -2, &"", 0, &"WATER_WASH_OIL", 0, &"", &"", true)
		OIL: return _r(tk, el, true, &"", &"", -2, &"", 0, &"OIL_SPREAD")
		ARCANE: return _r(tk, el, true, &"", &"alchemical_flux", -1)
		_: return _r(tk, el, false)


static func ice_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"shallow_water", &"", -2, &"", 0, &"", 0, &"", &"wet", true)
		LIGHTNING: return _r(tk, el, true, &"", &"", -2, &"", 0, &"ICE_LINEAR_LIGHTNING", 1, LIGHTNING)
		FROST: return _r(tk, el, true, &"", &"reinforced_permafrost", -1)
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"GALE_SKATE")
		PHYSICAL: return _r(tk, el, true, &"shallow_water", &"", -2, &"", 0, &"", 1, &"PIERCE", &"", true)
		WATER: return _r(tk, el, true, &"", &"", -2, &"", 0, &"ICE_ACCRETE")
		OIL: return _r(tk, el, true, &"", &"slick_black_ice", -1, &"", 0, &"", 0, &"", &"oiled")
		ARCANE: return _r(tk, el, true, &"", &"mirror_ice", -1)
		_: return _r(tk, el, false)


static func pillar_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"", &"superheated_pillar", -1)
		LIGHTNING: return _r(tk, el, true, &"", &"", -2, &"", 0, &"PILLAR_ARC", 1, LIGHTNING)
		FROST: return _r(tk, el, true, &"", &"brittle_frost", -1)
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"", false, true, 2)
		PHYSICAL: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"", false, true, 1)
		WATER: return _r(tk, el, true)
		OIL: return _r(tk, el, true, &"", &"oiled_pillar", -1)
		ARCANE: return _r(tk, el, true, &"", &"active_obelisk", -1)
		_: return _r(tk, el, false)


static func chasm_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"", &"thermal_updraft", 2)
		LIGHTNING: return _r(tk, el, true, &"", &"", -2, &"", 0, &"", 0, &"", &"staggered")
		FROST: return _r(tk, el, true, &"", &"fragile_ice_bridge", 1)
		WIND: return _r(tk, el, true, &"", &"", -2, &"", 0, &"VORTEX_PULL")
		PHYSICAL: return _r(tk, el, true, &"stone_bridge", &"", -2, &"", 0, &"", 0, &"", &"", true)
		WATER, OIL: return _r(tk, el, false)
		ARCANE: return _r(tk, el, true, &"", &"aether_bridge", 3)
		_: return _r(tk, el, false)


static func rune_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		FIRE: return _r(tk, el, true, &"", &"solar_rune", -1)
		LIGHTNING: return _r(tk, el, true, &"", &"storm_rune", -1, &"", 0, &"RUNE_STORM_CHAIN", 1, LIGHTNING)
		FROST: return _r(tk, el, true, &"", &"glacier_rune", -1, &"", 0, &"RUNE_GLACIER_SEED")
		WIND: return _r(tk, el, true, &"", &"zephyr_rune", -1, &"", 0, &"", 0, &"", &"", false, false, 0, 2)
		PHYSICAL: return _r(tk, el, true, &"", &"", -2, &"", 0, &"RUNE_PULSE_PUSH")
		WATER: return _r(tk, el, true, &"", &"tide_rune", -1, &"", 0, &"RUNE_TIDE_HEAL")
		OIL: return _r(tk, el, true, &"", &"muted_rune", -1)
		ARCANE: return _r(tk, el, true, &"", &"", -2, &"", 0, &"RUNE_OVERCHARGE_CASCADE", 0, &"", &"", true, false, 0, 0, 0, 3)
		_: return _r(tk, el, false)


static func floor_rule(tk: StringName, el: StringName) -> Dictionary:
	match el:
		WATER: return _r(tk, el, true, &"shallow_water")
		OIL: return _r(tk, el, true, &"", &"oil_slick", -1)
		FROST: return _r(tk, el, true, &"", &"sheet_ice", -1)
		_: return _r(tk, el, false)


static func empty_rule(tile_key: StringName, el: StringName) -> Dictionary:
	return _r(tile_key, el, false)


static func _r(
	tile_key: StringName, el: StringName, has_rx: bool,
	new_base: StringName = &"", new_surf: StringName = &"", new_ttl: int = -2,
	gas: StringName = &"", smoke_ttl: int = 0, bfs_kind: StringName = &"",
	dmg: int = 0, dmg_type: StringName = &"", status: StringName = &"",
	clear_surf: bool = false, topple: bool = false, pillar_dmg: int = 0,
	free_dash: int = 0, push_dist: int = 0, rune_cd: int = -1,
	bonus_ring: bool = false, secondary_el: StringName = &""
) -> Dictionary:
	return {
		"tile_key": tile_key, "element": el, "has_reaction": has_rx,
		"new_base_terrain": new_base, "new_surface": new_surf, "new_ttl": new_ttl,
		"clear_surface": clear_surf, "gas_state": gas, "smoke_ttl": smoke_ttl,
		"bfs_chain_kind": bfs_kind, "damage": dmg, "damage_type": dmg_type,
		"status_applied": status, "topple_pillar": topple, "pillar_damage": pillar_dmg,
		"free_dash": free_dash, "push_distance": push_dist, "rune_cooldown": rune_cd,
		"bonus_ring": 1 if bonus_ring else 0, "secondary_element": secondary_el,
	}
