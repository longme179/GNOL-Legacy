extends SceneTree
## Headless deterministic test suite for P1-T2: DisplacementSolver & Collision Math.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0


func _initialize() -> void:
	_test_standard_wall_slam_and_rebound()
	_test_heavy_pillar_slam_topple()
	_test_pull_adjacent_and_intermediate_slam()
	_test_billiard_chain_and_heavy_push_resist()
	_test_swap_wall_bypass_and_chasm_drop()
	_test_vault_and_drop_vault()
	_test_knock_aside_perpendicular_vectors()
	_test_chasm_flying_stagger_boss_and_player()
	_test_deep_water_and_ice_slide_trigger()
	_test_actor_state_serialization_and_grid_tick()

	_assert(_assertions_passed >= 35, "Expected >= 35 passed assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_displacement_solver.gd: %d assertions passed." % _assertions_passed)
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


func _spawn(grid: TacticalGrid, actors: Dictionary, id: StringName, team: StringName, cell: Vector2i, hp: int, weight: StringName = &"normal", tags: PackedStringArray = PackedStringArray()) -> CombatActorState:
	var actor: CombatActorState = CombatActorState.new(id, team, cell, hp, weight, tags)
	actors[id] = actor
	grid.set_occupant(cell, id)
	return actor


func _has_kind(events: Array[CollisionEvent], kind: CollisionEvent.Kind) -> bool:
	for ev: CollisionEvent in events:
		if ev.kind == kind:
			return true
	return false


func _test_standard_wall_slam_and_rebound() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 3)
	grid.set_base_terrain(Vector2i(4, 1), &"solid_wall")
	grid.set_base_terrain(Vector2i(4, 0), &"solid_wall")
	var actors: Dictionary = {}
	var grunt: CombatActorState = _spawn(grid, actors, &"grunt", &"enemy", Vector2i(3, 1), 4)
	var ev1: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, &"grunt", GridCoords.DIR_EAST, 1)
	_assert(grunt.hp == 3 and grunt.has_status("staggered"), "Wall slam F_rem=1 deals 1 DMG + staggered")
	_assert(grunt.cell == Vector2i(3, 1) and _has_kind(ev1, CollisionEvent.Kind.WALL_SLAM), "Wall slam keeps cell and emits WALL_SLAM")

	var reb_actor: CombatActorState = _spawn(grid, actors, &"reb", &"enemy", Vector2i(2, 0), 4)
	var ev2: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, &"reb", GridCoords.DIR_EAST, 2, false, true)
	_assert(reb_actor.cell == Vector2i(2, 0), "Wall rebound bounces back 1 cell along -dir")
	_assert(reb_actor.hp == 3 and reb_actor.has_status("staggered"), "Wall rebound slam F_rem=1 deals 1 DMG + staggered")
	_assert(grid.get_occupant(Vector2i(3, 0)) == &"" and grid.get_occupant(Vector2i(2, 0)) == &"reb", "Rebound updates grid occupancy")
	_assert(_has_kind(ev2, CollisionEvent.Kind.WALL_SLAM), "Rebound emits WALL_SLAM")


func _test_heavy_pillar_slam_topple() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 1)
	grid.set_base_terrain(Vector2i(3, 0), &"ruin_pillar", 2)
	var actors: Dictionary = {}
	var beetle: CombatActorState = _spawn(grid, actors, &"beetle", &"enemy", Vector2i(1, 0), 5)
	var ev: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, &"beetle", GridCoords.DIR_EAST, 3)
	_assert(beetle.cell == Vector2i(2, 0), "Heavy pillar slam stops before pillar")
	_assert(beetle.hp == 3 and beetle.has_status("staggered"), "Heavy pillar slam F_rem=2 deals 2 DMG + staggered")
	_assert(_has_kind(ev, CollisionEvent.Kind.PILLAR_SLAM) and _has_kind(ev, CollisionEvent.Kind.PILLAR_TOPPLED), "Pillar topples on F_rem=2")
	_assert(grid.get_tile(Vector2i(3, 0)).base_terrain == &"stone_floor" and grid.get_tile(Vector2i(3, 0)).structural_hp == 0, "Toppled pillar becomes stone_floor")


func _test_pull_adjacent_and_intermediate_slam() -> void:
	var grid: TacticalGrid = TacticalGrid.new(7, 2)
	var actors: Dictionary = {}
	var player: CombatActorState = _spawn(grid, actors, &"player", &"player", Vector2i(1, 0), 10)
	var target: CombatActorState = _spawn(grid, actors, &"target", &"enemy", Vector2i(5, 0), 4)
	var ev1: Array[CollisionEvent] = DisplacementSolver.pull(grid, actors, &"target", &"player", 4)
	_assert(target.cell == Vector2i(2, 0) and target.hp == 4 and player.hp == 10, "Pull stops cleanly adjacent with 0 collision DMG")
	_assert(not _has_kind(ev1, CollisionEvent.Kind.UNIT_COLLISION), "Clean pull emits no UNIT_COLLISION")

	var ev_over: Array[CollisionEvent] = DisplacementSolver.pull(grid, actors, &"target", &"player", 1, true)
	_assert(target.hp == 3 and player.hp == 9 and _has_kind(ev_over, CollisionEvent.Kind.UNIT_COLLISION), "over_pull_slam collides with source")

	grid.set_base_terrain(Vector2i(3, 1), &"ruin_pillar", 2)
	var blocked_t: CombatActorState = _spawn(grid, actors, &"blocked_t", &"enemy", Vector2i(5, 1), 5)
	var p2: CombatActorState = _spawn(grid, actors, &"p2", &"player", Vector2i(1, 1), 10)
	var ev2: Array[CollisionEvent] = DisplacementSolver.pull(grid, actors, blocked_t.actor_id, p2.actor_id, 4)
	_assert(blocked_t.cell == Vector2i(4, 1) and blocked_t.hp == 3 and blocked_t.has_status("staggered"), "Pull into pillar triggers Pillar Slam")
	_assert(_has_kind(ev2, CollisionEvent.Kind.PILLAR_TOPPLED), "Pull F_rem=3 into pillar topples pillar")


func _test_billiard_chain_and_heavy_push_resist() -> void:
	var grid: TacticalGrid = TacticalGrid.new(7, 2)
	var actors: Dictionary = {}
	var a: CombatActorState = _spawn(grid, actors, &"a", &"enemy", Vector2i(1, 0), 4)
	var b: CombatActorState = _spawn(grid, actors, &"b", &"enemy", Vector2i(2, 0), 4)
	var c: CombatActorState = _spawn(grid, actors, &"c", &"enemy", Vector2i(3, 0), 4)
	grid.set_base_terrain(Vector2i(4, 0), &"solid_wall")
	DisplacementSolver.push(grid, actors, &"a", GridCoords.DIR_EAST, 3, true)
	_assert(a.cell == Vector2i(1, 0) and b.cell == Vector2i(2, 0) and c.cell == Vector2i(3, 0), "3-enemy chain positions preserved against wall")
	_assert(a.hp == 3 and b.hp == 2 and c.hp == 2, "Billiard chain: A takes 1, B takes 2, C takes 1+1 wall slam")
	_assert(c.has_status("staggered"), "Last enemy in billiard chain staggered on wall slam")

	var golem: CombatActorState = _spawn(grid, actors, &"golem", &"enemy", Vector2i(1, 1), 8, &"heavy")
	golem.armor = 1
	var anchor: CombatActorState = _spawn(grid, actors, &"anchor", &"enemy", Vector2i(5, 1), 4, &"normal", PackedStringArray(["Anchored"]))
	DisplacementSolver.push(grid, actors, &"golem", GridCoords.DIR_EAST, 1)
	_assert(golem.cell == Vector2i(1, 1), "Heavy resists push distance 1")
	DisplacementSolver.push(grid, actors, &"golem", GridCoords.DIR_EAST, 2)
	_assert(golem.cell == Vector2i(2, 1), "Heavy reduces push distance 2 -> 1")
	DisplacementSolver.push(grid, actors, &"anchor", GridCoords.DIR_EAST, 3)
	_assert(anchor.cell == Vector2i(5, 1), "Anchored resists push completely")


func _test_swap_wall_bypass_and_chasm_drop() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 1)
	grid.set_base_terrain(Vector2i(0, 0), &"chasm_pit")
	grid.set_base_terrain(Vector2i(2, 0), &"solid_wall")
	var actors: Dictionary = {}
	var wisp: CombatActorState = _spawn(grid, actors, &"wisp", &"enemy", Vector2i(0, 0), 3, &"normal", PackedStringArray(["Flying"]))
	var grunt: CombatActorState = _spawn(grid, actors, &"grunt", &"enemy", Vector2i(4, 0), 4)
	var ev: Array[CollisionEvent] = DisplacementSolver.swap(grid, actors, &"wisp", &"grunt")
	_assert(_has_kind(ev, CollisionEvent.Kind.SWAPPED), "Swap ignores intervening solid_wall")
	_assert(wisp.cell == Vector2i(4, 0) and wisp.alive, "Flying unit swaps onto solid ground")
	_assert(not grunt.alive and grunt.hp == 0, "Ground enemy swapped onto chasm_pit dies")
	_assert(grunt.loot_dropped_cell == Vector2i(1, 0), "Chasm kill ejects loot to nearest walkable land cell (1,0)")
	_assert(grid.get_occupant(Vector2i(0, 0)) == &"", "Dead enemy cleared from chasm_pit")

	var rg: TacticalGrid = TacticalGrid.new(4, 1)
	rg.set_base_terrain(Vector2i(1, 0), &"rubble_low_cover")
	rg.set_base_terrain(Vector2i(2, 0), &"rubble_low_cover")
	var ra: Dictionary = {}
	var p_ground: CombatActorState = _spawn(rg, ra, &"p_ground", &"player", Vector2i(0, 0), 10)
	var w_rub: CombatActorState = _spawn(rg, ra, &"w_rub", &"enemy", Vector2i(1, 0), 3, &"normal", PackedStringArray(["Flying"]))
	var w_sky: CombatActorState = _spawn(rg, ra, &"w_sky", &"enemy", Vector2i(2, 0), 3, &"normal", PackedStringArray(["Flying"]))
	_assert(not PlayerSkillKit.can_cast(rg, ra, p_ground, &"skill_6", Vector2i(1, 0)), "skill_6 rejects swap onto rubble_low_cover for non-flying player")
	var rub_ev: Array[CollisionEvent] = DisplacementSolver.swap(rg, ra, &"p_ground", &"w_rub")
	_assert(_has_kind(rub_ev, CollisionEvent.Kind.BLOCKED) and p_ground.cell == Vector2i(0, 0) and w_rub.cell == Vector2i(1, 0), "Swap blocks stranding non-flying unit on rubble_low_cover")
	var fly_ev: Array[CollisionEvent] = DisplacementSolver.swap(rg, ra, &"w_rub", &"w_sky")
	_assert(_has_kind(fly_ev, CollisionEvent.Kind.SWAPPED) and w_rub.cell == Vector2i(2, 0) and w_sky.cell == Vector2i(1, 0), "Swap permits two Flying units across rubble_low_cover")


func _test_vault_and_drop_vault() -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 2)
	grid.set_base_terrain(Vector2i(2, 0), &"rubble_low_cover")
	var actors: Dictionary = {}
	var p: CombatActorState = _spawn(grid, actors, &"player", &"player", Vector2i(1, 0), 10)
	var ev1: Array[CollisionEvent] = DisplacementSolver.vault(grid, actors, &"player", GridCoords.DIR_EAST)
	_assert(p.cell == Vector2i(3, 0) and p.facing == GridCoords.DIR_WEST and _has_kind(ev1, CollisionEvent.Kind.VAULTED), "Vault lands at c+2*dir facing -dir")

	var pivot: CombatActorState = _spawn(grid, actors, &"pivot", &"enemy", Vector2i(1, 1), 4)
	var jumper: CombatActorState = _spawn(grid, actors, &"jumper", &"player", Vector2i(0, 1), 10)
	var landing_enemy: CombatActorState = _spawn(grid, actors, &"land_e", &"enemy", Vector2i(2, 1), 4)
	DisplacementSolver.vault(grid, actors, &"jumper", GridCoords.DIR_EAST, true, false)
	_assert(jumper.cell == Vector2i(2, 1) and jumper.hp == 9, "Drop-vault lands on occupied cell and takes 1 DMG")
	_assert(landing_enemy.cell == Vector2i(3, 1) and landing_enemy.hp == 3, "Drop-vault damages landing enemy 1 and pushes 1 cell")
	_assert(pivot.cell == Vector2i(1, 1), "Vault pivot untouched when push_pivot=false")


func _test_knock_aside_perpendicular_vectors() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 5)
	var actors: Dictionary = {}
	var e1: CombatActorState = _spawn(grid, actors, &"e1", &"enemy", Vector2i(2, 2), 4)
	DisplacementSolver.knock_aside(grid, actors, &"e1", GridCoords.DIR_NORTH, -1, 1)
	_assert(e1.cell == Vector2i(1, 2), "Knock-aside North + left(-1) pushes West")
	DisplacementSolver.knock_aside(grid, actors, &"e1", GridCoords.DIR_NORTH, 1, 2)
	_assert(e1.cell == Vector2i(3, 2), "Knock-aside North + right(+1) pushes East")


func _test_chasm_flying_stagger_boss_and_player() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 3)
	grid.set_base_terrain(Vector2i(2, 0), &"chasm_pit")
	grid.set_base_terrain(Vector2i(2, 1), &"chasm_pit")
	grid.set_base_terrain(Vector2i(2, 2), &"chasm_pit")
	var actors: Dictionary = {}

	var flyer: CombatActorState = _spawn(grid, actors, &"flyer", &"enemy", Vector2i(1, 0), 3, &"normal", PackedStringArray(["Flying"]))
	flyer.set_status("staggered", true)
	DisplacementSolver.push(grid, actors, &"flyer", GridCoords.DIR_EAST, 1)
	_assert(not flyer.alive and grid.in_bounds(flyer.loot_dropped_cell), "Staggered Flying unit falls in chasm_pit and ejects loot")

	var hoverer: CombatActorState = _spawn(grid, actors, &"hoverer", &"enemy", Vector2i(1, 0), 3, &"normal", PackedStringArray(["Flying"]))
	DisplacementSolver.push(grid, actors, &"hoverer", GridCoords.DIR_EAST, 1)
	_assert(hoverer.alive and hoverer.cell == Vector2i(2, 0), "Healthy Flying unit hovers safely over chasm_pit")
	hoverer.set_status("staggered", true)
	DisplacementSolver.resolve_actor_hazards(grid, actors, &"hoverer")
	_assert(not hoverer.alive and grid.in_bounds(hoverer.loot_dropped_cell), "Hovering Flying unit afflicted with staggered falls and ejects loot")

	var boss: CombatActorState = _spawn(grid, actors, &"boss", &"enemy", Vector2i(1, 1), 10, &"boss")
	boss.armor = 1
	DisplacementSolver.push(grid, actors, &"boss", GridCoords.DIR_EAST, 2)
	_assert(boss.alive and boss.hp == 7 and boss.has_status("staggered") and boss.cell == Vector2i(1, 1), "Boss bounces from chasm with 3 DMG (ignoring armor) + staggered")

	var player: CombatActorState = _spawn(grid, actors, &"player", &"player", Vector2i(0, 2), 10)
	DisplacementSolver.push(grid, actors, &"player", GridCoords.DIR_EAST, 2)
	_assert(player.alive and player.hp == 8 and player.cell == Vector2i(1, 2), "Player returns to last_land_cell with 2 DMG")


func _test_deep_water_and_ice_slide_trigger() -> void:
	var grid: TacticalGrid = TacticalGrid.new(5, 2)
	grid.set_base_terrain(Vector2i(2, 0), &"deep_water")
	grid.set_surface(Vector2i(2, 1), &"sheet_ice", -1)
	var actors: Dictionary = {}
	var grunt: CombatActorState = _spawn(grid, actors, &"grunt", &"enemy", Vector2i(1, 0), 4)
	var aquatic: CombatActorState = _spawn(grid, actors, &"aq", &"enemy", Vector2i(3, 0), 4, &"normal", PackedStringArray(["Aquatic"]))
	DisplacementSolver.push(grid, actors, &"grunt", GridCoords.DIR_EAST, 1)
	_assert(not grunt.alive and grunt.has_status("wet") and grid.in_bounds(grunt.loot_dropped_cell), "Normal enemy drowns in deep_water")
	DisplacementSolver.push(grid, actors, &"aq", GridCoords.DIR_WEST, 1)
	_assert(aquatic.alive and aquatic.cell == Vector2i(2, 0) and aquatic.has_status("wet"), "Aquatic unit stands safely in deep_water with wet")

	var skater: CombatActorState = _spawn(grid, actors, &"skater", &"enemy", Vector2i(1, 1), 4)
	var ice_ev: Array[CollisionEvent] = DisplacementSolver.push(grid, actors, &"skater", GridCoords.DIR_EAST, 1)
	_assert(_has_kind(ice_ev, CollisionEvent.Kind.ICE_SLIDE_TRIGGER), "Landing on sheet_ice emits ICE_SLIDE_TRIGGER")


func _test_actor_state_serialization_and_grid_tick() -> void:
	var grid: TacticalGrid = TacticalGrid.new(3, 1)
	grid.set_surface(Vector2i(0, 0), &"burning_ember", 2)
	grid.set_surface(Vector2i(1, 0), &"burning_ember", 2)
	var actors: Dictionary = {}
	var ground: CombatActorState = _spawn(grid, actors, &"ground", &"enemy", Vector2i(0, 0), 1)
	var flyer: CombatActorState = _spawn(grid, actors, &"flyer", &"enemy", Vector2i(1, 0), 3, &"normal", PackedStringArray(["Flying"]))
	var events: Array[Dictionary] = grid.tick_environment_step1(actors)
	_assert(events.size() == 1 and not ground.alive and ground.hp == 0, "TacticalGrid.tick_environment_step1 kills ground CombatActorState")
	_assert(flyer.hp == 3 and flyer.alive, "TacticalGrid.tick_environment_step1 skips Flying CombatActorState")

	var restored: CombatActorState = CombatActorState.from_dict(flyer.to_dict())
	_assert(restored.actor_id == &"flyer" and restored.is_flying() and restored.hp == 3, "CombatActorState JSON roundtrip preserves identity & tags")
