class_name ChainSpecialHelper
extends RefCounted
## ChainSpecialHelper — secondary elemental wave helpers & actor damage application (P1-T3).


static func handle_secondary_chain(
	grid: TacticalGrid,
	actors: Dictionary,
	origin: Vector2i,
	dir: Vector2i,
	spec: Dictionary,
	cap: int,
	depth: int,
	queue: Array[Dictionary],
	events: Array[Dictionary],
	max_events: int
) -> void:
	var kind: StringName = spec.get("bfs_chain_kind", &"") as StringName
	var tile: TileState = grid.get_tile(origin)
	ElementalMatrix.apply_to_tile(tile, spec)
	match kind:
		&"ICE_LINEAR_LIGHTNING":
			_ice_linear_lightning(grid, actors, origin, dir, depth, queue, events, max_events)
		&"GALE_SKATE":
			_gale_skate(grid, actors, origin, dir, cap, events, max_events)
		&"FIRESTORM_SPREAD":
			_firestorm_spread(grid, origin, dir, depth, queue, events)
		&"EMBER_OVERLOAD":
			apply_actor_hit(grid, actors, origin, 1, ElementalMatrix.LIGHTNING, &"", events, depth)
			for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
				queue.append({"cell": origin + nb_dir, "element": ElementalMatrix.LIGHTNING, "dir": nb_dir, "depth": depth + 1})
		&"WATER_SPLASH":
			apply_actor_hit(grid, actors, origin, 0, &"", &"wet", events, depth)
			for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var nb: Vector2i = origin + nb_dir
				if grid.in_bounds(nb):
					apply_actor_hit(grid, actors, nb, 0, &"", &"wet", events, depth)
		&"WATER_RIPPLE", &"WATER_WASH_OIL", &"OIL_SHIFT":
			var step_dir: Vector2i = dir if dir != Vector2i.ZERO else GridCoords.DIR_EAST
			var next_c: Vector2i = origin + step_dir
			if grid.in_bounds(next_c):
				var next_el: StringName = ElementalMatrix.OIL if (kind == &"WATER_WASH_OIL" or kind == &"OIL_SHIFT") else ElementalMatrix.WATER
				queue.append({"cell": next_c, "element": next_el, "dir": step_dir, "depth": depth + 1})
		&"OIL_SPREAD":
			for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var nb: Vector2i = origin + nb_dir
				var nb_tile: TileState = grid.get_tile(nb)
				if nb_tile != null and nb_tile.is_walkable(false) and nb_tile.surface_state == &"":
					queue.append({"cell": nb, "element": ElementalMatrix.OIL, "dir": nb_dir, "depth": depth + 1})
					break
		&"ICE_ACCRETE":
			for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var nb: Vector2i = origin + nb_dir
				var nb_tile: TileState = grid.get_tile(nb)
				if nb_tile != null and nb_tile.base_terrain == &"shallow_water" and nb_tile.surface_state == &"":
					queue.append({"cell": nb, "element": ElementalMatrix.FROST, "dir": nb_dir, "depth": depth + 1})
					break
		&"PILLAR_ARC":
			_pillar_arc(grid, actors, origin, depth, events)
		&"ICE_SHARD_BURST":
			ChainCollisionHelper.resolve_pillar_topple(grid, actors, origin, dir if dir != Vector2i.ZERO else GridCoords.DIR_EAST, events)
			for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
				if grid.in_bounds(origin + nb_dir):
					apply_actor_hit(grid, actors, origin + nb_dir, 1, ElementalMatrix.FROST, &"", events, depth)
		&"VORTEX_PULL":
			_vortex_pull(grid, actors, origin, depth, events, max_events)
		&"ARCANE_WATER_PULSE":
			events.append({"type": "arcane_water_pulse", "cell": [origin.x, origin.y], "depth": depth})


static func apply_actor_hit(
	grid: TacticalGrid,
	actors: Dictionary,
	cell: Vector2i,
	raw_dmg: int,
	dmg_type: StringName,
	status: StringName,
	events: Array[Dictionary],
	depth: int
) -> void:
	var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(cell))
	if actor == null or not actor.alive:
		return
	var effective: int = raw_dmg
	if dmg_type == ElementalMatrix.FIRE:
		if actor.has_tag("Fireproof"):
			effective = 0
		elif actor.has_status("oiled"):
			effective += 1
	var dealt: int = actor.apply_damage(effective, true) if effective > 0 else 0
	if status != &"":
		actor.set_status(String(status), true)
		if status == &"shocked":
			actor.set_status("reactive_stance", false)
		elif status == &"wet":
			actor.set_status("burning", false)
	if not actor.alive and grid.get_occupant(cell) == actor.actor_id:
		grid.clear_occupant(cell)
	elif status == &"staggered" and actor.is_flying():
		var haz_evs: Array[CollisionEvent] = []
		DisplacementHazards.resolve_tile_hazards(grid, actor, actor.last_land_cell, haz_evs)
	if dealt > 0 or status != &"":
		events.append({
			"type": "actor_element_hit",
			"cell": [cell.x, cell.y],
			"actor_id": String(actor.actor_id),
			"damage": dealt,
			"damage_type": String(dmg_type),
			"status": String(status),
			"depth": depth,
		})


static func _ice_linear_lightning(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, dir: Vector2i, depth: int, queue: Array[Dictionary], events: Array[Dictionary], max_events: int) -> void:
	var dirs: Array[Vector2i] = []
	if dir != Vector2i.ZERO:
		dirs.append(dir)
	else:
		dirs.append_array(GridCoords.CARDINAL_DIRS)
	for d: Vector2i in dirs:
		var curr: Vector2i = origin
		for _step: int in range(24):
			if events.size() >= max_events or not grid.in_bounds(curr):
				break
			var t: TileState = grid.get_tile(curr)
			if t == null:
				break
			if t.base_terrain == &"shallow_water" or t.surface_state == &"oil_slicked_water":
				queue.append({"cell": curr, "element": ElementalMatrix.LIGHTNING, "dir": d, "depth": depth + 1})
				break
			if not ChainCollisionHelper.is_ice_surface(t):
				break
			apply_actor_hit(grid, actors, curr, 1, ElementalMatrix.LIGHTNING, &"shocked", events, depth)
			curr += d


static func _gale_skate(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, dir: Vector2i, cap: int, events: Array[Dictionary], max_events: int) -> void:
	var push_dir: Vector2i = dir if dir != Vector2i.ZERO else GridCoords.DIR_EAST
	var visited: Dictionary = {origin: true}
	var frontier: Array[Vector2i] = [origin]
	var ice_cells: Array[Vector2i] = []
	while not frontier.is_empty() and ice_cells.size() < cap:
		var curr: Vector2i = frontier.pop_front() as Vector2i
		var t: TileState = grid.get_tile(curr)
		if t == null or not ChainCollisionHelper.is_ice_surface(t):
			continue
		ice_cells.append(curr)
		for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nb: Vector2i = curr + nb_dir
			if grid.in_bounds(nb) and not visited.has(nb):
				visited[nb] = true
				frontier.append(nb)
	var pending_topples: Array[Dictionary] = []
	for c: Vector2i in ice_cells:
		if events.size() >= max_events:
			break
		var occ: StringName = grid.get_occupant(c)
		if occ != &"":
			var ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.ICE_SLIDE_TRIGGER, occ, c, c, push_dir)
			ChainCollisionHelper.resolve_ice_slide(grid, actors, ev, cap, pending_topples, events)
	for topple: Dictionary in pending_topples:
		ChainCollisionHelper.resolve_pillar_topple(grid, actors, topple["pillar_cell"] as Vector2i, topple["dir"] as Vector2i, events)


static func _firestorm_spread(grid: TacticalGrid, origin: Vector2i, dir: Vector2i, depth: int, queue: Array[Dictionary], events: Array[Dictionary]) -> void:
	var d: Vector2i = dir if dir != Vector2i.ZERO else GridCoords.DIR_EAST
	for step: int in range(1, 3):
		var c: Vector2i = origin + d * step
		if grid.in_bounds(c):
			queue.append({"cell": c, "element": ElementalMatrix.FIRE, "dir": d, "depth": depth + 1})
	events.append({"type": "firestorm_spread", "cell": [origin.x, origin.y], "dir": [d.x, d.y], "depth": depth})


static func _pillar_arc(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, depth: int, events: Array[Dictionary]) -> void:
	var candidates: Array[Vector2i] = []
	for z: int in range(maxi(0, origin.y - 2), mini(grid.height, origin.y + 3)):
		for x: int in range(maxi(0, origin.x - 2), mini(grid.width, origin.x + 3)):
			var c: Vector2i = Vector2i(x, z)
			if c != origin and GridCoords.manhattan_distance(origin, c) <= 2 and grid.get_occupant(c) != &"":
				candidates.append(c)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = GridCoords.manhattan_distance(origin, a)
		var db: int = GridCoords.manhattan_distance(origin, b)
		if da != db:
			return da < db
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	if not candidates.is_empty():
		apply_actor_hit(grid, actors, candidates[0], 1, ElementalMatrix.LIGHTNING, &"shocked", events, depth)


static func _vortex_pull(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, depth: int, events: Array[Dictionary], max_events: int) -> void:
	for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
		if events.size() >= max_events:
			return
		var nb: Vector2i = origin + nb_dir
		var occ: StringName = grid.get_occupant(nb)
		if occ != &"":
			var push_evs: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, occ, -nb_dir, 1)
			for pev: CollisionEvent in push_evs:
				var d: Dictionary = pev.to_dict()
				d["type"] = String(d.get("kind", "MOVED")).to_lower()
				d["depth"] = depth
				events.append(d)
