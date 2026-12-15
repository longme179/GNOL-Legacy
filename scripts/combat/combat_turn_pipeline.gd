class_name CombatTurnPipeline
extends RefCounted
## CombatTurnPipeline — strict 6-step deterministic tactical turn resolution engine (P1-T5).

const PLAYER_ACTOR_ID: StringName = &"player"

var grid: TacticalGrid = null
var actors: Dictionary = {} # StringName -> CombatActorState
var rng: DeterministicRNG = null
var enemy_defs: Dictionary = {}
var locked_intents: Array[Dictionary] = []
var checksum_logger: TurnChecksumLogger = null
var displacement_solver: DisplacementSolver = null
var chain_resolver: ChainReactionResolver = null
var ai_controller: EnemyAIController = null
var intent_executor: IntentExecutor = null
var last_turn_index: int = 0
var wave_index: int = 1
var biome_id: StringName = &""
var equipped_affixes: Array[Dictionary] = []
var origin_scene: StringName = &""
var prestige_heat: int = 0


func _init(
	p_grid: TacticalGrid = null,
	p_actors: Dictionary = {},
	p_rng: DeterministicRNG = null,
	p_enemy_defs: Dictionary = {},
	p_locked_intents: Array[Dictionary] = []
) -> void:
	grid = p_grid if p_grid != null else TacticalGrid.new()
	actors = p_actors
	grid.actors_by_id = actors
	rng = p_rng if p_rng != null else DeterministicRNG.new()
	enemy_defs = p_enemy_defs
	locked_intents = p_locked_intents.duplicate(true)
	checksum_logger = TurnChecksumLogger.new(rng.master_seed_text)
	displacement_solver = DisplacementSolver.new()
	chain_resolver = ChainReactionResolver.new()
	ai_controller = EnemyAIController.new()
	intent_executor = IntentExecutor.new()


func set_equipped_items(items: Array[ItemInstance]) -> void:
	equipped_affixes.clear()
	for item: ItemInstance in items:
		if item != null:
			for af: Dictionary in item.affixes:
				equipped_affixes.append(af.duplicate(true))


func get_player() -> CombatActorState:
	return DisplacementHazards.lookup_actor(actors, PLAYER_ACTOR_ID)


func plan_initial_intents() -> Array[Dictionary]:
	locked_intents = EnemyAIController.plan_all_enemies(grid, actors, enemy_defs, rng)
	return locked_intents


func apply_player_free_move(payload: Dictionary) -> bool:
	var player: CombatActorState = get_player()
	if player == null or not player.alive:
		return false
	var step_dir: Vector2i = EnemyIntentResolver.parse_cell(payload.get("facing", Vector2i.ZERO), Vector2i.ZERO)
	var dest: Vector2i = EnemyIntentResolver.parse_cell(payload.get("to_cell", player.cell + step_dir), player.cell + step_dir)
	if absi(step_dir.x) + absi(step_dir.y) == 1:
		player.facing = step_dir
	if not grid.in_bounds(dest) or dest == player.cell:
		return false
	var tile: TileState = grid.get_tile(dest)
	var occ: StringName = grid.get_occupant(dest)
	if tile == null or not tile.is_walkable(player.is_flying()) or (occ != &"" and occ != player.actor_id):
		return false
	DisplacementHazards.move_actor_to(grid, player, dest)
	return true


func execute_turn(turn_index: int, player_action: Dictionary = {}) -> Dictionary:
	var events: Array[Dictionary] = []
	last_turn_index = turn_index
	var living_before: Dictionary = CombatPipelineHelper.snapshot_living_enemies(actors)
	var active_affixes: Array[Dictionary] = AffixHookDispatcher.collect_active_affixes(equipped_affixes, player_action)

	# Step 1: Environment & Hazard tick in strict (z ASC, x ASC) order
	var step1_evs: Array[Dictionary] = grid.tick_environment_step1(actors)
	events.append_array(step1_evs)
	CombatPipelineHelper.refresh_alive_and_occupancy(grid, actors)
	ResonancePrestigeRules.apply_turn_hazards(grid, actors, rng, turn_index, prestige_heat, events)

	# Step 2: Player action & affix hooks (on_cast / on_hit)
	var step2_res: Dictionary = CombatPipelineHelper.execute_player_step2(grid, actors, player_action, events)
	var action_tag: String = str(step2_res.get("action_tag", "wait"))
	var step2_collisions: Array[CollisionEvent] = []; if step2_res.get("collisions", null) is Array: step2_collisions.assign(step2_res["collisions"])
	var pending_disps: Array[Dictionary] = []; if step2_res.get("displacements", null) is Array: pending_disps.assign(step2_res["displacements"])
	var element_triggers: Array[Dictionary] = []; if step2_res.get("element_triggers", null) is Array: element_triggers.assign(step2_res["element_triggers"])
	AffixHookDispatcher.apply_displacement_modifiers(active_affixes, pending_disps, events)

	# Step 3: DisplacementSolver verbs produced by Step 2
	var all_collisions: Array[CollisionEvent] = []
	all_collisions.append_array(step2_collisions)
	for disp_spec: Dictionary in pending_disps:
		var verb_evs: Array[CollisionEvent] = _resolve_displacement_verb(disp_spec)
		all_collisions.append_array(verb_evs)
	AffixHookDispatcher.apply_post_displacement_hooks(active_affixes, grid, actors, player_action, events.duplicate(), all_collisions, events)
	for cev: CollisionEvent in all_collisions:
		var ev_dict: Dictionary = cev.to_dict()
		ev_dict["type"] = "displacement_" + str(ev_dict.get("kind", "MOVED")).to_lower()
		events.append(ev_dict)
	CombatPipelineHelper.refresh_alive_and_occupancy(grid, actors)

	# Step 4: ChainReactionResolver (collision chains + elemental BFS triggers)
	AffixHookDispatcher.apply_elemental_chain_hooks(active_affixes, grid, actors, player_action, events.duplicate(), element_triggers, events)
	var step4_budget: int = ChainReactionResolver.MAX_SUB_EVENTS_PER_TURN
	if not all_collisions.is_empty() and step4_budget > 0:
		var col_chains: Array[Dictionary] = chain_resolver.resolve_collision_chains(grid, actors, all_collisions, displacement_solver, step4_budget)
		events.append_array(col_chains)
		step4_budget = maxi(0, step4_budget - col_chains.size())
	for trig: Dictionary in element_triggers:
		if step4_budget <= 0:
			break
		var trig_cell: Vector2i = EnemyIntentResolver.parse_cell(trig.get("cell", Vector2i.ZERO))
		var trig_el: StringName = StringName(str(trig.get("element", "")))
		var trig_dir: Vector2i = EnemyIntentResolver.parse_cell(trig.get("dir", Vector2i.ZERO))
		var trig_bfs_cap: int = clampi(int(trig.get("max_bfs_cells", ChainReactionResolver.MAX_BFS_CELLS)), 1, ChainReactionResolver.MAX_BFS_CELLS)
		if trig_el != &"":
			var trig_evs: Array[Dictionary] = chain_resolver.apply_element_at(grid, actors, trig_cell, trig_el, trig_dir, trig_bfs_cap, step4_budget)
			events.append_array(trig_evs)
			step4_budget = maxi(0, step4_budget - trig_evs.size())
	CombatPipelineHelper.refresh_alive_and_occupancy(grid, actors)

	# Step 5: Execute living enemy locked intents in (initiative_rank ASC, spawn_index ASC) order
	var step5_evs: Array[Dictionary] = IntentExecutor.execute_all_intents(grid, actors, locked_intents, chain_resolver)
	events.append_array(step5_evs)
	CombatPipelineHelper.refresh_alive_and_occupancy(grid, actors)

	# Step 6: Clear staggered, tick cooldowns, plan next intents, compute board digest & checksum
	_finish_step6_statuses()
	locked_intents = EnemyAIController.plan_all_enemies(grid, actors, enemy_defs, rng)
	var board_digest: String = CombatSnapshotCodec.compute_board_digest(grid, actors)
	var log_entry: Dictionary = checksum_logger.record_turn(turn_index, action_tag, board_digest)

	return {
		"turn_index": turn_index,
		"action_tag": action_tag,
		"board_digest": board_digest,
		"events": events,
		"killed_enemies": CombatPipelineHelper.collect_killed_enemies(living_before, actors),
		"biome_id": String(biome_id),
		"checksum_hex": str(log_entry.get("sha256_hex", checksum_logger.get_checksum_hex())),
		"fnv_checksum": int(log_entry.get("fnv_checksum", checksum_logger.fnv_checksum)),
		"locked_intents": locked_intents.duplicate(true),
	}


func to_dict() -> Dictionary:
	var out: Dictionary = {
		"schema_version": 1,
		"last_turn_index": last_turn_index,
		"wave_index": wave_index,
		"grid": grid.to_dict(),
		"actors": CombatSnapshotCodec.serialize_actors(actors),
		"rng": rng.export_stream_states(),
		"locked_intents": CombatSnapshotCodec.serialize_intents(locked_intents),
		"checksum_logger": checksum_logger.to_dict(),
	}
	if not equipped_affixes.is_empty():
		out["equipped_affixes"] = equipped_affixes.duplicate(true)
	if origin_scene != &"":
		out["origin_scene"] = String(origin_scene)
	if prestige_heat > 0: out["prestige_heat"] = prestige_heat
	return out


static func from_dict(data: Dictionary, p_enemy_defs: Dictionary = {}) -> CombatTurnPipeline:
	var restored_grid: TacticalGrid = TacticalGrid.from_dict(data.get("grid", {}) as Dictionary)
	var restored_actors: Dictionary = CombatSnapshotCodec.deserialize_actors(data.get("actors", []))
	var rng_data: Dictionary = data.get("rng", {}) as Dictionary
	var restored_rng: DeterministicRNG = DeterministicRNG.new(str(rng_data.get("seed", "GNOL-PHASE0-SEED")))
	if not rng_data.is_empty():
		restored_rng.import_stream_states(rng_data)
	var restored_intents: Array[Dictionary] = CombatSnapshotCodec.deserialize_intents(data.get("locked_intents", []))
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(restored_grid, restored_actors, restored_rng, p_enemy_defs, restored_intents)
	pipe.last_turn_index = maxi(0, int(data.get("last_turn_index", 0)))
	pipe.wave_index = maxi(1, int(data.get("wave_index", 1)))
	pipe.origin_scene = StringName(str(data.get("origin_scene", "")))
	pipe.prestige_heat = ResonancePrestigeModifier.safe_heat(data.get("prestige_heat", 0))
	var raw_logger: Variant = data.get("checksum_logger", {})
	if raw_logger is Dictionary and not (raw_logger as Dictionary).is_empty():
		pipe.checksum_logger = TurnChecksumLogger.from_dict(raw_logger as Dictionary)
	for af_v: Variant in data.get("equipped_affixes", []) as Array:
		if af_v is Dictionary:
			pipe.equipped_affixes.append(CombatActorState._normalize_dict_numbers(af_v as Dictionary))
	return pipe


func _resolve_displacement_verb(spec: Dictionary) -> Array[CollisionEvent]:
	var verb: StringName = StringName(str(spec.get("verb", "")).to_lower())
	var target_id: StringName = StringName(str(spec.get("target_id", "")))
	match verb:
		&"push":
			var dir: Vector2i = EnemyIntentResolver.parse_cell(spec.get("dir", GridCoords.DIR_EAST), GridCoords.DIR_EAST)
			return DisplacementSolver.push(grid, actors, target_id, dir, maxi(1, int(spec.get("distance", 1))), bool(spec.get("chain_momentum", false)), bool(spec.get("wall_rebound", false)))
		&"pull":
			var source_id: StringName = StringName(str(spec.get("source_id", PLAYER_ACTOR_ID)))
			return DisplacementSolver.pull(grid, actors, target_id, source_id, maxi(1, int(spec.get("distance", 1))), bool(spec.get("over_pull_slam", false)))
		&"swap":
			var other_id: StringName = StringName(str(spec.get("other_id", PLAYER_ACTOR_ID)))
			return DisplacementSolver.swap(grid, actors, target_id, other_id)
		&"vault":
			var v_dir: Vector2i = EnemyIntentResolver.parse_cell(spec.get("dir", GridCoords.DIR_EAST), GridCoords.DIR_EAST)
			return DisplacementSolver.vault(grid, actors, target_id, v_dir, bool(spec.get("drop_vault", false)), bool(spec.get("push_pivot", false)))
		&"knock_aside":
			var k_dir: Vector2i = EnemyIntentResolver.parse_cell(spec.get("dir", GridCoords.DIR_EAST), GridCoords.DIR_EAST)
			return DisplacementSolver.knock_aside(grid, actors, target_id, k_dir, int(spec.get("side_sign", 1)), maxi(1, int(spec.get("distance", 1))), bool(spec.get("chain_momentum", false)))
	return []


func _finish_step6_statuses() -> void:
	var executed_cds: Dictionary = {}
	for intent: Dictionary in locked_intents:
		var aid: StringName = StringName(str(intent.get("actor_id", "")))
		var actor_ref: CombatActorState = DisplacementHazards.lookup_actor(actors, aid)
		if actor_ref != null and actor_ref.alive and not actor_ref.has_status("staggered"):
			var cd_turns: int = int(intent.get("cooldown_turns", 0))
			var pat_id: String = str(intent.get("pattern_id", ""))
			if cd_turns > 0 and not pat_id.is_empty():
				executed_cds[aid] = {"key": "cd_" + pat_id, "turns": cd_turns}

	for key: Variant in actors.keys():
		var actor: CombatActorState = actors[key] as CombatActorState
		if actor == null:
			continue
		actor.statuses.erase("staggered")
		var status_keys: Array[String] = []
		for sk: Variant in actor.statuses.keys():
			status_keys.append(str(sk))
		for sk_str: String in status_keys:
			if sk_str.begins_with("cd_"):
				var next_cd: int = maxi(0, int(actor.statuses[sk_str]) - 1)
				if next_cd <= 0:
					actor.statuses.erase(sk_str)
				else:
					actor.statuses[sk_str] = next_cd
		if executed_cds.has(actor.actor_id):
			var cd_info: Dictionary = executed_cds[actor.actor_id] as Dictionary
			actor.set_status(str(cd_info["key"]), int(cd_info["turns"]))
