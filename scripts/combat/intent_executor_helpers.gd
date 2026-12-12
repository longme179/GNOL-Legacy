class_name IntentExecutorHelpers
extends RefCounted
## IntentExecutorHelpers — step-5 execution helpers for all 7 IntentPattern families (P1-T4).


static func check_reactive_counter(
	grid: TacticalGrid,
	actors: Dictionary,
	attacker: CombatActorState,
	victim: CombatActorState,
	attack_dir: Vector2i,
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> bool:
	if victim == null or not victim.alive or not victim.has_status("reactive_stance"):
		return false
	var shield_val: Variant = victim.statuses.get("reactive_stance", null)
	if not (shield_val is Vector2i):
		return false
	var shield_dir: Vector2i = shield_val as Vector2i
	if shield_dir != -EnemyIntentResolver.normalize_cardinal(attack_dir):
		return false
	var counter_dmg: int = attacker.apply_damage(1, false)
	if not attacker.alive and grid.get_occupant(attacker.cell) == attacker.actor_id:
		grid.clear_occupant(attacker.cell)
	var push_evs: Array[CollisionEvent] = []
	if attacker.alive:
		push_evs = DisplacementSolver.push(grid, actors, attacker.actor_id, shield_dir, 2)
		if resolver != null and not push_evs.is_empty():
			resolver.resolve_collision_chains(grid, actors, push_evs)
	events.append({
		"type": "reactive_counter",
		"defender_id": String(victim.actor_id),
		"attacker_id": String(attacker.actor_id),
		"damage": counter_dmg,
		"push_events": push_evs.size(),
	})
	return true


static func apply_direct_hit_and_push(
	grid: TacticalGrid,
	actors: Dictionary,
	attacker: CombatActorState,
	target_cell: Vector2i,
	attack_dir: Vector2i,
	damage: int,
	push_dist: int,
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> bool:
	var victim: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
	if victim == null or not victim.alive:
		return false
	if check_reactive_counter(grid, actors, attacker, victim, attack_dir, resolver, events):
		return true
	var dealt: int = victim.apply_damage(damage, false)
	if not victim.alive and grid.get_occupant(target_cell) == victim.actor_id:
		grid.clear_occupant(target_cell)
	var push_count: int = 0
	if victim.alive and push_dist > 0 and attack_dir != Vector2i.ZERO:
		var push_evs: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, victim.actor_id, attack_dir, push_dist)
		push_count = push_evs.size()
		if resolver != null and not push_evs.is_empty():
			resolver.resolve_collision_chains(grid, actors, push_evs)
	events.append({
		"type": "intent_hit",
		"attacker_id": String(attacker.actor_id),
		"target_id": String(victim.actor_id),
		"cell": [target_cell.x, target_cell.y],
		"damage": dealt,
		"pushed": push_count > 0,
	})
	return true


static func execute_linear_charge(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> void:
	var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)
	var max_steps: int = maxi(1, int(intent.get("charge_range", 4)))
	var damage: int = int(intent.get("damage", 2))
	var push_dist: int = maxi(1, int(intent.get("push_distance", 1)))

	for _step: int in range(max_steps):
		if not actor.alive:
			break
		var next_cell: Vector2i = actor.cell + dir
		var tile_next: TileState = grid.get_tile(next_cell)
		if tile_next == null or TileState.BLOCKING_TERRAINS.has(tile_next.base_terrain):
			var self_dmg: int = actor.apply_damage(1, true)
			actor.set_status("staggered", true)
			if not actor.alive and grid.get_occupant(actor.cell) == actor.actor_id:
				grid.clear_occupant(actor.cell)
			events.append({
				"type": "charge_wall_self_slam",
				"actor_id": String(actor.actor_id),
				"hit_cell": [next_cell.x, next_cell.y],
				"self_damage": self_dmg,
				"staggered": true,
			})
			break

		var occ_id: StringName = grid.get_occupant(next_cell)
		if occ_id != &"":
			apply_direct_hit_and_push(grid, actors, actor, next_cell, dir, damage, push_dist, resolver, events)
			break

		if tile_next.is_hazard_pit() and not actor.is_flying():
			DisplacementHazards.move_actor_to(grid, actor, next_cell)
			var haz_evs: Array[CollisionEvent] = []
			DisplacementHazards.resolve_tile_hazards(grid, actor, actor.last_land_cell, haz_evs)
			events.append({"type": "charge_hazard_fall", "actor_id": String(actor.actor_id), "cell": [next_cell.x, next_cell.y]})
			break

		if not tile_next.is_walkable(actor.is_flying()):
			break

		DisplacementHazards.move_actor_to(grid, actor, next_cell)
		events.append({"type": "charge_step", "actor_id": String(actor.actor_id), "to_cell": [next_cell.x, next_cell.y]})
		if ChainCollisionHelper.is_ice_surface(tile_next) and not actor.is_flying():
			var slide_ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.ICE_SLIDE_TRIGGER, actor.actor_id, next_cell, next_cell, dir)
			resolver.resolve_collision_chains(grid, actors, [slide_ev])
			break


static func execute_grappling_force(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolved_cells: Array[Vector2i],
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> void:
	var lock_mode: StringName = StringName(str(intent.get("lock_mode", "ACTOR_FACING_RAY")))
	var disp_mode: StringName = StringName(str(intent.get("displacement_mode", "PULL")))
	var damage: int = int(intent.get("damage", 1))
	var dist: int = maxi(1, int(intent.get("push_distance", 1)))

	if lock_mode == &"ACTOR_RING" or disp_mode == &"PUSH":
		for c: Vector2i in resolved_cells:
			var push_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(c - actor.cell)
			apply_direct_hit_and_push(grid, actors, actor, c, push_dir, damage, dist, resolver, events)
		return

	for c: Vector2i in resolved_cells:
		var victim: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c))
		if victim == null or not victim.alive:
			continue
		var dealt: int = victim.apply_damage(damage, false)
		if not victim.alive and grid.get_occupant(c) == victim.actor_id:
			grid.clear_occupant(c)
		var pull_evs: Array[CollisionEvent] = []
		if victim.alive:
			pull_evs = DisplacementSolver.pull(grid, actors, victim.actor_id, actor.actor_id, dist)
			if resolver != null and not pull_evs.is_empty():
				resolver.resolve_collision_chains(grid, actors, pull_evs)
		events.append({
			"type": "grapple_pull",
			"actor_id": String(actor.actor_id),
			"target_id": String(victim.actor_id),
			"damage": dealt,
			"pull_events": pull_evs.size(),
		})
		break
