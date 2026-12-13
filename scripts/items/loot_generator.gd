class_name LootGenerator
extends RefCounted
## LootGenerator — deterministic tiered loot generator (T1–T10+) enforcing Anti-Stat-Bloat Laws (P2-T1).

const ITEMS_CATALOG_PATH: String = "res://data/items/items_catalog.json"
const AFFIXES_CATALOG_PATH: String = "res://data/items/tactical_affixes.json"
const FORBIDDEN_BLOAT_KEYS: Array[String] = [
	"crit_chance", "crit_damage", "crit_pct", "evasion_pct", "dodge_chance", "damage_pct", "attack_pct"
]

var base_items: Array[Dictionary] = []
var items_by_id: Dictionary = {}
var affixes: Array[Dictionary] = []
var affixes_by_id: Dictionary = {}
var incompatible_tag_pairs: Array[Array] = []
var loaded: bool = false


func _init(auto_load: bool = true) -> void:
	if auto_load:
		load_catalogs()


func load_catalogs(items_path: String = ITEMS_CATALOG_PATH, affixes_path: String = AFFIXES_CATALOG_PATH) -> bool:
	base_items.clear()
	items_by_id.clear()
	affixes.clear()
	affixes_by_id.clear()
	incompatible_tag_pairs.clear()
	loaded = false

	var item_doc: Dictionary = _read_json_doc(items_path)
	var affix_doc: Dictionary = _read_json_doc(affixes_path)
	if item_doc.is_empty() or affix_doc.is_empty():
		return false

	for raw_item: Variant in item_doc.get("items", []) as Array:
		if raw_item is Dictionary:
			var item_d: Dictionary = CombatActorState._normalize_dict_numbers(raw_item as Dictionary)
			var item_id: String = str(item_d.get("id", ""))
			if not item_id.is_empty() and not has_percentage_bloat(item_d):
				item_d["base_damage"] = clampi(int(item_d.get("base_damage", 0)), 0, ItemInstance.MAX_BASE_DAMAGE)
				base_items.append(item_d)
				items_by_id[item_id] = item_d

	for raw_pair: Variant in affix_doc.get("incompatible_tag_pairs", []) as Array:
		if raw_pair is Array and (raw_pair as Array).size() >= 2:
			var pair: Array = raw_pair as Array
			incompatible_tag_pairs.append([str(pair[0]), str(pair[1])])

	for raw_affix: Variant in affix_doc.get("affixes", []) as Array:
		if raw_affix is Dictionary:
			var af_d: Dictionary = CombatActorState._normalize_dict_numbers(raw_affix as Dictionary)
			var af_id: String = str(af_d.get("id", ""))
			if not af_id.is_empty() and not has_percentage_bloat(af_d):
				affixes.append(af_d)
				affixes_by_id[af_id] = af_d

	loaded = not base_items.is_empty() and not affixes.is_empty()
	return loaded


func generate_item(
	rng: DeterministicRNG,
	tier: int,
	forced_rarity: StringName = &"",
	forced_slot: StringName = &"",
	forced_base_id: StringName = &"",
	prestige_heat: int = 0
) -> ItemInstance:
	if not loaded:
		load_catalogs()
	var effective_rng: DeterministicRNG = rng if rng != null else DeterministicRNG.new()
	var eff_tier: int = maxi(1, tier)
	var stream_tag: int = DeterministicRNG.fnv1a_32("%s:%d:%s" % [effective_rng.master_seed_text, eff_tier, str(effective_rng.loot_stream.state)])
	var base_def: Dictionary = _pick_base_item(effective_rng, eff_tier, forced_slot, forced_base_id)
	var final_rarity: StringName = forced_rarity if ItemInstance.VALID_RARITIES.has(forced_rarity) else roll_rarity_for_tier(effective_rng, eff_tier, prestige_heat)

	var inst: ItemInstance = ItemInstance.new()
	inst.instance_id = "inst_%s_t%d_%08x" % [str(base_def.get("id", "item")), eff_tier, stream_tag]
	inst.base_item_id = StringName(str(base_def.get("id", "")))
	inst.base_id = StringName(str(base_def.get("base_id", "")))
	inst.name_key = StringName(str(base_def.get("name_key", "")))
	inst.desc_key = StringName(str(base_def.get("desc_key", "")))
	inst.equip_slot = StringName(str(base_def.get("equip_slot", "weapon")))
	inst.category = StringName(str(base_def.get("category", "STAFF")))
	inst.tier = eff_tier
	inst.rarity = final_rarity
	inst.base_damage = clampi(int(base_def.get("base_damage", 1)), 0, ItemInstance.MAX_BASE_DAMAGE)
	inst.element = StringName(str(base_def.get("element", "PHYSICAL")))
	inst.range_min = clampi(int(base_def.get("range_min", 1)), 0, 6)
	inst.range_max = clampi(int(base_def.get("range_max", 1)), maxi(1, inst.range_min), 6)
	var raw_cd: int = clampi(int(base_def.get("cooldown_turns", 0)), 0, 5)
	if eff_tier >= 9 and (final_rarity == &"RELIC" or final_rarity == &"MYTHIC") and raw_cd >= 3:
		raw_cd = maxi(2, raw_cd - 1)
	inst.cooldown_turns = raw_cd
	var ta_raw: Variant = base_def.get("tactical_action", {})
	inst.tactical_action = (ta_raw as Dictionary).duplicate(true) if ta_raw is Dictionary else {}
	inst.cosmetic_visual_id = StringName(str(base_def.get("cosmetic_visual_id", "")))
	inst.rune_socket_count = ItemInstance.compute_rune_socket_count(eff_tier)
	inst.has_mythic_keystone_socket = eff_tier >= 9 and final_rarity == &"MYTHIC"
	inst.generated_seed = effective_rng.master_seed_text
	for t_var: Variant in base_def.get("tags", []) as Array:
		inst.tags.append(str(t_var))
	if final_rarity == &"RELIC" or final_rarity == &"MYTHIC":
		inst.unique_relic_rule = StringName("RELIC_PEDESTAL_" + String(inst.base_id).to_upper())

	var target_affix_count: int = mini(ItemInstance.MAX_AFFIX_COUNT, ItemInstance.max_affixes_for_rarity(final_rarity))
	_roll_compatible_affixes(inst, base_def, effective_rng, target_affix_count)
	return inst


static func roll_rarity_for_tier(rng: DeterministicRNG, tier: int, prestige_heat: int = 0) -> StringName:
	var table: Array[StringName] = [&"COMMON", &"UNCOMMON", &"RARE", &"RELIC", &"MYTHIC"]
	var weights: Array[int] = [60, 35, 5, 0, 0]
	if tier >= 3 and tier <= 4:
		weights = [25, 45, 25, 5, 0]
	elif tier >= 5 and tier <= 6:
		weights = [10, 30, 40, 15, 5]
	elif tier >= 7 and tier <= 8:
		weights = [0, 15, 45, 25, 15]
	elif tier >= 9:
		weights = [0, 0, 30, 35, 35]
	if prestige_heat > 0:
		weights[4] += ResonancePrestigeModifier.get_mythic_weight_bonus(prestige_heat)
	var idx: int = DeterministicRNG.pick_weighted_index(rng.loot_stream, weights)
	return table[clampi(idx, 0, table.size() - 1)]


static func has_percentage_bloat(record: Dictionary) -> bool:
	for k: Variant in record.keys():
		var ks: String = str(k).to_lower()
		if FORBIDDEN_BLOAT_KEYS.has(ks):
			return true
		var val: Variant = record[k]
		if val is String and (val as String).contains("%"):
			return true
		if val is Dictionary and has_percentage_bloat(val as Dictionary):
			return true
	return false


static func are_affixes_compatible(affix_a: Dictionary, affix_b: Dictionary, tag_pairs: Array[Array]) -> bool:
	var id_a: String = str(affix_a.get("id", ""))
	var id_b: String = str(affix_b.get("id", ""))
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return false
	for c_a: Variant in affix_a.get("conflicts_with", []) as Array:
		if str(c_a) == id_b:
			return false
	for c_b: Variant in affix_b.get("conflicts_with", []) as Array:
		if str(c_b) == id_a:
			return false
	var tags_a: Array = affix_a.get("tags", []) as Array
	var tags_b: Array = affix_b.get("tags", []) as Array
	return not _tags_conflict(tags_a, tags_b, tag_pairs)


static func tags_conflict(tags_a: Array, tags_b: Array, tag_pairs: Array[Array]) -> bool:
	return _tags_conflict(tags_a, tags_b, tag_pairs)


static func _tags_conflict(tags_a: Array, tags_b: Array, tag_pairs: Array[Array]) -> bool:
	for ta_v: Variant in tags_a:
		var ta: String = str(ta_v)
		for tb_v: Variant in tags_b:
			var tb: String = str(tb_v)
			for pair: Array in tag_pairs:
				if (pair[0] == ta and pair[1] == tb) or (pair[0] == tb and pair[1] == ta):
					return true
	return false


func _pick_base_item(rng: DeterministicRNG, tier: int, forced_slot: StringName, forced_base_id: StringName) -> Dictionary:
	if forced_base_id != &"" and items_by_id.has(String(forced_base_id)):
		return items_by_id[String(forced_base_id)] as Dictionary
	var candidates: Array[Dictionary] = []
	for item_d: Dictionary in base_items:
		if forced_slot != &"" and StringName(str(item_d.get("equip_slot", ""))) != forced_slot:
			continue
		if int(item_d.get("min_tier", 1)) <= tier:
			candidates.append(item_d)
	if candidates.is_empty():
		for item_d: Dictionary in base_items:
			if forced_slot == &"" or StringName(str(item_d.get("equip_slot", ""))) == forced_slot:
				candidates.append(item_d)
	if candidates.is_empty():
		candidates = base_items
	var weights: Array[int] = []
	for _c: Dictionary in candidates:
		weights.append(10)
	var picked_idx: int = DeterministicRNG.pick_weighted_index(rng.loot_stream, weights)
	return candidates[clampi(picked_idx, 0, candidates.size() - 1)]


func _roll_compatible_affixes(inst: ItemInstance, base_def: Dictionary, rng: DeterministicRNG, count: int) -> void:
	if count <= 0:
		return
	var base_tags: Array = base_def.get("tags", []) as Array
	for _slot_idx: int in range(count):
		var pool: Array[Dictionary] = []
		var weights: Array[int] = []
		for af: Dictionary in affixes:
			if not _is_affix_eligible(af, inst, base_tags):
				continue
			pool.append(af)
			weights.append(maxi(1, int(af.get("rarity_weight", 10))))
		if pool.is_empty():
			break
		var pick_idx: int = DeterministicRNG.pick_weighted_index(rng.loot_stream, weights)
		var chosen: Dictionary = pool[clampi(pick_idx, 0, pool.size() - 1)]
		inst.affix_ids.append(StringName(str(chosen.get("id", ""))))
		inst.affixes.append(chosen.duplicate(true))


func _is_affix_eligible(candidate: Dictionary, inst: ItemInstance, base_tags: Array) -> bool:
	if int(candidate.get("min_tier", 1)) > inst.tier:
		return false
	var allowed: Array = candidate.get("allowed_categories", []) as Array
	if not allowed.is_empty() and not allowed.has(String(inst.category)):
		return false
	var cand_id: StringName = StringName(str(candidate.get("id", "")))
	if inst.affix_ids.has(cand_id):
		return false
	if _tags_conflict(base_tags, candidate.get("tags", []) as Array, incompatible_tag_pairs):
		return false
	for existing: Dictionary in inst.affixes:
		if not are_affixes_compatible(existing, candidate, incompatible_tag_pairs):
			return false
	return true


func _read_json_doc(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("LootGenerator: missing file %s" % path)
		return {}
	var raw: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		push_warning("LootGenerator: invalid JSON root in %s" % path)
		return {}
	var doc: Dictionary = parsed as Dictionary
	if int(doc.get("schema_version", -1)) != 1:
		push_warning("LootGenerator: invalid schema_version in %s" % path)
		return {}
	return doc
