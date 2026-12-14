class_name DailyRunSession
extends RefCounted
## DailyRunSession — UTC Daily Seeded Run state, cross-floor TurnChecksumLogger & anti-cheat envelope (P3-T5).

const DIGEST_MAX_BYTES: int = 1800

static var _active_state: Dictionary = {}


static func start_daily_run(gs: Node, daily_info: Dictionary, sm: Node = null) -> Dictionary:
	var tm: Node = ArenaSessionBridge.al(gs if gs != null else sm, "TurnManager")
	if tm != null and tm.has_method("set_run_active"):
		tm.call("set_run_active", true)
	if sm != null and sm.has_method("clear_active_run_autosave"):
		sm.call("clear_active_run_autosave")
	var utc_date: String = str(daily_info.get("seed_date", Time.get_date_string_from_system(true)))
	var seed_str: String = str(daily_info.get("seed_string", daily_info.get("seed", "GNOL-DAILY-%s" % utc_date)))
	var mods: Array[String] = []
	var raw_mods: Variant = daily_info.get("modifier_tags", ["CONDUCTIVE_RAIN", "CRACKED_PILLARS"])
	if raw_mods is Array:
		for m: Variant in raw_mods as Array:
			var s: String = str(m).strip_edges()
			if not s.is_empty(): mods.append(s)
	var logger: TurnChecksumLogger = TurnChecksumLogger.new(seed_str)
	_active_state = {
		"active": true, "mode": "DAILY_SEED", "seed_date": utc_date, "seed_string": seed_str,
		"ruleset_version": str(daily_info.get("ruleset_version", "v1.0.0")), "modifier_tags": mods,
		"target_floors": maxi(1, int(daily_info.get("target_floors", 5))),
		"min_possible_turns": maxi(1, int(daily_info.get("min_possible_turns", 18))),
		"max_turn_budget": maxi(18, int(daily_info.get("max_turn_budget", 600))),
		"is_offline_fallback": bool(daily_info.get("is_offline_fallback", false)),
		"floors_cleared": 0, "total_turns": 0, "damage_taken": 0, "environmental_kills": 0,
		"score": 0, "outcome": "", "submitted": false,
		"checksum_state": logger.export_checkpoint_state(), "turn_digest": [],
	}
	if gs != null:
		gs.call("reset_run", seed_str)
		gs.set("rift_floor", 1)
	return _active_state.duplicate(true)


static func clear_active_run() -> void: _active_state = {}
static func export_snapshot_state() -> Dictionary: return _active_state.duplicate(true)
static func import_snapshot_state(data: Dictionary) -> void:
	if data.is_empty():
		_active_state = {}
		return
	var s: Dictionary = data.duplicate(true)
	for k: String in ["target_floors", "min_possible_turns", "max_turn_budget", "floors_cleared", "total_turns", "damage_taken", "environmental_kills", "score"]:
		if s.has(k): s[k] = int(s[k])
	var raw_cs: Variant = s.get("checksum_state", {})
	if raw_cs is Dictionary:
		var cs: Dictionary = raw_cs as Dictionary
		if cs.has("fnv_checksum"): cs["fnv_checksum"] = int(cs["fnv_checksum"])
		if cs.has("turn_count"): cs["turn_count"] = int(cs["turn_count"])
	var raw_dig: Variant = s.get("turn_digest", [])
	if raw_dig is Array:
		for item: Variant in raw_dig as Array:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				for dk: String in ["floor", "turns", "score"]:
					if d.has(dk): d[dk] = int(d[dk])
	_active_state = s
static func is_active_for_seed(seed_text: String) -> bool:
	return not _active_state.is_empty() and bool(_active_state.get("active", false)) and seed_text == str(_active_state.get("seed_string", ""))


static func is_active_for_run(gs: Node) -> bool:
	if _active_state.is_empty() or not bool(_active_state.get("active", false)): return false
	if gs != null and str(gs.get("run_seed")) != str(_active_state.get("seed_string", "")): return false
	return true


static func get_active_state(gs: Node = null) -> Dictionary:
	return {} if (gs != null and not is_active_for_run(gs)) else _active_state.duplicate(true)


static func is_daily_target_reached(gs: Node, floor_index: int) -> bool:
	return is_active_for_run(gs) and floor_index >= maxi(1, int(_active_state.get("target_floors", 5)))


static func attach_to_floor_pipeline(gs: Node, pipe: CombatTurnPipeline, floor_index: int) -> void:
	if pipe == null or not is_active_for_run(gs): return
	var cs: Variant = _active_state.get("checksum_state", {})
	if cs is Dictionary and not (cs as Dictionary).is_empty():
		pipe.checksum_logger.import_checkpoint_state(cs as Dictionary)
	_apply_daily_modifiers(pipe, floor_index)


static func record_turn(gs: Node, pipe: CombatTurnPipeline, report: Dictionary, prev_player_hp: int) -> Dictionary:
	if not is_active_for_run(gs) or pipe == null: return {}
	var turns: int = int(_active_state.get("total_turns", 0)) + 1
	_active_state["total_turns"] = turns
	var player: CombatActorState = pipe.get_player()
	var curr_hp: int = player.hp if (player != null and player.alive) else 0
	if prev_player_hp >= 0 and curr_hp < prev_player_hp:
		_active_state["damage_taken"] = int(_active_state.get("damage_taken", 0)) + (prev_player_hp - curr_hp)
	_active_state["environmental_kills"] = int(_active_state.get("environmental_kills", 0)) + _count_env_kills(report)
	_active_state["checksum_state"] = pipe.checksum_logger.export_checkpoint_state()
	_active_state["score"] = compute_score(int(_active_state.get("floors_cleared", 0)), turns, int(_active_state.get("environmental_kills", 0)), int(_active_state.get("damage_taken", 0)))
	return _active_state.duplicate(true)


static func record_floor_cleared(gs: Node, pipe: CombatTurnPipeline, floor_index: int) -> Dictionary:
	if not is_active_for_run(gs): return {}
	var floors: int = maxi(int(_active_state.get("floors_cleared", 0)), floor_index)
	_active_state["floors_cleared"] = floors
	var turns: int = maxi(1, int(_active_state.get("total_turns", 0)))
	var score: int = compute_score(floors, turns, int(_active_state.get("environmental_kills", 0)), int(_active_state.get("damage_taken", 0)))
	_active_state["score"] = score
	if pipe != null and pipe.checksum_logger != null:
		_active_state["checksum_state"] = pipe.checksum_logger.export_checkpoint_state()
	var cs: Dictionary = _active_state.get("checksum_state", {}) as Dictionary
	var digest: Array = (_active_state.get("turn_digest", []) as Array).duplicate(true)
	digest.append({"floor": floor_index, "turns": turns, "score": score, "hash8": str(cs.get("sha256_hex", "")).left(8)})
	while digest.size() > 1 and JSON.stringify({"checkpoints": digest}).to_utf8_buffer().size() > DIGEST_MAX_BYTES:
		digest.remove_at(1)
	_active_state["turn_digest"] = digest
	return _active_state.duplicate(true)


static func compute_score(floors_cleared: int, total_turns: int, env_kills: int, damage_taken: int) -> int:
	var base_score: int = floors_cleared * 1800 + env_kills * 400
	var par_turns: int = maxi(1, floors_cleared * 12)
	var speed_bonus: int = clampi((par_turns - total_turns) * 60 + 2000, 0, 3500) if floors_cleared > 0 else 0
	var hp_bonus: int = maxi(0, 1500 - damage_taken * 150) if floors_cleared > 0 else 0
	var ceiling: int = floors_cleared * 2500 + env_kills * 450 + 5000
	return mini(base_score + mini(5000, speed_bonus + hp_bonus), ceiling)


static func build_submit_payload(gs: Node, async_client: Node, registry: ResourceRegistry, outcome: String) -> Dictionary:
	var pid: String = str(async_client.get("player_id")) if async_client != null else "plr_local"
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, registry)
	if not pid.is_empty(): showcase["player_id"] = pid
	var cs: Dictionary = _active_state.get("checksum_state", {}) as Dictionary
	var checksum_hex: String = str(cs.get("sha256_hex", ""))
	if checksum_hex.length() != 64: checksum_hex = TurnChecksumLogger.new(str(_active_state.get("seed_string", "GNOL-DAILY"))).get_checksum_hex()
	return {
		"player_id": pid, "category": str(_active_state.get("mode", "DAILY_SEED")),
		"seed_date": str(_active_state.get("seed_date", Time.get_date_string_from_system(true))),
		"seed_string": str(_active_state.get("seed_string", "")),
		"ruleset_version": str(_active_state.get("ruleset_version", "v1.0.0")),
		"score": int(_active_state.get("score", 0)), "floors_cleared": int(_active_state.get("floors_cleared", 0)),
		"total_turns": maxi(1, int(_active_state.get("total_turns", 1))),
		"damage_taken": maxi(0, int(_active_state.get("damage_taken", 0))),
		"environmental_kills": maxi(0, int(_active_state.get("environmental_kills", 0))),
		"outcome": outcome, "turn_log_checksum": checksum_hex,
		"turn_digest": (_active_state.get("turn_digest", []) as Array).duplicate(true), "showcase": showcase,
	}


static func finish_and_submit(ctx: Node, outcome: String, registry: ResourceRegistry = null) -> Dictionary:
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var ac: Node = ArenaSessionBridge.al(ctx, "AsyncClient")
	var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
	var bus: Node = ArenaSessionBridge.al(ctx, "EventBus")
	if _active_state.is_empty(): return {}
	if bool(_active_state.get("submitted", false)): return _active_state.duplicate(true)
	_active_state["outcome"] = outcome; _active_state["active"] = false; _active_state["submitted"] = true
	var payload: Dictionary = build_submit_payload(gs, ac, registry, outcome)
	var short_defeat: bool = outcome == "DEFEATED" and str(payload.get("category", "")) == "DAILY_SEED" and int(payload.get("total_turns", 0)) < int(_active_state.get("min_possible_turns", 18))
	var summary: Dictionary = {
		"seed_date": str(payload.get("seed_date", "")), "seed_string": str(payload.get("seed_string", "")),
		"outcome": outcome, "score": int(payload.get("score", 0)),
		"floors_cleared": int(payload.get("floors_cleared", 0)), "target_floors": int(_active_state.get("target_floors", 5)),
		"total_turns": int(payload.get("total_turns", 0)), "environmental_kills": int(payload.get("environmental_kills", 0)),
		"turn_log_checksum": str(payload.get("turn_log_checksum", "")), "submitted_to_worker": not short_defeat and ac != null,
	}
	if gs != null:
		var meta: Dictionary = gs.get("meta_progression") as Dictionary
		var hist: Array = meta.get("daily_history", []) as Array if meta.get("daily_history", []) is Array else []
		hist.append(summary.duplicate(true))
		if hist.size() > 30: hist.remove_at(0)
		meta["daily_history"] = hist
		var done_dates: Dictionary = meta.get("daily_completed_dates", {}) as Dictionary if meta.get("daily_completed_dates", {}) is Dictionary else {}
		done_dates[str(payload.get("seed_date", ""))] = summary.duplicate(true)
		meta["daily_completed_dates"] = done_dates
	if sm != null and sm.has_method("save_meta_progression"): sm.call("save_meta_progression")
	var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
	if tm != null:
		if tm.has_method("mark_run_ended"): tm.call("mark_run_ended")
		if tm.has_method("suppress_next_autosave") and bool(tm.call("is_resolving_turn")): tm.call("suppress_next_autosave")
	if sm != null and sm.has_method("clear_active_run_autosave"): sm.call("clear_active_run_autosave")
	if not short_defeat and ac != null and ac.has_method("submit_run"): ac.call("submit_run", payload)
	if bus != null: bus.emit_signal(&"daily_run_completed", summary)
	return summary


static func is_date_completed(gs: Node, seed_date: String) -> bool:
	if gs == null or seed_date.is_empty(): return false
	var done_dates: Variant = (gs.get("meta_progression") as Dictionary).get("daily_completed_dates", {})
	return done_dates is Dictionary and (done_dates as Dictionary).has(seed_date)


static func _count_env_kills(report: Dictionary) -> int:
	var killed_set: Dictionary = {}
	var killed_raw: Variant = report.get("killed_enemies", [])
	if killed_raw is Array:
		for kid: Variant in killed_raw as Array:
			var kid_id: String = str((kid as Dictionary).get("actor_id", "")) if kid is Dictionary else str(kid)
			if not kid_id.is_empty():
				killed_set[kid_id] = true
	var env_killed: Dictionary = {}
	var events: Variant = report.get("events", [])
	if not (events is Array): return 0
	for ev_var: Variant in events as Array:
		if not (ev_var is Dictionary): continue
		var ev: Dictionary = ev_var as Dictionary
		var etype: String = str(ev.get("type", "")); var aid: String = str(ev.get("actor_id", ""))
		if aid.is_empty() or aid == "player": continue
		if etype in ["displacement_wall_slam", "displacement_pillar_slam", "displacement_chasm_fall", "displacement_deep_water_fall", "displacement_unit_collision", "pillar_crush"]:
			if bool(ev.get("killed_actor", ev.get("killed", false))): env_killed[aid] = true
		elif etype in ["env_fire_damage", "lightning_hit", "oil_ignited", "actor_element_hit"] and (killed_set.has(aid) or bool(ev.get("killed", false))):
			env_killed[aid] = true
	return env_killed.size()


static func _apply_daily_modifiers(pipe: CombatTurnPipeline, floor_index: int) -> void:
	var mods: Array = _active_state.get("modifier_tags", []) as Array
	if mods.is_empty() or pipe.grid == null: return
	var rng: DeterministicRNG = DeterministicRNG.new("%s::DAILY_MOD_F%d" % [str(_active_state.get("seed_string", "")), floor_index])
	var stream: RandomNumberGenerator = rng.world_stream
	for mod_var: Variant in mods:
		var m: String = str(mod_var)
		var terrain: StringName = &"shallow_water" if m == "CONDUCTIVE_RAIN" else &""
		var surface: StringName = &"oil_slick" if m == "OIL_LANTERNS" else (&"sheet_ice" if m == "FROST_FLOOR" else &"")
		if surface == &"" and terrain == &"": continue
		for _i: int in range(2):
			var cell: Vector2i = Vector2i(stream.randi_range(2, pipe.grid.width - 3), stream.randi_range(2, pipe.grid.height - 3))
			var tile: TileState = pipe.grid.get_tile(cell)
			if tile != null and tile.base_terrain == &"stone_floor" and pipe.grid.get_occupant(cell) == &"":
				if terrain != &"": pipe.grid.set_base_terrain(cell, terrain, 0)
				if surface != &"": tile.surface_state = surface
