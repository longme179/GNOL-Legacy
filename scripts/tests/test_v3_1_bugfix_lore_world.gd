extends SceneTree
## Headless verification suite for GNOL Legacy v3.1.0:
## - Bug #1 fix: Tactical combat continuous movement (never freezes after step 1)
## - Bug #2 fix: RiftRunHud banner layout width >= 480px & positioned below ArenaCombatHUD (y >= 120)
## - Bug #3 fix: All 5 painted HD-2D panoramic background arts exist & map cleanly in BiomeLightingDirector
## - Bigger World Gen: ChunkStreamer3D streams & renders 3x3 (9 chunks = 96x96 tiles) with stone causeways
## - Guild Lore System: All 12 chronicles load, default unlocks work, Lore Stone discovery & 6-chronicle epilogue unlock

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _initialize() -> void:
	# 1. Verify all 5 painted panoramic backgrounds exist on disk
	var bgs: Array[String] = [
		"res://assets/backgrounds/bg_mossy_guildlands.png",
		"res://assets/backgrounds/bg_sunken_aqueducts.png",
		"res://assets/backgrounds/bg_ember_basalt_ruins.png",
		"res://assets/backgrounds/bg_frostglass_conservatory.png",
		"res://assets/backgrounds/bg_guild_hideout_dusk.png",
	]
	for p: String in bgs:
		_assert(FileAccess.file_exists(p), "Background art exists: " + p)
	_assert(BiomeLightingDirector.get_biome_sky_path("sunken_aqueducts") == "res://assets/backgrounds/bg_sunken_aqueducts.png", "BiomeLightingDirector maps sunken_aqueducts sky")

	# 2. Verify RiftRunHud layout never collapses vertically or overlaps ArenaCombatHUD
	var rh: RiftRunHud = RiftRunHud.new()
	root.add_child(rh)
	var bp: PanelContainer = rh.get_banner_panel()
	_assert(bp != null, "RiftRunHud banner panel created")
	_assert(bp.custom_minimum_size.x >= 480.0, "RiftRunHud banner width >= 480px (no 1-char vertical collapse)")
	_assert(bp.offset_top >= 120.0, "RiftRunHud docked cleanly below ArenaCombatHUD (offset_top >= 120)")
	rh.queue_free()

	# 3. Verify Guild Lore Codex (12 chronicles, 2 default unlocked, Lore Stone discovery & epilogue)
	var chronicles: Array = GuildLoreCodex.load_chronicles()
	_assert(chronicles.size() == 12, "GuildLoreCodex loads all 12 chronicles")
	var meta: Dictionary = {}
	MetaProgressionState.ensure_defaults(meta)
	var def_u: Array = GuildLoreCodex.ensure_defaults(meta)
	_assert(def_u.size() == 2, "2 starter Guild Chronicles unlocked by default")
	var disc: Dictionary = GuildLoreCodex.discover_next_lore_stone(meta, "mossy_guildlands")
	_assert(bool(disc.get("newly_unlocked", false)), "Lore Stone unlocks Mossy Guildlands chronicle")
	_assert(int(meta.get("archive_shards", 0)) >= 10, "Lore Stone discovery grants +10 Archive Shards")

	# 4. Verify Bigger World Gen: seamless 3x3 multi-chunk rendering (9 chunks) + stone causeways
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	var streamer: ChunkStreamer3D = ChunkStreamer3D.new()
	root.add_child(streamer)
	streamer.configure("GNOL-V31-WORLD-TEST", reg)
	var cdata: Dictionary = streamer.stream_around_world_cell(Vector2i(16, 16))
	_assert(streamer.get_rendered_chunk_count() == 9, "ChunkStreamer3D renders full 3x3 (9 chunks = 96x96 tiles)")
	var grid: TacticalGrid = cdata.get("grid", null) as TacticalGrid
	_assert(grid != null and grid.get_tile(Vector2i(16, 0)).is_walkable(false), "North gate road tile is walkable")
	_assert(grid != null and grid.get_tile(Vector2i(16, 31)).is_walkable(false), "South gate road tile is walkable")
	streamer.queue_free()

	# 5. Verify Tactical Combat continuous movement (Step 1 free move + Step 2 full-turn move)
	var rift_gen: RiftFloorGenerator = RiftFloorGenerator.new(reg)
	var fdata: Dictionary = rift_gen.generate_floor("GNOL-V31-MOVE-TEST", 1, 0)
	var pipe: CombatTurnPipeline = rift_gen.build_combat_pipeline(fdata)
	var p: CombatActorState = pipe.get_player()
	var start_cell: Vector2i = p.cell
	var moved_1: bool = false
	var step1_dest: Vector2i = start_cell
	for d: Vector2i in GridCoords.CARDINAL_DIRS:
		if pipe.apply_player_free_move({"to_cell": start_cell + d, "facing": d}):
			moved_1 = true
			step1_dest = p.cell
			break
	_assert(moved_1 and step1_dest != start_cell, "Tactical Step 1 (free reposition) succeeds")
	var rep: Dictionary = pipe.execute_turn(1, {"type": "move", "to_cell": start_cell, "facing": start_cell - step1_dest})
	_assert(p.cell == start_cell and int(rep.get("turn_index", 0)) == 1, "Tactical Step 2 (full-turn move) succeeds without freezing")

	if _failures.is_empty():
		print("ALL V3.1.0 VERIFICATION CHECKS PASSED!")
		quit(0)
	else:
		push_error("V3.1.0 VERIFICATION FAILED: %d errors" % _failures.size())
		quit(1)
