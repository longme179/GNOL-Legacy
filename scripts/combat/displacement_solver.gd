class_name DisplacementSolver
extends RefCounted
## DisplacementSolver — discrete 1-cell spatial verb & collision math (P1-T2).
##
## Implements Push, Pull, Swap, Vault, and Knock-Aside per docs/01_GDD_CORE.md §3.3.


static func push(
	grid: TacticalGrid,
	actors: Dictionary,
	target_id: StringName,
	dir: Vector2i,
	distance: int,
	chain_momentum: bool = false,
	wall_rebound: bool = false
) -> Array[CollisionEvent]:
	return DisplacementStepper.push(grid, actors, target_id, dir, distance, chain_momentum, wall_rebound)


static func pull(
	grid: TacticalGrid,
	actors: Dictionary,
	target_id: StringName,
	source_id: StringName,
	distance: int,
	over_pull_slam: bool = false
) -> Array[CollisionEvent]:
	var target: CombatActorState = DisplacementHazards.lookup_actor(actors, target_id)
	var source: CombatActorState = DisplacementHazards.lookup_actor(actors, source_id)
	if target == null or source == null or not target.alive or not source.alive or distance <= 0:
		return []

	var delta: Vector2i = source.cell - target.cell
	if delta == Vector2i.ZERO or (delta.x != 0 and delta.y != 0):
		return [CollisionEvent.create(CollisionEvent.Kind.BLOCKED, target_id, target.cell, target.cell, Vector2i.ZERO)]

	var step_dir: Vector2i = Vector2i(signi(delta.x), signi(delta.y))
	if target.is_immovable():
		var blocked: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.BLOCKED, target_id, target.cell, target.cell, step_dir)
		blocked.force_remaining = distance
		return [blocked]

	var slam_source: CombatActorState = source if over_pull_slam else null
	return DisplacementStepper.step_along_ray(grid, actors, target, step_dir, distance, source.cell, slam_source, false, false)


static func swap(grid: TacticalGrid, actors: Dictionary, actor_a_id: StringName, actor_b_id: StringName) -> Array[CollisionEvent]:
	var events: Array[CollisionEvent] = []
	var actor_a: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_a_id)
	var actor_b: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_b_id)
	if actor_a == null or actor_b == null or not actor_a.alive or not actor_b.alive or actor_a_id == actor_b_id:
		return events
	if actor_a.is_immovable() or actor_b.is_immovable():
		var blocked: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.BLOCKED, actor_a_id, actor_a.cell, actor_b.cell)
		blocked.other_id = actor_b_id
		return [blocked]
	var tile_a: TileState = grid.get_tile(actor_a.cell)
	var tile_b: TileState = grid.get_tile(actor_b.cell)
	var a_can_land: bool = tile_b != null and (tile_b.is_walkable(actor_a.is_flying()) or tile_b.is_hazard_pit())
	var b_can_land: bool = tile_a != null and (tile_a.is_walkable(actor_b.is_flying()) or tile_a.is_hazard_pit())
	if not a_can_land or not b_can_land:
		var blocked_tile: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.BLOCKED, actor_a_id, actor_a.cell, actor_b.cell)
		blocked_tile.other_id = actor_b_id
		return [blocked_tile]

	var cell_a: Vector2i = actor_a.cell
	var cell_b: Vector2i = actor_b.cell
	actor_a.cell = cell_b
	actor_b.cell = cell_a
	grid.set_occupant(cell_b, actor_a.actor_id)
	grid.set_occupant(cell_a, actor_b.actor_id)
	if DisplacementHazards.is_safe_land_tile(grid.get_tile(cell_b)):
		actor_a.last_land_cell = cell_b
	if DisplacementHazards.is_safe_land_tile(grid.get_tile(cell_a)):
		actor_b.last_land_cell = cell_a

	var swap_ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.SWAPPED, actor_a_id, cell_a, cell_b)
	swap_ev.other_id = actor_b_id
	events.append(swap_ev)

	if not DisplacementHazards.resolve_tile_hazards(grid, actor_a, cell_a, events):
		DisplacementStepper.emit_ice_trigger_if_landed(grid, actor_a, Vector2i.ZERO, events)
	if not DisplacementHazards.resolve_tile_hazards(grid, actor_b, cell_b, events):
		DisplacementStepper.emit_ice_trigger_if_landed(grid, actor_b, Vector2i.ZERO, events)
	return events


static func vault(
	grid: TacticalGrid,
	actors: Dictionary,
	jumper_id: StringName,
	dir: Vector2i,
	drop_vault: bool = false,
	push_pivot: bool = false
) -> Array[CollisionEvent]:
	var events: Array[CollisionEvent] = []
	var jumper: CombatActorState = DisplacementHazards.lookup_actor(actors, jumper_id)
	var step_dir: Vector2i = DisplacementStepper.normalize_cardinal(dir)
	if jumper == null or not jumper.alive or step_dir == Vector2i.ZERO:
		return events

	var c_jumper: Vector2i = jumper.cell
	var c_pivot: Vector2i = c_jumper + step_dir
	var c_land: Vector2i = c_jumper + step_dir * 2
	if not grid.in_bounds(c_pivot) or not grid.in_bounds(c_land):
		return [CollisionEvent.create(CollisionEvent.Kind.BLOCKED, jumper_id, c_jumper, c_land, step_dir)]

	var tile_pivot: TileState = grid.get_tile(c_pivot)
	var pivot_actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c_pivot))
	var valid_pivot: bool = (pivot_actor != null and pivot_actor.alive) or tile_pivot.base_terrain == &"ruin_pillar" or tile_pivot.base_terrain == &"rubble_low_cover"
	if not valid_pivot:
		return [CollisionEvent.create(CollisionEvent.Kind.BLOCKED, jumper_id, c_jumper, c_pivot, step_dir)]

	var tile_land: TileState = grid.get_tile(c_land)
	if TileState.BLOCKING_TERRAINS.has(tile_land.base_terrain) or (tile_land.base_terrain == &"rubble_low_cover" and not jumper.is_flying()):
		return [CollisionEvent.create(CollisionEvent.Kind.BLOCKED, jumper_id, c_jumper, c_land, step_dir)]

	var land_actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c_land))
	if land_actor != null and land_actor.alive:
		if not drop_vault:
			return [CollisionEvent.create(CollisionEvent.Kind.BLOCKED, jumper_id, c_jumper, c_land, step_dir)]
		var col_ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.UNIT_COLLISION, jumper_id, c_jumper, c_land, step_dir)
		col_ev.other_id = land_actor.actor_id
		col_ev.damage_to_actor = jumper.apply_damage(1, true)
		col_ev.damage_to_other = land_actor.apply_damage(1, true)
		events.append(col_ev)
		if land_actor.alive:
			events.append_array(push(grid, actors, land_actor.actor_id, step_dir, 1))
		elif grid.get_occupant(c_land) == land_actor.actor_id:
			grid.clear_occupant(c_land)
		if not jumper.alive:
			if grid.get_occupant(c_jumper) == jumper_id:
				grid.clear_occupant(c_jumper)
			return events
		if grid.get_occupant(c_land) != &"":
			return events

	DisplacementHazards.move_actor_to(grid, jumper, c_land)
	jumper.facing = -step_dir
	var vault_ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.VAULTED, jumper_id, c_jumper, c_land, step_dir)
	vault_ev.other_id = pivot_actor.actor_id if pivot_actor != null else &""
	events.append(vault_ev)
	if push_pivot and pivot_actor != null and pivot_actor.alive:
		events.append_array(push(grid, actors, pivot_actor.actor_id, -step_dir, 1))
	if not DisplacementHazards.resolve_tile_hazards(grid, jumper, c_jumper, events):
		DisplacementStepper.emit_ice_trigger_if_landed(grid, jumper, step_dir, events)
	return events


static func knock_aside(
	grid: TacticalGrid,
	actors: Dictionary,
	target_id: StringName,
	attack_dir: Vector2i,
	side_sign: int,
	distance: int = 1,
	chain_momentum: bool = false
) -> Array[CollisionEvent]:
	var u: Vector2i = DisplacementStepper.normalize_cardinal(attack_dir)
	if u == Vector2i.ZERO or side_sign == 0:
		return []
	var s: int = -1 if side_sign < 0 else 1
	return push(grid, actors, target_id, Vector2i(-u.y * s, u.x * s), distance, chain_momentum, false)


static func resolve_actor_hazards(grid: TacticalGrid, actors: Dictionary, target_id: StringName) -> Array[CollisionEvent]:
	var events: Array[CollisionEvent] = []
	var target: CombatActorState = DisplacementHazards.lookup_actor(actors, target_id)
	if target == null or not target.alive:
		return events
	if not DisplacementHazards.resolve_tile_hazards(grid, target, target.last_land_cell, events):
		DisplacementStepper.emit_ice_trigger_if_landed(grid, target, Vector2i.ZERO, events)
	return events
