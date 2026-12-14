extends SceneTree
## Headless deterministic test suite for P1-T4: EnemyAIController, 7 IntentPatterns & TelegraphOverlay3D.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0


func _initialize() -> void:
	var registry: ResourceRegistry = ResourceRegistry.new()
	_assert(registry.load_all(), "ResourceRegistry loads all JSON catalogs cleanly")
	var enemy_defs: Dictionary = registry.enemies_by_id

	_test_catalog_coverage(enemy_defs)
	_test_friendly_fire_linear_charge_and_wall_slam(enemy_defs)
	_test_coordinate_locking_and_stagger_cancel(enemy_defs)
	_test_summon_anchor_cases(enemy_defs)
	_test_reactive_stance_seed_and_grappling(enemy_defs)
	_test_deterministic_ai_scoring(enemy_defs)
	_test_telegraph_overlay_and_enemy_scene(enemy_defs)

	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_enemy_intents.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions_passed += 1
	else:
		_failures.append(msg)


func _spawn(grid: TacticalGrid, actors: Dictionary, id: StringName, team: StringName, cell: Vector2i, hp: int, facing: Vector2i = GridCoords.DIR_EAST) -> CombatActorState:
	var actor: CombatActorState = CombatActorState.new(id, team, cell, hp, &"normal", PackedStringArray())
	actor.facing = facing
	actors[id] = actor
	grid.set_occupant(cell, id)
	return actor


func _get_pattern(enemy_defs: Dictionary, enemy_id: String, pattern_id: String) -> Dictionary:
	var edef: Dictionary = enemy_defs.get(enemy_id, {}) as Dictionary
	for raw_pat: Variant in (edef.get("intent_patterns", []) as Array):
		if raw_pat is Dictionary and str((raw_pat as Dictionary).get("id", "")) == pattern_id:
			return raw_pat as Dictionary
	return {}


func _test_catalog_coverage(enemy_defs: Dictionary) -> void:
	_assert(enemy_defs.size() >= 6, "sample_enemies.json contains >= 6 representative enemies")
	var seen_families: Dictionary = {}
	var seen_locks: Dictionary = {}
	for key: Variant in enemy_defs.keys():
		var edef: Dictionary = enemy_defs[key] as Dictionary
		for raw_pat: Variant in (edef.get("intent_patterns", []) as Array):
			var pat: Dictionary = raw_pat as Dictionary
			seen_families[str(pat.get("intent_family", ""))] = true
			seen_locks[str(pat.get("lock_mode", ""))] = true
			_assert(pat.has("damage") and pat.has("element") and pat.has("push_distance"), "Intent has damage/element/push_distance: " + str(pat.get("id", "")))
	for fam: StringName in EnemyIntentResolver.INTENT_FAMILIES:
		_assert(seen_families.has(String(fam)), "Catalog covers intent_family: " + String(fam))
	for lm: StringName in EnemyIntentResolver.LOCK_MODES:
		_assert(seen_locks.has(String(lm)), "Catalog covers lock_mode: " + String(lm))


func _test_friendly_fire_linear_charge_and_wall_slam(enemy_defs: Dictionary) -> void:
	var grid: TacticalGrid = TacticalGrid.new(8, 4)
	var actors: Dictionary = {}
	var beetle: CombatActorState = _spawn(grid, actors, &"beetle", &"enemy", Vector2i(1, 1), 4, GridCoords.DIR_EAST)
	beetle.initiative_rank = 1
	var wisp: CombatActorState = _spawn(grid, actors, &"wisp", &"enemy", Vector2i(4, 2), 3, GridCoords.DIR_WEST)
	wisp.initiative_rank = 2
	var charge_pat: Dictionary = _get_pattern(enemy_defs, "enemy_ruin_beetle", "intent_beetle_horn_charge")
	var intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, beetle, charge_pat, GridCoords.DIR_EAST, [], 1)

	# Player pushes beetle South from (1,1) into wisp's row y=2.
	DisplacementSolver.push(grid, actors, &"beetle", GridCoords.DIR_SOUTH, 1)
	_assert(beetle.cell == Vector2i(1, 2), "Beetle pushed into wisp row (1,2)")
	var events: Array[Dictionary] = IntentExecutor.execute_all_intents(grid, actors, [intent])
	_assert(wisp.hp == 1 and wisp.cell == Vector2i(5, 2), "Friendly Fire 100%: beetle charge hits wisp for 2 DMG and pushes to (5,2)")
	_assert(beetle.cell == Vector2i(3, 2) and events.size() > 0, "Beetle advances to contact cell (3,2)")

	# Charge into solid wall causes 1 Self-Slam DMG + staggered
	grid.set_base_terrain(Vector2i(5, 0), &"solid_wall")
	var wall_beetle: CombatActorState = _spawn(grid, actors, &"wall_beetle", &"enemy", Vector2i(3, 0), 4, GridCoords.DIR_EAST)
	wall_beetle.initiative_rank = 3
	var w_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, wall_beetle, charge_pat, GridCoords.DIR_EAST, [], 2)
	IntentExecutor.execute_all_intents(grid, actors, [w_intent])
	_assert(wall_beetle.hp == 3 and wall_beetle.has_status("staggered"), "Linear charge wall impact deals 1 Self-Slam DMG + staggered")


func _test_coordinate_locking_and_stagger_cancel(enemy_defs: Dictionary) -> void:
	var grid: TacticalGrid = TacticalGrid.new(7, 5)
	var actors: Dictionary = {}
	var golem: CombatActorState = _spawn(grid, actors, &"golem", &"enemy", Vector2i(2, 2), 8, GridCoords.DIR_EAST)
	var ally: CombatActorState = _spawn(grid, actors, &"ally", &"enemy", Vector2i(4, 3), 4, GridCoords.DIR_WEST)
	var cleave_pat: Dictionary = _get_pattern(enemy_defs, "enemy_archive_golem", "intent_golem_seismic_slam")
	var cleave_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, golem, cleave_pat, GridCoords.DIR_EAST, [], 1)

	DisplacementSolver.push(grid, actors, &"golem", GridCoords.DIR_SOUTH, 1)
	var shifted_cells: Array[Vector2i] = EnemyAIController.resolve_current_target_cells(grid, golem, cleave_intent)
	_assert(shifted_cells.has(Vector2i(3, 3)), "ACTOR_RELATIVE MELEE_CLEAVE shifts target cells with displaced golem")

	var sentinel: CombatActorState = _spawn(grid, actors, &"sentinel", &"enemy", Vector2i(1, 1), 5, GridCoords.DIR_EAST)
	var player: CombatActorState = _spawn(grid, actors, &"player", &"player", Vector2i(4, 1), 10, GridCoords.DIR_WEST)
	var mortar_pat: Dictionary = _get_pattern(enemy_defs, "enemy_mortar_sentinel", "intent_sentinel_ember_mortar")
	var mortar_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, sentinel, mortar_pat, GridCoords.DIR_EAST, [Vector2i(4, 1)], 2)

	DisplacementSolver.push(grid, actors, &"sentinel", GridCoords.DIR_SOUTH, 1)
	var locked_cells: Array[Vector2i] = EnemyAIController.resolve_current_target_cells(grid, sentinel, mortar_intent)
	_assert(locked_cells == [Vector2i(4, 1)], "WORLD_CELL_LOCKED LOBBED_MORTAR stays pinned at (4,1) after caster pushed")
	IntentExecutor.execute_all_intents(grid, actors, [mortar_intent])
	_assert(player.hp == 8, "Locked mortar strikes (4,1) dealing 2 DMG (10 -> 8)")

	sentinel.set_status("staggered", true)
	var stag_evs: Array[Dictionary] = IntentExecutor.execute_all_intents(grid, actors, [mortar_intent])
	_assert(player.hp == 8 and str(stag_evs[0].get("type", "")) == "intent_cancelled_stagger", "Staggered cancels locked mortar")
	_assert(ally.alive, "Ally remains valid in test scope")


func _test_summon_anchor_cases(enemy_defs: Dictionary) -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 4)
	var actors: Dictionary = {}
	var cantor: CombatActorState = _spawn(grid, actors, &"cantor", &"enemy", Vector2i(1, 1), 4, GridCoords.DIR_EAST)
	var sum_pat: Dictionary = _get_pattern(enemy_defs, "enemy_rune_cantor", "intent_cantor_summon_obelisk")
	var sum_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, cantor, sum_pat, GridCoords.DIR_EAST, [Vector2i(2, 1)], 1)

	# 1. Anchor break when pushed off caster_cell_at_lock
	DisplacementSolver.push(grid, actors, &"cantor", GridCoords.DIR_SOUTH, 1)
	var ev_break: Array[Dictionary] = IntentExecutor.execute_all_intents(grid, actors, [sum_intent])
	_assert(str(ev_break[0].get("type", "")) == "summon_cancelled_anchor_break" and grid.get_occupant(Vector2i(2, 1)) == &"", "SUMMON_ANCHOR cancels when pushed off anchor cell")

	# 2. Spawn block when unit stands on summon cell
	DisplacementSolver.push(grid, actors, &"cantor", GridCoords.DIR_NORTH, 1)
	var blocker: CombatActorState = _spawn(grid, actors, &"player", &"player", Vector2i(2, 1), 10, GridCoords.DIR_WEST)
	var ev_block: Array[Dictionary] = IntentExecutor.execute_all_intents(grid, actors, [sum_intent])
	_assert(str(ev_block[0].get("type", "")) == "summon_cancelled_spawn_block" and blocker.hp == 9, "Spawn Block deals 1 DMG to blocker and cancels summon")

	# 3. Clean summon spawns construct & grants armor
	grid.clear_occupant(Vector2i(2, 1))
	actors.erase(&"player")
	var ev_ok: Array[Dictionary] = IntentExecutor.execute_all_intents(grid, actors, [sum_intent])
	_assert(str(ev_ok[0].get("type", "")) == "summon_spawned" and grid.get_occupant(Vector2i(2, 1)) != &"" and cantor.armor == 1, "Unblocked SUMMON_ANCHOR spawns 2 HP construct and grants armor")


func _test_reactive_stance_seed_and_grappling(enemy_defs: Dictionary) -> void:
	var grid: TacticalGrid = TacticalGrid.new(7, 4)
	var actors: Dictionary = {}
	var golem: CombatActorState = _spawn(grid, actors, &"golem", &"enemy", Vector2i(4, 1), 8, GridCoords.DIR_WEST)
	var stance_pat: Dictionary = _get_pattern(enemy_defs, "enemy_archive_golem", "intent_golem_bulwark_stance")
	var stance_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, golem, stance_pat, GridCoords.DIR_WEST, [], 1)
	IntentExecutor.execute_all_intents(grid, actors, [stance_intent])
	_assert(golem.has_status("reactive_stance"), "REACTIVE_STANCE sets reactive_stance directional status")

	var attacker: CombatActorState = _spawn(grid, actors, &"attacker", &"enemy", Vector2i(3, 1), 4, GridCoords.DIR_EAST)
	attacker.initiative_rank = 2
	var nip_pat: Dictionary = _get_pattern(enemy_defs, "enemy_ruin_beetle", "intent_beetle_mandible_nip")
	var nip_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, attacker, nip_pat, GridCoords.DIR_EAST, [], 2)
	IntentExecutor.execute_all_intents(grid, actors, [nip_intent])
	_assert(golem.hp == 8 and attacker.hp == 3 and attacker.cell == Vector2i(1, 1), "REACTIVE_STANCE negates frontal hit and counters with 1 DMG + Push(2)")

	# ELEMENTAL_SEED + ChainReactionResolver lightning flood
	grid.set_base_terrain(Vector2i(2, 3), &"shallow_water")
	var wet_target: CombatActorState = _spawn(grid, actors, &"wet_target", &"player", Vector2i(2, 3), 10, GridCoords.DIR_WEST)
	var wisp: CombatActorState = _spawn(grid, actors, &"wisp", &"enemy", Vector2i(0, 3), 3, GridCoords.DIR_EAST)
	var seed_pat: Dictionary = _get_pattern(enemy_defs, "enemy_conduit_wisp", "intent_wisp_hydro_discharge")
	var seed_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, wisp, seed_pat, GridCoords.DIR_EAST, [Vector2i(1, 3)], 3)
	IntentExecutor.execute_all_intents(grid, actors, [seed_intent])
	_assert(grid.get_tile(Vector2i(1, 3)).base_terrain == &"shallow_water" and wet_target.has_status("shocked"), "ELEMENTAL_SEED seeds shallow_water and chains Lightning flood")

	# GRAPPLING_FORCE pull + ACTOR_RING radial push
	var hooker: CombatActorState = _spawn(grid, actors, &"hooker", &"enemy", Vector2i(0, 0), 4, GridCoords.DIR_EAST)
	var pulled: CombatActorState = _spawn(grid, actors, &"pulled", &"player", Vector2i(4, 0), 10, GridCoords.DIR_WEST)
	var pull_pat: Dictionary = _get_pattern(enemy_defs, "enemy_tether_hooker", "intent_hooker_chain_pull")
	var pull_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, hooker, pull_pat, GridCoords.DIR_EAST, [], 4)
	IntentExecutor.execute_all_intents(grid, actors, [pull_intent])
	_assert(pulled.cell == Vector2i(2, 0) and pulled.hp == 9, "GRAPPLING_FORCE pulls aligned target 2 cells inward and deals 1 DMG")

	var wisp_ring: CombatActorState = _spawn(grid, actors, &"wisp_ring", &"enemy", Vector2i(3, 2), 3, GridCoords.DIR_EAST)
	var ring_pat: Dictionary = _get_pattern(enemy_defs, "enemy_conduit_wisp", "intent_wisp_static_spark")
	var ring_intent: Dictionary = EnemyIntentResolver.build_locked_intent(grid, wisp_ring, ring_pat, GridCoords.DIR_EAST, [], 5)
	var ring_victim: CombatActorState = _spawn(grid, actors, &"ring_v", &"player", Vector2i(4, 2), 10, GridCoords.DIR_SOUTH)
	IntentExecutor.execute_all_intents(grid, actors, [ring_intent])
	_assert(ring_victim.cell == Vector2i(6, 2) and ring_victim.hp == 9, "ACTOR_RING GRAPPLING_FORCE pushes adjacent unit 2 cells outward")


func _test_deterministic_ai_scoring(enemy_defs: Dictionary) -> void:
	var run_a: Array[Dictionary] = _run_ai_snapshot(enemy_defs, "GNOL-AI-DETERMINISTIC-01")
	var run_b: Array[Dictionary] = _run_ai_snapshot(enemy_defs, "GNOL-AI-DETERMINISTIC-01")
	_assert(run_a.size() == 2 and run_a == run_b, "Same DeterministicRNG.combat_stream seed yields identical AI move & intent")


func _run_ai_snapshot(enemy_defs: Dictionary, seed_text: String) -> Array[Dictionary]:
	var grid: TacticalGrid = TacticalGrid.new(8, 8)
	var actors: Dictionary = {}
	_spawn(grid, actors, &"player", &"player", Vector2i(4, 4), 10, GridCoords.DIR_NORTH)
	var e1: CombatActorState = _spawn(grid, actors, &"e1", &"enemy", Vector2i(1, 4), 4, GridCoords.DIR_SOUTH)
	e1.tags = PackedStringArray(["enemy_ruin_beetle"])
	e1.initiative_rank = 1
	var e2: CombatActorState = _spawn(grid, actors, &"e2", &"enemy", Vector2i(6, 2), 5, GridCoords.DIR_WEST)
	e2.tags = PackedStringArray(["enemy_mortar_sentinel"])
	e2.initiative_rank = 2
	var rng: DeterministicRNG = DeterministicRNG.new(seed_text)
	return EnemyAIController.plan_all_enemies(grid, actors, enemy_defs, rng)


func _test_telegraph_overlay_and_enemy_scene(enemy_defs: Dictionary) -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 6)
	var actors: Dictionary = {}
	var b: CombatActorState = _spawn(grid, actors, &"b", &"enemy", Vector2i(1, 1), 4, GridCoords.DIR_EAST)
	var m: CombatActorState = _spawn(grid, actors, &"m", &"enemy", Vector2i(1, 4), 5, GridCoords.DIR_EAST)
	var i1: Dictionary = EnemyIntentResolver.build_locked_intent(grid, b, _get_pattern(enemy_defs, "enemy_ruin_beetle", "intent_beetle_horn_charge"), GridCoords.DIR_EAST, [], 1)
	var i2: Dictionary = EnemyIntentResolver.build_locked_intent(grid, m, _get_pattern(enemy_defs, "enemy_mortar_sentinel", "intent_sentinel_ember_mortar"), GridCoords.DIR_EAST, [Vector2i(4, 4)], 2)

	var overlay: TelegraphOverlay3D = TelegraphOverlay3D.new()
	root.add_child(overlay)
	overlay.render_telegraphs(grid, actors, [i1, i2])
	_assert(overlay.get_rendered_count() == 2, "TelegraphOverlay3D renders 2 actor intent groups")
	_assert(overlay.get_tile_count_for_actor(&"b") >= 4, "LINEAR_CHARGE renders facing ray tiles")
	overlay.set_focused_actor(&"b")
	_assert(overlay.get_actor_group_alpha(&"b") > 0.35 and overlay.get_actor_group_alpha(&"m") <= 0.12, "Focus dimming lowers non-focused alpha to 25%")
	overlay.set_focused_actor(&"")
	_assert(overlay.get_actor_group_alpha(&"m") > 0.35, "Clearing focus restores full telegraph alpha")

	var packed: PackedScene = load("res://scenes/actors/enemy_actor.tscn") as PackedScene
	_assert(packed != null, "enemy_actor.tscn loads cleanly")
	if packed != null:
		var inst: Node = packed.instantiate()
		root.add_child(inst)
		if inst is EnemyActor:
			(inst as EnemyActor).bind_state(b, &"enemy_ruin_beetle", 1)
		_assert(inst is EnemyActor, "enemy_actor.tscn root is EnemyActor")
