extends SceneTree
## Headless deterministic E2E test suite for P1-T6: PlayerSkillKit, CombatTweenDirector & Phase1CombatArena.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
	_test_player_skill_kit_contracts()
	_test_combat_tween_director()
	_test_arena_e2e_keyboard_save_restore_and_3wave_victory()

	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_phase1_e2e_arena.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures: push_error("[FAIL] " + msg)
		quit(1)
	return true


func _assert(cond: bool, msg: String) -> void:
	if cond: _assertions_passed += 1
	else: _failures.append(msg)


func _test_player_skill_kit_contracts() -> void:
	var skills: Array[Dictionary] = PlayerSkillKit.get_skill_list()
	_assert(skills.size() == 6, "PlayerSkillKit defines 6 skills")
	_assert(int(PlayerSkillKit.get_skill_def(&"skill_1")["push_distance"]) == 2, "skill_1 Push 2")
	_assert(int(PlayerSkillKit.get_skill_def(&"skill_6")["cooldown"]) == 2, "skill_6 CD 2")

	var grid: TacticalGrid = TacticalGrid.new(8, 5)
	grid.set_base_terrain(Vector2i(4, 1), &"ruin_pillar", 2)
	grid.set_base_terrain(Vector2i(3, 3), &"shallow_water")
	grid.set_base_terrain(Vector2i(4, 3), &"shallow_water")
	var actors: Dictionary = {}
	var p: CombatActorState = CombatActorState.new(&"player", &"player", Vector2i(2, 1), 14, &"normal", PackedStringArray(["PLAYER"]))
	var e1: CombatActorState = CombatActorState.new(&"e1", &"enemy", Vector2i(3, 1), 6, &"normal", PackedStringArray(["enemy_ruin_beetle"]))
	var e2: CombatActorState = CombatActorState.new(&"e2", &"enemy", Vector2i(4, 3), 4, &"normal", PackedStringArray(["enemy_conduit_wisp"]))
	actors[&"player"] = p
	actors[&"e1"] = e1
	actors[&"e2"] = e2
	grid.set_occupant(Vector2i(2, 1), &"player")
	grid.set_occupant(Vector2i(3, 1), &"e1")
	grid.set_occupant(Vector2i(4, 3), &"e2")

	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-SKILL-TEST"), {})
	pipe.execute_turn(1, PlayerSkillKit.build_pipeline_action(&"skill_1", Vector2i(3, 1), GridCoords.DIR_EAST))
	_assert(e1.cell == Vector2i(3, 1) and e1.hp == 3, "skill_1 deals 1 DMG + pillar slam (2 DMG, 6->3 HP)")
	_assert(grid.get_tile(Vector2i(4, 1)).base_terrain == &"stone_floor", "ruin_pillar toppled by push slam")

	grid.set_gas_overlay(Vector2i(3, 1), &"smoke_cloud", 2)
	_assert(not PlayerSkillKit.can_cast(grid, actors, p, &"skill_2", Vector2i(5, 1)), "skill_2 blocked by smoke_cloud LoS")
	_assert(PlayerSkillKit.can_cast(grid, actors, p, &"skill_2", Vector2i(3, 3)), "skill_2 has LoS to (3,3) within Range 4")

	pipe.execute_turn(2, PlayerSkillKit.build_pipeline_action(&"skill_2", Vector2i(3, 3)))
	_assert(e2.hp == 3 and e2.has_status("shocked"), "skill_2 chains Lightning across shallow_water pool to e2")
	_assert(not PlayerSkillKit.can_cast(grid, actors, p, &"skill_2", Vector2i(3, 3)), "skill_2 enters 1-turn cooldown")

	pipe.execute_turn(3, PlayerSkillKit.build_pipeline_action(&"skill_5", Vector2i(2, 3), GridCoords.DIR_SOUTH))
	_assert(grid.get_tile(Vector2i(1, 3)).surface_state == &"sheet_ice" and grid.get_tile(Vector2i(2, 3)).surface_state == &"sheet_ice" and grid.get_tile(Vector2i(3, 3)).surface_state == &"sheet_ice", "skill_5 seeds 3-cell sheet_ice strip")
	_assert(PlayerSkillKit.can_cast(grid, actors, p, &"skill_2", Vector2i(3, 3)), "skill_2 cooldown expires after Turn 3 Step 6")

	pipe.execute_turn(4, PlayerSkillKit.build_pipeline_action(&"skill_6", Vector2i(4, 3)))
	_assert(p.cell == Vector2i(4, 3) and e2.cell == Vector2i(2, 1), "skill_6 swaps player and e2 positions")
	_assert(PlayerSkillKit.can_cast(grid, actors, p, &"skill_4", Vector2i(2, 1)) == false, "skill_4 requires cardinal ray")
	DisplacementHazards.move_actor_to(grid, p, Vector2i(5, 2))
	DisplacementHazards.move_actor_to(grid, e2, Vector2i(2, 2))
	pipe.execute_turn(5, PlayerSkillKit.build_pipeline_action(&"skill_4", Vector2i(2, 2)))
	_assert(e2.cell == Vector2i(4, 2) and e2.hp == 2, "skill_4 deals 1 DMG and pulls e2 2 cells along cardinal ray")
	_assert(PlayerSkillKit.can_cast(grid, actors, p, &"skill_3", Vector2i(4, 2)), "skill_3 Vault valid over adjacent e2")
	pipe.execute_turn(6, PlayerSkillKit.build_pipeline_action(&"skill_3", Vector2i(4, 2)))
	_assert(p.cell == Vector2i(3, 2), "skill_3 Vault leaps player over e2 to (3,2)")


func _test_combat_tween_director() -> void:
	var director: CombatTweenDirector = CombatTweenDirector.new()
	var dummy: Node3D = Node3D.new()
	root.add_child(director)
	root.add_child(dummy)
	_assert(CombatTweenDirector.STEP_DURATION < 0.18, "CombatTweenDirector STEP_DURATION < 180ms")
	director.play_hop(dummy, Vector3.ZERO, Vector3(2.0, 0.0, 0.0))
	_assert(director.is_animating(), "play_hop registers active tween")
	director.skip_all()
	_assert(not director.is_animating() and dummy.position.is_equal_approx(Vector3(2.0, 0.0, 0.0)), "skip_all jumps immediately to target transform")
	director.play_slam_shake(dummy, Vector3(1.0, 0.0, 0.0))
	director.skip_all()
	_assert(dummy.position.is_equal_approx(Vector3(2.0, 0.0, 0.0)), "skip_all restores slam shake origin")
	director.queue_free()
	dummy.queue_free()


func _test_arena_e2e_keyboard_save_restore_and_3wave_victory() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var tm: Node = root.get_node("TurnManager")
	var sm: Node = root.get_node("SaveManager")
	im.call("set_preset", &"STANDARD_WASD")

	var scene_res: PackedScene = load("res://scenes/main/phase1_combat_arena.tscn") as PackedScene
	var arena: Phase1CombatArena = scene_res.instantiate() as Phase1CombatArena
	root.add_child(arena)
	arena.reset_battle("GNOL-ARENA-E2E")
	var cursor: TacticalCursorController = arena.get_node("TacticalCursorController") as TacticalCursorController
	var readout_bar: TelegraphReadoutBar = arena.get_node("ArenaCombatHUD/TelegraphReadoutBar") as TelegraphReadoutBar
	var pipe: CombatTurnPipeline = arena.get_pipeline()

	_assert(pipe != null and pipe.grid.width == 12 and pipe.grid.height == 12, "phase1_combat_arena.tscn initializes 12x12 TacticalGrid")
	_assert(pipe.grid.get_tile(Vector2i(5, 7)).base_terrain == &"shallow_water", "Arena has shallow_water pool")
	_assert(pipe.grid.get_tile(Vector2i(7, 3)).surface_state == &"oil_slick", "Arena has oil_slick")
	_assert(pipe.grid.get_tile(Vector2i(5, 4)).base_terrain == &"resonance_rune", "Arena has resonance_rune")

	# Turn 1 (STANDARD_WASD): Key W moves North (2,5 -> 2,4), J aims skill_1, Esc cancels aim without pausing, Space waits
	_send_key(arena, KEY_W)
	_assert(pipe.get_player().cell == Vector2i(2, 4), "WASD W moves player north to (2,4)")
	_send_key(arena, KEY_J)
	_assert(arena.get("_aim_skill") == &"skill_1", "STANDARD_WASD J arms skill_1 aim")
	_send_key(arena.get_node("PauseModal"), KEY_ESCAPE)
	_send_key(arena, KEY_ESCAPE)
	_assert(arena.get("_aim_skill") == &"" and not bool(gs.call("is_paused")), "Esc cancels skill aim before opening PauseModal")
	_send_key(arena, KEY_SPACE)
	_assert(arena.get_turn_count() == 1, "Space commits Turn 1")

	# Turn 2: Toggle VIM_HJKL via F3, press K to move North (2,4 -> 2,3), Tab inspects enemy, Space waits
	_send_key(arena, KEY_F3)
	_assert(im.get("current_preset") == &"VIM_HJKL", "F3 toggles preset to VIM_HJKL")
	_send_key(arena, KEY_K)
	_assert(pipe.get_player().cell == Vector2i(2, 3), "VIM K moves player north to (2,3)")
	_send_key(cursor, KEY_TAB)
	_assert(cursor.get_focused_actor_id() != &"" and not readout_bar.get_display_text().is_empty(), "Tab inspects enemy telegraph readout")
	_send_key(arena, KEY_SPACE)

	# Turn 3 & 4: Seed burning_ember with ttl=3 so Turn 4 save/restore verifies live ttl > 0
	pipe.grid.set_surface(Vector2i(4, 2), &"burning_ember", 3)
	_send_key(arena, KEY_1)
	_send_key(arena, KEY_ENTER)
	_send_key(arena, KEY_SPACE)
	_assert(arena.get_turn_count() == 4, "Reached Turn 4 via keyboard inputs")

	var saved_wave: int = arena.get_wave_index()
	var saved_ember_ttl: int = pipe.grid.get_tile(Vector2i(4, 2)).ttl
	var saved_beetle_hp: int = (pipe.actors[&"w1_beetle"] as CombatActorState).hp
	var saved_intents_size: int = pipe.locked_intents.size()
	var saved_checksum: String = pipe.checksum_logger.get_checksum_hex()
	_assert(bool(sm.call("autosave_turn_snapshot")), "SaveManager autosaves Turn 4 snapshot")

	# Wipe GameState & TurnManager, reload autosave.json from disk, and verify exact restoration
	tm.call("end_tactical_combat")
	gs.call("reset_run", "WIPED-SEED")
	arena.reset_battle("WIPED-SEED")
	_assert(arena.get_turn_count() == 0, "State reset clears turn count to 0")

	var loaded_snap: Dictionary = sm.call("load_latest_snapshot") as Dictionary
	arena.restore_from_snapshot(loaded_snap)
	var restored: CombatTurnPipeline = arena.get_pipeline()
	_assert(arena.get_wave_index() == saved_wave, "Restored wave_index matches Turn 4")
	_assert(saved_ember_ttl > 0 and restored.grid.get_tile(Vector2i(4, 2)).ttl == saved_ember_ttl, "Restored active burning_ember ttl > 0 matches")
	_assert(restored.grid.get_tile(Vector2i(5, 7)).base_terrain == &"shallow_water", "Restored shallow_water preserved")
	_assert((restored.actors[&"w1_beetle"] as CombatActorState).hp == saved_beetle_hp, "Restored enemy HP matches")
	_assert(restored.locked_intents.size() == saved_intents_size, "Restored locked_intents count matches")
	_assert(restored.checksum_logger.get_checksum_hex() == saved_checksum, "Restored turn_log_checksum matches")

	# Mid-turn move_used_this_turn save/restore regression (VIM_HJKL active)
	var p_before: Vector2i = restored.get_player().cell
	var dir_keys: Array[Array] = [[GridCoords.DIR_NORTH, KEY_K, KEY_J], [GridCoords.DIR_SOUTH, KEY_J, KEY_K], [GridCoords.DIR_WEST, KEY_H, KEY_L], [GridCoords.DIR_EAST, KEY_L, KEY_H]]
	var chosen: Array = []
	for dk: Array in dir_keys:
		var cand: Vector2i = p_before + (dk[0] as Vector2i)
		var ct: TileState = restored.grid.get_tile(cand)
		if ct != null and ct.is_walkable(false) and restored.grid.get_occupant(cand) == &"":
			chosen = dk
			break
	var mid_cell: Vector2i = p_before + (chosen[0] as Vector2i)
	_send_key(arena, chosen[1] as Key)
	_assert(restored.get_player().cell == mid_cell and bool(tm.get("move_used_this_turn")), "Mid-turn move sets move_used_this_turn=true")
	_assert(bool(sm.call("autosave_turn_snapshot")), "SaveManager autosaves mid-turn snapshot")
	tm.call("end_tactical_combat")
	gs.call("reset_run", "WIPED-MID")
	arena.reset_battle("WIPED-MID")
	arena.restore_from_snapshot(sm.call("load_latest_snapshot") as Dictionary)
	_assert(bool(tm.get("move_used_this_turn")), "Restored mid-turn snapshot preserves move_used_this_turn=true")
	_send_key(arena, chosen[2] as Key)
	_assert(arena.get_pipeline().get_player().cell == mid_cell, "Post-reload mid-turn blocks second free move back to open cell")
	_send_key(arena, KEY_SPACE)
	_assert(not bool(tm.get("move_used_this_turn")), "Committing Turn 5 clears move_used_this_turn")

	# Clear Wave 1 -> Wave 2 -> Wave 3 through VICTORY
	_clear_wave(arena, [&"w1_beetle", &"w1_wisp"])
	_assert(arena.get_wave_index() == 2, "Wave 1 cleared -> Wave 2 spawned")
	_clear_wave(arena, [&"w2_hooker", &"w2_sentinel"])
	_assert(arena.get_wave_index() == 3, "Wave 2 cleared -> Wave 3 spawned")
	_clear_wave(arena, [&"w3_cantor", &"w3_golem"])
	_assert(arena.get_battle_outcome() == &"VICTORY", "Wave 3 cleared -> VICTORY outcome")
	arena.queue_free()

func _clear_wave(arena: Phase1CombatArena, ids: Array[StringName]) -> void:
	var start_wave: int = arena.get_wave_index()
	var pipe: CombatTurnPipeline = arena.get_pipeline()
	for target_id: StringName in ids: _attack_until_wave_or_dead(arena, pipe, start_wave, target_id)
	var extra_guard: int = 0
	while arena.get_wave_index() == start_wave and arena.get_battle_outcome() == &"" and ArenaWaveBuilder.count_living_enemies(pipe.actors) > 0 and extra_guard < 16:
		extra_guard += 1
		var rem: CombatActorState = _first_living_enemy(pipe.actors)
		if rem == null: break
		_attack_until_wave_or_dead(arena, pipe, start_wave, rem.actor_id, 1)

func _attack_until_wave_or_dead(arena: Phase1CombatArena, pipe: CombatTurnPipeline, start_wave: int, target_id: StringName, max_steps: int = 24) -> void:
	var player: CombatActorState = pipe.get_player()
	var guard: int = 0
	while guard < max_steps and arena.get_wave_index() == start_wave and arena.get_battle_outcome() == &"":
		guard += 1
		if player.hp <= 6: player.hp = player.max_hp
		var enemy: CombatActorState = DisplacementHazards.lookup_actor(pipe.actors, target_id)
		if enemy == null or not enemy.alive: break
		if PlayerSkillKit.can_cast(pipe.grid, pipe.actors, player, &"skill_2", enemy.cell):
			arena.execute_skill_at(&"skill_2", enemy.cell)
		else:
			var adj: Vector2i = _find_adjacent_walkable(pipe.grid, player, enemy.cell)
			if adj != player.cell: DisplacementHazards.move_actor_to(pipe.grid, player, adj)
			if not arena.execute_skill_at(&"skill_1", enemy.cell, EnemyIntentResolver.normalize_cardinal(enemy.cell - player.cell)):
				_send_key(arena, KEY_SPACE)

func _find_adjacent_walkable(grid: TacticalGrid, player: CombatActorState, target: Vector2i) -> Vector2i:
	for dir: Vector2i in GridCoords.CARDINAL_DIRS:
		var c: Vector2i = target + dir
		if c == player.cell: return c
		var t: TileState = grid.get_tile(c)
		if t != null and t.is_walkable(false) and grid.get_occupant(c) == &"": return c
	return player.cell

func _first_living_enemy(actors: Dictionary) -> CombatActorState:
	for k: Variant in actors.keys():
		var a: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(str(k)))
		if a != null and a.alive and a.team == &"enemy": return a
	return null

func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true; ev.keycode = keycode; ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
