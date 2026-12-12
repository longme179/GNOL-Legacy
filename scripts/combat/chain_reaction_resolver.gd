class_name ChainReactionResolver
extends RefCounted
## ChainReactionResolver — deterministic 8x8 BFS elemental & collision chain engine (P1-T3).
##
## Guarantees convergence via per-pass visited tracking, MAX_CHAIN_DEPTH = 16,
## MAX_BFS_CELLS = 24, and MAX_SUB_EVENTS_PER_TURN = 64.

const MAX_CHAIN_DEPTH: int = 16
const MAX_BFS_CELLS: int = 24
const MAX_SUB_EVENTS_PER_TURN: int = 64


func apply_element_at(
	grid: TacticalGrid,
	actors: Dictionary,
	origin: Vector2i,
	element: StringName,
	impact_dir: Vector2i = Vector2i.ZERO,
	max_bfs_cells: int = MAX_BFS_CELLS,
	max_sub_events: int = MAX_SUB_EVENTS_PER_TURN
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var event_cap: int = mini(MAX_SUB_EVENTS_PER_TURN, max_sub_events)
	if grid == null or not grid.in_bounds(origin) or event_cap <= 0:
		return events

	var cap: int = clampi(max_bfs_cells, 1, MAX_BFS_CELLS)
	var norm_el: StringName = ElementalMatrix.normalize_element(element)
	var queue: Array[Dictionary] = [{"cell": origin, "element": norm_el, "dir": impact_dir, "depth": 0}]
	var visited_pairs: Dictionary = {}
	var hit_flood_units: Dictionary = {}
	var hit_oil_units: Dictionary = {}

	while not queue.is_empty() and events.size() < event_cap:
		var task: Dictionary = queue.pop_front() as Dictionary
		var cell: Vector2i = task["cell"] as Vector2i
		var el: StringName = task["element"] as StringName
		var dir: Vector2i = task["dir"] as Vector2i
		var depth: int = int(task["depth"])
		if depth > MAX_CHAIN_DEPTH or not grid.in_bounds(cell):
			continue

		var pair_key: String = "%d,%d:%s" % [cell.x, cell.y, String(el)]
		if visited_pairs.has(pair_key):
			continue
		visited_pairs[pair_key] = true

		var tile: TileState = grid.get_tile(cell)
		if tile == null:
			continue
		if tile.base_terrain == &"resonance_rune" and tile.rune_cooldown > 0 and el != ElementalMatrix.OIL:
			events.append({"type": "rune_on_cooldown", "cell": [cell.x, cell.y], "cooldown": tile.rune_cooldown, "depth": depth})
			continue

		var spec: Dictionary = ElementalMatrix.evaluate_tile(tile, el)
		if not bool(spec.get("has_reaction", false)):
			continue

		var chain_kind: StringName = spec.get("bfs_chain_kind", &"") as StringName
		if chain_kind == &"FLOOD_LIGHTNING":
			ChainBfsHelper.run_flood_lightning(grid, actors, cell, cap, depth, hit_flood_units, queue, events, event_cap)
			if spec.get("secondary_element", &"") == ElementalMatrix.FIRE and tile.surface_state == &"oil_slicked_water":
				queue.append({"cell": cell, "element": ElementalMatrix.FIRE, "dir": dir, "depth": depth + 1})
		elif chain_kind == &"OIL_IGNITION":
			ChainBfsHelper.run_oil_ignition(grid, actors, cell, cap, depth, hit_oil_units, queue, events, event_cap)
		elif String(chain_kind).begins_with("RUNE_"):
			ChainRuneHelper.handle_rune_chain(grid, actors, cell, tile, spec, depth, queue, events, event_cap)
		elif chain_kind != &"":
			ChainSpecialHelper.handle_secondary_chain(grid, actors, cell, dir, spec, cap, depth, queue, events, event_cap)
		else:
			_apply_single_cell(grid, actors, cell, tile, el, dir, spec, depth, queue, events)

	if events.size() > event_cap:
		events.resize(event_cap)
	return events


func resolve_collision_chains(
	grid: TacticalGrid,
	actors: Dictionary,
	collision_events: Array[CollisionEvent],
	_displacement_solver: DisplacementSolver = null,
	max_sub_events: int = MAX_SUB_EVENTS_PER_TURN
) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var event_cap: int = mini(MAX_SUB_EVENTS_PER_TURN, max_sub_events)
	if grid == null or collision_events.is_empty() or event_cap <= 0:
		return events

	var pending_topples: Array[Dictionary] = []
	for ev: CollisionEvent in collision_events:
		if events.size() >= event_cap:
			break
		if ev.kind == CollisionEvent.Kind.ICE_SLIDE_TRIGGER:
			ChainCollisionHelper.resolve_ice_slide(grid, actors, ev, MAX_CHAIN_DEPTH, pending_topples, events)
		elif ev.kind == CollisionEvent.Kind.PILLAR_TOPPLED:
			pending_topples.append({"pillar_cell": ev.from_cell, "dir": ev.impact_dir})

	var topple_idx: int = 0
	while topple_idx < pending_topples.size() and topple_idx < MAX_CHAIN_DEPTH and events.size() < event_cap:
		var item: Dictionary = pending_topples[topple_idx]
		topple_idx += 1
		ChainCollisionHelper.resolve_pillar_topple(grid, actors, item["pillar_cell"] as Vector2i, item["dir"] as Vector2i, events)

	if events.size() > event_cap:
		events.resize(event_cap)
	return events


func _apply_single_cell(
	grid: TacticalGrid,
	actors: Dictionary,
	cell: Vector2i,
	tile: TileState,
	el: StringName,
	dir: Vector2i,
	spec: Dictionary,
	depth: int,
	queue: Array[Dictionary],
	events: Array[Dictionary]
) -> void:
	ElementalMatrix.apply_to_tile(tile, spec)
	events.append({
		"type": "tile_reaction",
		"cell": [cell.x, cell.y],
		"element": String(el),
		"tile_key": String(spec.get("tile_key", &"")),
		"new_base_terrain": String(tile.base_terrain),
		"new_surface": String(tile.surface_state),
		"gas_state": String(tile.gas_state),
		"smoke_ttl": tile.smoke_ttl,
		"depth": depth,
	})

	if bool(spec.get("topple_pillar", false)):
		var p_dmg: int = int(spec.get("pillar_damage", 1))
		if el == ElementalMatrix.WIND or tile.structural_hp <= p_dmg:
			var topple_dir: Vector2i = dir if dir != Vector2i.ZERO else GridCoords.DIR_EAST
			ChainCollisionHelper.resolve_pillar_topple(grid, actors, cell, topple_dir, events)
		else:
			tile.structural_hp = maxi(0, tile.structural_hp - p_dmg)

	var dmg: int = int(spec.get("damage", 0))
	var dmg_type: StringName = spec.get("damage_type", &"") as StringName
	var status: StringName = spec.get("status_applied", &"") as StringName
	ChainSpecialHelper.apply_actor_hit(grid, actors, cell, dmg, dmg_type, status, events, depth)

	var dash_len: int = int(spec.get("free_dash", 0))
	if dash_len > 0:
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(cell))
		if actor != null and actor.alive:
			actor.set_status("free_dash", dash_len)

	var push_dist: int = int(spec.get("push_distance", 0))
	if push_dist > 0 and dir != Vector2i.ZERO:
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(cell))
		if actor != null and actor.alive and not DisplacementHazards.is_heavy_or_boss(actor):
			DisplacementSolver.push(grid, actors, actor.actor_id, dir, push_dist)

	if int(spec.get("bonus_ring", 0)) > 0:
		for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
			queue.append({"cell": cell + nb_dir, "element": el, "dir": nb_dir, "depth": depth + 1})

	var sec_el: StringName = spec.get("secondary_element", &"") as StringName
	if sec_el != &"":
		queue.append({"cell": cell, "element": sec_el, "dir": dir, "depth": depth + 1})
