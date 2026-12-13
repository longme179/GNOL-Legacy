class_name ResonancePrestigeRules
extends RefCounted
## ResonancePrestigeRules — deterministic Rift floor mutations & turn hazards for Heat 0..10 (P4-T4).


static func compute_threat_budget_bonus(heat: int) -> int:
	var safe_heat: int = clampi(heat, 0, ResonancePrestigeModifier.MAX_HEAT)
	return (2 if safe_heat >= 1 else 0) + (2 if safe_heat >= 10 else 0)


static func apply_tier_cfg_adjustments(tier_cfg: Dictionary, heat: int) -> Dictionary:
	var out: Dictionary = tier_cfg.duplicate(true)
	var safe_heat: int = clampi(heat, 0, ResonancePrestigeModifier.MAX_HEAT)
	if safe_heat >= 4:
		out["elite_squad_chance_pct"] = clampi(int(out.get("elite_squad_chance_pct", 10)) + 25, 0, 100)
	if safe_heat >= 10:
		out["max_enemies"] = clampi(maxi(int(out.get("max_enemies", 3)), 6), 2, 6)
	return out


static func apply_floor_mutations(
	grid: TacticalGrid,
	world_stream: RandomNumberGenerator,
	heat: int,
	start_cell: Vector2i,
	wp_cell: Vector2i
) -> Dictionary:
	var summary: Dictionary = {
		"chasm_added": 0,
		"water_added": 0,
		"oil_added": 0,
		"ice_added": 0,
		"rune_added": 0,
	}
	var safe_heat: int = clampi(heat, 0, ResonancePrestigeModifier.MAX_HEAT)
	if grid == null or world_stream == null or safe_heat <= 0:
		return summary

	var protected: Dictionary = _build_protected_cells(grid, start_cell, wp_cell)
	if safe_heat >= 3:
		summary["chasm_added"] = _mutate_perimeter_chasms(grid, world_stream, protected, 4)
	if safe_heat >= 5:
		summary["water_added"] = _mutate_interior_terrains(grid, world_stream, protected, &"shallow_water", 3)
	if safe_heat >= 6:
		summary["oil_added"] = _mutate_interior_surfaces(grid, world_stream, protected, &"oil_slick", -1, 3)
	if safe_heat >= 7:
		summary["ice_added"] = _mutate_interior_surfaces(grid, world_stream, protected, &"sheet_ice", -1, 3)
	if safe_heat >= 9:
		summary["rune_added"] = _mutate_interior_terrains(grid, world_stream, protected, &"resonance_rune", 2)
	return summary


static func apply_turn_hazards(
	grid: TacticalGrid,
	actors: Dictionary,
	rng: DeterministicRNG,
	turn_index: int,
	heat: int,
	out_events: Array[Dictionary]
) -> void:
	var safe_heat: int = clampi(heat, 0, ResonancePrestigeModifier.MAX_HEAT)
	if grid == null or rng == null or safe_heat <= 0 or turn_index <= 0:
		return

	if safe_heat >= 2 and turn_index % 3 == 0:
		var pillar_cell: Vector2i = _pick_empty_stone_cell(grid, actors, rng.world_stream)
		if pillar_cell.x >= 0:
			grid.set_base_terrain(pillar_cell, &"ruin_pillar", 2)
			out_events.append({
				"type": "prestige_seismic_pillar",
				"cell": [pillar_cell.x, pillar_cell.y],
				"turn": turn_index,
				"heat": safe_heat,
			})

	if safe_heat >= 8 and turn_index % 4 == 0:
		var ember_cell: Vector2i = _pick_empty_stone_cell(grid, actors, rng.world_stream)
		if ember_cell.x >= 0:
			grid.set_surface(ember_cell, &"burning_ember", 2)
			out_events.append({
				"type": "prestige_ember_vent",
				"cell": [ember_cell.x, ember_cell.y],
				"turn": turn_index,
				"heat": safe_heat,
			})


static func format_cumulative_rules(ctx: Node, heat: int, reg: ResourceRegistry) -> String:
	var safe_heat: int = clampi(heat, 0, ResonancePrestigeModifier.MAX_HEAT)
	if safe_heat <= 0:
		return "- " + InventoryModalView.t(ctx, &"PRESTIGE_HEAT_0_DESC")
	var lines: PackedStringArray = PackedStringArray()
	for h: int in range(1, safe_heat + 1):
		var td: Dictionary = ResonancePrestigeModifier.get_tier_for_heat(h, reg)
		var nk: StringName = StringName(str(td.get("name_key", "PRESTIGE_HEAT_%d_NAME" % h)))
		var dk: StringName = StringName(str(td.get("desc_key", "PRESTIGE_HEAT_%d_DESC" % h)))
		lines.append("- %s: %s" % [InventoryModalView.t(ctx, nk), InventoryModalView.t(ctx, dk)])
	return "\n".join(lines)


static func _build_protected_cells(grid: TacticalGrid, start_cell: Vector2i, wp_cell: Vector2i) -> Dictionary:
	var protected: Dictionary = {}
	if grid.in_bounds(start_cell):
		protected[start_cell] = true
		for dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nb: Vector2i = start_cell + dir
			if grid.in_bounds(nb):
				protected[nb] = true
	if wp_cell.x >= 0 and grid.in_bounds(wp_cell):
		protected[wp_cell] = true
	return protected


static func _mutate_perimeter_chasms(
	grid: TacticalGrid,
	world_stream: RandomNumberGenerator,
	protected: Dictionary,
	target_count: int
) -> int:
	var candidates: Array[Vector2i] = []
	for z: int in range(grid.height):
		for x: int in range(grid.width):
			if x != 0 and x != grid.width - 1 and z != 0 and z != grid.height - 1:
				continue
			var c: Vector2i = Vector2i(x, z)
			if protected.has(c):
				continue
			var tile: TileState = grid.get_tile(c)
			if tile != null and tile.base_terrain != &"chasm_pit":
				candidates.append(c)
	return _apply_terrain_picks(grid, world_stream, candidates, &"chasm_pit", 0, target_count)


static func _mutate_interior_terrains(
	grid: TacticalGrid,
	world_stream: RandomNumberGenerator,
	protected: Dictionary,
	terrain_id: StringName,
	target_count: int
) -> int:
	var candidates: Array[Vector2i] = []
	for z: int in range(1, grid.height - 1):
		for x: int in range(1, grid.width - 1):
			var c: Vector2i = Vector2i(x, z)
			if protected.has(c):
				continue
			var tile: TileState = grid.get_tile(c)
			if tile != null and (tile.base_terrain == &"stone_floor" or tile.base_terrain == &"moss_grass"):
				candidates.append(c)
	return _apply_terrain_picks(grid, world_stream, candidates, terrain_id, 0, target_count)


static func _mutate_interior_surfaces(
	grid: TacticalGrid,
	world_stream: RandomNumberGenerator,
	protected: Dictionary,
	surface_id: StringName,
	ttl: int,
	target_count: int
) -> int:
	var candidates: Array[Vector2i] = []
	for z: int in range(1, grid.height - 1):
		for x: int in range(1, grid.width - 1):
			var c: Vector2i = Vector2i(x, z)
			if protected.has(c):
				continue
			var tile: TileState = grid.get_tile(c)
			if tile != null and tile.is_walkable(false) and not tile.is_hazard_pit() and tile.surface_state == &"":
				candidates.append(c)
	var added: int = 0
	while added < target_count and not candidates.is_empty():
		var idx: int = world_stream.randi_range(0, candidates.size() - 1)
		var cell: Vector2i = candidates[idx]
		candidates.remove_at(idx)
		grid.set_surface(cell, surface_id, ttl)
		added += 1
	return added


static func _apply_terrain_picks(
	grid: TacticalGrid,
	world_stream: RandomNumberGenerator,
	candidates: Array[Vector2i],
	terrain_id: StringName,
	structural_hp: int,
	target_count: int
) -> int:
	var added: int = 0
	while added < target_count and not candidates.is_empty():
		var idx: int = world_stream.randi_range(0, candidates.size() - 1)
		var cell: Vector2i = candidates[idx]
		candidates.remove_at(idx)
		grid.set_base_terrain(cell, terrain_id, structural_hp)
		if terrain_id == &"chasm_pit":
			grid.set_surface(cell, &"", -1)
		added += 1
	return added


static func _pick_empty_stone_cell(
	grid: TacticalGrid,
	actors: Dictionary,
	world_stream: RandomNumberGenerator
) -> Vector2i:
	var occupied: Dictionary = {}
	for k: Variant in actors.keys():
		var actor: CombatActorState = actors[k] as CombatActorState
		if actor != null and actor.alive:
			occupied[actor.cell] = true
	var candidates: Array[Vector2i] = []
	for z: int in range(grid.height):
		for x: int in range(grid.width):
			var c: Vector2i = Vector2i(x, z)
			if occupied.has(c):
				continue
			var tile: TileState = grid.get_tile(c)
			if tile != null and tile.base_terrain == &"stone_floor" and tile.surface_state == &"" and tile.occupant_id == &"":
				candidates.append(c)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	return candidates[world_stream.randi_range(0, candidates.size() - 1)]
