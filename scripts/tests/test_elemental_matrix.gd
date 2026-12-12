extends SceneTree
## Headless deterministic test suite for P1-T3: ElementalMatrix, ChainReactionResolver & LosRaycaster.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0


func _initialize() -> void:
	_test_u_shaped_shallow_water_bfs_lightning()
	_test_sheet_ice_4_tile_slide_and_wall_slam()
	_test_fire_oil_chain_and_moss_smoke_los()
	_test_directional_pillar_topple_crush_and_chasm_bridge()
	_test_fire_oil_water_ice_convergence()
	_test_resonance_rune_storm_oil_arcane()
	_test_step4_multi_trigger_sub_event_budget()

	_assert(_assertions_passed >= 30, "Expected >= 30 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_elemental_matrix.gd: %d assertions passed." % _assertions_passed)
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


func _spawn(grid: TacticalGrid, actors: Dictionary, id: StringName, team: StringName, cell: Vector2i, hp: int, tags: PackedStringArray = PackedStringArray()) -> CombatActorState:
	var actor: CombatActorState = CombatActorState.new(id, team, cell, hp, &"normal", tags)
	actors[id] = actor
	grid.set_occupant(cell, id)
	return actor


func _test_u_shaped_shallow_water_bfs_lightning() -> void:
	var grid: TacticalGrid = TacticalGrid.new(7, 5)
	var u_cells: Array[Vector2i] = [
		Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3),
		Vector2i(2, 3), Vector2i(3, 3), Vector2i(3, 2), Vector2i(3, 1),
	]
	for c: Vector2i in u_cells:
		grid.set_base_terrain(c, &"shallow_water")
	grid.set_base_terrain(Vector2i(5, 1), &"shallow_water")

	var actors: Dictionary = {}
	var e1: CombatActorState = _spawn(grid, actors, &"e1", &"enemy", Vector2i(1, 2), 4)
	e1.set_status("reactive_stance", true)
	var e2: CombatActorState = _spawn(grid, actors, &"e2", &"enemy", Vector2i(3, 1), 4)
	var e3: CombatActorState = _spawn(grid, actors, &"e3", &"enemy", Vector2i(1, 3), 4)
	var e4: CombatActorState = _spawn(grid, actors, &"e4", &"enemy", Vector2i(3, 3), 4)
	var e_disc: CombatActorState = _spawn(grid, actors, &"e_disc", &"enemy", Vector2i(5, 1), 4)

	var resolver: ChainReactionResolver = ChainReactionResolver.new()
	var events: Array[Dictionary] = resolver.apply_element_at(grid, actors, Vector2i(1, 1), ElementalMatrix.LIGHTNING)

	var hit_order: Array[String] = []
	for ev: Dictionary in events:
		if str(ev.get("type", "")) == "lightning_hit":
			hit_order.append(str(ev.get("actor_id", "")))

	_assert(hit_order.size() == 4, "U-shaped BFS hits all 4 connected units exactly once")
	_assert(hit_order == ["e1", "e2", "e3", "e4"], "BFS hits sorted strictly by (Manhattan ASC, z ASC, x ASC), got " + str(hit_order))
	_assert(e1.hp == 3 and e1.has_status("shocked") and not e1.has_status("reactive_stance"), "Shocked clears reactive_stance")
	_assert(e2.hp == 3 and e3.hp == 3 and e4.hp == 3, "Each unit in U-pool takes exactly 1 DMG")
	_assert(e_disc.hp == 4 and not e_disc.has_status("shocked"), "Disconnected water pool unaffected")


func _test_sheet_ice_4_tile_slide_and_wall_slam() -> void:
	var grid: TacticalGrid = TacticalGrid.new(7, 1)
	for x: int in range(1, 5):
		grid.set_surface(Vector2i(x, 0), &"sheet_ice", -1)
	grid.set_base_terrain(Vector2i(5, 0), &"solid_wall")

	var actors: Dictionary = {}
	var skater: CombatActorState = _spawn(grid, actors, &"skater", &"enemy", Vector2i(0, 0), 4)
	var push_evs: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, &"skater", GridCoords.DIR_EAST, 1)
	var resolver: ChainReactionResolver = ChainReactionResolver.new()
	var chain_evs: Array[Dictionary] = resolver.resolve_collision_chains(grid, actors, push_evs, DisplacementSolver.new())

	_assert(skater.cell == Vector2i(4, 0), "Skater slides across all 4 sheet_ice tiles and stops at (4,0)")
	_assert(skater.hp == 3 and skater.has_status("staggered"), "Wall slam after ice slide deals +1 DMG + staggered")
	_assert(grid.get_occupant(Vector2i(4, 0)) == &"skater" and chain_evs.size() >= 4, "Slide steps and slam recorded")


func _test_fire_oil_chain_and_moss_smoke_los() -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 5)
	for c: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1), Vector2i(3, 1)]:
		grid.set_surface(c, &"oil_slick", -1)
	var actors: Dictionary = {}
	var u1: CombatActorState = _spawn(grid, actors, &"u1", &"enemy", Vector2i(2, 0), 4)
	var u2: CombatActorState = _spawn(grid, actors, &"u2", &"enemy", Vector2i(3, 1), 4)
	var fp: CombatActorState = _spawn(grid, actors, &"fp", &"enemy", Vector2i(2, 1), 4, PackedStringArray(["Fireproof"]))

	var resolver: ChainReactionResolver = ChainReactionResolver.new()
	resolver.apply_element_at(grid, actors, Vector2i(1, 0), ElementalMatrix.FIRE)

	_assert(grid.get_tile(Vector2i(3, 1)).surface_state == &"burning_ember", "Oil slick chain ignites connected pool to burning_ember")
	_assert(grid.get_tile(Vector2i(3, 1)).ttl == 2, "Ignited oil burning_ember has ttl == 2")
	_assert(u1.hp == 3 and u2.hp == 3 and fp.hp == 4, "Oil ignition deals +1 Fire DMG except Fireproof")

	grid.set_base_terrain(Vector2i(2, 3), &"moss_grass")
	_assert(LosRaycaster.has_los(grid, Vector2i(0, 3), Vector2i(4, 3)), "LoS clear across moss_grass before fire")
	resolver.apply_element_at(grid, actors, Vector2i(2, 3), ElementalMatrix.FIRE)
	var grass_tile: TileState = grid.get_tile(Vector2i(2, 3))
	_assert(grass_tile.surface_state == &"burning_ember" and grass_tile.gas_state == &"smoke_cloud" and grass_tile.smoke_ttl == 2, "Moss grass burns into ember + smoke_cloud ttl=2")
	var ray: Dictionary = LosRaycaster.trace_ray(grid, Vector2i(0, 3), Vector2i(4, 3))
	_assert(not bool(ray["has_los"]) and ray["blocked_cell"] == Vector2i(2, 3), "Smoke cloud blocks LosRaycaster at (2,3)")

	grid.tick_environment_step1({})
	_assert(not LosRaycaster.has_los(grid, Vector2i(0, 3), Vector2i(4, 3)), "Smoke cloud still blocks LoS after 1 tick")
	grid.tick_environment_step1({})
	_assert(LosRaycaster.has_los(grid, Vector2i(0, 3), Vector2i(4, 3)), "LoS becomes clear after smoke_cloud expires")


func _test_directional_pillar_topple_crush_and_chasm_bridge() -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 2)
	grid.set_base_terrain(Vector2i(2, 0), &"ruin_pillar", 2)
	grid.set_base_terrain(Vector2i(4, 0), &"chasm_pit")
	grid.set_base_terrain(Vector2i(2, 1), &"ruin_pillar", 2)
	grid.set_base_terrain(Vector2i(3, 1), &"solid_wall")

	var actors: Dictionary = {}
	var charger: CombatActorState = _spawn(grid, actors, &"charger", &"enemy", Vector2i(0, 0), 6)
	var victim: CombatActorState = _spawn(grid, actors, &"victim", &"enemy", Vector2i(3, 0), 4)
	var safe_unit: CombatActorState = _spawn(grid, actors, &"safe", &"enemy", Vector2i(4, 1), 4)

	var push_evs: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, &"charger", GridCoords.DIR_EAST, 3)
	var resolver: ChainReactionResolver = ChainReactionResolver.new()
	resolver.resolve_collision_chains(grid, actors, push_evs, DisplacementSolver.new())

	_assert(charger.cell == Vector2i(1, 0), "Charger stops before toppled pillar")
	_assert(grid.get_tile(Vector2i(2, 0)).base_terrain == &"stone_floor", "Toppled pillar cell becomes stone_floor")
	_assert(victim.hp == 2 and victim.has_status("staggered"), "Pillar topple crushes c1 unit for +2 DMG + staggered")
	_assert(grid.get_tile(Vector2i(3, 0)).base_terrain == &"rubble_low_cover", "c1 becomes rubble_low_cover")
	var bridge: TileState = grid.get_tile(Vector2i(4, 0))
	_assert(bridge.base_terrain == &"stone_bridge" and bridge.is_walkable(false) and not bridge.is_hazard_pit(), "c2 chasm_pit filled into permanent stone_bridge")

	resolver.apply_element_at(grid, actors, Vector2i(2, 1), ElementalMatrix.WIND, GridCoords.DIR_EAST)
	_assert(safe_unit.hp == 4, "Solid wall stops pillar topple from crushing behind wall")


func _test_fire_oil_water_ice_convergence() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 5)
	grid.set_base_terrain(Vector2i(0, 0), &"shallow_water")
	grid.set_surface(Vector2i(0, 0), &"oil_slicked_water", -1)
	grid.set_surface(Vector2i(1, 0), &"alchemical_flux", -1)
	grid.set_base_terrain(Vector2i(2, 0), &"shallow_water")
	grid.set_surface(Vector2i(2, 0), &"sheet_ice", -1)
	grid.set_base_terrain(Vector2i(1, 1), &"moss_grass")
	grid.set_surface(Vector2i(1, 1), &"oil_slick", -1)
	grid.set_surface(Vector2i(2, 1), &"burning_ember", 2)
	grid.set_base_terrain(Vector2i(3, 1), &"shallow_water")
	grid.set_surface(Vector2i(3, 1), &"oil_slicked_water", -1)
	grid.set_base_terrain(Vector2i(0, 1), &"resonance_rune")
	grid.set_surface(Vector2i(0, 1), &"storm_rune", -1)

	var actors: Dictionary = {}
	_spawn(grid, actors, &"dummy", &"enemy", Vector2i(2, 1), 8)
	var resolver: ChainReactionResolver = ChainReactionResolver.new()
	var events: Array[Dictionary] = resolver.apply_element_at(grid, actors, Vector2i(0, 0), ElementalMatrix.LIGHTNING, GridCoords.DIR_EAST)

	var max_depth: int = 0
	for ev: Dictionary in events:
		max_depth = maxi(max_depth, int(ev.get("depth", 0)))
	_assert(events.size() > 0 and events.size() <= ChainReactionResolver.MAX_SUB_EVENTS_PER_TURN, "Cross-reaction stays <= 64 sub-events")
	_assert(max_depth <= ChainReactionResolver.MAX_CHAIN_DEPTH, "Cross-reaction converges within <= 16 steps")


func _test_resonance_rune_storm_oil_arcane() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 3)
	grid.set_base_terrain(Vector2i(0, 0), &"resonance_rune")
	grid.set_base_terrain(Vector2i(4, 0), &"resonance_rune")
	grid.set_base_terrain(Vector2i(2, 2), &"resonance_rune")

	var actors: Dictionary = {}
	var r1: CombatActorState = _spawn(grid, actors, &"r1", &"enemy", Vector2i(0, 0), 4)
	var r2: CombatActorState = _spawn(grid, actors, &"r2", &"enemy", Vector2i(4, 0), 4)
	var r3: CombatActorState = _spawn(grid, actors, &"r3", &"enemy", Vector2i(2, 2), 4)

	var resolver: ChainReactionResolver = ChainReactionResolver.new()
	resolver.apply_element_at(grid, actors, Vector2i(2, 2), ElementalMatrix.OIL)
	_assert(grid.get_tile(Vector2i(2, 2)).surface_state == &"muted_rune", "OIL on resonance_rune sets muted_rune")

	resolver.apply_element_at(grid, actors, Vector2i(0, 0), ElementalMatrix.LIGHTNING)
	_assert(r1.hp == 3 and r2.hp == 3 and r2.has_status("shocked"), "STORM rune chains across active resonance_rune tiles")
	_assert(r3.hp == 4, "Muted rune does not conduct STORM chain")

	resolver.apply_element_at(grid, actors, Vector2i(2, 2), ElementalMatrix.WATER)
	_assert(grid.get_tile(Vector2i(2, 2)).surface_state == &"", "WATER washes muted_rune clean")

	resolver.apply_element_at(grid, actors, Vector2i(0, 0), ElementalMatrix.ARCANE)
	_assert(grid.get_tile(Vector2i(0, 0)).rune_cooldown == 3, "ARCANE Overcharge Cascade sets rune_cooldown == 3")
	_assert(r2.hp == 2, "Overcharge Cascade re-triggers active storm_rune at (4,0)")


func _test_step4_multi_trigger_sub_event_budget() -> void:
	var grid: TacticalGrid = TacticalGrid.new(12, 12)
	for z: int in range(12):
		for x: int in range(12):
			grid.set_base_terrain(Vector2i(x, z), &"shallow_water")
			grid.set_surface(Vector2i(x, z), &"oil_slicked_water", -1)
	var actors: Dictionary = {&"player": CombatActorState.new(&"player", &"player", Vector2i(0, 0), 10)}
	grid.set_occupant(Vector2i(0, 0), &"player")
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-CAP-TEST"), {})
	var report: Dictionary = pipe.execute_turn(1, {
		"type": "custom_multi",
		"element_triggers": [
			{"cell": Vector2i(0, 0), "element": "LIGHTNING", "dir": GridCoords.DIR_EAST},
			{"cell": Vector2i(11, 11), "element": "LIGHTNING", "dir": GridCoords.DIR_WEST},
		],
	})
	var chain_evs: int = 0
	for ev: Dictionary in report.get("events", []) as Array:
		var etype: String = str(ev.get("type", ""))
		if str(ev.get("bfs_chain_kind", "")) != "" or etype == "tile_reaction" or etype == "actor_element_hit":
			chain_evs += 1
	_assert(chain_evs == ChainReactionResolver.MAX_SUB_EVENTS_PER_TURN, "Step 4 caps multiple triggers in one turn at 64 sub-events, got " + str(chain_evs))
	var capped: Array[Dictionary] = ChainReactionResolver.new().apply_element_at(grid, actors, Vector2i(0, 0), ElementalMatrix.FIRE, Vector2i.ZERO, 24, 5)
	_assert(capped.size() <= 5, "apply_element_at respects explicit max_sub_events budget")
