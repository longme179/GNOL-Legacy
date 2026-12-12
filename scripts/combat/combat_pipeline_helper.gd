class_name CombatPipelineHelper
extends RefCounted
## CombatPipelineHelper — Step 2 player action & affix hook dispatchers (P1-T5).

const DEFAULT_PLAYER_ID: StringName = &"player"


static func refresh_alive_and_occupancy(grid: TacticalGrid, actors: Dictionary) -> void:
	if grid == null:
		return
	var keys: Array[String] = []
	for k: Variant in actors.keys():
		keys.append(str(k))
	keys.sort()
	for k_str: String in keys:
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(k_str))
		if actor == null:
			continue
		if actor.hp <= 0:
			actor.alive = false
		if not actor.alive:
			if grid.get_occupant(actor.cell) == actor.actor_id:
				grid.clear_occupant(actor.cell)
		elif grid.in_bounds(actor.cell) and grid.get_occupant(actor.cell) == &"":
			grid.set_occupant(actor.cell, actor.actor_id)


static func execute_player_step2(
	grid: TacticalGrid,
	actors: Dictionary,
	player_action: Dictionary,
	out_events: Array[Dictionary]
) -> Dictionary:
	var action_type: StringName = StringName(str(player_action.get("type", player_action.get("action_type", "wait"))))
	var actor_id: StringName = StringName(str(player_action.get("actor_id", DEFAULT_PLAYER_ID)))
	var player: CombatActorState = DisplacementHazards.lookup_actor(actors, actor_id)
	var collisions: Array[CollisionEvent] = []
	var displacements: Array[Dictionary] = []
	var element_triggers: Array[Dictionary] = []

	if player == null or not player.alive:
		return {"action_tag": String(action_type), "collisions": collisions, "displacements": displacements, "element_triggers": element_triggers}

	if player_action.has("facing"):
		var f: Vector2i = EnemyIntentResolver.parse_cell(player_action["facing"], player.facing)
		if absi(f.x) + absi(f.y) == 1:
			player.facing = f

	invoke_affix_hooks(player_action, "on_cast", grid, actors, player, null, out_events)

	if player_action.has("handler") and player_action["handler"] is Callable:
		var custom_res: Variant = (player_action["handler"] as Callable).call(grid, actors, player, player_action)
		if custom_res is Dictionary:
			_merge_custom_result(custom_res as Dictionary, collisions, displacements, element_triggers, out_events)
	elif action_type == &"move":
		_apply_player_move(grid, player, player_action, collisions, out_events)
	elif action_type == &"wait":
		out_events.append({"type": "player_wait", "actor_id": String(player.actor_id), "cell": [player.cell.x, player.cell.y]})
	else:
		_apply_player_skill(grid, actors, player, action_type, player_action, displacements, element_triggers, out_events)

	_append_action_queues(player_action, displacements, element_triggers)
	return {
		"action_tag": _build_action_tag(action_type, player_action),
		"collisions": collisions,
		"displacements": displacements,
		"element_triggers": element_triggers,
	}


static func invoke_affix_hooks(
	player_action: Dictionary,
	hook_phase: String,
	grid: TacticalGrid,
	actors: Dictionary,
	caster: CombatActorState,
	target: CombatActorState,
	out_events: Array[Dictionary]
) -> void:
	var raw_hooks: Variant = player_action.get("affix_hooks", null)
	if raw_hooks == null:
		return
	if raw_hooks is Callable:
		(raw_hooks as Callable).call(hook_phase, grid, actors, caster, target, player_action, out_events)
	elif raw_hooks is Dictionary:
		var dict_hooks: Dictionary = raw_hooks as Dictionary
		if dict_hooks.has(hook_phase):
			_call_hook_entry(dict_hooks[hook_phase], hook_phase, grid, actors, caster, target, player_action, out_events)
	elif raw_hooks is Array:
		for item: Variant in raw_hooks as Array:
			if item is Callable:
				(item as Callable).call(hook_phase, grid, actors, caster, target, player_action, out_events)
			elif item is Dictionary and (item as Dictionary).has(hook_phase):
				_call_hook_entry((item as Dictionary)[hook_phase], hook_phase, grid, actors, caster, target, player_action, out_events)


static func _apply_player_move(
	grid: TacticalGrid,
	player: CombatActorState,
	action: Dictionary,
	collisions: Array[CollisionEvent],
	out_events: Array[Dictionary]
) -> void:
	var dir: Vector2i = EnemyIntentResolver.parse_cell(action.get("dir", Vector2i.ZERO), Vector2i.ZERO)
	var dest: Vector2i = EnemyIntentResolver.parse_cell(action.get("to_cell", player.cell + dir), player.cell + dir)
	if not grid.in_bounds(dest) or dest == player.cell:
		return
	var tile: TileState = grid.get_tile(dest)
	var occ: StringName = grid.get_occupant(dest)
	if tile == null or not tile.is_walkable(player.is_flying()) or (occ != &"" and occ != player.actor_id):
		return
	var from_cell: Vector2i = player.cell
	DisplacementHazards.move_actor_to(grid, player, dest)
	out_events.append({"type": "player_move", "actor_id": String(player.actor_id), "from_cell": [from_cell.x, from_cell.y], "to_cell": [dest.x, dest.y]})
	if ChainCollisionHelper.is_ice_surface(tile) and not player.is_flying():
		var slide_dir: Vector2i = DisplacementStepper.normalize_cardinal(dest - from_cell)
		collisions.append(CollisionEvent.create(CollisionEvent.Kind.ICE_SLIDE_TRIGGER, player.actor_id, dest, dest, slide_dir))


static func _apply_player_skill(
	grid: TacticalGrid,
	actors: Dictionary,
	player: CombatActorState,
	action_type: StringName,
	action: Dictionary,
	displacements: Array[Dictionary],
	element_triggers: Array[Dictionary],
	out_events: Array[Dictionary]
) -> void:
	var target_cell: Vector2i = EnemyIntentResolver.parse_cell(action.get("target_cell", player.cell + player.facing), player.cell + player.facing)
	var atk_dir: Vector2i = EnemyIntentResolver.normalize_cardinal(EnemyIntentResolver.parse_cell(action.get("dir", target_cell - player.cell), player.facing))
	var dmg: int = maxi(0, int(action.get("damage", 0)))
	var element: StringName = StringName(str(action.get("element", "")))
	var target: CombatActorState = DisplacementHazards.lookup_actor(actors, grid.get_occupant(target_cell))
	if target != null and target.alive and dmg > 0:
		var dealt: int = target.apply_damage(dmg, bool(action.get("bypass_armor", false)))
		if not target.alive and grid.get_occupant(target_cell) == target.actor_id:
			grid.clear_occupant(target_cell)
		out_events.append({"type": "player_skill_hit", "skill": String(action_type), "target_id": String(target.actor_id), "cell": [target_cell.x, target_cell.y], "damage": dealt})
		invoke_affix_hooks(action, "on_hit", grid, actors, player, target, out_events)
	elif target == null:
		out_events.append({"type": "player_skill_cast", "skill": String(action_type), "cell": [target_cell.x, target_cell.y]})
	if action.has("displacement") and action["displacement"] is Dictionary:
		displacements.append(action["displacement"] as Dictionary)
	elif int(action.get("push_distance", 0)) > 0 and target != null and target.alive:
		displacements.append({"verb": "push", "target_id": target.actor_id, "dir": atk_dir, "distance": int(action["push_distance"]), "chain_momentum": bool(action.get("chain_momentum", false)), "wall_rebound": bool(action.get("wall_rebound", false))})
	elif int(action.get("pull_distance", 0)) > 0 and target != null and target.alive:
		displacements.append({"verb": "pull", "target_id": target.actor_id, "source_id": player.actor_id, "distance": int(action["pull_distance"])})
	if element != &"" and element != &"PHYSICAL":
		element_triggers.append({"cell": target_cell, "element": element, "dir": atk_dir})


static func _merge_custom_result(res: Dictionary, collisions: Array[CollisionEvent], displacements: Array[Dictionary], element_triggers: Array[Dictionary], out_events: Array[Dictionary]) -> void:
	for c: Variant in res.get("collisions", []) as Array:
		if c is CollisionEvent:
			collisions.append(c as CollisionEvent)
	for d: Variant in res.get("displacements", []) as Array:
		if d is Dictionary:
			displacements.append(d as Dictionary)
	for e: Variant in res.get("element_triggers", []) as Array:
		if e is Dictionary:
			element_triggers.append(e as Dictionary)
	for ev: Variant in res.get("events", []) as Array:
		if ev is Dictionary:
			out_events.append(ev as Dictionary)


static func _append_action_queues(action: Dictionary, displacements: Array[Dictionary], element_triggers: Array[Dictionary]) -> void:
	for d: Variant in action.get("displacements", []) as Array:
		if d is Dictionary:
			displacements.append(d as Dictionary)
	for e: Variant in action.get("element_triggers", []) as Array:
		if e is Dictionary:
			element_triggers.append(e as Dictionary)


static func _call_hook_entry(entry: Variant, phase: String, grid: TacticalGrid, actors: Dictionary, caster: CombatActorState, target: CombatActorState, action: Dictionary, out_events: Array[Dictionary]) -> void:
	if entry is Callable:
		(entry as Callable).call(phase, grid, actors, caster, target, action, out_events)
	elif entry is Array:
		for c: Variant in entry as Array:
			if c is Callable:
				(c as Callable).call(phase, grid, actors, caster, target, action, out_events)


static func _build_action_tag(action_type: StringName, action: Dictionary) -> String:
	var base: String = str(action.get("skill_id", String(action_type)))
	if action.has("target_cell"):
		var tc: Vector2i = EnemyIntentResolver.parse_cell(action["target_cell"])
		return "%s@%d,%d" % [base, tc.x, tc.y]
	if action.has("to_cell"):
		var mc: Vector2i = EnemyIntentResolver.parse_cell(action["to_cell"])
		return "%s>%d,%d" % [base, mc.x, mc.y]
	return base


static func snapshot_living_enemies(actors: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in actors.keys():
		var actor: CombatActorState = actors[k] as CombatActorState
		if actor != null and actor.alive and actor.team == &"enemy":
			var def_id: String = str(actor.tags[0]) if not actor.tags.is_empty() else String(actor.actor_id)
			out[String(actor.actor_id)] = def_id
	return out


static func collect_killed_enemies(living_before: Dictionary, actors: Dictionary) -> Array[Dictionary]:
	var killed: Array[Dictionary] = []
	var ids: Array[String] = []
	for k: Variant in living_before.keys():
		ids.append(str(k))
	ids.sort()
	for aid_str: String in ids:
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(aid_str))
		if actor == null or not actor.alive:
			killed.append({"actor_id": aid_str, "def_id": str(living_before[aid_str])})
	return killed
