class_name IntentExecutor
extends RefCounted
## IntentExecutor — deterministic Step-5 enemy intent execution with 100% Friendly Fire (P1-T4).


static func execute_all_intents(
	grid: TacticalGrid,
	actors: Dictionary,
	locked_intents: Array[Dictionary],
	chain_resolver: ChainReactionResolver = null
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if grid == null or locked_intents.is_empty():
		return events

	var resolver: ChainReactionResolver = chain_resolver if chain_resolver != null else ChainReactionResolver.new()
	var intent_by_actor: Dictionary = {}
	for item: Dictionary in locked_intents:
		var aid: StringName = StringName(str(item.get("actor_id", "")))
		if aid != &"":
			intent_by_actor[aid] = item

	var ordered_actors: Array[CombatActorState] = EnemyAIController.sort_living_enemies(actors)
	for actor: CombatActorState in ordered_actors:
		if not actor.alive or not intent_by_actor.has(actor.actor_id):
			continue
		var intent: Dictionary = intent_by_actor[actor.actor_id] as Dictionary
		execute_single_intent(grid, actors, actor, intent, resolver, events)
	return events


static func execute_single_intent(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> void:
	if actor == null or not actor.alive:
		return
	var family: StringName = StringName(str(intent.get("intent_family", "MELEE_CLEAVE")))
	if actor.has_status("staggered"):
		events.append({
			"type": "intent_cancelled_stagger",
			"actor_id": String(actor.actor_id),
			"pattern_id": String(intent.get("pattern_id", "")),
			"intent_family": String(family),
		})
		return

	var resolved_cells: Array[Vector2i] = EnemyIntentResolver.resolve_current_target_cells(grid, actor, intent)
	match family:
		&"MELEE_CLEAVE":
			_execute_melee_cleave(grid, actors, actor, intent, resolved_cells, resolver, events)
		&"LINEAR_CHARGE":
			IntentExecutorHelpers.execute_linear_charge(grid, actors, actor, intent, resolver, events)
		&"LOBBED_MORTAR":
			_execute_lobbed_mortar(grid, actors, actor, intent, resolved_cells, resolver, events)
		&"GRAPPLING_FORCE":
			IntentExecutorHelpers.execute_grappling_force(grid, actors, actor, intent, resolved_cells, resolver, events)
		&"ELEMENTAL_SEED":
			_execute_elemental_seed(grid, actors, actor, intent, resolved_cells, resolver, events)
		&"REACTIVE_STANCE":
			var shield_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)
			actor.set_status("reactive_stance", shield_dir)
			events.append({
				"type": "reactive_stance_enabled",
				"actor_id": String(actor.actor_id),
				"facing": [shield_dir.x, shield_dir.y],
			})
		&"SUMMON_ANCHOR":
			_execute_summon_anchor(grid, actors, actor, intent, resolved_cells, events)


static func _execute_melee_cleave(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolved_cells: Array[Vector2i],
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> void:
	var dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)
	var damage: int = int(intent.get("damage", 1))
	var push_dist: int = int(intent.get("push_distance", 0))
	var topples: bool = bool(intent.get("topples_cracked_pillar", false))

	for c: Vector2i in resolved_cells:
		var tile: TileState = grid.get_tile(c)
		if tile != null and tile.base_terrain == &"ruin_pillar" and topples:
			ChainCollisionHelper.resolve_pillar_topple(grid, actors, c, dir, events)
			continue
		IntentExecutorHelpers.apply_direct_hit_and_push(grid, actors, actor, c, dir, damage, push_dist, resolver, events)


static func _execute_lobbed_mortar(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolved_cells: Array[Vector2i],
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> void:
	var damage: int = int(intent.get("damage", 2))
	var element: StringName = StringName(str(intent.get("element", "FIRE")))
	for c: Vector2i in resolved_cells:
		var victim: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c))
		if victim != null and victim.alive:
			var dealt: int = victim.apply_damage(damage, false)
			if not victim.alive and grid.get_occupant(c) == victim.actor_id:
				grid.clear_occupant(c)
			events.append({
				"type": "mortar_hit",
				"attacker_id": String(actor.actor_id),
				"target_id": String(victim.actor_id),
				"cell": [c.x, c.y],
				"damage": dealt,
			})
		if element != &"PHYSICAL" and element != &"":
			var chain_evs: Array[Dictionary] = resolver.apply_element_at(grid, actors, c, element, Vector2i.ZERO)
			events.append_array(chain_evs)


static func _execute_elemental_seed(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolved_cells: Array[Vector2i],
	resolver: ChainReactionResolver,
	events: Array[Dictionary]
) -> void:
	var seed_terrain: StringName = StringName(str(intent.get("seed_terrain", "")))
	var element: StringName = StringName(str(intent.get("element", "LIGHTNING")))
	var damage: int = int(intent.get("damage", 1))

	for c: Vector2i in resolved_cells:
		var tile: TileState = grid.get_tile(c)
		if tile == null:
			continue
		if seed_terrain == &"shallow_water" and (tile.base_terrain == &"stone_floor" or tile.base_terrain == &"moss_grass"):
			grid.set_base_terrain(c, &"shallow_water")
		elif seed_terrain == &"oil_slick":
			grid.set_surface(c, &"oil_slick", -1)
		elif seed_terrain == &"burning_ember":
			grid.set_surface(c, &"burning_ember", 2)
		elif seed_terrain == &"sheet_ice":
			grid.set_surface(c, &"sheet_ice", -1)

		var victim: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c))
		var dealt: int = 0
		if victim != null and victim.alive and damage > 0:
			dealt = victim.apply_damage(damage, false)
			if not victim.alive and grid.get_occupant(c) == victim.actor_id:
				grid.clear_occupant(c)

		events.append({
			"type": "elemental_seed",
			"actor_id": String(actor.actor_id),
			"cell": [c.x, c.y],
			"seed_terrain": String(seed_terrain),
			"element": String(element),
			"damage": dealt,
		})
		if element != &"" and element != &"PHYSICAL":
			var chain_evs: Array[Dictionary] = resolver.apply_element_at(grid, actors, c, element, Vector2i.ZERO)
			events.append_array(chain_evs)


static func _execute_summon_anchor(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	intent: Dictionary,
	resolved_cells: Array[Vector2i],
	events: Array[Dictionary]
) -> void:
	var caster_lock_cell: Vector2i = EnemyIntentResolver.parse_cell(intent.get("caster_cell_at_lock", actor.cell), actor.cell)
	if actor.cell != caster_lock_cell:
		events.append({
			"type": "summon_cancelled_anchor_break",
			"actor_id": String(actor.actor_id),
			"locked_cell": [caster_lock_cell.x, caster_lock_cell.y],
			"current_cell": [actor.cell.x, actor.cell.y],
		})
		return

	if resolved_cells.is_empty():
		return
	var target_cell: Vector2i = resolved_cells[0]
	var blocker: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
	if blocker != null and blocker.alive:
		var block_dmg: int = maxi(1, int(intent.get("spawn_block_damage", 1)))
		var dealt: int = blocker.apply_damage(block_dmg, true)
		if not blocker.alive and grid.get_occupant(target_cell) == blocker.actor_id:
			grid.clear_occupant(target_cell)
		events.append({
			"type": "summon_cancelled_spawn_block",
			"actor_id": String(actor.actor_id),
			"blocker_id": String(blocker.actor_id),
			"cell": [target_cell.x, target_cell.y],
			"damage": dealt,
		})
		return

	var tile: TileState = grid.get_tile(target_cell)
	if tile == null or not tile.is_walkable(false):
		return
	var summon_hp: int = maxi(1, int(intent.get("summon_hp", 2)))
	var construct_id: StringName = StringName("%s_construct_%d_%d" % [String(actor.actor_id), target_cell.x, target_cell.y])
	var construct: CombatActorState = CombatActorState.new(construct_id, actor.team, target_cell, summon_hp, &"normal", PackedStringArray(["CONSTRUCT"]))
	construct.initiative_rank = actor.initiative_rank + 10
	construct.spawn_index = actors.size()
	actors[construct_id] = construct
	grid.set_occupant(target_cell, construct_id)

	var armor_grant: int = maxi(0, int(intent.get("armor_grant", 0)))
	if armor_grant > 0:
		actor.armor += armor_grant

	events.append({
		"type": "summon_spawned",
		"actor_id": String(actor.actor_id),
		"summon_id": String(construct_id),
		"cell": [target_cell.x, target_cell.y],
		"summon_hp": summon_hp,
		"armor_grant": armor_grant,
	})
