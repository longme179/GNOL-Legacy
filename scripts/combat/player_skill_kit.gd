class_name PlayerSkillKit
extends RefCounted
## PlayerSkillKit — 6 starter tactical spatial skills compatible with CombatTurnPipeline Step 2 (P1-T6).

const SKILL_ORDER: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4", &"skill_5", &"skill_6"]

const SKILL_DEFS: Dictionary = {
	&"skill_1": {"id": &"skill_1", "slot": 1, "name_key": &"SKILL_1_NAME", "desc_key": &"SKILL_1_DESC", "verb": &"PUSH", "damage": 1, "push_distance": 2, "pull_distance": 0, "range": 1, "cooldown": 0, "element": &"PHYSICAL", "requires_los": false},
	&"skill_2": {"id": &"skill_2", "slot": 2, "name_key": &"SKILL_2_NAME", "desc_key": &"SKILL_2_DESC", "verb": &"LIGHTNING", "damage": 1, "push_distance": 0, "pull_distance": 0, "range": 4, "cooldown": 1, "element": &"LIGHTNING", "requires_los": true},
	&"skill_3": {"id": &"skill_3", "slot": 3, "name_key": &"SKILL_3_NAME", "desc_key": &"SKILL_3_DESC", "verb": &"VAULT", "damage": 0, "push_distance": 0, "pull_distance": 0, "range": 1, "cooldown": 1, "element": &"PHYSICAL", "requires_los": false},
	&"skill_4": {"id": &"skill_4", "slot": 4, "name_key": &"SKILL_4_NAME", "desc_key": &"SKILL_4_DESC", "verb": &"PULL", "damage": 1, "push_distance": 0, "pull_distance": 2, "range": 4, "cooldown": 1, "element": &"PHYSICAL", "requires_los": true},
	&"skill_5": {"id": &"skill_5", "slot": 5, "name_key": &"SKILL_5_NAME", "desc_key": &"SKILL_5_DESC", "verb": &"FROST", "damage": 0, "push_distance": 0, "pull_distance": 0, "range": 3, "cooldown": 1, "element": &"FROST", "requires_los": false},
	&"skill_6": {"id": &"skill_6", "slot": 6, "name_key": &"SKILL_6_NAME", "desc_key": &"SKILL_6_DESC", "verb": &"SWAP", "damage": 0, "push_distance": 0, "pull_distance": 0, "range": 4, "cooldown": 2, "element": &"ARCANE", "requires_los": false},
}


static func get_skill_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid: StringName in SKILL_ORDER:
		out.append((SKILL_DEFS[sid] as Dictionary).duplicate(true))
	return out


static func get_skill_def(skill_id: StringName) -> Dictionary:
	var norm_id: StringName = StringName(String(skill_id).to_lower())
	return (SKILL_DEFS[norm_id] as Dictionary).duplicate(true) if SKILL_DEFS.has(norm_id) else {}


static func get_cooldown_remaining(caster: CombatActorState, skill_id: StringName) -> int:
	if caster == null:
		return 0
	return maxi(0, int(caster.statuses.get("cd_" + String(skill_id).to_lower(), 0)))


static func can_cast(grid: TacticalGrid, actors: Dictionary, caster: CombatActorState, skill_id: StringName, target_cell: Vector2i) -> bool:
	var def: Dictionary = get_skill_def(skill_id)
	if def.is_empty() or grid == null or caster == null or not caster.alive:
		return false
	if not grid.in_bounds(target_cell) or get_cooldown_remaining(caster, skill_id) > 0:
		return false
	var dist: int = GridCoords.manhattan_distance(caster.cell, target_cell)
	if dist < 1 or dist > int(def.get("range", 1)):
		return false
	match def["id"] as StringName:
		&"skill_1":
			return dist == 1
		&"skill_2":
			return LosRaycaster.has_los(grid, caster.cell, target_cell)
		&"skill_3":
			return _can_cast_vault(grid, actors, caster, target_cell)
		&"skill_4":
			return _can_cast_pull(grid, actors, caster, target_cell, dist)
		&"skill_5":
			var tile: TileState = grid.get_tile(target_cell)
			return tile != null and not TileState.BLOCKING_TERRAINS.has(tile.base_terrain)
		&"skill_6":
			var occ: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
			if occ == null or not occ.alive or occ.actor_id == caster.actor_id or occ.is_immovable() or caster.is_immovable():
				return false
			var caster_tile: TileState = grid.get_tile(caster.cell)
			var target_tile: TileState = grid.get_tile(target_cell)
			if caster_tile == null or target_tile == null:
				return false
			var caster_ok: bool = target_tile.is_walkable(caster.is_flying()) or target_tile.is_hazard_pit()
			var occ_ok: bool = caster_tile.is_walkable(occ.is_flying()) or caster_tile.is_hazard_pit()
			return caster_ok and occ_ok
	return false


static func build_pipeline_action(skill_id: StringName, target_cell: Vector2i, dir: Vector2i = Vector2i.ZERO) -> Dictionary:
	var norm_id: StringName = StringName(String(skill_id).to_lower())
	var def: Dictionary = get_skill_def(norm_id)
	var action: Dictionary = {
		"type": "skill",
		"skill_id": String(norm_id),
		"target_cell": target_cell,
		"handler": Callable(PlayerSkillKit, "_pipeline_skill_handler"),
	}
	if dir != Vector2i.ZERO:
		var norm_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(dir)
		action["dir"] = norm_dir
		action["facing"] = norm_dir
	if not def.is_empty():
		action["element"] = String(def.get("element", "PHYSICAL"))
	return action


static func execute_skill(
	grid: TacticalGrid,
	actors: Dictionary,
	displacement_solver: DisplacementSolver,
	chain_resolver: ChainReactionResolver,
	caster: CombatActorState,
	skill_id: StringName,
	target_cell: Vector2i,
	dir: Vector2i = Vector2i.ZERO
) -> Dictionary:
	var norm_dir: Vector2i = _resolve_cast_dir(caster, target_cell, dir)
	var step2: Dictionary = _pipeline_skill_handler(grid, actors, caster, {"skill_id": String(skill_id), "target_cell": target_cell, "dir": norm_dir})
	var events: Array[Dictionary] = (step2.get("events", []) as Array).duplicate()
	var collisions: Array[CollisionEvent] = []
	for d_var: Variant in step2.get("displacements", []) as Array:
		if d_var is Dictionary:
			collisions.append_array(_run_displacement(grid, actors, d_var as Dictionary))
	for cev: CollisionEvent in collisions:
		var ev_d: Dictionary = cev.to_dict()
		ev_d["type"] = "displacement_" + str(ev_d.get("kind", "MOVED")).to_lower()
		events.append(ev_d)
	var resolver: ChainReactionResolver = chain_resolver if chain_resolver != null else ChainReactionResolver.new()
	var step4_budget: int = ChainReactionResolver.MAX_SUB_EVENTS_PER_TURN
	if not collisions.is_empty() and step4_budget > 0:
		var col_chains: Array[Dictionary] = resolver.resolve_collision_chains(grid, actors, collisions, displacement_solver, step4_budget)
		events.append_array(col_chains)
		step4_budget = maxi(0, step4_budget - col_chains.size())
	for trig_var: Variant in step2.get("element_triggers", []) as Array:
		if step4_budget <= 0:
			break
		if trig_var is Dictionary:
			var trig: Dictionary = trig_var as Dictionary
			var c: Vector2i = EnemyIntentResolver.parse_cell(trig.get("cell", target_cell), target_cell)
			var el: StringName = StringName(str(trig.get("element", "")))
			var tdir: Vector2i = EnemyIntentResolver.parse_cell(trig.get("dir", norm_dir), norm_dir)
			if el != &"":
				var trig_evs: Array[Dictionary] = resolver.apply_element_at(grid, actors, c, el, tdir, ChainReactionResolver.MAX_BFS_CELLS, step4_budget)
				events.append_array(trig_evs)
				step4_budget = maxi(0, step4_budget - trig_evs.size())
	CombatPipelineHelper.refresh_alive_and_occupancy(grid, actors)
	return {"ok": bool(step2.get("ok", false)), "skill_id": String(skill_id), "events": events, "collisions": collisions}


static func _pipeline_skill_handler(grid: TacticalGrid, actors: Dictionary, caster: CombatActorState, action: Dictionary) -> Dictionary:
	var skill_id: StringName = StringName(str(action.get("skill_id", "skill_1")).to_lower())
	var target_cell: Vector2i = EnemyIntentResolver.parse_cell(action.get("target_cell", Vector2i.ZERO))
	var norm_dir: Vector2i = _resolve_cast_dir(caster, target_cell, EnemyIntentResolver.parse_cell(action.get("dir", Vector2i.ZERO), Vector2i.ZERO))
	var events: Array[Dictionary] = []
	var displacements: Array[Dictionary] = []
	var element_triggers: Array[Dictionary] = []

	if not can_cast(grid, actors, caster, skill_id, target_cell):
		events.append({"type": "skill_invalid", "skill_id": String(skill_id), "cell": [target_cell.x, target_cell.y]})
		return {"ok": false, "collisions": [], "displacements": displacements, "element_triggers": element_triggers, "events": events}

	caster.facing = norm_dir
	var def: Dictionary = get_skill_def(skill_id)
	var cd: int = int(def.get("cooldown", 0))
	if cd > 0:
		caster.set_status("cd_" + String(skill_id), cd + 1)

	var target: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
	var dmg: int = int(def.get("damage", 0))
	var bypass_armor: bool = StringName(def.get("element", &"PHYSICAL")) != &"PHYSICAL"
	if target != null and target.alive and dmg > 0:
		var dealt: int = target.apply_damage(dmg, bypass_armor)
		if not target.alive and grid.get_occupant(target_cell) == target.actor_id:
			grid.clear_occupant(target_cell)
		events.append({"type": "player_skill_hit", "skill": String(skill_id), "target_id": String(target.actor_id), "cell": [target_cell.x, target_cell.y], "damage": dealt})
	else:
		events.append({"type": "player_skill_cast", "skill": String(skill_id), "cell": [target_cell.x, target_cell.y]})

	match skill_id:
		&"skill_1":
			if target != null and target.alive:
				displacements.append({"verb": "push", "target_id": target.actor_id, "dir": norm_dir, "distance": 2})
			else:
				var t: TileState = grid.get_tile(target_cell)
				if t != null and (t.base_terrain == &"ruin_pillar" or t.surface_state == &"brittle_frost" or t.surface_state == &"fragile_ice_bridge" or t.surface_state == &"sheet_ice"):
					element_triggers.append({"cell": target_cell, "element": &"PHYSICAL", "dir": norm_dir})
		&"skill_2":
			element_triggers.append({"cell": target_cell, "element": &"LIGHTNING", "dir": norm_dir})
		&"skill_3":
			displacements.append({"verb": "vault", "target_id": caster.actor_id, "dir": norm_dir})
		&"skill_4":
			if target != null and target.alive:
				displacements.append({"verb": "pull", "target_id": target.actor_id, "source_id": caster.actor_id, "distance": 2})
		&"skill_5":
			var perp: Vector2i = GridCoords.rotate_clockwise(norm_dir)
			for c: Vector2i in [target_cell - perp, target_cell, target_cell + perp]:
				var t_ice: TileState = grid.get_tile(c)
				if t_ice != null and not TileState.BLOCKING_TERRAINS.has(t_ice.base_terrain):
					element_triggers.append({"cell": c, "element": &"FROST", "dir": norm_dir})
		&"skill_6":
			if target != null and target.alive:
				displacements.append({"verb": "swap", "target_id": caster.actor_id, "other_id": target.actor_id})

	return {"ok": true, "collisions": [], "displacements": displacements, "element_triggers": element_triggers, "events": events}


static func _can_cast_vault(grid: TacticalGrid, actors: Dictionary, caster: CombatActorState, target_cell: Vector2i) -> bool:
	var dir: Vector2i = target_cell - caster.cell
	if absi(dir.x) + absi(dir.y) != 1:
		return false
	var c_land: Vector2i = caster.cell + dir * 2
	if not grid.in_bounds(c_land):
		return false
	var pivot_tile: TileState = grid.get_tile(target_cell)
	var pivot_actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
	var has_pivot: bool = (pivot_actor != null and pivot_actor.alive) or (pivot_tile != null and (pivot_tile.base_terrain == &"ruin_pillar" or pivot_tile.base_terrain == &"rubble_low_cover"))
	var land_tile: TileState = grid.get_tile(c_land)
	return has_pivot and land_tile != null and land_tile.is_walkable(caster.is_flying()) and grid.get_occupant(c_land) == &""


static func _can_cast_pull(grid: TacticalGrid, actors: Dictionary, caster: CombatActorState, target_cell: Vector2i, dist: int) -> bool:
	if target_cell.x != caster.cell.x and target_cell.y != caster.cell.y:
		return false
	if not LosRaycaster.has_los(grid, caster.cell, target_cell):
		return false
	var step_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(target_cell - caster.cell)
	for s: int in range(1, dist):
		if grid.get_occupant(caster.cell + step_dir * s) != &"":
			return false
	var occ: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
	return occ != null and occ.alive and occ.actor_id != caster.actor_id


static func _resolve_cast_dir(caster: CombatActorState, target_cell: Vector2i, raw_dir: Vector2i) -> Vector2i:
	if raw_dir != Vector2i.ZERO:
		return EnemyIntentResolver.normalize_cardinal(raw_dir)
	if caster != null and target_cell != caster.cell:
		return EnemyIntentResolver.normalize_cardinal(target_cell - caster.cell)
	return caster.facing if caster != null else GridCoords.DIR_SOUTH


static func _run_displacement(grid: TacticalGrid, actors: Dictionary, spec: Dictionary) -> Array[CollisionEvent]:
	var tid: StringName = StringName(str(spec.get("target_id", "")))
	match StringName(str(spec.get("verb", "")).to_lower()):
		&"push":
			return DisplacementSolver.push(grid, actors, tid, EnemyIntentResolver.parse_cell(spec.get("dir", GridCoords.DIR_EAST)), maxi(1, int(spec.get("distance", 1))))
		&"pull":
			return DisplacementSolver.pull(grid, actors, tid, StringName(str(spec.get("source_id", &"player"))), maxi(1, int(spec.get("distance", 1))))
		&"swap":
			return DisplacementSolver.swap(grid, actors, tid, StringName(str(spec.get("other_id", &"player"))))
		&"vault":
			return DisplacementSolver.vault(grid, actors, tid, EnemyIntentResolver.parse_cell(spec.get("dir", GridCoords.DIR_EAST)))
	return []
