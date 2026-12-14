class_name OverworldGenerator
extends RefCounted
## OverworldGenerator — deterministic 32x32 FastNoiseLite + stone causeways + POI chunk generator (P2-T3 / v3.1).

const CHUNK_SIZE: int = 32
const GATE_MID: int = 16
const DEFAULT_RUN_SEED: String = "GNOL-PHASE0-SEED"
const START_LOCAL_CELL: Vector2i = Vector2i(16, 16)
const SURFACE_TILE_IDS: Array[StringName] = [
	&"burning_ember",
	&"oil_slick",
	&"sheet_ice",
	&"frosted_grass",
]

var biomes_by_id: Dictionary = {}
var poi_templates_by_id: Dictionary = {}
var sorted_biome_ids: Array[String] = []
var loaded: bool = false


func _init(registry: ResourceRegistry = null) -> void:
	load_catalogs(registry)


func load_catalogs(registry: ResourceRegistry = null) -> bool:
	var reg: ResourceRegistry = registry
	if reg == null:
		reg = ResourceRegistry.new()
		reg.load_all()
	elif reg.biomes_by_id.is_empty() or reg.poi_templates_by_id.is_empty():
		reg.load_all()
	biomes_by_id = reg.biomes_by_id.duplicate(true)
	poi_templates_by_id = reg.poi_templates_by_id.duplicate(true)
	sorted_biome_ids = reg.get_all_biome_ids()
	loaded = not sorted_biome_ids.is_empty() and not poi_templates_by_id.is_empty()
	return loaded


func select_biome_for_chunk(run_seed: String, chunk_coord: Vector2i) -> StringName:
	if sorted_biome_ids.is_empty():
		return &"mossy_guildlands"
	var biome_noise: FastNoiseLite = FastNoiseLite.new()
	biome_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	biome_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	biome_noise.frequency = 0.025
	biome_noise.seed = int(DeterministicRNG.fnv1a_32(run_seed + "::BIOME_MAP") & 0x7FFFFFFF)
	var sample_x: float = float(chunk_coord.x * CHUNK_SIZE) + 16.5
	var sample_z: float = float(chunk_coord.y * CHUNK_SIZE) + 16.5
	var raw_val: float = clampf((biome_noise.get_noise_2d(sample_x, sample_z) + 0.75) / 1.5, 0.0, 0.9999)
	var idx: int = clampi(int(floor(raw_val * float(sorted_biome_ids.size()))), 0, sorted_biome_ids.size() - 1)
	if chunk_coord == Vector2i.ZERO:
		var seed_hash: int = DeterministicRNG.fnv1a_32(run_seed + "::ORIGIN_BIOME")
		idx = posmod(seed_hash, sorted_biome_ids.size())
	return StringName(sorted_biome_ids[idx])


func generate_chunk(run_seed: String, chunk_coord: Vector2i, forced_biome_id: StringName = &"") -> Dictionary:
	var safe_seed: String = run_seed if not run_seed.is_empty() else DEFAULT_RUN_SEED
	var biome_id: StringName = forced_biome_id if forced_biome_id != &"" and biomes_by_id.has(String(forced_biome_id)) else select_biome_for_chunk(safe_seed, chunk_coord)
	var biome_def: Dictionary = biomes_by_id.get(String(biome_id), {}) as Dictionary
	var chunk_rng: DeterministicRNG = DeterministicRNG.new("%s::CHUNK(%d,%d)" % [safe_seed, chunk_coord.x, chunk_coord.y])

	var grid: TacticalGrid = TacticalGrid.new(CHUNK_SIZE, CHUNK_SIZE, &"stone_floor")
	_populate_biome_terrain(grid, safe_seed, chunk_coord, biome_id, biome_def, chunk_rng.world_stream)

	var edge_gates: Array[Vector2i] = [
		Vector2i(GATE_MID, 0),
		Vector2i(GATE_MID, CHUNK_SIZE - 1),
		Vector2i(0, GATE_MID),
		Vector2i(CHUNK_SIZE - 1, GATE_MID),
	]
	_carve_ancient_roads(grid, edge_gates)

	var stitch_result: Dictionary = PoiStitcher.stitch_chunk_pois(
		grid,
		biome_id,
		chunk_coord,
		poi_templates_by_id,
		chunk_rng.poi_stream,
		START_LOCAL_CELL,
		edge_gates
	)
	var checksum: String = _compute_chunk_checksum(biome_id, grid, stitch_result.get("pois", []) as Array)

	return {
		"schema_version": 1,
		"run_seed": safe_seed,
		"chunk_coord": chunk_coord,
		"biome_id": biome_id,
		"biome_def": biome_def.duplicate(true),
		"grid": grid,
		"start_cell": START_LOCAL_CELL,
		"edge_gates": edge_gates,
		"pois": stitch_result.get("pois", []) as Array,
		"required_cells": stitch_result.get("required_cells", []) as Array,
		"connectivity": stitch_result.get("connectivity", {}) as Dictionary,
		"checksum": checksum,
	}


func _populate_biome_terrain(
	grid: TacticalGrid,
	run_seed: String,
	chunk_coord: Vector2i,
	biome_id: StringName,
	biome_def: Dictionary,
	world_stream: RandomNumberGenerator
) -> void:
	var noise_cfg: Dictionary = biome_def.get("noise_config", {}) as Dictionary
	var terrain_noise: FastNoiseLite = FastNoiseLite.new()
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	terrain_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	terrain_noise.fractal_octaves = clampi(int(noise_cfg.get("octaves", 3)), 1, 6)
	terrain_noise.fractal_lacunarity = float(noise_cfg.get("lacunarity", 2.0))
	terrain_noise.frequency = float(noise_cfg.get("frequency", 0.08))
	terrain_noise.seed = int(DeterministicRNG.fnv1a_32("%s::NOISE::%s" % [run_seed, String(biome_id)]) & 0x7FFFFFFF)

	var detail_noise: FastNoiseLite = FastNoiseLite.new()
	detail_noise.noise_type = FastNoiseLite.TYPE_VALUE
	detail_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	detail_noise.frequency = 0.21
	detail_noise.seed = int(DeterministicRNG.fnv1a_32("%s::DETAIL::%s" % [run_seed, String(biome_id)]) & 0x7FFFFFFF)

	var water_thresh: float = float(noise_cfg.get("water_threshold", -0.25))
	var obstacle_thresh: float = float(noise_cfg.get("obstacle_threshold", 0.34))
	var hazard_thresh: float = float(noise_cfg.get("hazard_threshold", 0.42))
	var weighted_tiles: Dictionary = _build_weighted_table(biome_def.get("tile_weights", {}) as Dictionary)
	var weighted_ids: Array[StringName] = weighted_tiles["ids"] as Array[StringName]
	var weighted_vals: Array[int] = weighted_tiles["weights"] as Array[int]

	var base_wx: int = chunk_coord.x * CHUNK_SIZE
	var base_wz: int = chunk_coord.y * CHUNK_SIZE
	for z: int in range(CHUNK_SIZE):
		for x: int in range(CHUNK_SIZE):
			var wx: float = float(base_wx + x)
			var wz: float = float(base_wz + z)
			var n_val: float = terrain_noise.get_noise_2d(wx, wz)
			var d_val: float = detail_noise.get_noise_2d(wx, wz)
			var cell: Vector2i = Vector2i(x, z)
			var picked_id: StringName = _pick_cell_tile(
				n_val, d_val, water_thresh, obstacle_thresh, hazard_thresh,
				biome_id, weighted_ids, weighted_vals, world_stream
			)
			_apply_tile_choice(grid, cell, picked_id)


func _build_weighted_table(raw_weights: Dictionary) -> Dictionary:
	var ids: Array[StringName] = []
	var weights: Array[int] = []
	var keys: Array[String] = []
	for k: Variant in raw_weights.keys():
		keys.append(str(k))
	keys.sort()
	for key_str: String in keys:
		var w: int = maxi(0, int(raw_weights[key_str]))
		if w > 0:
			ids.append(StringName(key_str))
			weights.append(w)
	if ids.is_empty():
		ids.append(&"stone_floor")
		weights.append(1)
	return {"ids": ids, "weights": weights}


func _pick_cell_tile(
	n_val: float,
	d_val: float,
	water_thresh: float,
	obstacle_thresh: float,
	hazard_thresh: float,
	biome_id: StringName,
	weighted_ids: Array[StringName],
	weighted_vals: Array[int],
	world_stream: RandomNumberGenerator
) -> StringName:
	if n_val <= water_thresh:
		if biome_id == &"ember_basalt_ruins":
			return &"chasm_pit" if d_val < -0.15 else &"oil_slick"
		if biome_id == &"frostglass_conservatory":
			return &"shallow_water" if d_val < -0.2 else &"sheet_ice"
		return &"shallow_water"
	if n_val >= obstacle_thresh:
		if d_val >= 0.35 and biome_id == &"ember_basalt_ruins":
			return &"solid_wall"
		if d_val >= 0.12:
			return &"ruin_pillar"
		return &"stone_floor"
	if d_val >= hazard_thresh:
		var pick_idx: int = DeterministicRNG.pick_weighted_index(world_stream, weighted_vals)
		return weighted_ids[pick_idx]
	var roll_idx: int = DeterministicRNG.pick_weighted_index(world_stream, weighted_vals)
	var chosen: StringName = weighted_ids[roll_idx]
	if chosen == &"ruin_pillar" and d_val < 0.0:
		return &"stone_floor"
	return chosen


func _apply_tile_choice(grid: TacticalGrid, cell: Vector2i, tile_id: StringName) -> void:
	if SURFACE_TILE_IDS.has(tile_id):
		grid.set_base_terrain(cell, &"stone_floor")
		var ttl: int = 3 if tile_id == &"burning_ember" else -1
		grid.set_surface(cell, tile_id, ttl)
	else:
		grid.set_base_terrain(cell, tile_id)


func _carve_ancient_roads(grid: TacticalGrid, edge_gates: Array[Vector2i]) -> void:
	# Carve scenic 2-tile-wide ancient Guild stone causeways linking N/S/E/W gates across chunks!
	for i: int in range(CHUNK_SIZE):
		for cell: Vector2i in [Vector2i(GATE_MID, i), Vector2i(i, GATE_MID)]:
			var cur: TileState = grid.get_tile(cell)
			var road_tile: StringName = &"stone_bridge" if (cur != null and (cur.base_terrain == &"shallow_water" or cur.base_terrain == &"chasm_pit")) else &"stone_floor"
			grid.set_base_terrain(cell, road_tile)
			grid.set_surface(cell, &"", -1)
	# Clear a welcoming 3x3 crossroads plaza at chunk center
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var c: Vector2i = START_LOCAL_CELL + Vector2i(dx, dz)
			grid.set_base_terrain(c, &"stone_floor")
			grid.set_surface(c, &"", -1)
	for gate: Vector2i in edge_gates:
		grid.set_base_terrain(gate, &"stone_floor")
		grid.set_surface(gate, &"", -1)


func _compute_chunk_checksum(biome_id: StringName, grid: TacticalGrid, pois: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(String(biome_id))
	for tile: TileState in grid.cells:
		parts.append("%s|%s|%d" % [String(tile.base_terrain), String(tile.surface_state), tile.structural_hp])
	for poi_var: Variant in pois:
		if poi_var is Dictionary:
			var poi_d: Dictionary = poi_var as Dictionary
			parts.append("%s@%s" % [str(poi_d.get("id", "")), str(poi_d.get("entry_cell", Vector2i.ZERO))])
	return "\n".join(parts).sha256_text()
