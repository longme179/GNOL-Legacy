class_name RiftFloorGenerator
extends RefCounted
## RiftFloorGenerator — deterministic Floor 1..100+ Endless Archive Rift generator (P2-T4).

const ARENA_SIZE: int = 12
const WAYPOINT_INTERVAL: int = 3
const DEFAULT_RUN_SEED: String = "GNOL-PHASE0-SEED"
const PLAYER_START_CELL: Vector2i = Vector2i(2, 5)
const WAYPOINT_CELL: Vector2i = Vector2i(10, 5)
const PLAYER_MAX_HP: int = 12
const INTERACTIVE_BASE_TERRAINS: Array[StringName] = [
	&"shallow_water", &"moss_grass", &"ruin_pillar", &"chasm_pit", &"resonance_rune", &"stone_bridge",
]
const INTERACTIVE_SURFACES: Array[StringName] = [
	&"burning_ember", &"oil_slick", &"sheet_ice",
]

var rift_modifiers: Dictionary = {}
var biomes_by_id: Dictionary = {}
var enemies_by_id: Dictionary = {}
var _registry: ResourceRegistry = null
var loaded: bool = false

func _init(registry: ResourceRegistry = null) -> void:
	load_catalogs(registry)

func load_catalogs(registry: ResourceRegistry = null) -> bool:
	var reg: ResourceRegistry = registry
	if reg == null:
		reg = ResourceRegistry.new()
		reg.load_all()
	elif reg.rift_modifiers.is_empty() or reg.enemies_by_id.is_empty():
		reg.load_all()
	_registry = reg
	rift_modifiers = reg.rift_modifiers.duplicate(true)
	biomes_by_id = reg.biomes_by_id.duplicate(true)
	enemies_by_id = reg.enemies_by_id.duplicate(true)
	loaded = not rift_modifiers.is_empty() and not enemies_by_id.is_empty()
	return loaded

static func is_waypoint_floor(floor_index: int) -> bool:
	return floor_index > 0 and (floor_index % WAYPOINT_INTERVAL == 0)

static func compute_loot_tier_for_floor(floor_index: int) -> int:
	return RiftSquadPlanner.compute_loot_tier_for_floor(floor_index)

func generate_floor(run_seed: String, floor_index: int, prestige_heat: int = 0) -> Dictionary:
	var safe_seed: String = run_seed if not run_seed.is_empty() else DEFAULT_RUN_SEED
	var safe_floor: int = maxi(1, floor_index)
	var safe_heat: int = clampi(prestige_heat, 0, ResonancePrestigeModifier.MAX_HEAT)
	var floor_rng: DeterministicRNG = DeterministicRNG.new("%s::RIFT_FLOOR_%d" % [safe_seed, safe_floor])

	var tiers: Array = rift_modifiers.get("threat_budget_tiers", []) as Array
	var combos: Array = rift_modifiers.get("hazard_combos", []) as Array
	var synergies: Array = rift_modifiers.get("squad_synergies", []) as Array

	var tier_cfg: Dictionary = ResonancePrestigeRules.apply_tier_cfg_adjustments(RiftSquadPlanner.find_tier_config(tiers, safe_floor), safe_heat)
	var loot_tier: int = compute_loot_tier_for_floor(safe_floor)
	var threat_budget: int = RiftSquadPlanner.compute_threat_budget(tier_cfg, safe_floor) + ResonancePrestigeRules.compute_threat_budget_bonus(safe_heat)

	var hazard_combo: Dictionary = RiftSquadPlanner.select_hazard_combo(combos, safe_floor, floor_rng.world_stream)
	var biome_id: StringName = StringName(str(hazard_combo.get("biome_id", "mossy_guildlands")))
	var biome_def: Dictionary = biomes_by_id.get(String(biome_id), {}) as Dictionary

	var grid: TacticalGrid = TacticalGrid.new(ARENA_SIZE, ARENA_SIZE, &"stone_floor")
	_populate_rift_tiles(grid, safe_floor, tier_cfg, hazard_combo, floor_rng.world_stream)

	var waypoint_floor: bool = is_waypoint_floor(safe_floor)
	var wp_cell: Vector2i = WAYPOINT_CELL if waypoint_floor else Vector2i(-1, -1)
	_prepare_anchor_tiles(grid, PLAYER_START_CELL, wp_cell)
	ResonancePrestigeRules.apply_floor_mutations(grid, floor_rng.world_stream, safe_heat, PLAYER_START_CELL, wp_cell)

	var elite_pct: int = int(tier_cfg.get("elite_squad_chance_pct", 10))
	var squad_synergy: Dictionary = RiftSquadPlanner.select_squad_synergy(
		synergies, safe_floor, str(hazard_combo.get("id", "")), threat_budget, elite_pct, floor_rng.combat_stream
	)
	var squad_plan: Dictionary = RiftSquadPlanner.plan_enemy_squad(
		grid, safe_floor, threat_budget, tier_cfg, squad_synergy, enemies_by_id,
		floor_rng.combat_stream, PLAYER_START_CELL, wp_cell
	)

	var enemy_list: Array[Dictionary] = []
	var raw_e: Variant = squad_plan.get("enemies", null)
	if raw_e is Array: enemy_list.assign(raw_e)
	BossEncounterRules.inject_biome_boss(enemy_list, biome_id, safe_floor, enemies_by_id)
	var required_cells: Array[Vector2i] = []
	if waypoint_floor:
		required_cells.append(wp_cell)
	for e_dict: Dictionary in enemy_list:
		required_cells.append(e_dict["cell"] as Vector2i)
	var conn: Dictionary = ChunkConnectivity.validate_and_repair(grid, PLAYER_START_CELL, required_cells)

	var interactive_count: int = _count_interactive_tiles(grid)
	var interactive_density: float = float(interactive_count) / float(ARENA_SIZE * ARENA_SIZE)
	var preview_rarity: StringName = LootGenerator.roll_rarity_for_tier(floor_rng, loot_tier, safe_heat)
	preview_rarity = LootDropTables.enforce_rarity_floor(_registry, safe_floor, preview_rarity)
	var checksum: String = _compute_floor_checksum(safe_floor, loot_tier, biome_id, grid, enemy_list)

	return {
		"schema_version": 1,
		"run_seed": safe_seed,
		"floor_index": safe_floor,
		"prestige_heat": safe_heat,
		"loot_tier": loot_tier,
		"reward_rarity": preview_rarity,
		"threat_budget": threat_budget,
		"budget_spent": int(squad_plan.get("budget_spent", 0)),
		"threat_tier_id": str(tier_cfg.get("id", "tier_1_2_threshold")),
		"biome_id": biome_id,
		"biome_def": biome_def.duplicate(true),
		"hazard_combo": hazard_combo,
		"squad_synergy": squad_synergy,
		"is_waypoint_floor": waypoint_floor,
		"waypoint_cell": wp_cell,
		"player_start": PLAYER_START_CELL,
		"grid": grid,
		"enemies": enemy_list,
		"elite_count": int(squad_plan.get("elite_count", 0)),
		"has_elite_combo": bool(squad_plan.get("has_elite_combo", false)),
		"interactive_tile_count": interactive_count,
		"interactive_density": interactive_density,
		"connectivity": conn,
		"checksum": checksum,
	}

func generate_floor_reward(floor_data: Dictionary, loot_gen: LootGenerator = null) -> ItemInstance:
	var gen: LootGenerator = loot_gen if loot_gen != null else LootGenerator.new(true)
	var seed_str: String = str(floor_data.get("run_seed", DEFAULT_RUN_SEED))
	var f_idx: int = maxi(1, int(floor_data.get("floor_index", 1)))
	var tier: int = clampi(int(floor_data.get("loot_tier", 1)), 1, 10)
	var rarity: StringName = floor_data.get("reward_rarity", &"") as StringName
	var loot_rng: DeterministicRNG = DeterministicRNG.new("%s::RIFT_REWARD_F%d" % [seed_str, f_idx])
	var item: ItemInstance = gen.generate_item(loot_rng, tier, rarity, &"", &"", int(floor_data.get("prestige_heat", 0)), floor_data.get("biome_id", &"") as StringName)
	item.instance_id = "rift_f%d_t%d_%s" % [f_idx, tier, item.instance_id]
	return item

func build_combat_pipeline(floor_data: Dictionary) -> CombatTurnPipeline:
	var orig_grid: TacticalGrid = floor_data.get("grid", null) as TacticalGrid
	var grid: TacticalGrid = TacticalGrid.from_dict(orig_grid.to_dict()) if orig_grid != null else TacticalGrid.new(ARENA_SIZE, ARENA_SIZE)
	var start_cell: Vector2i = floor_data.get("player_start", PLAYER_START_CELL) as Vector2i
	var actors: Dictionary = {}
	var player: CombatActorState = CombatActorState.new(
		&"player", &"player", start_cell, PLAYER_MAX_HP, &"normal", PackedStringArray(["PLAYER"])
	)
	player.facing = GridCoords.DIR_EAST
	actors[&"player"] = player
	grid.set_occupant(start_cell, &"player")

	var raw_enemies: Array = floor_data.get("enemies", []) as Array
	for idx: int in range(raw_enemies.size()):
		var ed: Dictionary = raw_enemies[idx] as Dictionary
		var aid: StringName = StringName(str(ed.get("actor_id", "rift_enemy_%d" % idx)))
		var e_cell: Vector2i = ed.get("cell", Vector2i(8, 5)) as Vector2i
		var hp: int = BossEncounterRules.clamp_enemy_hp(ed)
		var weight: StringName = StringName(str(ed.get("weight_class", "normal")).to_lower())
		var tags_arr: PackedStringArray = PackedStringArray()
		for tv: Variant in ed.get("tags", []) as Array:
			tags_arr.append(str(tv))
		var enemy: CombatActorState = CombatActorState.new(aid, &"enemy", e_cell, hp, weight, tags_arr)
		enemy.armor = int(ed.get("armor", 0))
		enemy.facing = ed.get("facing", GridCoords.DIR_WEST) as Vector2i
		enemy.initiative_rank = int(ed.get("initiative_rank", idx + 1))
		enemy.spawn_index = idx + 1
		actors[aid] = enemy
		grid.set_occupant(e_cell, aid)

	var seed_text: String = "%s::RIFT_COMBAT_F%d" % [str(floor_data.get("run_seed", DEFAULT_RUN_SEED)), int(floor_data.get("floor_index", 1))]
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new(seed_text), enemies_by_id)
	pipe.wave_index = int(floor_data.get("floor_index", 1))
	pipe.biome_id = floor_data.get("biome_id", &"") as StringName
	pipe.prestige_heat = clampi(int(floor_data.get("prestige_heat", 0)), 0, ResonancePrestigeModifier.MAX_HEAT)
	pipe.plan_initial_intents()
	return pipe

func _populate_rift_tiles(
	grid: TacticalGrid,
	floor_index: int,
	tier_cfg: Dictionary,
	combo: Dictionary,
	world_stream: RandomNumberGenerator
) -> void:
	var base_pct: int = int(tier_cfg.get("interactive_density_pct", 20))
	var bonus_pct: int = int(combo.get("tile_density_bonus", 0))
	var floor_ramp: int = mini(14, int(floor(float(floor_index) * 0.2)))
	var target_pct: int = clampi(base_pct + bonus_pct + floor_ramp, 15, 62)

	var terrains: Array = combo.get("base_terrains", ["moss_grass", "ruin_pillar", "shallow_water"]) as Array
	var surfaces: Array = combo.get("surface_hazards", []) as Array
	var total_options: int = terrains.size() + surfaces.size()
	if total_options <= 0:
		return

	for z: int in range(ARENA_SIZE):
		for x: int in range(ARENA_SIZE):
			if world_stream.randi_range(1, 100) > target_pct:
				continue
			var cell: Vector2i = Vector2i(x, z)
			var pick: int = world_stream.randi_range(0, total_options - 1)
			if pick < terrains.size():
				var t_name: StringName = StringName(str(terrains[pick]))
				grid.set_base_terrain(cell, t_name, 2 if t_name == &"ruin_pillar" else 0)
			else:
				var s_name: StringName = StringName(str(surfaces[pick - terrains.size()]))
				grid.set_base_terrain(cell, &"stone_floor")
				grid.set_surface(cell, s_name, 3 if s_name == &"burning_ember" else -1)

func _prepare_anchor_tiles(grid: TacticalGrid, start_cell: Vector2i, wp_cell: Vector2i) -> void:
	grid.set_base_terrain(start_cell, &"stone_floor")
	grid.set_surface(start_cell, &"", -1)
	for off: Vector2i in GridCoords.CARDINAL_DIRS:
		var n: Vector2i = start_cell + off
		if grid.in_bounds(n):
			grid.set_base_terrain(n, &"stone_floor")
			grid.set_surface(n, &"", -1)
	if wp_cell.x >= 0 and grid.in_bounds(wp_cell):
		grid.set_base_terrain(wp_cell, &"resonance_rune")
		grid.set_surface(wp_cell, &"", -1)

func _count_interactive_tiles(grid: TacticalGrid) -> int:
	var count: int = 0
	for tile: TileState in grid.cells:
		if INTERACTIVE_SURFACES.has(tile.surface_state) or INTERACTIVE_BASE_TERRAINS.has(tile.base_terrain):
			count += 1
	return count

func _compute_floor_checksum(
	floor_index: int,
	loot_tier: int,
	biome_id: StringName,
	grid: TacticalGrid,
	enemies: Array[Dictionary]
) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%d|%d|%s" % [floor_index, loot_tier, String(biome_id)])
	for tile: TileState in grid.cells:
		parts.append("%s:%s" % [String(tile.base_terrain), String(tile.surface_state)])
	for e_dict: Dictionary in enemies:
		var c: Vector2i = e_dict["cell"] as Vector2i
		parts.append("%s@%d,%d:%d" % [str(e_dict["def_id"]), c.x, c.y, int(e_dict["max_hp"])])
	return "\n".join(parts).sha256_text()
