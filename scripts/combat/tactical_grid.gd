class_name TacticalGrid
extends RefCounted
## TacticalGrid — deterministic XZ tactical board model decoupled from 3D visuals (P1-T1).
##
## Cells are stored in row-major order (z * width + x) so sequential iteration
## always visits coordinates in strict deterministic (z ASC, x ASC) order.

const SCHEMA_VERSION: int = 1
const DECAYING_SURFACES: Array[StringName] = [
	&"smoke_cloud", &"steam_mist", &"thermal_updraft", &"fragile_ice_bridge",
	&"aether_bridge", &"hardened_tar", &"sheet_ice", &"frosted_grass",
	&"luminous_moss", &"astral_flame",
]

var width: int = 0
var height: int = 0
var cells: Array[TileState] = []
var actors_by_id: Dictionary = {}


func _init(w: int = 0, h: int = 0, default_terrain: StringName = &"stone_floor") -> void:
	if w > 0 and h > 0:
		resize_grid(w, h, default_terrain)


func resize_grid(w: int, h: int, default_terrain: StringName = &"stone_floor") -> void:
	width = maxi(0, w)
	height = maxi(0, h)
	cells.clear()
	for z: int in range(height):
		for x: int in range(width):
			cells.append(TileState.new(Vector2i(x, z), default_terrain, 0))


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func get_tile(cell: Vector2i) -> TileState:
	if not in_bounds(cell):
		return null
	return cells[cell.y * width + cell.x]


func set_base_terrain(cell: Vector2i, terrain: StringName, structural_hp: int = 0) -> void:
	var tile: TileState = get_tile(cell)
	if tile == null:
		return
	tile.base_terrain = terrain
	if terrain == &"ruin_pillar" and structural_hp <= 0:
		tile.structural_hp = 2
	else:
		tile.structural_hp = maxi(0, structural_hp)


func set_surface(cell: Vector2i, surface: StringName, ttl: int = -1) -> void:
	var tile: TileState = get_tile(cell)
	if tile == null:
		return
	if surface == &"" or surface == &"none":
		tile.surface_state = &""
		tile.ttl = -1
		return
	tile.surface_state = surface
	tile.ttl = ttl


func set_gas_overlay(cell: Vector2i, gas: StringName, duration: int) -> void:
	var tile: TileState = get_tile(cell)
	if tile == null:
		return
	if gas == &"" or duration <= 0:
		tile.gas_state = &""
		tile.smoke_ttl = 0
		return
	tile.gas_state = gas
	tile.smoke_ttl = duration


func set_occupant(cell: Vector2i, actor_id: StringName) -> void:
	var tile: TileState = get_tile(cell)
	if tile == null:
		return
	tile.occupant_id = actor_id


func clear_occupant(cell: Vector2i) -> void:
	set_occupant(cell, &"")


func get_occupant(cell: Vector2i) -> StringName:
	var tile: TileState = get_tile(cell)
	if tile == null:
		return &""
	return tile.occupant_id


func tick_environment_step1(actor_registry: Dictionary = {}) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var registry: Dictionary = actor_registry if not actor_registry.is_empty() else actors_by_id
	for z: int in range(height):
		for x: int in range(width):
			var tile: TileState = cells[z * width + x]
			_tick_tile_surface(tile, x, z, registry, events)
			_tick_tile_gas(tile, x, z, events)
			_tick_tile_rune(tile, x, z, events)
	return events


func to_dict() -> Dictionary:
	var serialized_cells: Array[Dictionary] = []
	for tile: TileState in cells:
		serialized_cells.append(tile.to_dict())
	return {
		"schema_version": SCHEMA_VERSION,
		"width": width,
		"height": height,
		"cells": serialized_cells,
	}


static func from_dict(data: Dictionary) -> TacticalGrid:
	var w: int = maxi(0, int(data.get("width", 0)))
	var h: int = maxi(0, int(data.get("height", 0)))
	var grid: TacticalGrid = TacticalGrid.new(w, h)
	var raw_cells: Variant = data.get("cells", [])
	if raw_cells is Array:
		for raw_cell: Variant in raw_cells as Array:
			if not (raw_cell is Dictionary):
				continue
			var tile: TileState = TileState.from_dict(raw_cell as Dictionary)
			if grid.in_bounds(tile.coords):
				grid.cells[tile.coords.y * grid.width + tile.coords.x] = tile
	return grid


func _tick_tile_surface(tile: TileState, x: int, z: int, registry: Dictionary, events: Array[Dictionary]) -> void:
	if tile.surface_state == &"burning_ember":
		if tile.occupant_id != &"":
			var actor: Variant = _lookup_actor(registry, tile.occupant_id)
			if not _actor_has_tag(actor, "flying") and not _actor_has_tag(actor, "fireproof"):
				_apply_fire_damage(actor, 1)
				events.append({"type": "env_fire_damage", "cell": [x, z], "actor_id": String(tile.occupant_id), "amount": 1})
		if tile.ttl >= 0:
			tile.ttl -= 1
			if tile.ttl <= 0:
				tile.surface_state = &""
				tile.ttl = -1
				if tile.base_terrain == &"moss_grass":
					tile.base_terrain = &"stone_floor"
				events.append({"type": "surface_expired", "cell": [x, z], "surface": "burning_ember"})
	elif DECAYING_SURFACES.has(tile.surface_state) and tile.ttl > 0:
		tile.ttl -= 1
		if tile.ttl <= 0:
			var expired: String = String(tile.surface_state)
			tile.surface_state = &""
			tile.ttl = -1
			events.append({"type": "surface_expired", "cell": [x, z], "surface": expired})


func _tick_tile_gas(tile: TileState, x: int, z: int, events: Array[Dictionary]) -> void:
	if tile.smoke_ttl <= 0:
		return
	tile.smoke_ttl -= 1
	if tile.smoke_ttl <= 0:
		var expired_gas: String = String(tile.gas_state) if tile.gas_state != &"" else "smoke_cloud"
		tile.gas_state = &""
		tile.smoke_ttl = 0
		events.append({"type": "gas_expired", "cell": [x, z], "gas": expired_gas})


func _tick_tile_rune(tile: TileState, x: int, z: int, events: Array[Dictionary]) -> void:
	if tile.base_terrain != &"resonance_rune":
		return
	if tile.rune_cooldown > 0:
		tile.rune_cooldown -= 1
		return
	if tile.surface_state != &"muted_rune" and tile.occupant_id != &"":
		tile.rune_charge = mini(tile.rune_charge + 1, 2)
		events.append({"type": "rune_charge", "cell": [x, z], "actor_id": String(tile.occupant_id), "rune_charge": tile.rune_charge})


func _lookup_actor(registry: Dictionary, actor_id: StringName) -> Variant:
	if registry.has(actor_id):
		return registry[actor_id]
	var str_id: String = String(actor_id)
	if registry.has(str_id):
		return registry[str_id]
	return null


func _actor_has_tag(actor: Variant, tag_lower: String) -> bool:
	if actor == null:
		return false
	var raw_tags: Variant = null
	var weight_val: String = ""
	if actor is Dictionary:
		var d: Dictionary = actor as Dictionary
		raw_tags = d.get("tags", [])
		weight_val = str(d.get("weight_class", "")).to_lower()
	elif actor is Object:
		var obj: Object = actor as Object
		if obj.has_method("has_tag"):
			return bool(obj.call("has_tag", tag_lower))
		if "tags" in obj:
			raw_tags = obj.get("tags")
		if "weight_class" in obj:
			weight_val = str(obj.get("weight_class")).to_lower()
	if tag_lower == "flying" and weight_val == "flying":
		return true
	if raw_tags is Array:
		for item: Variant in raw_tags as Array:
			if str(item).to_lower() == tag_lower:
				return true
	elif raw_tags is PackedStringArray:
		for item: String in raw_tags as PackedStringArray:
			if item.to_lower() == tag_lower:
				return true
	return false


func _apply_fire_damage(actor: Variant, amount: int) -> void:
	if actor is Dictionary:
		var d: Dictionary = actor as Dictionary
		if d.has("hp"):
			d["hp"] = maxi(0, int(d["hp"]) - amount)
	elif actor is Object:
		var obj: Object = actor as Object
		if obj.has_method("apply_damage"):
			obj.call("apply_damage", amount, true)
		elif "hp" in obj:
			obj.set("hp", maxi(0, int(obj.get("hp")) - amount))
