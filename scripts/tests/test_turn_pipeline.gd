extends SceneTree
## Headless deterministic test suite for P1-T5: CombatTurnPipeline, TurnChecksumLogger & Tab TacticalCursor.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _enemy_defs: Dictionary = {}


func _initialize() -> void:
	var th_script: GDScript = load("res://scripts/autoload/translation_helper.gd") as GDScript
	var th_node: Node = th_script.new() as Node
	th_node.name = "TranslationHelper"
	root.add_child(th_node)
	th_node.call("_ready")

	var registry: ResourceRegistry = ResourceRegistry.new()
	_assert(registry.load_all(), "ResourceRegistry loads enemy definitions cleanly")
	_enemy_defs = registry.enemies_by_id

	_test_checksum_logger_and_replay_determinism()
	_test_divergence_on_seed_or_action()
	_test_mid_combat_json_snapshot_roundtrip()
	_test_six_step_order_and_affix_hooks()
	_test_tab_tactical_cursor_and_readout_bar()

	_assert(_assertions_passed >= 30, "Expected >= 30 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_turn_pipeline.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _assert(cond: bool, msg: String) -> void:
	if cond: _assertions_passed += 1
	else: _failures.append(msg)


func _is_hex64(s: String) -> bool:
	if s.length() != 64: return false
	for i: int in range(s.length()):
		var c: int = s.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 97 and c <= 102)): return false
	return true


func _build_sample_pipeline(seed_text: String) -> CombatTurnPipeline:
	var grid: TacticalGrid = TacticalGrid.new(8, 6)
	grid.set_base_terrain(Vector2i(5, 2), &"ruin_pillar", 2)
	grid.set_base_terrain(Vector2i(1, 3), &"shallow_water")
	grid.set_base_terrain(Vector2i(2, 3), &"shallow_water")
	grid.set_surface(Vector2i(4, 4), &"burning_ember", 2)
	var actors: Dictionary = {}
	var player: CombatActorState = CombatActorState.new(&"player", &"player", Vector2i(2, 2), 10, &"normal", PackedStringArray(["PLAYER"]))
	player.facing = GridCoords.DIR_EAST
	actors[&"player"] = player
	grid.set_occupant(Vector2i(2, 2), &"player")
	var beetle: CombatActorState = CombatActorState.new(&"beetle_1", &"enemy", Vector2i(3, 2), 4, &"normal", PackedStringArray(["enemy_ruin_beetle"]))
	beetle.facing = GridCoords.DIR_WEST
	beetle.initiative_rank = 1
	beetle.spawn_index = 1
	actors[&"beetle_1"] = beetle
	grid.set_occupant(Vector2i(3, 2), &"beetle_1")
	var wisp: CombatActorState = CombatActorState.new(&"wisp_1", &"enemy", Vector2i(2, 3), 3, &"flying", PackedStringArray(["enemy_conduit_wisp"]))
	wisp.facing = GridCoords.DIR_NORTH
	wisp.initiative_rank = 2
	wisp.spawn_index = 2
	actors[&"wisp_1"] = wisp
	grid.set_occupant(Vector2i(2, 3), &"wisp_1")
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new(seed_text), _enemy_defs)
	pipe.plan_initial_intents()
	return pipe


func _sample_action_sequence() -> Array[Dictionary]:
	return [
		{"type": "skill_1", "target_cell": Vector2i(3, 2), "dir": GridCoords.DIR_EAST, "damage": 1, "push_distance": 2},
		{"type": "skill_2", "target_cell": Vector2i(2, 3), "dir": GridCoords.DIR_SOUTH, "damage": 1, "element": "LIGHTNING"},
		{"type": "move", "to_cell": Vector2i(3, 2), "facing": GridCoords.DIR_SOUTH},
		{"type": "wait"},
	]


func _run_sequence(pipe: CombatTurnPipeline, actions: Array[Dictionary], start_turn: int = 1) -> Dictionary:
	var last_report: Dictionary = {}
	for i: int in range(actions.size()):
		last_report = pipe.execute_turn(start_turn + i, actions[i])
	return last_report


func _test_checksum_logger_and_replay_determinism() -> void:
	var pipe_a: CombatTurnPipeline = _build_sample_pipeline("GNOL-REPLAY-SEED-01")
	var pipe_b: CombatTurnPipeline = _build_sample_pipeline("GNOL-REPLAY-SEED-01")
	var actions: Array[Dictionary] = _sample_action_sequence()

	var rep_a: Dictionary = _run_sequence(pipe_a, actions)
	var rep_b: Dictionary = _run_sequence(pipe_b, actions)
	var hex_a: String = str(rep_a.get("checksum_hex", ""))
	var hex_b: String = str(rep_b.get("checksum_hex", ""))

	_assert(_is_hex64(hex_a), "turn_log_checksum is 64-char lowercase SHA-256 hex")
	_assert(hex_a == hex_b, "Identical seed & action sequence yield identical SHA-256 checksum")
	_assert(int(rep_a.get("fnv_checksum", 0)) == int(rep_b.get("fnv_checksum", -1)), "Identical replay yields identical FNV-1a checksum")
	_assert(str(rep_a.get("board_digest", "")) == str(rep_b.get("board_digest", "")), "Identical replay yields identical board_digest")
	_assert(pipe_a.get_player().hp == pipe_b.get_player().hp and pipe_a.get_player().cell == pipe_b.get_player().cell, "Identical replay preserves exact player HP & cell")
	_assert(pipe_a.checksum_logger.turn_log.size() == actions.size(), "TurnChecksumLogger records every turn")
	var logger_copy: TurnChecksumLogger = TurnChecksumLogger.from_dict(pipe_a.checksum_logger.to_dict())
	_assert(logger_copy.get_checksum_hex() == hex_a and logger_copy.turn_log.size() == actions.size(), "TurnChecksumLogger roundtrips to_dict/from_dict cleanly")
	var open_dest: Vector2i = pipe_a.get_player().cell
	for d: Vector2i in GridCoords.CARDINAL_DIRS:
		var cand: Vector2i = pipe_a.get_player().cell + d
		var t: TileState = pipe_a.grid.get_tile(cand)
		if t != null and t.is_walkable(false) and pipe_a.grid.get_occupant(cand) == &"":
			open_dest = cand
			break
	_assert(pipe_a.apply_player_free_move({"to_cell": open_dest, "facing": GridCoords.DIR_NORTH}) and pipe_a.get_player().cell == open_dest, "apply_player_free_move moves to open cardinal cell")
	_assert(not pipe_a.apply_player_free_move({"to_cell": Vector2i(-1, 0), "facing": GridCoords.DIR_WEST}), "apply_player_free_move rejects out-of-bounds cell")


func _test_divergence_on_seed_or_action() -> void:
	var pipe_base: CombatTurnPipeline = _build_sample_pipeline("GNOL-REPLAY-SEED-01")
	var pipe_diff_seed: CombatTurnPipeline = _build_sample_pipeline("GNOL-REPLAY-SEED-99")
	var pipe_diff_act: CombatTurnPipeline = _build_sample_pipeline("GNOL-REPLAY-SEED-01")

	var actions: Array[Dictionary] = _sample_action_sequence()
	var rep_base: Dictionary = _run_sequence(pipe_base, actions)
	var rep_seed: Dictionary = _run_sequence(pipe_diff_seed, actions)

	var alt_actions: Array[Dictionary] = actions.duplicate(true)
	alt_actions[0] = {"type": "wait"}
	var rep_act: Dictionary = _run_sequence(pipe_diff_act, alt_actions)

	_assert(str(rep_base["checksum_hex"]) != str(rep_seed["checksum_hex"]), "Different run_seed produces distinct SHA-256 checksum")
	_assert(str(rep_base["checksum_hex"]) != str(rep_act["checksum_hex"]), "Different action sequence produces distinct SHA-256 checksum")


func _test_mid_combat_json_snapshot_roundtrip() -> void:
	var actions: Array[Dictionary] = _sample_action_sequence()
	var pipe_cont: CombatTurnPipeline = _build_sample_pipeline("GNOL-SNAPSHOT-SEED")
	pipe_cont.get_player().set_status("free_dash", 2)
	pipe_cont.get_player().set_status("charge_count", 0)
	_run_sequence(pipe_cont, [actions[0], actions[1]], 1)

	var parsed: Variant = JSON.parse_string(JSON.stringify(pipe_cont.to_dict()))
	_assert(parsed is Dictionary, "Mid-combat pipeline snapshot JSON roundtrips to Dictionary")
	var pipe_restored: CombatTurnPipeline = CombatTurnPipeline.from_dict(parsed as Dictionary, _enemy_defs)
	var rest_p: CombatActorState = pipe_restored.get_player()
	_assert(rest_p.statuses.get("free_dash", -1) is int and int(rest_p.statuses["free_dash"]) == 2, "JSON roundtrip normalizes integral float status free_dash=2 to int")
	_assert(not rest_p.has_status("charge_count"), "has_status treats JSON 0.0 numeric status as false")
	_assert(pipe_restored.checksum_logger.get_checksum_hex() == pipe_cont.checksum_logger.get_checksum_hex(), "Restored pipeline preserves exact SHA-256 checksum")
	_assert(pipe_restored.locked_intents.size() == pipe_cont.locked_intents.size(), "Restored pipeline preserves locked_intents count")

	var rep_cont: Dictionary = _run_sequence(pipe_cont, [actions[2], actions[3]], 3)
	var rep_rest: Dictionary = _run_sequence(pipe_restored, [actions[2], actions[3]], 3)
	_assert(str(rep_cont["checksum_hex"]) == str(rep_rest["checksum_hex"]), "Post-reload Turn N+1 matches continuous run SHA-256 checksum with active int status")
	_assert(str(rep_cont["board_digest"]) == str(rep_rest["board_digest"]), "Post-reload Turn N+1 matches continuous run board_digest with active int status")


func _test_six_step_order_and_affix_hooks() -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 4)
	grid.set_surface(Vector2i(1, 1), &"burning_ember", 1)
	grid.set_base_terrain(Vector2i(4, 1), &"solid_wall")

	var actors: Dictionary = {}
	var p: CombatActorState = CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10)
	p.facing = GridCoords.DIR_EAST
	var e: CombatActorState = CombatActorState.new(&"beetle_test", &"enemy", Vector2i(2, 1), 5, &"normal", PackedStringArray(["enemy_ruin_beetle"]))
	e.facing = GridCoords.DIR_WEST
	e.set_status("cd_intent_beetle_horn_charge", 2)
	actors[&"player"] = p
	actors[&"beetle_test"] = e
	grid.set_occupant(Vector2i(1, 1), &"player")
	grid.set_occupant(Vector2i(2, 1), &"beetle_test")

	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-STEP-ORDER"), _enemy_defs)
	var hook_log: Array[String] = []
	var hook_cb: Callable = func(phase: String, _g: TacticalGrid, _a: Dictionary, _c: CombatActorState, _t: CombatActorState, _act: Dictionary, out_evs: Array[Dictionary]) -> void:
		hook_log.append(phase)
		out_evs.append({"type": "affix_hook", "phase": phase})

	var report: Dictionary = pipe.execute_turn(1, {"type": "skill_1", "target_cell": Vector2i(2, 1), "dir": GridCoords.DIR_EAST, "damage": 1, "push_distance": 2, "affix_hooks": hook_cb})
	_assert(p.hp == 9, "Step 1 ember tick dealt 1 Fire DMG to player (10 -> 9)")
	_assert(hook_log == ["on_cast", "on_hit"], "Step 2 fired affix hooks on_cast then on_hit")
	var found_slam: bool = false
	for ev: Dictionary in report.get("events", []) as Array:
		if str(ev.get("type", "")) == "displacement_wall_slam" and ev.get("from_cell", []) == [3, 1]:
			found_slam = true
	_assert(found_slam and e.hp == 3, "Step 3 pushed beetle to (3,1) slamming wall at (4,1): 1 skill + 1 wall slam DMG (5 -> 3)")
	_assert(not e.has_status("staggered"), "Step 6 cleared staggered status after Step 5 skip")
	_assert(int(e.statuses.get("cd_intent_beetle_horn_charge", 0)) == 1, "Step 6 decremented cooldown 2 -> 1")
	_assert(not (report.get("locked_intents", []) as Array).is_empty(), "Step 6 planned next-turn enemy intents")


func _test_tab_tactical_cursor_and_readout_bar() -> void:
	var pipe: CombatTurnPipeline = _build_sample_pipeline("GNOL-TAB-CURSOR")
	var overlay: TelegraphOverlay3D = TelegraphOverlay3D.new()
	var readout_bar: TelegraphReadoutBar = TelegraphReadoutBar.new()
	var cursor: TacticalCursorController = TacticalCursorController.new()
	root.add_child(overlay)
	root.add_child(readout_bar)
	root.add_child(cursor)

	overlay.render_telegraphs(pipe.grid, pipe.actors, pipe.locked_intents)
	cursor.bind_context(pipe.grid, pipe.actors, pipe.locked_intents, _enemy_defs, overlay, readout_bar)
	var tab_ev: InputEventKey = _make_key(KEY_TAB)
	cursor._unhandled_input(tab_ev)
	var focused_1: StringName = cursor.get_focused_actor_id()
	_assert(focused_1 != &"", "Tab selects first living enemy intent")
	var other_id: StringName = &"wisp_1" if focused_1 == &"beetle_1" else &"beetle_1"
	_assert(overlay.get_actor_group_alpha(focused_1) > 0.35, "Focused telegraph stays at full alpha")
	_assert(overlay.get_actor_group_alpha(other_id) <= 0.12, "Non-focused telegraph dims to 25% alpha")
	var txt1: String = readout_bar.get_display_text()
	_assert(txt1.contains("[#1/2]") and txt1.contains("DMG") and not txt1.contains("READOUT_"), "TelegraphReadoutBar renders translated causal readout: " + txt1)
	cursor._unhandled_input(tab_ev)
	_assert(cursor.get_focused_actor_id() == other_id, "Second Tab advances to second enemy")
	cursor._unhandled_input(_make_key(KEY_TAB, true))
	_assert(cursor.get_focused_actor_id() == focused_1, "Shift+Tab cycles backward to first enemy")
	cursor.clear_focus()
	_assert(cursor.get_focused_actor_id() == &"" and overlay.get_actor_group_alpha(other_id) > 0.35, "clear_focus restores full alpha across telegraphs")

	var slam_grid: TacticalGrid = TacticalGrid.new(6, 3)
	slam_grid.set_base_terrain(Vector2i(4, 1), &"ruin_pillar", 2)
	var slam_actors: Dictionary = {}
	var ch_beetle: CombatActorState = CombatActorState.new(&"ch_beetle", &"enemy", Vector2i(1, 1), 4, &"normal", PackedStringArray(["enemy_ruin_beetle"]))
	ch_beetle.facing = GridCoords.DIR_EAST
	slam_actors[&"ch_beetle"] = ch_beetle
	slam_grid.set_occupant(Vector2i(1, 1), &"ch_beetle")
	var charge_pat: Dictionary = (_enemy_defs["enemy_ruin_beetle"] as Dictionary)["intent_patterns"][0] as Dictionary
	var ch_intent: Dictionary = EnemyIntentResolver.build_locked_intent(slam_grid, ch_beetle, charge_pat, GridCoords.DIR_EAST, [], 1)
	cursor.bind_context(slam_grid, slam_actors, [ch_intent], _enemy_defs, overlay, readout_bar)
	var slam_ro: Dictionary = cursor.cycle_target(1)
	_assert(bool(slam_ro.get("slam_risk", false)) and slam_ro.get("slam_cell", Vector2i.ZERO) == Vector2i(4, 1), "TacticalCursorController predicts LINEAR_CHARGE slam at (4,1)")
	_assert(readout_bar.get_display_text().contains("(4, 1)"), "TelegraphReadoutBar displays collision coordinates (4, 1)")


func _make_key(kc: Key, shift: bool = false) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.shift_pressed = shift
	ev.keycode = kc
	return ev
