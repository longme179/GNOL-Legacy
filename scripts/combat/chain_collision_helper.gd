class_name ChainCollisionHelper
extends RefCounted
## ChainCollisionHelper — Momentum Ice Sliding & Directional Pillar Topple (P1-T3).


static func is_ice_surface(tile: TileState) -> bool:
	if tile == null:
		return false
	return (
		tile.surface_state == &"sheet_ice"
		or tile.surface_state == &"reinforced_permafrost"
		or tile.surface_state == &"slick_black_ice"
		or tile.surface_state == &"mirror_ice"
	)


static func resolve_ice_slide(
	grid: TacticalGrid,
	actors: Dictionary,
	trigger_ev: CollisionEvent,
	max_steps: int,
	pending_topples: Array[Dictionary],
	out_events: Array[Dictionary]
) -> void:
	var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, trigger_ev.actor_id)
	if actor == null or not actor.alive or actor.is_flying():
		return
	var slide_dir: Vector2i = DisplacementStepper.normalize_cardinal(trigger_ev.impact_dir)
	if slide_dir == Vector2i.ZERO:
		slide_dir = DisplacementStepper.normalize_cardinal(actor.facing)
	if slide_dir == Vector2i.ZERO:
		return

	var steps: int = 0
	while actor.alive and not actor.is_flying() and steps < max_steps:
		var curr_tile: TileState = grid.get_tile(actor.cell)
		if not is_ice_surface(curr_tile):
			break
		steps += 1
		var c_curr: Vector2i = actor.cell
		var c_next: Vector2i = c_curr + slide_dir

		if DisplacementStepper.is_hard_obstacle(grid, c_next):
			var slam_evs: Array[CollisionEvent] = []
			DisplacementHazards.apply_wall_or_pillar_slam(grid, actor, c_curr, c_next, slide_dir, 1, slam_evs)
			if curr_tile.surface_state == &"reinforced_permafrost" and actor.alive:
				var bonus: int = actor.apply_damage(1, true)
				if not slam_evs.is_empty():
					slam_evs[0].damage_to_actor += bonus
				if not actor.alive and grid.get_occupant(actor.cell) == actor.actor_id:
					grid.clear_occupant(actor.cell)
			for sev: CollisionEvent in slam_evs:
				out_events.append(_col_to_dict(sev))
				if sev.kind == CollisionEvent.Kind.PILLAR_TOPPLED:
					pending_topples.append({"pillar_cell": sev.from_cell, "dir": sev.impact_dir})
			break

		var tile_next: TileState = grid.get_tile(c_next)
		if tile_next != null and not tile_next.is_walkable(actor.is_flying()) and not DisplacementHazards.is_unbridged_chasm(tile_next) and not DisplacementHazards.is_unbridged_deep_water(tile_next):
			out_events.append({"type": "ice_slide_blocked", "actor_id": String(actor.actor_id), "cell": [c_curr.x, c_curr.y], "blocked_at": [c_next.x, c_next.y]})
			break

		var other: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(c_next))
		if other != null and other.alive and other.actor_id != actor.actor_id:
			var col_ev: CollisionEvent = CollisionEvent.create(CollisionEvent.Kind.UNIT_COLLISION, actor.actor_id, c_curr, c_next, slide_dir)
			col_ev.other_id = other.actor_id
			col_ev.force_remaining = 1
			col_ev.damage_to_actor = actor.apply_damage(1, true)
			col_ev.damage_to_other = other.apply_damage(1, true)
			if not actor.alive and grid.get_occupant(c_curr) == actor.actor_id:
				grid.clear_occupant(c_curr)
			if not other.alive and grid.get_occupant(c_next) == other.actor_id:
				grid.clear_occupant(c_next)
			out_events.append(_col_to_dict(col_ev))
			break

		DisplacementHazards.move_actor_to(grid, actor, c_next)
		if tile_next != null and tile_next.surface_state == &"slick_black_ice":
			actor.set_status("oiled", true)
		out_events.append({"type": "ice_slide_step", "actor_id": String(actor.actor_id), "from_cell": [c_curr.x, c_curr.y], "to_cell": [c_next.x, c_next.y], "dir": [slide_dir.x, slide_dir.y]})

		var haz_evs: Array[CollisionEvent] = []
		if DisplacementHazards.resolve_tile_hazards(grid, actor, c_curr, haz_evs):
			for hev: CollisionEvent in haz_evs:
				out_events.append(_col_to_dict(hev))
			break


static func resolve_pillar_topple(
	grid: TacticalGrid,
	actors: Dictionary,
	pillar_cell: Vector2i,
	raw_dir: Vector2i,
	out_events: Array[Dictionary]
) -> void:
	var dir: Vector2i = DisplacementStepper.normalize_cardinal(raw_dir)
	if dir == Vector2i.ZERO:
		return
	var pillar_tile: TileState = grid.get_tile(pillar_cell)
	var was_oiled: bool = false
	if pillar_tile != null:
		was_oiled = pillar_tile.surface_state == &"oiled_pillar"
		pillar_tile.base_terrain = &"stone_floor"
		pillar_tile.structural_hp = 0
		if pillar_tile.surface_state == &"superheated_pillar" or pillar_tile.surface_state == &"oiled_pillar" or pillar_tile.surface_state == &"brittle_frost" or pillar_tile.surface_state == &"active_obelisk":
			pillar_tile.surface_state = &""

	for step: int in range(1, 3):
		var target_cell: Vector2i = pillar_cell + dir * step
		if not grid.in_bounds(target_cell):
			break
		var tile: TileState = grid.get_tile(target_cell)
		if tile == null:
			break
		if TileState.BLOCKING_TERRAINS.has(tile.base_terrain):
			out_events.append({"type": "pillar_topple_stopped", "pillar_cell": [pillar_cell.x, pillar_cell.y], "stopped_at": [target_cell.x, target_cell.y]})
			break

		var victim: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
		var dmg_dealt: int = 0
		if victim != null and victim.alive:
			dmg_dealt = victim.apply_damage(2, true)
			victim.set_status("staggered", true)
			if not victim.alive and grid.get_occupant(target_cell) == victim.actor_id:
				grid.clear_occupant(target_cell)

		var outcome_terrain: StringName = &"rubble_low_cover"
		if tile.base_terrain == &"chasm_pit" or tile.base_terrain == &"deep_water":
			outcome_terrain = &"stone_bridge"
			tile.surface_state = &""
			tile.ttl = -1
		elif tile.surface_state == &"burning_ember" or was_oiled:
			if was_oiled:
				tile.surface_state = &"burning_ember"
				tile.ttl = 2
		elif is_ice_surface(tile):
			tile.surface_state = &""
			tile.ttl = -1
		tile.base_terrain = outcome_terrain

		out_events.append({
			"type": "pillar_crush",
			"pillar_cell": [pillar_cell.x, pillar_cell.y],
			"cell": [target_cell.x, target_cell.y],
			"new_base_terrain": String(outcome_terrain),
			"actor_id": String(victim.actor_id) if victim != null else "",
			"damage": dmg_dealt,
			"staggered": victim != null,
			"killed": victim != null and not victim.alive,
		})


static func _col_to_dict(ev: CollisionEvent) -> Dictionary:
	var d: Dictionary = ev.to_dict()
	d["type"] = String(d.get("kind", "MOVED")).to_lower()
	return d
