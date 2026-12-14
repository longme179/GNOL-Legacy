class_name LootDropTables
extends RefCounted
## LootDropTables — Biome & Rift-tier weighted drop table loader and selector (P4-T6).

const DROP_TABLES_PATH: String = "res://data/items/drop_tables.json"


static func load_tables_dict(path: String = DROP_TABLES_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"biome_pools": {}, "rift_tier_bands": []}
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return {"biome_pools": {}, "rift_tier_bands": []}
	var doc: Dictionary = parsed as Dictionary
	if int(doc.get("schema_version", -1)) != 1:
		return {"biome_pools": {}, "rift_tier_bands": []}
	var pools_by_biome: Dictionary = {}
	for raw_pool: Variant in doc.get("biome_pools", []) as Array:
		if raw_pool is Dictionary:
			var pool: Dictionary = CombatActorState._normalize_dict_numbers((raw_pool as Dictionary).duplicate(true))
			var bid: String = str(pool.get("biome_id", "")).strip_edges()
			if not bid.is_empty():
				pools_by_biome[bid] = pool
	var bands: Array[Dictionary] = []
	for raw_band: Variant in doc.get("rift_tier_bands", []) as Array:
		if raw_band is Dictionary:
			bands.append(CombatActorState._normalize_dict_numbers((raw_band as Dictionary).duplicate(true)))
	return {"biome_pools": pools_by_biome, "rift_tier_bands": bands}


static func load_into_registry(registry: ResourceRegistry, path: String = DROP_TABLES_PATH) -> bool:
	if registry == null:
		return false
	var data: Dictionary = load_tables_dict(path)
	registry.drop_tables_by_biome = (data.get("biome_pools", {}) as Dictionary).duplicate(true)
	registry.rift_drop_bands.clear()
	for band: Variant in data.get("rift_tier_bands", []) as Array:
		if band is Dictionary:
			registry.rift_drop_bands.append((band as Dictionary).duplicate(true))
	return not registry.drop_tables_by_biome.is_empty() and not registry.rift_drop_bands.is_empty()


static func pick_weighted_item(
	base_items: Array[Dictionary],
	drop_tables_by_biome: Dictionary,
	rng: DeterministicRNG,
	tier: int,
	forced_slot: StringName,
	biome_id: StringName
) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var weights: Array[int] = []
	var biome_str: String = String(biome_id).strip_edges()
	if not biome_str.is_empty() and drop_tables_by_biome.has(biome_str):
		var pool: Dictionary = drop_tables_by_biome[biome_str] as Dictionary
		var weight_map: Dictionary = {}
		for entry_v: Variant in pool.get("weighted_items", []) as Array:
			if entry_v is Dictionary:
				var ed: Dictionary = entry_v as Dictionary
				weight_map[str(ed.get("item_id", ""))] = maxi(1, int(ed.get("weight", 10)))
		for item_d: Dictionary in base_items:
			var iid: String = str(item_d.get("id", ""))
			if not weight_map.has(iid):
				continue
			if forced_slot != &"" and StringName(str(item_d.get("equip_slot", ""))) != forced_slot:
				continue
			if int(item_d.get("min_tier", 1)) <= tier:
				candidates.append(item_d)
				weights.append(int(weight_map[iid]))
	if candidates.is_empty():
		for item_d: Dictionary in base_items:
			if forced_slot != &"" and StringName(str(item_d.get("equip_slot", ""))) != forced_slot:
				continue
			if int(item_d.get("min_tier", 1)) <= tier:
				candidates.append(item_d)
				weights.append(10)
	if candidates.is_empty():
		for item_d: Dictionary in base_items:
			if forced_slot == &"" or StringName(str(item_d.get("equip_slot", ""))) == forced_slot:
				candidates.append(item_d)
				weights.append(10)
	if candidates.is_empty():
		candidates = base_items
		for _c: Dictionary in candidates:
			weights.append(10)
	var picked_idx: int = DeterministicRNG.pick_weighted_index(rng.loot_stream, weights)
	return candidates[clampi(picked_idx, 0, candidates.size() - 1)]


static func enforce_rarity_floor(registry: ResourceRegistry, floor_number: int, rolled_rarity: StringName) -> StringName:
	var bands: Array = registry.rift_drop_bands if registry != null and not registry.rift_drop_bands.is_empty() else (load_tables_dict().get("rift_tier_bands", []) as Array)
	var safe_floor: int = maxi(1, floor_number)
	var matched_band: Dictionary = {}
	var fallback_band: Dictionary = {}
	var best_fmin: int = -1
	for band_v: Variant in bands:
		if not (band_v is Dictionary):
			continue
		var band: Dictionary = band_v as Dictionary
		var fmin: int = int(band.get("floor_min", 1))
		var fmax: int = int(band.get("floor_max", 999))
		if safe_floor >= fmin and fmin >= best_fmin:
			best_fmin = fmin
			fallback_band = band
		if safe_floor >= fmin and safe_floor <= fmax:
			matched_band = band
			break
	if matched_band.is_empty():
		matched_band = fallback_band
	var floor_name: StringName = StringName(str(matched_band.get("guaranteed_rarity_floor", "COMMON")).strip_edges().to_upper())
	var floor_idx: int = maxi(0, ItemInstance.VALID_RARITIES.find(floor_name))
	var rolled_norm: StringName = StringName(String(rolled_rarity).strip_edges().to_upper())
	var rolled_idx: int = ItemInstance.VALID_RARITIES.find(rolled_norm)
	if rolled_idx < 0:
		return ItemInstance.VALID_RARITIES[floor_idx]
	return ItemInstance.VALID_RARITIES[maxi(rolled_idx, floor_idx)]
