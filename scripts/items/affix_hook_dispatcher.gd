class_name AffixHookDispatcher
extends RefCounted
## AffixHookDispatcher — dispatches TacticalAffix hooks across CombatTurnPipeline Steps 2–4 (P2-T1).

static var _cached_affixes_by_id: Dictionary = {}


static func collect_active_affixes(equipped_affixes: Array[Dictionary], player_action: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	_append_affix_source(equipped_affixes, result, seen)
	if player_action.has("equipped_items") and player_action["equipped_items"] is Array:
		for item_v: Variant in player_action["equipped_items"] as Array:
			if item_v is ItemInstance:
				_append_affix_source((item_v as ItemInstance).affixes, result, seen)
	if player_action.has("affixes") and player_action["affixes"] is Array:
		_append_affix_source(player_action["affixes"] as Array, result, seen)
	return result


static func apply_displacement_modifiers(
	active_affixes: Array[Dictionary],
	pending_disps: Array[Dictionary],
	out_events: Array[Dictionary]
) -> void:
	if active_affixes.is_empty() or pending_disps.is_empty():
		return
	for af: Dictionary in active_affixes:
		if StringName(str(af.get("trigger_phase", ""))) != &"ON_DISPLACEMENT_CALC":
			continue
		var af_id: String = str(af.get("id", ""))
		var sm: Dictionary = af.get("spatial_modifier", {}) as Dictionary
		var mod_type: String = str(sm.get("modifier_type", ""))
		for disp: Dictionary in pending_disps:
			var verb: String = str(disp.get("verb", "")).to_lower()
			match mod_type:
				"KNOCKBACK_BOOST":
					if verb == "push" or verb == "pull" or verb == "knock_aside":
						disp["distance"] = maxi(1, int(disp.get("distance", 1)) + int(sm.get("delta_displacement", 1)))
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC", "new_distance": disp["distance"]})
				"PULL_BOOST":
					if verb == "pull":
						disp["distance"] = maxi(1, int(disp.get("distance", 1)) + int(sm.get("delta_displacement", 1)))
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC", "new_distance": disp["distance"]})
				"CONVERT_TO_KNOCK_ASIDE":
					if verb == "push":
						disp["verb"] = "knock_aside"
						disp["side_sign"] = int(sm.get("side_sign", 1))
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC"})
				"WALL_REBOUND":
					if verb == "push":
						disp["wall_rebound"] = true
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC"})
				"KINETIC_CHAIN_TRANSFER":
					if verb == "push" or verb == "knock_aside":
						disp["chain_momentum"] = true
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC"})
				"OVER_PULL_SLAM":
					if verb == "pull":
						disp["over_pull_slam"] = true
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC"})


static func apply_post_displacement_hooks(
	active_affixes: Array[Dictionary],
	grid: TacticalGrid,
	actors: Dictionary,
	player_action: Dictionary,
	step2_events: Array[Dictionary],
	all_collisions: Array[CollisionEvent],
	out_events: Array[Dictionary]
) -> void:
	if active_affixes.is_empty():
		return
	var caster_id: StringName = StringName(str(player_action.get("actor_id", CombatTurnPipeline.PLAYER_ACTOR_ID)))
	var caster: CombatActorState = DisplacementHazards.lookup_actor(actors, caster_id)
	var target_cell: Vector2i = _resolve_target_cell(caster, player_action)
	var atk_dir: Vector2i = _resolve_atk_dir(caster, player_action, target_cell)
	var hit_targets: Array[CombatActorState] = _collect_hit_targets(actors, step2_events)

	_apply_slam_aftermath(active_affixes, grid, actors, all_collisions, out_events)
	AffixPostEffects.apply_slide_path_hooks(active_affixes, grid, actors, caster, step2_events, all_collisions, out_events)
	AffixPostEffects.apply_post_hit_hooks(active_affixes, grid, actors, caster, hit_targets, target_cell, atk_dir, out_events)


static func apply_elemental_chain_hooks(
	active_affixes: Array[Dictionary],
	grid: TacticalGrid,
	actors: Dictionary,
	player_action: Dictionary,
	step2_events: Array[Dictionary],
	element_triggers: Array[Dictionary],
	out_events: Array[Dictionary]
) -> void:
	if active_affixes.is_empty():
		return
	var caster_id: StringName = StringName(str(player_action.get("actor_id", CombatTurnPipeline.PLAYER_ACTOR_ID)))
	var caster: CombatActorState = DisplacementHazards.lookup_actor(actors, caster_id)
	var target_cell: Vector2i = _resolve_target_cell(caster, player_action)
	var atk_dir: Vector2i = _resolve_atk_dir(caster, player_action, target_cell)
	var hit_targets: Array[CombatActorState] = _collect_hit_targets(actors, step2_events)
	AffixElementEffects.apply_elemental_chain_hooks(active_affixes, grid, actors, hit_targets, target_cell, atk_dir, element_triggers, out_events)


static func _apply_slam_aftermath(
	active_affixes: Array[Dictionary],
	grid: TacticalGrid,
	actors: Dictionary,
	all_collisions: Array[CollisionEvent],
	out_events: Array[Dictionary]
) -> void:
	for af: Dictionary in active_affixes:
		if StringName(str(af.get("trigger_phase", ""))) != &"ON_DISPLACEMENT_CALC":
			continue
		var af_id: String = str(af.get("id", ""))
		var sm: Dictionary = af.get("spatial_modifier", {}) as Dictionary
		var mod_type: String = str(sm.get("modifier_type", ""))
		if mod_type == "KNOCKBACK_BOOST":
			var p_bonus: int = int(sm.get("pillar_slam_bonus_damage", 0))
			if p_bonus <= 0:
				continue
			for cev: CollisionEvent in all_collisions:
				if cev.kind == CollisionEvent.Kind.PILLAR_SLAM:
					var target: CombatActorState = DisplacementHazards.lookup_actor(actors, cev.actor_id)
					if target != null and target.alive:
						var dealt: int = target.apply_damage(p_bonus, true)
						target.set_status("staggered", true)
						if not target.alive and grid.get_occupant(target.cell) == target.actor_id:
							grid.clear_occupant(target.cell)
						out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC", "target_id": String(target.actor_id), "bonus_damage": dealt})
		elif mod_type == "WALL_REBOUND" and bool(sm.get("adjacent_stagger", true)):
			for cev: CollisionEvent in all_collisions:
				if cev.kind == CollisionEvent.Kind.WALL_SLAM:
					var reb_target: CombatActorState = DisplacementHazards.lookup_actor(actors, cev.actor_id)
					var center: Vector2i = reb_target.cell if (reb_target != null and reb_target.alive) else cev.from_cell
					for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
						var nb_actor: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(center + nb_dir))
						if nb_actor != null and nb_actor.alive and nb_actor.team != &"player" and nb_actor.actor_id != cev.actor_id:
							nb_actor.set_status("staggered", true)
							out_events.append({"type": "affix_triggered", "affix_id": af_id, "phase": "ON_DISPLACEMENT_CALC", "staggered_neighbor": String(nb_actor.actor_id)})


static func _append_affix_source(source: Array, out: Array[Dictionary], seen: Dictionary) -> void:
	for entry: Variant in source:
		var resolved: Dictionary = {}
		if entry is Dictionary:
			resolved = entry as Dictionary
		elif entry is String or entry is StringName:
			resolved = _lookup_affix_by_id(str(entry))
		var aid: String = str(resolved.get("id", ""))
		if aid.is_empty() or seen.has(aid):
			continue
		seen[aid] = true
		out.append(resolved)


static func _lookup_affix_by_id(affix_id: String) -> Dictionary:
	if _cached_affixes_by_id.is_empty():
		var gen: LootGenerator = LootGenerator.new(true)
		_cached_affixes_by_id = gen.affixes_by_id.duplicate(true)
	return _cached_affixes_by_id.get(affix_id, {}) as Dictionary


static func _collect_hit_targets(actors: Dictionary, step2_events: Array[Dictionary]) -> Array[CombatActorState]:
	var out: Array[CombatActorState] = []
	var seen: Dictionary = {}
	for ev: Dictionary in step2_events:
		if str(ev.get("type", "")) == "player_skill_hit":
			var tid: StringName = StringName(str(ev.get("target_id", "")))
			if tid != &"" and not seen.has(tid):
				var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, tid)
				if actor != null:
					seen[tid] = true
					out.append(actor)
	return out


static func _resolve_target_cell(caster: CombatActorState, action: Dictionary) -> Vector2i:
	var fallback: Vector2i = caster.cell + caster.facing if caster != null else Vector2i.ZERO
	return EnemyIntentResolver.parse_cell(action.get("target_cell", fallback), fallback)


static func _resolve_atk_dir(caster: CombatActorState, action: Dictionary, target_cell: Vector2i) -> Vector2i:
	var fallback: Vector2i = caster.facing if caster != null else GridCoords.DIR_EAST
	var raw_dir: Vector2i = EnemyIntentResolver.parse_cell(action.get("dir", target_cell - (caster.cell if caster != null else Vector2i.ZERO)), fallback)
	var norm: Vector2i = EnemyIntentResolver.normalize_cardinal(raw_dir)
	return norm if norm != Vector2i.ZERO else fallback
