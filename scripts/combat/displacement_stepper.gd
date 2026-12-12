class_name DisplacementStepper
extends RefCounted
## DisplacementStepper — discrete 1-cell stepping & collision transfer helpers (P1-T2).


static func push(
	grid: TacticalGrid,
	actors: Dictionary,
	target_id: StringName,
	dir: Vector2i,
	distance: int,
	chain_momentum: bool = false,
	wall_rebound: bool = false
) -> Array[CollisionEvent]:
	var target: CombatActorState = DisplacementHazards.lookup_actor(actors, target_id)
	var step_dir: Vector2i = normalize_cardinal(dir)
	if target == null or not target.alive or step_dir == Vector2i.ZERO or distance <= 0:
		return []
	if target.is_immovable():
		var blocked: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.BLOCKED, target_id, target.cell, target.cell, step_dir)
		blocked.force_remaining = distance
		return [blocked]

	var eff_dist: int = distance
	if DisplacementHazards.is_heavy_or_boss(target) or target.has_tag("KNOCKBACK_RESIST_1"):
		eff_dist = maxi(0, distance - 1)
		if eff_dist == 0:
			return [CollisionEvent.create(CollisionEvent.Kind.BLOCKED, target_id, target.cell, target.cell, step_dir)]

	return step_along_ray(grid, actors, target, step_dir, eff_dist, Vector2i(-1, -1), null, chain_momentum, wall_rebound)


static func step_along_ray(
	grid: TacticalGrid,
	actors: Dictionary,
	target: CombatActorState,
	step_dir: Vector2i,
	distance: int,
	stop_before_cell: Vector2i,
	over_slam_actor: CombatActorState,
	chain_momentum: bool,
	wall_rebound: bool
) -> Array[CollisionEvent]:
	var events: Array[CollisionEvent] = []
	var stopped_early: bool = false
	for s: int in range(1, distance + 1):
		var f_rem: int = distance - s + 1
		var c_curr: Vector2i = target.cell
		var c_next: Vector2i = c_curr + step_dir

		if c_next == stop_before_cell:
			if over_slam_actor != null:
				_resolve_unit_collision(grid, actors, target, over_slam_actor, c_curr, c_next, step_dir, f_rem, false, false, events)
				stopped_early = true
			break

		if is_hard_obstacle(grid, c_next):
			DisplacementHazards.apply_wall_or_pillar_slam(grid, target, c_curr, c_next, step_dir, f_rem, events)
			if wall_rebound and target.alive and is_hard_obstacle(grid, c_next):
				_try_wall_rebound(grid, target, c_curr, step_dir, events)
			stopped_early = true
			break

		var tile_next: TileState = grid.get_tile(c_next)
		if tile_next != null and not tile_next.is_walkable(target.is_flying()) and not DisplacementHazards.is_unbridged_chasm(tile_next) and not DisplacementHazards.is_unbridged_deep_water(tile_next):
			events.append(CollisionEvent.create(CollisionEvent.Kind.BLOCKED, target.actor_id, c_curr, c_next, step_dir))
			stopped_early = true
			break

		var other: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c_next))
		if other != null and other.alive and other.actor_id != target.actor_id:
			_resolve_unit_collision(grid, actors, target, other, c_curr, c_next, step_dir, f_rem, chain_momentum, wall_rebound, events)
			stopped_early = true
			break

		DisplacementHazards.move_actor_to(grid, target, c_next)
		var move_ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.MOVED, target.actor_id, c_curr, c_next, step_dir)
		move_ev.force_remaining = f_rem
		events.append(move_ev)

		if DisplacementHazards.resolve_tile_hazards(grid, target, c_curr, events):
			stopped_early = true
			break

	if not stopped_early:
		emit_ice_trigger_if_landed(grid, target, step_dir, events)
	return events


static func normalize_cardinal(dir: Vector2i) -> Vector2i:
	if absi(dir.x) + absi(dir.y) == 1:
		return dir
	if dir.x != 0 and dir.y == 0:
		return Vector2i(signi(dir.x), 0)
	if dir.y != 0 and dir.x == 0:
		return Vector2i(0, signi(dir.y))
	return Vector2i.ZERO


static func is_hard_obstacle(grid: TacticalGrid, cell: Vector2i) -> bool:
	if not grid.in_bounds(cell):
		return true
	var tile: TileState = grid.get_tile(cell)
	return tile != null and TileState.BLOCKING_TERRAINS.has(tile.base_terrain)


static func _try_wall_rebound(grid: TacticalGrid, actor: CombatActorState, c_curr: Vector2i, dir: Vector2i, events: Array[CollisionEvent]) -> void:
	var reb_cell: Vector2i = c_curr - dir
	if not grid.in_bounds(reb_cell) or is_hard_obstacle(grid, reb_cell) or grid.get_occupant(reb_cell) != &"":
		return
	var tile: TileState = grid.get_tile(reb_cell)
	if tile == null or (not tile.is_walkable(actor.is_flying()) and not DisplacementHazards.is_unbridged_chasm(tile) and not DisplacementHazards.is_unbridged_deep_water(tile)):
		return
	DisplacementHazards.move_actor_to(grid, actor, reb_cell)
	events.append(CollisionEvent.create(CollisionEvent.Kind.MOVED, actor.actor_id, c_curr, reb_cell, -dir))
	DisplacementHazards.resolve_tile_hazards(grid, actor, c_curr, events)


static func _resolve_unit_collision(
	grid: TacticalGrid,
	actors: Dictionary,
	actor_a: CombatActorState,
	actor_b: CombatActorState,
	c_curr: Vector2i,
	c_next: Vector2i,
	step_dir: Vector2i,
	f_rem: int,
	chain_momentum: bool,
	wall_rebound: bool,
	events: Array[CollisionEvent]
) -> void:
	var heavy_crush: bool = DisplacementHazards.is_heavy_or_boss(actor_a) and not DisplacementHazards.is_heavy_or_boss(actor_b)
	var ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.UNIT_COLLISION, actor_a.actor_id, c_curr, c_next, step_dir)
	ev.other_id = actor_b.actor_id
	ev.force_remaining = f_rem
	ev.damage_to_actor = actor_a.apply_damage(1, true)
	ev.damage_to_other = actor_b.apply_damage(1, true)
	ev.killed_actor = not actor_a.alive
	ev.killed_other = not actor_b.alive
	events.append(ev)

	if not actor_a.alive and grid.get_occupant(c_curr) == actor_a.actor_id:
		grid.clear_occupant(c_curr)
	if not actor_b.alive:
		if grid.get_occupant(c_next) == actor_b.actor_id:
			grid.clear_occupant(c_next)
		return
	if (chain_momentum or heavy_crush) and f_rem > 1:
		events.append_array(push(grid, actors, actor_b.actor_id, step_dir, f_rem - 1, chain_momentum, wall_rebound))


static func emit_ice_trigger_if_landed(grid: TacticalGrid, actor: CombatActorState, dir: Vector2i, events: Array[CollisionEvent]) -> void:
	if actor == null or not actor.alive or actor.is_flying():
		return
	var tile: TileState = grid.get_tile(actor.cell)
	if tile != null and tile.surface_state == &"sheet_ice":
		events.append(CollisionEvent.create(CollisionEvent.Kind.ICE_SLIDE_TRIGGER, actor.actor_id, actor.cell, actor.cell, dir))
