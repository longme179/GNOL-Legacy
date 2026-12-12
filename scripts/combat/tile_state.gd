class_name TileState
extends RefCounted
## TileState — pure data model for a single tactical grid cell (P1-T1).
##
## Tracks base terrain, surface states, optional smoke/steam gas overlay,
## remaining TTL, structural HP for destructible pillars, occupant ID,
## and Resonance Rune state. Decoupled from 3D visuals.

const BLOCKING_TERRAINS: Array[StringName] = [
	&"solid_wall",
	&"ruin_pillar",
	&"closed_gate",
]

const LOS_BLOCKING_SURFACES: Array[StringName] = [
	&"smoke_cloud",
	&"steam_mist",
]

const BRIDGE_SURFACES: Array[StringName] = [
	&"fragile_ice_bridge",
	&"aether_bridge",
	&"sheet_ice",
]

var coords: Vector2i = Vector2i.ZERO
var base_terrain: StringName = &"stone_floor"
var surface_state: StringName = &""
var ttl: int = -1
var structural_hp: int = 0
var occupant_id: StringName = &""
var rune_charge: int = 0
var rune_cooldown: int = 0
var rune_tide_used: bool = false
var gas_state: StringName = &""
var smoke_ttl: int = 0


func _init(
	p_coords: Vector2i = Vector2i.ZERO,
	p_base_terrain: StringName = &"stone_floor",
	p_structural_hp: int = 0
) -> void:
	coords = p_coords
	base_terrain = p_base_terrain
	structural_hp = maxi(0, p_structural_hp)
	if base_terrain == &"ruin_pillar" and structural_hp == 0:
		structural_hp = 2


func blocks_movement() -> bool:
	return BLOCKING_TERRAINS.has(base_terrain) or base_terrain == &"rubble_low_cover"


func is_hazard_pit() -> bool:
	if base_terrain != &"chasm_pit" and base_terrain != &"deep_water":
		return false
	return not BRIDGE_SURFACES.has(surface_state)


func is_walkable(is_flying: bool = false) -> bool:
	if BLOCKING_TERRAINS.has(base_terrain):
		return false
	if base_terrain == &"rubble_low_cover":
		return is_flying
	if is_hazard_pit():
		return is_flying
	return true


func blocks_los() -> bool:
	if BLOCKING_TERRAINS.has(base_terrain):
		return true
	if LOS_BLOCKING_SURFACES.has(surface_state):
		return true
	if LOS_BLOCKING_SURFACES.has(gas_state) or smoke_ttl > 0:
		return true
	return false


func to_dict() -> Dictionary:
	return {
		"coords": [coords.x, coords.y],
		"base_terrain": String(base_terrain),
		"surface_state": String(surface_state),
		"ttl": ttl,
		"structural_hp": structural_hp,
		"occupant_id": String(occupant_id),
		"rune_charge": rune_charge,
		"rune_cooldown": rune_cooldown,
		"rune_tide_used": rune_tide_used,
		"gas_state": String(gas_state),
		"smoke_ttl": smoke_ttl,
	}


static func from_dict(data: Dictionary) -> TileState:
	var raw_coords: Variant = data.get("coords", [0, 0])
	var parsed_coords: Vector2i = Vector2i.ZERO
	if raw_coords is Array:
		var arr: Array = raw_coords as Array
		if arr.size() >= 2:
			parsed_coords = Vector2i(int(arr[0]), int(arr[1]))
	var terrain: StringName = StringName(str(data.get("base_terrain", "stone_floor")))
	var hp: int = maxi(0, int(data.get("structural_hp", 0)))
	var tile: TileState = TileState.new(parsed_coords, terrain, hp)
	var surf_str: String = str(data.get("surface_state", ""))
	tile.surface_state = &"" if surf_str == "none" else StringName(surf_str)
	tile.ttl = int(data.get("ttl", -1))
	tile.structural_hp = hp
	tile.occupant_id = StringName(str(data.get("occupant_id", "")))
	tile.rune_charge = clampi(int(data.get("rune_charge", 0)), 0, 2)
	tile.rune_cooldown = maxi(0, int(data.get("rune_cooldown", 0)))
	tile.rune_tide_used = bool(data.get("rune_tide_used", false))
	tile.gas_state = StringName(str(data.get("gas_state", "")))
	tile.smoke_ttl = maxi(0, int(data.get("smoke_ttl", 0)))
	return tile
