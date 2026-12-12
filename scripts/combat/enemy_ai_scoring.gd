class_name EnemyAIScoring
extends RefCounted
## EnemyAIScoring — deterministic candidate move & utility scoring helpers for EnemyAIController (P1-T4).


static func evaluate_candidate(
	grid: TacticalGrid,
	actors: Dictionary,
	actor: CombatActorState,
	from_cell: Vector2i,
	dir: Vector2i,
	pat: Dictionary,
	hostiles: Array[CombatActorState],
	rng: DeterministicRNG
) -> Dictionary:
	var rules: Dictionary = pat.get("ai_priority_rules", {}) as Dictionary
	var family: StringName = StringName(str(pat.get("intent_family", "MELEE_CLEAVE")))
	var lock_mode: StringName = StringName(str(pat.get("lock_mode", "ACTOR_RELATIVE")))
	var r_min: int = maxi(1, int(pat.get("range_min", 1)))
	var r_max: int = maxi(r_min, int(pat.get("range_max", 4)))
	var base_w: int = int(rules.get("base_weight", 60))
	var req_cardinal: bool = bool(rules.get("requires_cardinal_alignment", false))
	var req_los: bool = bool(rules.get("requires_clear_line_of_sight", false))

	var primary_target: CombatActorState = pick_primary_hostile(from_cell, hostiles)
	var locked_cells: Array[Vector2i] = []
	var hits_hostile: bool = false
	var dist_score: int = 0

	if primary_target != null:
		var delta: Vector2i = primary_target.cell - from_cell
		var manhattan: int = absi(delta.x) + absi(delta.y)
		dist_score = maxi(0, 20 - manhattan * 3)

	if lock_mode == &"WORLD_CELL_LOCKED":
		var chosen: Vector2i = pick_world_locked_cell(grid, from_cell, dir, r_min, r_max, family, primary_target, req_los)
		if not grid.in_bounds(chosen):
			return {"valid": false}
		locked_cells = [chosen]
		var occ: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(chosen))
		hits_hostile = occ != null and occ.alive and occ.team != actor.team
	else:
		if req_cardinal and primary_target != null:
			var delta: Vector2i = primary_target.cell - from_cell
			if delta != Vector2i.ZERO and (delta.x != 0 and delta.y != 0):
				dist_score -= 10
		var probe: CombatActorState = CombatActorState.new(actor.actor_id, actor.team, from_cell, actor.max_hp, actor.weight_class, actor.tags)
		probe.facing = dir
		var temp_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, probe, pat, dir, [], 1)
		locked_cells = EnemyIntentResolver.resolve_current_target_cells(grid, probe, temp_intent)
		if locked_cells.is_empty():
			return {"valid": false}
		for c: Vector2i in locked_cells:
			if req_los and not LosRaycaster.has_los(grid, from_cell, c):
				continue
			var occ: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c))
			if occ != null and occ.alive and occ.team != actor.team:
				hits_hostile = true
				break

	var score: int = base_w + dist_score
	if hits_hostile:
		score += 80
	elif family == &"REACTIVE_STANCE" or family == &"SUMMON_ANCHOR":
		score += 35

	if hits_hostile and primary_target != null:
		var behind: Vector2i = primary_target.cell + dir
		var behind_tile: TileState = grid.get_tile(behind)
		if behind_tile != null and TileState.BLOCKING_TERRAINS.has(behind_tile.base_terrain):
			score += int(rules.get("bonus_if_obstacle_behind_target", 0))
		var target_tile: TileState = grid.get_tile(primary_target.cell)
		if target_tile != null and target_tile.base_terrain == &"shallow_water":
			score += int(rules.get("bonus_if_target_on_conductive_water", 0))

	if int(rules.get("bonus_if_adjacent_cracked_pillar", 0)) > 0:
		for c: Vector2i in locked_cells:
			var t: TileState = grid.get_tile(c)
			if t != null and t.base_terrain == &"ruin_pillar":
				score += int(rules.get("bonus_if_adjacent_cracked_pillar", 0))
				break

	if rng != null:
		score += rng.next_combat_int(0, 3)

	return {"valid": true, "score": score, "locked_cells": locked_cells}


static func pick_world_locked_cell(
	grid: TacticalGrid,
	from_cell: Vector2i,
	dir: Vector2i,
	r_min: int,
	r_max: int,
	family: StringName,
	primary_target: CombatActorState,
	req_los: bool
) -> Vector2i:
	if family == &"SUMMON_ANCHOR":
		var preferred: Vector2i = from_cell + dir
		var pref_tile: TileState = grid.get_tile(preferred)
		if pref_tile != null and pref_tile.is_walkable(false) and pref_tile.occupant_id == &"":
			return preferred
		for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var summon_c: Vector2i = from_cell + nb_dir
			var st: TileState = grid.get_tile(summon_c)
			if st != null and st.is_walkable(false) and st.occupant_id == &"":
				return summon_c
	if primary_target != null:
		var d: int = GridCoords.manhattan_distance(from_cell, primary_target.cell)
		if d >= r_min and d <= r_max and (not req_los or LosRaycaster.has_los(grid, from_cell, primary_target.cell)):
			return primary_target.cell
	var fallback: Vector2i = from_cell + dir * r_min
	if grid.in_bounds(fallback):
		return fallback
	return from_cell + dir


static func get_reachable_cells(grid: TacticalGrid, actor: CombatActorState, move_range: int) -> Array[Vector2i]:
	var visited: Dictionary = {actor.cell: 0}
	var queue: Array[Vector2i] = [actor.cell]
	var out: Array[Vector2i] = [actor.cell]
	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front() as Vector2i
		var dist: int = int(visited[curr])
		if dist >= move_range:
			continue
		for dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nb: Vector2i = curr + dir
			if not grid.in_bounds(nb) or visited.has(nb):
				continue
			var tile: TileState = grid.get_tile(nb)
			if tile == null or not tile.is_walkable(actor.is_flying()) or tile.occupant_id != &"":
				continue
			visited[nb] = dist + 1
			queue.append(nb)
			out.append(nb)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = int(visited[a])
		var db: int = int(visited[b])
		if da != db:
			return da < db
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	return out


static func get_hostile_targets(actors: Dictionary, my_team: StringName) -> Array[CombatActorState]:
	var out: Array[CombatActorState] = []
	for key: Variant in actors.keys():
		var a: CombatActorState = actors[key] as CombatActorState
		if a != null and a.alive and a.team != my_team:
			out.append(a)
	out.sort_custom(func(a: CombatActorState, b: CombatActorState) -> bool:
		return String(a.actor_id) < String(b.actor_id)
	)
	return out


static func pick_primary_hostile(from_cell: Vector2i, hostiles: Array[CombatActorState]) -> CombatActorState:
	var best: CombatActorState = null
	var best_dist: int = 999999
	for h: CombatActorState in hostiles:
		var d: int = GridCoords.manhattan_distance(from_cell, h.cell)
		if d < best_dist:
			best_dist = d
			best = h
	return best
