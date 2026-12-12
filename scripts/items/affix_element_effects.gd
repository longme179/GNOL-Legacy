class_name AffixElementEffects
extends RefCounted
## AffixElementEffects — Step 4 ON_ELEMENTAL_CHAIN TacticalAffix handlers (P2-T1).


static func apply_elemental_chain_hooks(
	active_affixes: Array[Dictionary],
	grid: TacticalGrid,
	actors: Dictionary,
	hit_targets: Array[CombatActorState],
	target_cell: Vector2i,
	atk_dir: Vector2i,
	element_triggers: Array[Dictionary],
	out_events: Array[Dictionary]
) -> void:
	for af: Dictionary in active_affixes:
		if StringName(str(af.get("trigger_phase", ""))) != &"ON_ELEMENTAL_CHAIN":
			continue
		var af_id: String = str(af.get("id", ""))
		var sm: Dictionary = af.get("spatial_modifier", {}) as Dictionary
		var mod_type: String = str(sm.get("modifier_type", ""))
		match mod_type:
			"WET_LIGHTNING_ARC":
				_handle_wet_lightning_arc(af_id, sm, grid, actors, hit_targets, target_cell, atk_dir, element_triggers, out_events)
			"APPLY_SURFACE_SPLASH":
				if not hit_targets.is_empty():
					var t: CombatActorState = hit_targets[0]
					t.set_status("wet", true)
					var tile: TileState = grid.get_tile(t.cell)
					if tile != null and (tile.base_terrain == &"stone_floor" or tile.base_terrain == &"moss_grass"):
						grid.set_base_terrain(t.cell, &"shallow_water")
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN", "cell": [t.cell.x, t.cell.y]})
			"IGNITE_TARGET_CELL":
				if not hit_targets.is_empty():
					element_triggers.append({"cell": hit_targets[0].cell, "element": &"FIRE", "dir": atk_dir})
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN"})
			"FREEZE_TARGET_CELL":
				if not hit_targets.is_empty():
					element_triggers.append({"cell": hit_targets[0].cell, "element": &"FROST", "dir": atk_dir})
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN"})
			"WIND_GUST_CELL":
				if grid.in_bounds(target_cell):
					grid.set_gas_overlay(target_cell, &"", 0)
					element_triggers.append({"cell": target_cell, "element": &"WIND", "dir": atk_dir})
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN"})
			"RUNE_PULSE_BRIDGE":
				if grid.in_bounds(target_cell):
					element_triggers.append({"cell": target_cell, "element": &"ARCANE", "dir": atk_dir})
					out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN"})
			"RESONANCE_OVERCHARGE":
				var bonus: int = maxi(1, int(sm.get("max_bfs_bonus", 4)))
				for trig: Dictionary in element_triggers:
					var cur_cap: int = int(trig.get("max_bfs_cells", ChainReactionResolver.MAX_BFS_CELLS))
					trig["max_bfs_cells"] = mini(ChainReactionResolver.MAX_BFS_CELLS, cur_cap + bonus)


static func _handle_wet_lightning_arc(
	af_id: String,
	sm: Dictionary,
	grid: TacticalGrid,
	actors: Dictionary,
	hit_targets: Array[CombatActorState],
	target_cell: Vector2i,
	atk_dir: Vector2i,
	element_triggers: Array[Dictionary],
	out_events: Array[Dictionary]
) -> void:
	if hit_targets.is_empty():
		return
	var max_bfs: int = clampi(int(sm.get("max_bfs_flood_cells", 6)), 1, ChainReactionResolver.MAX_BFS_CELLS)
	var arc_dmg: int = maxi(1, int(sm.get("arc_damage", 1)))
	var primary: CombatActorState = hit_targets[0]
	var hit_cell: Vector2i = primary.cell if primary.alive else target_cell
	var tile: TileState = grid.get_tile(hit_cell)
	var is_water_tile: bool = tile != null and (tile.base_terrain == &"shallow_water" or tile.surface_state == &"oil_slicked_water")
	if not (primary.has_status("wet") or is_water_tile):
		return

	if is_water_tile:
		if not _has_element_trigger(element_triggers, hit_cell, &"LIGHTNING"):
			element_triggers.append({"cell": hit_cell, "element": &"LIGHTNING", "dir": atk_dir, "max_bfs_cells": max_bfs})
		out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN", "cell": [hit_cell.x, hit_cell.y]})
		return

	var dealt: int = primary.apply_damage(arc_dmg, true) if primary.alive else 0
	if primary.alive:
		primary.set_status("shocked", true)
	out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_ELEMENTAL_CHAIN", "target_id": String(primary.actor_id), "damage": dealt})
	for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
		var nb: Vector2i = hit_cell + nb_dir
		var nb_tile: TileState = grid.get_tile(nb)
		if nb_tile != null and (nb_tile.base_terrain == &"shallow_water" or nb_tile.surface_state == &"oil_slicked_water"):
			if not _has_element_trigger(element_triggers, nb, &"LIGHTNING"):
				element_triggers.append({"cell": nb, "element": &"LIGHTNING", "dir": nb_dir, "max_bfs_cells": max_bfs})
		else:
			var nb_actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(nb))
			if nb_actor != null and nb_actor.alive and nb_actor.has_status("wet"):
				nb_actor.apply_damage(arc_dmg, true)
				nb_actor.set_status("shocked", true)


static func _has_element_trigger(triggers: Array[Dictionary], cell: Vector2i, el: StringName) -> bool:
	for t: Dictionary in triggers:
		if EnemyIntentResolver.parse_cell(t.get("cell", Vector2i(-99, -99))) == cell and StringName(str(t.get("element", ""))) == el:
			return true
	return false
