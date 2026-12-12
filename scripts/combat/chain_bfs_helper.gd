class_name ChainBfsHelper
extends RefCounted
## ChainBfsHelper — BFS Flood Lightning & Chain Oil Ignition (P1-T3).


static func run_flood_lightning(
	grid: TacticalGrid,
	actors: Dictionary,
	origin: Vector2i,
	cap: int,
	depth: int,
	hit_units: Dictionary,
	queue: Array[Dictionary],
	events: Array[Dictionary],
	max_events: int
) -> void:
	var pool: Array[Vector2i] = collect_bfs_cells(grid, origin, cap, func(t: TileState) -> bool:
		return (t.base_terrain == &"shallow_water" and (t.surface_state == &"" or t.surface_state == &"oil_slicked_water")) or t.surface_state == &"oil_slicked_water"
	)
	sort_by_manhattan(origin, pool)

	for c: Vector2i in pool:
		if events.size() >= max_events:
			break
		var tile: TileState = grid.get_tile(c)
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, tile.occupant_id)
		var dealt: int = 0
		var hit_id: String = ""
		if actor != null and actor.alive and not hit_units.has(actor.actor_id):
			hit_units[actor.actor_id] = true
			hit_id = String(actor.actor_id)
			dealt = actor.apply_damage(1, true)
			actor.set_status("shocked", true)
			actor.set_status("reactive_stance", false)
			if not actor.alive and grid.get_occupant(c) == actor.actor_id:
				grid.clear_occupant(c)
		events.append({
			"type": "lightning_hit" if hit_id != "" else "lightning_arc",
			"bfs_chain_kind": "FLOOD_LIGHTNING",
			"cell": [c.x, c.y],
			"manhattan": GridCoords.manhattan_distance(origin, c),
			"actor_id": hit_id,
			"damage": dealt,
			"status": "shocked" if hit_id != "" else "",
			"depth": depth,
		})
		if tile.surface_state == &"oil_slicked_water":
			queue.append({"cell": c, "element": ElementalMatrix.FIRE, "dir": Vector2i.ZERO, "depth": depth + 1})


static func run_oil_ignition(
	grid: TacticalGrid,
	actors: Dictionary,
	origin: Vector2i,
	cap: int,
	depth: int,
	hit_units: Dictionary,
	queue: Array[Dictionary],
	events: Array[Dictionary],
	max_events: int
) -> void:
	var pool: Array[Vector2i] = collect_bfs_cells(grid, origin, cap, func(t: TileState) -> bool:
		return t.surface_state == &"oil_slick" or t.surface_state == &"oil_slicked_water" or t.surface_state == &"hardened_tar"
	)
	sort_by_manhattan(origin, pool)

	for c: Vector2i in pool:
		if events.size() >= max_events:
			break
		var tile: TileState = grid.get_tile(c)
		grid.set_surface(c, &"burning_ember", 2)
		if tile.base_terrain == &"moss_grass":
			grid.set_gas_overlay(c, &"smoke_cloud", 2)
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, tile.occupant_id)
		var dealt: int = 0
		var hit_id: String = ""
		if actor != null and actor.alive and not hit_units.has(actor.actor_id):
			hit_units[actor.actor_id] = true
			hit_id = String(actor.actor_id)
			if not actor.has_tag("Fireproof"):
				var raw: int = 2 if actor.has_status("oiled") else 1
				dealt = actor.apply_damage(raw, true)
			if not actor.alive and grid.get_occupant(c) == actor.actor_id:
				grid.clear_occupant(c)
		events.append({
			"type": "oil_ignited",
			"bfs_chain_kind": "OIL_IGNITION",
			"cell": [c.x, c.y],
			"manhattan": GridCoords.manhattan_distance(origin, c),
			"actor_id": hit_id,
			"damage": dealt,
			"depth": depth,
		})
		for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
			var nb_tile: TileState = grid.get_tile(c + nb_dir)
			if nb_tile != null and nb_tile.surface_state == &"alchemical_flux":
				queue.append({"cell": c + nb_dir, "element": ElementalMatrix.FIRE, "dir": nb_dir, "depth": depth + 1})


static func collect_bfs_cells(grid: TacticalGrid, origin: Vector2i, cap: int, pred: Callable) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var visited: Dictionary = {origin: true}
	var frontier: Array[Vector2i] = [origin]
	while not frontier.is_empty() and result.size() < cap:
		frontier.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.y < b.y or (a.y == b.y and a.x < b.x)
		)
		var next_frontier: Array[Vector2i] = []
		for curr: Vector2i in frontier:
			if result.size() >= cap:
				break
			var tile: TileState = grid.get_tile(curr)
			if tile == null or not bool(pred.call(tile)):
				continue
			result.append(curr)
			for dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var nb: Vector2i = curr + dir
				if grid.in_bounds(nb) and not visited.has(nb):
					visited[nb] = true
					next_frontier.append(nb)
		frontier = next_frontier
	return result


static func sort_by_manhattan(origin: Vector2i, cells: Array[Vector2i]) -> void:
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: int = GridCoords.manhattan_distance(origin, a)
		var db: int = GridCoords.manhattan_distance(origin, b)
		if da != db:
			return da < db
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
