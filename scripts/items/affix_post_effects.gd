class_name AffixPostEffects
extends RefCounted
## AffixPostEffects — Step 3/4 slide-path & post-hit TacticalAffix execution helpers (P2-T1).


static func build_item_attack_action(item: ItemInstance, target_cell: Vector2i, dir: Vector2i = Vector2i.ZERO) -> Dictionary:
	if item == null:
		return {"type": "wait"}
	var verb: String = str(item.tactical_action.get("verb", "PUSH")).to_upper()
	var dist: int = int(item.tactical_action.get("displacement_distance", 0))
	var action: Dictionary = {
		"type": "item_action",
		"skill_id": String(item.base_item_id),
		"target_cell": target_cell,
		"damage": item.base_damage,
		"element": String(item.element),
		"bypass_armor": item.element != &"PHYSICAL",
		"affixes": item.affixes.duplicate(true),
	}
	if dir != Vector2i.ZERO:
		var nd: Vector2i = EnemyIntentResolver.normalize_cardinal(dir)
		action["dir"] = nd
		action["facing"] = nd
	if (verb == "PUSH" or verb == "IGNITE_PUSH") and dist > 0:
		action["push_distance"] = dist
	elif verb == "PULL" and dist > 0:
		action["pull_distance"] = dist
	elif verb == "KNOCK_ASIDE" and dist > 0:
		action["displacements"] = [{"verb": "knock_aside", "target_id": &"", "dir": dir, "side_sign": 1, "distance": dist}]
	return action


static func apply_slide_path_hooks(
	active_affixes: Array[Dictionary],
	grid: TacticalGrid,
	actors: Dictionary,
	caster: CombatActorState,
	step2_events: Array[Dictionary],
	all_collisions: Array[CollisionEvent],
	out_events: Array[Dictionary]
) -> void:
	for af: Dictionary in active_affixes:
		if StringName(str(af.get("trigger_phase", ""))) != &"ON_UNIT_SLIDE_PATH":
			continue
		var af_id: String = str(af.get("id", ""))
		var sm: Dictionary = af.get("spatial_modifier", {}) as Dictionary
		var mod_type: String = str(sm.get("modifier_type", ""))
		if mod_type == "ICE_TRAIL_ON_SLIDE":
			_apply_ice_trail(af_id, sm, grid, actors, step2_events, all_collisions, out_events)
		elif mod_type == "EMBER_TRAIL_ON_SLIDE":
			_apply_ember_trail(af_id, sm, grid, step2_events, all_collisions, out_events)
		elif mod_type == "FREE_STEP_ON_ENGAGE" and caster != null and caster.alive:
			if _has_move_or_vault(step2_events, all_collisions):
				caster.set_status("free_dash", maxi(1, int(sm.get("free_dash", 1))))
				out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_UNIT_SLIDE_PATH"})


static func apply_post_hit_hooks(
	active_affixes: Array[Dictionary],
	grid: TacticalGrid,
	actors: Dictionary,
	caster: CombatActorState,
	hit_targets: Array[CombatActorState],
	target_cell: Vector2i,
	atk_dir: Vector2i,
	out_events: Array[Dictionary]
) -> void:
	if caster == null or hit_targets.is_empty():
		return
	var primary: CombatActorState = hit_targets[0]
	for af: Dictionary in active_affixes:
		if StringName(str(af.get("trigger_phase", ""))) != &"POST_HIT_RESOLUTION":
			continue
		var af_id: String = str(af.get("id", ""))
		var sm: Dictionary = af.get("spatial_modifier", {}) as Dictionary
		var mod_type: String = str(sm.get("modifier_type", ""))
		match mod_type:
			"SWAP_COORDS_WITH_TARGET":
				if caster.alive and primary.alive and caster.actor_id != primary.actor_id:
					var swap_evs: Array[CollisionEvent] = DisplacementSolver.swap(grid, actors, caster.actor_id, primary.actor_id)
					for sev: CollisionEvent in swap_evs:
						var ev_d: Dictionary = sev.to_dict()
						ev_d["type"] = "displacement_" + str(ev_d.get("kind", "SWAPPED")).to_lower()
						out_events.append(ev_d)
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION", "target_id": String(primary.actor_id)})
			"APPLY_SURFACE_OIL":
				var oil_cell: Vector2i = primary.cell if primary.alive else target_cell
				var tile: TileState = grid.get_tile(oil_cell)
				if tile != null and not TileState.BLOCKING_TERRAINS.has(tile.base_terrain) and not tile.is_hazard_pit():
					grid.set_surface(oil_cell, &"oil_slick", int(sm.get("duration_turns", 3)))
					if primary.alive:
						primary.set_status("oiled", true)
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION", "cell": [oil_cell.x, oil_cell.y]})
			"SPAWN_SMOKE_CLOUD":
				var smoke_cell: Vector2i = primary.cell if primary.alive else target_cell
				if grid.in_bounds(smoke_cell):
					grid.set_gas_overlay(smoke_cell, &"smoke_cloud", int(sm.get("duration_turns", 2)))
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION", "cell": [smoke_cell.x, smoke_cell.y]})
			"APPLY_ROOT_AND_STAGGER":
				if primary.alive:
					primary.set_status("rooted", true)
					primary.set_status("staggered", true)
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION", "target_id": String(primary.actor_id)})
			"PULL_SELF_TO_TARGET":
				if caster.alive and primary.alive:
					var pull_evs: Array[CollisionEvent] = DisplacementSolver.pull(grid, actors, caster.actor_id, primary.actor_id, 3, false)
					for pev: CollisionEvent in pull_evs:
						var pev_d: Dictionary = pev.to_dict()
						pev_d["type"] = "displacement_" + str(pev_d.get("kind", "MOVED")).to_lower()
						out_events.append(pev_d)
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION"})
			"RAISE_CRACKED_PILLAR":
				var behind: Vector2i = (primary.cell if primary.alive else target_cell) + atk_dir
				var b_tile: TileState = grid.get_tile(behind)
				if b_tile != null and b_tile.base_terrain == &"stone_floor" and grid.get_occupant(behind) == &"":
					grid.set_base_terrain(behind, &"ruin_pillar", maxi(1, int(sm.get("structural_hp", 1))))
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION", "cell": [behind.x, behind.y]})
			"ECHO_ELEMENTAL_PULSE":
				if primary.alive:
					var echo_dmg: int = primary.apply_damage(maxi(1, int(sm.get("echo_damage", 1))), true)
					if not primary.alive and grid.get_occupant(primary.cell) == primary.actor_id:
						grid.clear_occupant(primary.cell)
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "POST_HIT_RESOLUTION", "target_id": String(primary.actor_id), "damage": echo_dmg})


static func _apply_ice_trail(
	af_id: String,
	sm: Dictionary,
	grid: TacticalGrid,
	actors: Dictionary,
	step2_events: Array[Dictionary],
	all_collisions: Array[CollisionEvent],
	out_events: Array[Dictionary]
) -> void:
	var ttl: int = maxi(1, int(sm.get("duration_turns", 2)))
	var preserve_momentum: bool = bool(sm.get("preserve_slide_momentum", true))
	var frozen_cells: Array[Array] = []
	var last_moved_by_actor: Dictionary = {}

	for ev_d: Dictionary in step2_events:
		if str(ev_d.get("type", "")) == "player_move":
			var fc_arr: Array = ev_d.get("from_cell", []) as Array
			if fc_arr.size() >= 2:
				var fc: Vector2i = Vector2i(int(fc_arr[0]), int(fc_arr[1]))
				if _freeze_cell_to_ice(grid, fc, ttl):
					frozen_cells.append([fc.x, fc.y])

	for cev: CollisionEvent in all_collisions:
		if cev.kind == CollisionEvent.Kind.VAULTED:
			if _freeze_cell_to_ice(grid, cev.from_cell, ttl):
				frozen_cells.append([cev.from_cell.x, cev.from_cell.y])
			var mid: Vector2i = cev.from_cell + cev.impact_dir
			if _freeze_cell_to_ice(grid, mid, ttl):
				frozen_cells.append([mid.x, mid.y])
		elif cev.kind == CollisionEvent.Kind.MOVED:
			if _freeze_cell_to_ice(grid, cev.from_cell, ttl):
				frozen_cells.append([cev.from_cell.x, cev.from_cell.y])
			if _freeze_cell_to_ice(grid, cev.to_cell, ttl):
				frozen_cells.append([cev.to_cell.x, cev.to_cell.y])
			last_moved_by_actor[cev.actor_id] = cev

	if preserve_momentum:
		for aid_v: Variant in last_moved_by_actor.keys():
			var aid: StringName = aid_v as StringName
			var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, aid)
			var last_ev: CollisionEvent = last_moved_by_actor[aid] as CollisionEvent
			if actor != null and actor.alive and not actor.is_flying() and not _has_ice_trigger(all_collisions, aid):
				var tile: TileState = grid.get_tile(actor.cell)
				if ChainCollisionHelper.is_ice_surface(tile):
					all_collisions.append(CollisionEvent.create(CollisionEvent.Kind.ICE_SLIDE_TRIGGER, aid, actor.cell, actor.cell, last_ev.impact_dir))

	if not frozen_cells.is_empty():
		out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_UNIT_SLIDE_PATH", "cells": frozen_cells})


static func _apply_ember_trail(
	af_id: String,
	sm: Dictionary,
	grid: TacticalGrid,
	step2_events: Array[Dictionary],
	all_collisions: Array[CollisionEvent],
	out_events: Array[Dictionary]
) -> void:
	var ttl: int = maxi(1, int(sm.get("duration_turns", 2)))
	var cells: Array[Array] = []
	for ev_d: Dictionary in step2_events:
		if str(ev_d.get("type", "")) == "player_move":
			var fc_arr: Array = ev_d.get("from_cell", []) as Array
			if fc_arr.size() >= 2:
				var fc: Vector2i = Vector2i(int(fc_arr[0]), int(fc_arr[1]))
				var t: TileState = grid.get_tile(fc)
				if t != null and not TileState.BLOCKING_TERRAINS.has(t.base_terrain) and not t.is_hazard_pit():
					grid.set_surface(fc, &"burning_ember", ttl)
					cells.append([fc.x, fc.y])
	for cev: CollisionEvent in all_collisions:
		if cev.kind == CollisionEvent.Kind.MOVED or cev.kind == CollisionEvent.Kind.VAULTED:
			var t: TileState = grid.get_tile(cev.from_cell)
			if t != null and not TileState.BLOCKING_TERRAINS.has(t.base_terrain) and not t.is_hazard_pit():
				grid.set_surface(cev.from_cell, &"burning_ember", ttl)
				cells.append([cev.from_cell.x, cev.from_cell.y])
	if not cells.is_empty():
		out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_UNIT_SLIDE_PATH", "cells": cells})


static func _freeze_cell_to_ice(grid: TacticalGrid, cell: Vector2i, ttl: int) -> bool:
	var tile: TileState = grid.get_tile(cell)
	if tile == null or TileState.BLOCKING_TERRAINS.has(tile.base_terrain) or tile.is_hazard_pit():
		return false
	grid.set_surface(cell, &"sheet_ice", ttl)
	return true


static func _has_ice_trigger(collisions: Array[CollisionEvent], actor_id: StringName) -> bool:
	for cev: CollisionEvent in collisions:
		if cev.kind == CollisionEvent.Kind.ICE_SLIDE_TRIGGER and cev.actor_id == actor_id:
			return true
	return false


static func _has_move_or_vault(step2_events: Array[Dictionary], collisions: Array[CollisionEvent]) -> bool:
	for ev_d: Dictionary in step2_events:
		if str(ev_d.get("type", "")) == "player_move":
			return true
	for cev: CollisionEvent in collisions:
		if cev.kind == CollisionEvent.Kind.VAULTED:
			return true
	return false
