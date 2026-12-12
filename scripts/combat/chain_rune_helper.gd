class_name ChainRuneHelper
extends RefCounted
## ChainRuneHelper — deterministic Resonance Rune chain reactions (P1-T3).


static func handle_rune_chain(
	grid: TacticalGrid,
	actors: Dictionary,
	origin: Vector2i,
	tile: TileState,
	spec: Dictionary,
	depth: int,
	queue: Array[Dictionary],
	events: Array[Dictionary],
	max_events: int
) -> void:
	var kind: StringName = spec.get("bfs_chain_kind", &"") as StringName
	ElementalMatrix.apply_to_tile(tile, spec)
	events.append({
		"type": "rune_triggered",
		"bfs_chain_kind": String(kind),
		"cell": [origin.x, origin.y],
		"surface": String(tile.surface_state),
		"free_dash": int(spec.get("free_dash", 0)),
		"rune_cooldown": tile.rune_cooldown,
		"depth": depth,
	})
	match kind:
		&"RUNE_STORM_CHAIN":
			_rune_storm_chain(grid, actors, depth, events, max_events)
		&"RUNE_GLACIER_SEED":
			_rune_glacier_seed(grid, origin, depth, events, max_events)
		&"RUNE_PULSE_PUSH":
			_rune_pulse_push(grid, actors, origin, depth, events, max_events)
		&"RUNE_TIDE_HEAL":
			_rune_tide_heal(grid, actors, origin, tile, depth, events)
		&"RUNE_OVERCHARGE_CASCADE":
			_rune_overcharge_cascade(grid, actors, origin, depth, queue, events, max_events)


static func _rune_storm_chain(grid: TacticalGrid, actors: Dictionary, depth: int, events: Array[Dictionary], max_events: int) -> void:
	var hit_units: Dictionary = {}
	for z: int in range(grid.height):
		for x: int in range(grid.width):
			if events.size() >= max_events:
				return
			var c: Vector2i = Vector2i(x, z)
			var t: TileState = grid.get_tile(c)
			if t == null or t.base_terrain != &"resonance_rune" or t.surface_state == &"muted_rune" or t.rune_cooldown > 0:
				continue
			t.surface_state = &"storm_rune"
			var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, t.occupant_id)
			var dealt: int = 0
			if actor != null and actor.alive and not hit_units.has(actor.actor_id):
				hit_units[actor.actor_id] = true
				dealt = actor.apply_damage(1, true)
				actor.set_status("shocked", true)
				actor.set_status("reactive_stance", false)
				if not actor.alive and grid.get_occupant(c) == actor.actor_id:
					grid.clear_occupant(c)
			events.append({
				"type": "rune_storm_arc",
				"cell": [x, z],
				"actor_id": String(actor.actor_id) if actor != null else "",
				"damage": dealt,
				"depth": depth,
			})


static func _rune_glacier_seed(grid: TacticalGrid, origin: Vector2i, depth: int, events: Array[Dictionary], max_events: int) -> void:
	for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
		if events.size() >= max_events:
			return
		var nb: Vector2i = origin + nb_dir
		var t: TileState = grid.get_tile(nb)
		if t == null or TileState.BLOCKING_TERRAINS.has(t.base_terrain):
			continue
		if t.base_terrain == &"chasm_pit" or t.base_terrain == &"deep_water":
			grid.set_surface(nb, &"fragile_ice_bridge", 1)
		else:
			grid.set_surface(nb, &"sheet_ice", -1)
		events.append({"type": "rune_glacier_ice", "cell": [nb.x, nb.y], "surface": String(t.surface_state), "depth": depth})


static func _rune_pulse_push(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, depth: int, events: Array[Dictionary], max_events: int) -> void:
	for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
		if events.size() >= max_events:
			return
		var nb: Vector2i = origin + nb_dir
		var occ: StringName = grid.get_occupant(nb)
		if occ != &"":
			var push_evs: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, occ, nb_dir, 1)
			for pev: CollisionEvent in push_evs:
				var d: Dictionary = pev.to_dict()
				d["type"] = String(d.get("kind", "MOVED")).to_lower()
				d["depth"] = depth
				events.append(d)


static func _rune_tide_heal(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, tile: TileState, depth: int, events: Array[Dictionary]) -> void:
	if tile.rune_tide_used:
		return
	var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(origin))
	if actor == null or not actor.alive:
		return
	tile.rune_tide_used = true
	for debuff: String in ["poison", "bleed", "burning", "shocked", "staggered", "oiled", "rooted"]:
		actor.set_status(debuff, false)
	var prev: int = actor.hp
	actor.hp = mini(actor.max_hp, actor.hp + 1)
	events.append({"type": "rune_tide_heal", "cell": [origin.x, origin.y], "actor_id": String(actor.actor_id), "healed": actor.hp - prev, "depth": depth})


static func _rune_overcharge_cascade(grid: TacticalGrid, actors: Dictionary, origin: Vector2i, depth: int, queue: Array[Dictionary], events: Array[Dictionary], max_events: int) -> void:
	for z: int in range(grid.height):
		for x: int in range(grid.width):
			if events.size() >= max_events:
				return
			var c: Vector2i = Vector2i(x, z)
			if c == origin:
				continue
			var t: TileState = grid.get_tile(c)
			if t == null or t.base_terrain != &"resonance_rune" or t.surface_state == &"muted_rune" or t.rune_cooldown > 0:
				continue
			if t.surface_state == &"storm_rune":
				queue.append({"cell": c, "element": ElementalMatrix.LIGHTNING, "dir": Vector2i.ZERO, "depth": depth + 1})
			elif t.surface_state == &"glacier_rune":
				queue.append({"cell": c, "element": ElementalMatrix.FROST, "dir": Vector2i.ZERO, "depth": depth + 1})
			elif t.surface_state == &"tide_rune":
				_rune_tide_heal(grid, actors, c, t, depth + 1, events)
