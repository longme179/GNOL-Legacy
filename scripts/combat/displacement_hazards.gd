class_name DisplacementHazards
extends RefCounted
## DisplacementHazards — slam, pit/water fall, and deterministic land-recovery helpers (P1-T2).


static func lookup_actor(actors: Dictionary, id: StringName) -> CombatActorState:
	if id == &"":
		return null
	var raw: Variant = actors[id] if actors.has(id) else (actors[String(id)] if actors.has(String(id)) else null)
	return raw as CombatActorState if raw is CombatActorState else null


static func is_heavy_or_boss(actor: CombatActorState) -> bool:
	if actor == null:
		return false
	return actor.weight_class == &"heavy" or actor.weight_class == &"boss" or actor.has_tag("Heavy") or actor.has_tag("Boss")


static func is_safe_land_tile(tile: TileState) -> bool:
	if tile == null:
		return false
	return tile.base_terrain != &"chasm_pit" and tile.base_terrain != &"deep_water" and tile.is_walkable(false)


static func is_unbridged_chasm(tile: TileState) -> bool:
	return tile != null and tile.base_terrain == &"chasm_pit" and not TileState.BRIDGE_SURFACES.has(tile.surface_state)


static func is_unbridged_deep_water(tile: TileState) -> bool:
	return tile != null and tile.base_terrain == &"deep_water" and not TileState.BRIDGE_SURFACES.has(tile.surface_state)


static func move_actor_to(grid: TacticalGrid, actor: CombatActorState, dest: Vector2i) -> void:
	if grid.get_occupant(actor.cell) == actor.actor_id:
		grid.clear_occupant(actor.cell)
	actor.cell = dest
	if actor.alive:
		grid.set_occupant(dest, actor.actor_id)
		if is_safe_land_tile(grid.get_tile(dest)):
			actor.last_land_cell = dest


static func apply_wall_or_pillar_slam(
	grid: TacticalGrid,
	actor: CombatActorState,
	c_curr: Vector2i,
	c_next: Vector2i,
	dir: Vector2i,
	f_rem: int,
	events: Array[CollisionEvent]
) -> void:
	var tile_next: TileState = grid.get_tile(c_next)
	var is_pillar: bool = tile_next != null and tile_next.base_terrain == &"ruin_pillar"
	var dmg: int = 2 if (f_rem >= 2 or is_pillar) else 1
	var actual_dmg: int = actor.apply_damage(dmg, true)
	actor.set_status("staggered", true)
	if not actor.alive and grid.get_occupant(actor.cell) == actor.actor_id:
		grid.clear_occupant(actor.cell)

	var kind: CollisionEvent.Kind = CollisionEvent.Kind.PILLAR_SLAM if is_pillar else CollisionEvent.Kind.WALL_SLAM
	var ev: CollisionEvent = CollisionEvent.create(kind, actor.actor_id, c_curr, c_next, dir)
	ev.force_remaining = f_rem
	ev.damage_to_actor = actual_dmg
	ev.staggered = true
	ev.killed_actor = not actor.alive
	events.append(ev)

	if is_pillar and tile_next != null:
		var pillar_dmg: int = 2 if f_rem >= 2 else 1
		tile_next.structural_hp = maxi(0, tile_next.structural_hp - pillar_dmg)
		if tile_next.structural_hp <= 0 or f_rem >= 2:
			tile_next.structural_hp = 0
			tile_next.base_terrain = &"stone_floor"
			var topple: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.PILLAR_TOPPLED, actor.actor_id, c_next, c_next + dir, dir)
			topple.force_remaining = f_rem
			events.append(topple)


static func resolve_tile_hazards(grid: TacticalGrid, actor: CombatActorState, from_cell: Vector2i, events: Array[CollisionEvent]) -> bool:
	if actor == null or not actor.alive:
		return false
	var tile: TileState = grid.get_tile(actor.cell)
	if tile == null:
		return false
	if is_unbridged_chasm(tile):
		return _resolve_chasm_fall(grid, actor, from_cell, events)
	if is_unbridged_deep_water(tile):
		return _resolve_deep_water_fall(grid, actor, from_cell, events)
	return false


static func _resolve_chasm_fall(grid: TacticalGrid, actor: CombatActorState, from_cell: Vector2i, events: Array[CollisionEvent]) -> bool:
	if actor.is_flying() and not actor.has_status("staggered") and not actor.has_status("frozen"):
		return false
	if actor.has_tag("Player"):
		var rec: Vector2i = _pick_recovery_cell(grid, actor, actor.last_land_cell, from_cell)
		return _apply_fall_damage_and_recover(grid, actor, CollisionEvent.Kind.CHASM_FALL, 2, false, rec, events)
	if is_heavy_or_boss(actor):
		var bounce: Vector2i = _pick_recovery_cell(grid, actor, from_cell, actor.last_land_cell)
		return _apply_fall_damage_and_recover(grid, actor, CollisionEvent.Kind.CHASM_FALL, 3, true, bounce, events)
	return _apply_instant_hazard_kill(grid, actor, CollisionEvent.Kind.CHASM_FALL, events)


static func _resolve_deep_water_fall(grid: TacticalGrid, actor: CombatActorState, from_cell: Vector2i, events: Array[CollisionEvent]) -> bool:
	var can_hover: bool = actor.is_flying() and not actor.has_status("staggered") and not actor.has_status("frozen")
	if actor.has_tag("Aquatic") or can_hover:
		actor.set_status("wet", true)
		return false
	actor.set_status("wet", true)
	if actor.has_tag("Player") or is_heavy_or_boss(actor):
		var dmg: int = 3 if is_heavy_or_boss(actor) else 2
		var shore: Vector2i = find_nearest_walkable_land_cell(grid, actor.cell, false)
		if not grid.in_bounds(shore):
			shore = _pick_recovery_cell(grid, actor, from_cell, actor.last_land_cell)
		return _apply_fall_damage_and_recover(grid, actor, CollisionEvent.Kind.DEEP_WATER_FALL, dmg, true, shore, events)
	return _apply_instant_hazard_kill(grid, actor, CollisionEvent.Kind.DEEP_WATER_FALL, events)


static func _apply_fall_damage_and_recover(
	grid: TacticalGrid,
	actor: CombatActorState,
	kind: CollisionEvent.Kind,
	raw_dmg: int,
	apply_stagger: bool,
	recover_cell: Vector2i,
	events: Array[CollisionEvent]
) -> bool:
	var hazard_cell: Vector2i = actor.cell
	if grid.get_occupant(hazard_cell) == actor.actor_id:
		grid.clear_occupant(hazard_cell)
	var dmg: int = actor.apply_damage(raw_dmg, true)
	if apply_stagger:
		actor.set_status("staggered", true)
	var dest: Vector2i = recover_cell
	var loot_at: Vector2i = Vector2i(-1, -1)
	if actor.alive and grid.in_bounds(dest):
		actor.cell = dest
		grid.set_occupant(dest, actor.actor_id)
	else:
		loot_at = find_nearest_walkable_land_cell(grid, hazard_cell, true)
		actor.loot_dropped_cell = loot_at
		dest = hazard_cell
	var ev: CollisionEvent = CollisionEvent.create(kind, actor.actor_id, hazard_cell, dest)
	ev.damage_to_actor = dmg
	ev.staggered = apply_stagger
	ev.ring_out = not actor.alive
	ev.killed_actor = not actor.alive
	ev.loot_cell = loot_at
	events.append(ev)
	return true


static func _apply_instant_hazard_kill(grid: TacticalGrid, actor: CombatActorState, kind: CollisionEvent.Kind, events: Array[CollisionEvent]) -> bool:
	var hazard_cell: Vector2i = actor.cell
	if grid.get_occupant(hazard_cell) == actor.actor_id:
		grid.clear_occupant(hazard_cell)
	var dmg: int = actor.apply_damage(actor.hp, true)
	actor.alive = false
	var loot_cell: Vector2i = find_nearest_walkable_land_cell(grid, hazard_cell, true)
	actor.loot_dropped_cell = loot_cell
	var ev: CollisionEvent = CollisionEvent.create(kind, actor.actor_id, hazard_cell, hazard_cell)
	ev.damage_to_actor = dmg
	ev.ring_out = true
	ev.killed_actor = true
	ev.loot_cell = loot_cell
	events.append(ev)
	return true


static func _pick_recovery_cell(grid: TacticalGrid, actor: CombatActorState, primary: Vector2i, secondary: Vector2i) -> Vector2i:
	for candidate: Vector2i in [primary, secondary]:
		if grid.in_bounds(candidate):
			var tile: TileState = grid.get_tile(candidate)
			if is_safe_land_tile(tile) and (tile.occupant_id == &"" or tile.occupant_id == actor.actor_id):
				return candidate
	return find_nearest_walkable_land_cell(grid, actor.cell, false)


static func find_nearest_walkable_land_cell(grid: TacticalGrid, origin: Vector2i, allow_occupied: bool = false) -> Vector2i:
	var visited: Dictionary = {origin: true}
	var frontier: Array[Vector2i] = [origin]
	var fallback_occupied: Vector2i = Vector2i(-1, -1)
	while not frontier.is_empty():
		var next_frontier: Array[Vector2i] = []
		frontier.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.y < b.y or (a.y == b.y and a.x < b.x)
		)
		for cell: Vector2i in frontier:
			if cell != origin:
				var tile: TileState = grid.get_tile(cell)
				if is_safe_land_tile(tile):
					if tile.occupant_id == &"":
						return cell
					if allow_occupied and not grid.in_bounds(fallback_occupied):
						fallback_occupied = cell
			for dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var nb: Vector2i = cell + dir
				if grid.in_bounds(nb) and not visited.has(nb):
					visited[nb] = true
					next_frontier.append(nb)
		if grid.in_bounds(fallback_occupied):
			return fallback_occupied
		frontier = next_frontier
	return Vector2i(-1, -1)
