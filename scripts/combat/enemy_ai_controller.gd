class_name EnemyAIController
extends RefCounted
## EnemyAIController — deterministic AI move + intent locking via DeterministicRNG.combat_stream (P1-T4).


static func resolve_current_target_cells(
	grid: TacticalGrid,
	actor: CombatActorState,
	intent: Dictionary
) -> Array[Vector2i]:
	return EnemyIntentResolver.resolve_current_target_cells(grid, actor, intent)


static func plan_all_enemies(
	grid: TacticalGrid,
	actors: Dictionary,
	enemy_defs: Dictionary,
	rng: DeterministicRNG
) -> Array[Dictionary]:
	var enemies: Array[CombatActorState] = sort_living_enemies(actors)
	var locked_intents: Array[Dictionary] = []
	for idx: int in range(enemies.size()):
		var enemy: CombatActorState = enemies[idx]
		var enemy_def: Dictionary = _lookup_enemy_def(enemy, enemy_defs, String(enemy.actor_id))
		var locked: Dictionary = plan_enemy_turn(grid, actors, enemy, enemy_def, rng, idx + 1)
		if not locked.is_empty():
			locked_intents.append(locked)
	return locked_intents


static func sort_living_enemies(actors: Dictionary) -> Array[CombatActorState]:
	var enemies: Array[CombatActorState] = []
	for key: Variant in actors.keys():
		var actor: CombatActorState = actors[key] as CombatActorState
		if actor != null and actor.alive and actor.team == &"enemy":
			enemies.append(actor)
	enemies.sort_custom(func(a: CombatActorState, b: CombatActorState) -> bool:
		if a.initiative_rank != b.initiative_rank:
			return a.initiative_rank < b.initiative_rank
		if a.spawn_index != b.spawn_index:
			return a.spawn_index < b.spawn_index
		return String(a.actor_id) < String(b.actor_id)
	)
	return enemies


static func plan_enemy_turn(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	enemy_def: Dictionary,
	rng: DeterministicRNG,
	order_index: int = 1
) -> Dictionary:
	if grid == null or actor == null or not actor.alive:
		return {}

	var patterns: Array = enemy_def.get("intent_patterns", []) as Array
	if patterns.is_empty():
		return {}

	var move_range: int = maxi(0, int(enemy_def.get("move_range", 2)))
	var reachable: Array[Vector2i] = EnemyAIScoring.get_reachable_cells(grid, actor, move_range)
	var hostiles: Array[CombatActorState] = EnemyAIScoring.get_hostile_targets(actors, actor.team)

	var best_score: int = -999999
	var best_cell: Vector2i = actor.cell
	var best_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(actor.facing)
	var best_pattern: Dictionary = patterns[0] as Dictionary
	var best_locked_cells: Array[Vector2i] = []

	for move_cell: Vector2i in reachable:
		for raw_pat: Variant in patterns:
			if not (raw_pat is Dictionary):
				continue
			var pat: Dictionary = raw_pat as Dictionary
			var pat_id: String = str(pat.get("id", ""))
			if int(actor.statuses.get("cd_" + pat_id, 0)) > 0:
				continue
			for dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var eval: Dictionary = EnemyAIScoring.evaluate_candidate(grid, actors, actor, move_cell, dir, pat, hostiles, rng)
				if not bool(eval.get("valid", false)):
					continue
				var score: int = int(eval.get("score", -999999))
				if score > best_score:
					best_score = score
					best_cell = move_cell
					best_dir = dir
					best_pattern = pat
					best_locked_cells = eval["locked_cells"] as Array[Vector2i]

	if best_cell != actor.cell:
		if grid.get_occupant(actor.cell) == actor.actor_id:
			grid.clear_occupant(actor.cell)
		actor.cell = best_cell
		grid.set_occupant(best_cell, actor.actor_id)
		var tile: TileState = grid.get_tile(best_cell)
		if tile != null and not tile.is_hazard_pit():
			actor.last_land_cell = best_cell

	actor.facing = best_dir
	return EnemyIntentResolver.build_locked_intent(grid, actor, best_pattern, best_dir, best_locked_cells, order_index)


static func _lookup_enemy_def(actor: CombatActorState, enemy_defs: Dictionary, def_id: String) -> Dictionary:
	if enemy_defs.has(def_id):
		return enemy_defs[def_id] as Dictionary
	for tag: String in actor.tags:
		if enemy_defs.has(tag):
			return enemy_defs[tag] as Dictionary
	for key: Variant in enemy_defs.keys():
		var k_str: String = str(key)
		if def_id.begins_with(k_str):
			return enemy_defs[key] as Dictionary
	return {}
