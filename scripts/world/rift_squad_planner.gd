class_name RiftSquadPlanner
extends RefCounted
## RiftSquadPlanner — Tactical Threat Budget & horizontal Elite squad planner (P2-T4).

const MIN_ENEMY_HP: int = 2
const MAX_ENEMY_HP: int = 10
const MAX_ENEMY_ARMOR: int = 2
const FALLBACK_ENEMY_IDS: Array[String] = [
	"enemy_ruin_beetle",
	"enemy_conduit_wisp",
	"enemy_tether_hooker",
	"enemy_mortar_sentinel",
	"enemy_archive_golem",
	"enemy_rune_cantor",
]


static func compute_loot_tier_for_floor(floor_index: int) -> int:
	var f: int = maxi(1, floor_index)
	if f <= 3: return 1
	if f <= 5: return 2
	if f <= 10: return 3
	if f <= 15: return 4
	if f <= 22: return 5
	if f <= 30: return 6
	if f <= 40: return 7
	if f <= 50: return 8
	if f <= 58: return 9
	return 10


static func find_tier_config(tiers: Array, floor_index: int) -> Dictionary:
	var f: int = maxi(1, floor_index)
	var fallback: Dictionary = {}
	for t_var: Variant in tiers:
		if not (t_var is Dictionary): continue
		var td: Dictionary = t_var as Dictionary
		fallback = td
		if f >= int(td.get("floor_min", 1)) and f <= int(td.get("floor_max", 999)):
			return td
	return fallback


static func compute_threat_budget(tier_cfg: Dictionary, floor_index: int) -> int:
	var f: int = maxi(1, floor_index)
	var fmin: int = int(tier_cfg.get("floor_min", 1))
	return int(tier_cfg.get("threat_budget_base", 4)) + maxi(0, f - fmin) * int(tier_cfg.get("threat_budget_per_floor", 1))


static func select_hazard_combo(combos: Array, floor_index: int, world_stream: RandomNumberGenerator) -> Dictionary:
	var eligible: Array[Dictionary] = []
	var weights: Array[int] = []
	for c_var: Variant in combos:
		if not (c_var is Dictionary): continue
		var cd: Dictionary = c_var as Dictionary
		if int(cd.get("min_floor", 1)) <= floor_index:
			eligible.append(cd)
			weights.append(maxi(1, int(cd.get("threat_weight", 25))))
	if eligible.is_empty():
		for c_var: Variant in combos:
			if c_var is Dictionary:
				eligible.append(c_var as Dictionary)
				weights.append(10)
	if eligible.is_empty():
		return {"id": "combo_default", "i18n_name_key": "COMBO_DOMINO_COLONNADE_NAME", "i18n_desc_key": "COMBO_DOMINO_COLONNADE_DESC", "biome_id": "mossy_guildlands", "tile_density_bonus": 0, "base_terrains": ["moss_grass", "ruin_pillar", "shallow_water"], "surface_hazards": []}
	var idx: int = DeterministicRNG.pick_weighted_index(world_stream, weights)
	return (eligible[clampi(idx, 0, eligible.size() - 1)]).duplicate(true)


static func select_squad_synergy(
	synergies: Array,
	floor_index: int,
	hazard_id: String,
	budget: int,
	elite_chance_pct: int,
	combat_stream: RandomNumberGenerator
) -> Dictionary:
	var roll_elite: bool = combat_stream.randi_range(1, 100) <= clampi(elite_chance_pct, 0, 100)
	var pool: Array[Dictionary] = []
	var weights: Array[int] = []
	for s_var: Variant in synergies:
		if not (s_var is Dictionary): continue
		var sd: Dictionary = s_var as Dictionary
		if int(sd.get("min_floor", 1)) > floor_index or int(sd.get("threat_cost", 3)) > budget + 1:
			continue
		var is_elite: bool = bool(sd.get("is_elite", false))
		var w: int = 20 + (30 if is_elite == roll_elite else (40 if roll_elite and is_elite else 0))
		if (sd.get("preferred_hazards", []) as Array).has(hazard_id):
			w += 25
		pool.append(sd)
		weights.append(w)

	if pool.is_empty():
		for s_var: Variant in synergies:
			if s_var is Dictionary:
				pool.append(s_var as Dictionary)
				weights.append(10)
	if pool.is_empty():
		return {"id": "squad_skirmish_pair", "i18n_name_key": "SQUAD_SKIRMISH_PAIR_NAME", "i18n_desc_key": "SQUAD_SKIRMISH_PAIR_DESC", "threat_cost": 3, "is_elite": false, "roles": ["CHARGER", "WATER_ZAPPER"], "enemy_ids": ["enemy_ruin_beetle", "enemy_conduit_wisp"]}
	var idx: int = DeterministicRNG.pick_weighted_index(combat_stream, weights)
	return (pool[clampi(idx, 0, pool.size() - 1)]).duplicate(true)


static func plan_enemy_squad(
	grid: TacticalGrid,
	floor_index: int,
	budget: int,
	tier_cfg: Dictionary,
	synergy: Dictionary,
	enemies_by_id: Dictionary,
	combat_stream: RandomNumberGenerator,
	player_start: Vector2i,
	waypoint_cell: Vector2i
) -> Dictionary:
	var max_enemies: int = clampi(int(tier_cfg.get("max_enemies", 3)), 2, 6)
	var elite_chance: int = clampi(int(tier_cfg.get("elite_squad_chance_pct", 10)), 0, 100)
	var squad_is_elite: bool = bool(synergy.get("is_elite", false))
	var chosen_ids: Array[String] = []
	for eid_v: Variant in synergy.get("enemy_ids", []) as Array:
		if chosen_ids.size() < max_enemies:
			chosen_ids.append(str(eid_v))

	var spent: int = int(synergy.get("threat_cost", maxi(2, chosen_ids.size() * 2)))
	var available_ids: Array[String] = _sorted_enemy_ids(enemies_by_id)
	while chosen_ids.size() < max_enemies and spent + 2 <= budget and not available_ids.is_empty():
		var pick: String = available_ids[combat_stream.randi_range(0, available_ids.size() - 1)]
		chosen_ids.append(pick)
		spent += 2

	var occupied: Dictionary = {player_start: true}
	if waypoint_cell.x >= 0:
		occupied[waypoint_cell] = true
	var spawned: Array[Dictionary] = []
	var elite_count: int = 0

	for idx: int in range(chosen_ids.size()):
		var def_id: String = chosen_ids[idx]
		var edef: Dictionary = enemies_by_id.get(def_id, {}) as Dictionary
		var weight_str: String = str(edef.get("weight_class", "NORMAL")).to_lower()
		var is_flying: bool = weight_str == "flying"
		var is_elite: bool = (squad_is_elite and idx == 0) or (combat_stream.randi_range(1, 100) <= elite_chance)
		if is_elite:
			elite_count += 1
		var base_hp: int = int(edef.get("max_hp", 4))
		var hp_bonus: int = 1 if (is_elite and floor_index >= 12) else 0
		var clamped_hp: int = clampi(base_hp + hp_bonus, MIN_ENEMY_HP, MAX_ENEMY_HP)
		var base_armor: int = int(edef.get("armor", 0))
		var armor_val: int = clampi(base_armor + (1 if (is_elite and floor_index >= 20) else 0), 0, MAX_ENEMY_ARMOR)

		var spawn_cell: Vector2i = _pick_spawn_cell(grid, occupied, player_start, is_flying, combat_stream)
		occupied[spawn_cell] = true

		var tags: Array[String] = [def_id]
		for t_v: Variant in edef.get("tags", []) as Array:
			tags.append(str(t_v))
		if is_elite and not tags.has("ELITE"):
			tags.append("ELITE")

		spawned.append({
			"actor_id": "rift_f%d_e%d_%s" % [floor_index, idx + 1, def_id],
			"def_id": def_id,
			"archetype": str(edef.get("archetype", "CHARGER")),
			"cell": spawn_cell,
			"facing": _facing_toward(spawn_cell, player_start),
			"max_hp": clamped_hp,
			"armor": armor_val,
			"weight_class": weight_str,
			"tags": tags,
			"is_elite": is_elite,
			"initiative_rank": idx + 1,
		})

	return {
		"enemies": spawned,
		"budget_spent": spent,
		"elite_count": elite_count,
		"has_elite_combo": squad_is_elite or elite_count >= 2,
	}


static func _sorted_enemy_ids(enemies_by_id: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for k: Variant in enemies_by_id.keys():
		var ed: Variant = enemies_by_id[k]
		if ed is Dictionary and BossEncounterRules.is_boss_dict(ed as Dictionary):
			continue
		ids.append(str(k))
	ids.sort()
	return ids if not ids.is_empty() else FALLBACK_ENEMY_IDS.duplicate()


static func _pick_spawn_cell(
	grid: TacticalGrid,
	occupied: Dictionary,
	player_start: Vector2i,
	is_flying: bool,
	combat_stream: RandomNumberGenerator
) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for z: int in range(1, grid.height - 1):
		for x: int in range(4, grid.width - 1):
			var c: Vector2i = Vector2i(x, z)
			if occupied.has(c):
				continue
			if absi(c.x - player_start.x) + absi(c.y - player_start.y) < 3:
				continue
			var tile: TileState = grid.get_tile(c)
			if tile != null and tile.is_walkable(is_flying):
				candidates.append(c)
	if not candidates.is_empty():
		return candidates[combat_stream.randi_range(0, candidates.size() - 1)]
	for z: int in range(grid.height):
		for x: int in range(grid.width - 1, -1, -1):
			var c: Vector2i = Vector2i(x, z)
			if occupied.has(c):
				continue
			grid.set_base_terrain(c, &"stone_floor")
			grid.set_surface(c, &"", -1)
			return c
	return Vector2i(grid.width - 2, 5)


static func _facing_toward(from_cell: Vector2i, to_cell: Vector2i) -> Vector2i:
	var dx: int = to_cell.x - from_cell.x
	var dz: int = to_cell.y - from_cell.y
	if absi(dx) >= absi(dz):
		return GridCoords.DIR_EAST if dx > 0 else GridCoords.DIR_WEST
	return GridCoords.DIR_SOUTH if dz > 0 else GridCoords.DIR_NORTH
