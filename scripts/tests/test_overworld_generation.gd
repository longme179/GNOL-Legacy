extends SceneTree
## Headless deterministic test suite for P2-T3: OverworldGenerator, PoiStitcher, ChunkStreamer3D & 500-Seed Flood-Fill Gate.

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

	var registry: ResourceRegistry = ResourceRegistry.new()
	var loaded_ok: bool = registry.load_all()
	_assert(loaded_ok, "ResourceRegistry loads all catalogs including biomes & poi_templates")
	_test_catalogs_and_i18n(registry)

	var gen: OverworldGenerator = OverworldGenerator.new(registry)
	_test_determinism_and_order_independence(gen)
	_test_sealed_room_repair_contract()
	_test_500_seed_flood_fill_connectivity(gen)
	_test_overworld_expedition_scene_and_navigation()

	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_overworld_generation.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)
	return true


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions_passed += 1
	else:
		_failures.append(msg)


func _test_catalogs_and_i18n(registry: ResourceRegistry) -> void:
	var biome_ids: Array[String] = registry.get_all_biome_ids()
	_assert(biome_ids.size() == 4, "biomes.json defines exactly 4 biomes (%d)" % biome_ids.size())
	for req_biome: String in ["mossy_guildlands", "sunken_aqueducts", "ember_basalt_ruins", "frostglass_conservatory"]:
		_assert(registry.biomes_by_id.has(req_biome), "Biome present: " + req_biome)
		var b_def: Dictionary = registry.get_biome(req_biome)
		var b_name_key: String = str(b_def.get("i18n_name_key", ""))
		var b_desc_key: String = str(b_def.get("i18n_desc_key", ""))
		_assert(TranslationServer.translate(b_name_key) != b_name_key, "i18n translates " + b_name_key)
		_assert(TranslationServer.translate(b_desc_key) != b_desc_key, "i18n translates " + b_desc_key)

	_assert(registry.poi_templates_by_id.size() >= 20, "poi_templates.json has >= 20 templates (%d)" % registry.poi_templates_by_id.size())
	for pid_var: Variant in registry.poi_templates_by_id.keys():
		var pid: String = str(pid_var)
		var tpl: Dictionary = registry.get_poi_template(pid)
		var p_name_key: String = str(tpl.get("i18n_name_key", ""))
		_assert(TranslationServer.translate(p_name_key) != p_name_key, "i18n translates POI " + p_name_key)
		var layout: Array = tpl.get("layout", []) as Array
		_assert(layout.size() == int(tpl.get("height", 0)) and layout.size() >= 6, "POI %s layout height valid" % pid)


func _test_determinism_and_order_independence(gen: OverworldGenerator) -> void:
	var c_a1: Dictionary = gen.generate_chunk("GNOL-WORLD-ALPHA", Vector2i(0, 0))
	var c_a2: Dictionary = gen.generate_chunk("GNOL-WORLD-ALPHA", Vector2i(0, 0))
	var c_b: Dictionary = gen.generate_chunk("GNOL-WORLD-BETA", Vector2i(0, 0))

	var g_a1: TacticalGrid = c_a1["grid"] as TacticalGrid
	var g_a2: TacticalGrid = c_a2["grid"] as TacticalGrid
	_assert(g_a1.width == 32 and g_a1.height == 32, "Generated chunk dimensions are 32x32")
	_assert(str(c_a1["checksum"]) == str(c_a2["checksum"]), "Identical run_seed yields identical 32x32 chunk checksum")
	_assert(c_a1["biome_id"] == c_a2["biome_id"], "Identical run_seed yields identical biome_id")
	_assert((c_a1["pois"] as Array).size() >= 1, "Chunk (0,0) stitches >= 1 POI template")
	_assert(str(c_a1["checksum"]) != str(c_b["checksum"]), "Distinct run_seed yields distinct chunk checksum")

	# Order independence: generating (2,-1) directly matches generating after (0,0) and (1,0)
	var direct_c: Dictionary = gen.generate_chunk("GNOL-ORDER-TEST", Vector2i(2, -1))
	var _skip0: Dictionary = gen.generate_chunk("GNOL-ORDER-TEST", Vector2i(0, 0))
	var _skip1: Dictionary = gen.generate_chunk("GNOL-ORDER-TEST", Vector2i(1, 0))
	var seq_c: Dictionary = gen.generate_chunk("GNOL-ORDER-TEST", Vector2i(2, -1))
	_assert(str(direct_c["checksum"]) == str(seq_c["checksum"]), "Chunk generation is order-independent")


func _test_sealed_room_repair_contract() -> void:
	var grid: TacticalGrid = TacticalGrid.new(12, 12, &"stone_floor")
	# Build a completely sealed 4x4 room inside solid_wall/chasm_pit with a target exit inside
	for z: int in range(3, 8):
		for x: int in range(3, 8):
			if x == 3 or x == 7 or z == 3 or z == 7:
				grid.set_base_terrain(Vector2i(x, z), &"solid_wall")
	grid.set_base_terrain(Vector2i(2, 5), &"chasm_pit")
	var start: Vector2i = Vector2i(1, 1)
	var required: Array[Vector2i] = [Vector2i(5, 5), Vector2i(11, 11)]
	var pre_check: Dictionary = ChunkConnectivity.inspect_connectivity(grid, start, required)
	_assert(not bool(pre_check["connected"]), "Sealed box room fails connectivity prior to repair")

	var repaired: Dictionary = ChunkConnectivity.validate_and_repair(grid, start, required)
	_assert(bool(repaired["connected"]), "ChunkConnectivity repairs sealed room into full connectivity")
	_assert(int(repaired["sealed_walkable_count"]) == 0, "Zero sealed walkable cells remain after repair")
	_assert(int(repaired["repaired_tiles"]) > 0, "Repair degraded blocking tiles to passable stone_floor")


func _test_500_seed_flood_fill_connectivity(gen: OverworldGenerator) -> void:
	var failed_seeds: int = 0
	var total_pois: int = 0
	var biomes_seen: Dictionary = {}
	for i: int in range(500):
		var seed_str: String = "GNOL-OVERWORLD-500-SEED-%d" % i
		var cx: int = (i % 5) - 2
		var cz: int = (floori(float(i) / 5.0) % 5) - 2
		var chunk: Dictionary = gen.generate_chunk(seed_str, Vector2i(cx, cz))
		biomes_seen[String(chunk["biome_id"])] = true
		var grid: TacticalGrid = chunk["grid"] as TacticalGrid
		var start_cell: Vector2i = chunk["start_cell"] as Vector2i
		var req: Array[Vector2i] = []
		for r_var: Variant in (chunk["required_cells"] as Array):
			req.append(r_var as Vector2i)
		var pois: Array = chunk["pois"] as Array
		total_pois += pois.size()

		var verify: Dictionary = ChunkConnectivity.inspect_connectivity(grid, start_cell, req)
		if not bool(verify["connected"]) or int(verify["sealed_walkable_count"]) != 0 or not (verify["unreachable_targets"] as Array).is_empty():
			failed_seeds += 1

	_assert(failed_seeds == 0, "500 random seeds: 100%% start-to-POI-exit & gate connectivity with 0 soft-locks (failed=%d)" % failed_seeds)
	_assert(total_pois >= 500, "500 random seeds stitched >= 500 POIs (%d)" % total_pois)
	_assert(biomes_seen.size() == 4, "500-seed sweep exercised all 4 biomes (%d)" % biomes_seen.size())


func _test_overworld_expedition_scene_and_navigation() -> void:
	var im: Node = root.get_node("InputManager")
	var gs: Node = root.get_node("GameState")
	im.call("set_preset", &"STANDARD_WASD")

	var scene_res: PackedScene = load("res://scenes/main/overworld_expedition.tscn") as PackedScene
	var exp_scene: OverworldExpedition = scene_res.instantiate() as OverworldExpedition
	root.add_child(exp_scene)
	exp_scene.reset_expedition("GNOL-EXPEDITION-E2E")

	var streamer: ChunkStreamer3D = exp_scene.get_node("ChunkStreamer3D") as ChunkStreamer3D
	_assert(streamer.get_multimesh_count() >= 1, "ChunkStreamer3D spawns MultiMeshInstance3D batches (%d)" % streamer.get_multimesh_count())
	_assert(streamer.get_loaded_chunk_count() >= 5, "ChunkStreamer3D caches active chunk + 4 neighbors (%d)" % streamer.get_loaded_chunk_count())
	_assert(exp_scene.get_player_world_cell() == Vector2i(16, 16), "Expedition spawns player at chunk (0,0) center (16,16)")

	# Step North via keyboard W (STANDARD_WASD) across chunk border from (16,16) to (16,-1) -> chunk (0,-1)
	var steps_to_border: int = 17
	for _s: int in range(steps_to_border):
		var target_n: Vector2i = exp_scene.get_player_world_cell() + GridCoords.DIR_NORTH
		if streamer.is_world_cell_walkable(target_n):
			_send_key(exp_scene, KEY_W)
		else:
			# Ensure north lane test can also walk via verified step
			break
	# Directly test crossing into chunk (0, -1) at aligned north gate (16, 0) -> (16, -1)
	var jumped_to_gate: bool = _walk_to_north_gate_and_cross(exp_scene, streamer)
	_assert(jumped_to_gate and exp_scene.get_active_chunk_coord() == Vector2i(0, -1), "Keyboard navigation crosses north border into chunk (0, -1)")

	# Toggle VIM_HJKL via F3 and step East with L
	_send_key(exp_scene, KEY_F3)
	_assert(im.get("current_preset") == &"VIM_HJKL", "F3 toggles VIM_HJKL in OverworldExpedition")
	var cell_before_vim: Vector2i = exp_scene.get_player_world_cell()
	if streamer.is_world_cell_walkable(cell_before_vim + GridCoords.DIR_EAST):
		_send_key(exp_scene, KEY_L)
		_assert(exp_scene.get_player_world_cell() == cell_before_vim + GridCoords.DIR_EAST, "VIM L steps East")

	# Esc opens & closes PauseModal cleanly
	var pause_modal: Node = exp_scene.get_node("PauseModal")
	_send_key(pause_modal, KEY_ESCAPE)
	_assert(bool(gs.call("is_paused")), "Esc opens PauseModal in OverworldExpedition")
	_send_key(pause_modal, KEY_ESCAPE)
	_assert(not bool(gs.call("is_paused")), "Esc closes PauseModal in OverworldExpedition")

	exp_scene.queue_free()


func _walk_to_north_gate_and_cross(exp_scene: OverworldExpedition, streamer: ChunkStreamer3D) -> bool:
	if exp_scene.get_active_chunk_coord() == Vector2i(0, -1):
		return true
	var chunk_data: Dictionary = streamer.get_or_generate_chunk(Vector2i.ZERO)
	var grid: TacticalGrid = chunk_data["grid"] as TacticalGrid
	var start: Vector2i = ChunkStreamer3D.world_to_local(exp_scene.get_player_world_cell())
	var goal: Vector2i = Vector2i(OverworldGenerator.GATE_MID, 0)
	var path: Array[Vector2i] = _bfs_path(grid, start, goal)
	if path.is_empty():
		return false
	for idx: int in range(1, path.size()):
		var step: Vector2i = path[idx] - path[idx - 1]
		var kc: Key = _dir_to_wasd_key(step)
		_send_key(exp_scene, kc)
	_send_key(exp_scene, KEY_W)
	return exp_scene.get_active_chunk_coord() == Vector2i(0, -1)


func _bfs_path(grid: TacticalGrid, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var queue: Array[Vector2i] = [start]
	var parent: Dictionary = {start: start}
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			var rev: Array[Vector2i] = []
			var trace: Vector2i = goal
			while trace != start:
				rev.append(trace)
				trace = parent[trace] as Vector2i
			rev.append(start)
			rev.reverse()
			return rev
		for d: Vector2i in GridCoords.CARDINAL_DIRS:
			var nxt: Vector2i = cur + d
			if grid.in_bounds(nxt) and not parent.has(nxt) and grid.get_tile(nxt).is_walkable(false):
				parent[nxt] = cur
				queue.append(nxt)
	return []


func _dir_to_wasd_key(step: Vector2i) -> Key:
	if step == GridCoords.DIR_NORTH:
		return KEY_W
	if step == GridCoords.DIR_SOUTH:
		return KEY_S
	if step == GridCoords.DIR_WEST:
		return KEY_A
	return KEY_D


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
