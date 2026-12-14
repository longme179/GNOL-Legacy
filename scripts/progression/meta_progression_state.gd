class_name MetaProgressionState
extends RefCounted
## MetaProgressionState — typed schema helpers for permanent meta-progression unlocks (P2-T5).

const SCHEMA_VERSION: int = 1
const GUILD_STATION_IDS: Array[String] = [
	"cartographers_astrolabe",
	"runesmith_workbench",
	"quartermasters_rack",
]
const ARRAY_FIELDS: Array[String] = [
	"donated_relic_ids",
	"unlocked_cosmetic_ids",
	"unlocked_dye_ids",
	"unlocked_hideout_expansions",
	"unlocked_title_keys",
]


static func ensure_defaults(meta: Dictionary) -> Dictionary:
	meta["schema_version"] = SCHEMA_VERSION
	for field: String in ARRAY_FIELDS:
		if not (meta.get(field, null) is Array):
			meta[field] = []
	if not (meta.get("mastery_counters", null) is Dictionary):
		meta["mastery_counters"] = {}
	if not (meta.get("mastery_claimed_milestones", null) is Dictionary):
		meta["mastery_claimed_milestones"] = {}
	if not (meta.get("guild_upgrades", null) is Dictionary):
		meta["guild_upgrades"] = {}
	var upgrades: Dictionary = meta["guild_upgrades"] as Dictionary
	for sid: String in GUILD_STATION_IDS:
		upgrades[sid] = clampi(int(upgrades.get(sid, 0)), 0, 3)
	if not (meta.get("boss_clear_counts", null) is Dictionary):
		meta["boss_clear_counts"] = {}
	if not (meta.get("drop_pity_counters", null) is Dictionary):
		meta["drop_pity_counters"] = {}
	if not (meta.get("bestiary_seen_ids", null) is Array):
		meta["bestiary_seen_ids"] = []
	if not (meta.get("banked_stash", null) is Array):
		meta["banked_stash"] = []
	meta["archive_shards"] = maxi(0, int(meta.get("archive_shards", 0)))
	meta["guild_gold"] = maxi(0, int(meta.get("guild_gold", 0)))
	meta["hideout_fame"] = maxi(0, int(meta.get("hideout_fame", 0)))
	TransmogProfile.ensure_in_meta(meta)
	GameSettings.ensure_in_meta(meta)
	ResonancePrestigeModifier.ensure_in_meta(meta)
	return meta


static func append_unique(arr: Array, value: String) -> bool:
	var clean: String = value.strip_edges()
	if clean.is_empty() or arr.has(clean):
		return false
	arr.append(clean)
	return true


static func add_fame(meta: Dictionary, delta: int) -> int:
	ensure_defaults(meta)
	var next_val: int = maxi(0, int(meta.get("hideout_fame", 0)) + maxi(0, delta))
	meta["hideout_fame"] = next_val
	return next_val


static func grant_reward(meta: Dictionary, reward_type: String, reward_id: String, fame_delta: int = 0) -> Dictionary:
	ensure_defaults(meta)
	var unlocked_new: bool = false
	var clean_id: String = reward_id.strip_edges()
	match reward_type:
		"COSMETIC":
			unlocked_new = append_unique(meta["unlocked_cosmetic_ids"] as Array, clean_id)
		"DYE_PALETTE":
			unlocked_new = append_unique(meta["unlocked_dye_ids"] as Array, clean_id)
		"HIDEOUT_EXPANSION", "FURNITURE":
			unlocked_new = append_unique(meta["unlocked_hideout_expansions"] as Array, clean_id)
		"TITLE_KEY":
			unlocked_new = append_unique(meta["unlocked_title_keys"] as Array, clean_id)
	var total_fame: int = add_fame(meta, fame_delta)
	return {
		"reward_type": reward_type,
		"reward_id": clean_id,
		"unlocked_new": unlocked_new,
		"fame_added": maxi(0, fame_delta),
		"total_fame": total_fame,
	}


static func increment_counter(meta: Dictionary, counter_key: String, amount: int = 1) -> int:
	ensure_defaults(meta)
	if counter_key.is_empty() or amount <= 0:
		return get_counter(meta, counter_key)
	var counters: Dictionary = meta["mastery_counters"] as Dictionary
	var next_val: int = maxi(0, int(counters.get(counter_key, 0))) + amount
	counters[counter_key] = next_val
	return next_val


static func get_counter(meta: Dictionary, counter_key: String) -> int:
	var counters: Variant = meta.get("mastery_counters", {})
	if not (counters is Dictionary):
		return 0
	return maxi(0, int((counters as Dictionary).get(counter_key, 0)))


static func is_milestone_claimed(meta: Dictionary, quest_id: String, tier_index: int) -> bool:
	var claimed_map: Variant = meta.get("mastery_claimed_milestones", {})
	if not (claimed_map is Dictionary):
		return false
	var raw_arr: Variant = (claimed_map as Dictionary).get(quest_id, [])
	if not (raw_arr is Array):
		return false
	for v: Variant in raw_arr as Array:
		if int(v) == tier_index:
			return true
	return false


static func mark_milestone_claimed(meta: Dictionary, quest_id: String, tier_index: int) -> void:
	ensure_defaults(meta)
	var claimed_map: Dictionary = meta["mastery_claimed_milestones"] as Dictionary
	if not (claimed_map.get(quest_id, null) is Array):
		claimed_map[quest_id] = []
	var arr: Array = claimed_map[quest_id] as Array
	if not is_milestone_claimed(meta, quest_id, tier_index):
		arr.append(tier_index)


static func serialize_meta(meta: Dictionary) -> Dictionary:
	ensure_defaults(meta)
	var out: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"hideout_fame": int(meta.get("hideout_fame", 0)),
		"archive_shards": int(meta.get("archive_shards", 0)),
		"guild_gold": int(meta.get("guild_gold", 0)),
	}
	for field: String in ARRAY_FIELDS:
		var copied: Array[String] = []
		for item: Variant in meta[field] as Array:
			copied.append(str(item))
		out[field] = copied
	var counters_out: Dictionary = {}
	var raw_counters: Dictionary = meta["mastery_counters"] as Dictionary
	for k: Variant in raw_counters.keys():
		counters_out[str(k)] = int(raw_counters[k])
	out["mastery_counters"] = counters_out
	var claimed_out: Dictionary = {}
	var raw_claimed: Dictionary = meta["mastery_claimed_milestones"] as Dictionary
	for qk: Variant in raw_claimed.keys():
		var tiers: Array[int] = []
		for tv: Variant in raw_claimed[qk] as Array:
			tiers.append(int(tv))
		claimed_out[str(qk)] = tiers
	out["mastery_claimed_milestones"] = claimed_out
	var upg_out: Dictionary = {}
	var raw_upg: Dictionary = meta["guild_upgrades"] as Dictionary
	for sid: String in GUILD_STATION_IDS:
		upg_out[sid] = clampi(int(raw_upg.get(sid, 0)), 0, 3)
	out["guild_upgrades"] = upg_out
	var stash_out: Array[Dictionary] = []
	for entry: Variant in meta.get("banked_stash", []) as Array:
		if entry is Dictionary:
			stash_out.append(CombatActorState._normalize_dict_numbers((entry as Dictionary).duplicate(true)))
	out["banked_stash"] = stash_out
	out["transmog_profile"] = TransmogProfile.serialize_from_meta(meta)
	out["settings"] = GameSettings.serialize_from_meta(meta)
	out["prestige"] = ResonancePrestigeModifier.serialize_from_meta(meta)
	return out


static func deserialize_meta(raw: Dictionary) -> Dictionary:
	var out: Dictionary = ensure_defaults({})
	if int(raw.get("schema_version", 0)) != SCHEMA_VERSION:
		return out
	out["hideout_fame"] = maxi(0, int(raw.get("hideout_fame", 0)))
	out["archive_shards"] = maxi(0, int(raw.get("archive_shards", 0)))
	out["guild_gold"] = maxi(0, int(raw.get("guild_gold", 0)))
	for field: String in ARRAY_FIELDS:
		var raw_arr: Variant = raw.get(field, [])
		if raw_arr is Array:
			for v: Variant in raw_arr as Array:
				append_unique(out[field] as Array, str(v))
	var raw_counters: Variant = raw.get("mastery_counters", {})
	if raw_counters is Dictionary:
		var c_dict: Dictionary = raw_counters as Dictionary
		for k: Variant in c_dict.keys():
			(out["mastery_counters"] as Dictionary)[str(k)] = maxi(0, int(c_dict[k]))
	var raw_claimed: Variant = raw.get("mastery_claimed_milestones", {})
	if raw_claimed is Dictionary:
		var m_dict: Dictionary = raw_claimed as Dictionary
		for qk: Variant in m_dict.keys():
			var tiers: Variant = m_dict[qk]
			if tiers is Array:
				for tv: Variant in tiers as Array:
					mark_milestone_claimed(out, str(qk), int(tv))
	var raw_upg: Variant = raw.get("guild_upgrades", {})
	if raw_upg is Dictionary:
		var u_dict: Dictionary = raw_upg as Dictionary
		for sid: String in GUILD_STATION_IDS:
			(out["guild_upgrades"] as Dictionary)[sid] = clampi(int(u_dict.get(sid, 0)), 0, 3)
	var raw_stash: Variant = raw.get("banked_stash", [])
	if raw_stash is Array:
		var stash_arr: Array = out["banked_stash"] as Array
		for s_entry: Variant in raw_stash as Array:
			if s_entry is Dictionary:
				stash_arr.append(CombatActorState._normalize_dict_numbers((s_entry as Dictionary).duplicate(true)))
	TransmogProfile.deserialize_into_meta(out, raw.get("transmog_profile", null))
	GameSettings.deserialize_into_meta(out, raw.get("settings", null))
	ResonancePrestigeModifier.deserialize_into_meta(out, raw.get("prestige", null))
	return out


static func sync_stash_to_meta(meta: Dictionary, stash: Array[ItemInstance]) -> void:
	ensure_defaults(meta)
	var out: Array[Dictionary] = []
	for item: ItemInstance in stash:
		if item != null: out.append(item.to_dict())
	meta["banked_stash"] = out

static func extract_stash_from_meta(meta: Dictionary) -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	var raw_stash: Variant = meta.get("banked_stash", [])
	if raw_stash is Array:
		for entry: Variant in raw_stash as Array:
			if entry is Dictionary: out.append(ItemInstance.from_dict(entry as Dictionary))
	return out

static func translate_key(th: Node, key: StringName, params: Dictionary = {}) -> String:
	if th != null and th.has_method("t"): return str(th.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)

static func format_reward_label(registry: ResourceRegistry, th: Node, reward_type: String, reward_id: String, fame: int) -> String:
	if reward_id.is_empty(): return translate_key(th, &"TOAST_FAME_ONLY", {"fame": fame})
	if reward_type == "COSMETIC" and registry != null:
		return translate_key(th, StringName(str(registry.get_cosmetic(reward_id).get("name_key", reward_id))))
	if reward_type == "DYE_PALETTE" and registry != null:
		return translate_key(th, StringName(str(registry.get_dye_palette(reward_id).get("name_key", reward_id))))
	if reward_type == "HIDEOUT_EXPANSION" or reward_type == "FURNITURE":
		return translate_key(th, StringName("HIDEOUT_EXP_" + reward_id.to_upper()))
	return translate_key(th, StringName(reward_id))

static func record_boss_clear(meta: Dictionary, boss_id: String) -> int:
	ensure_defaults(meta)
	var clears: Dictionary = meta["boss_clear_counts"] as Dictionary
	var next_count: int = maxi(0, int(clears.get(boss_id, 0))) + 1
	clears[boss_id] = next_count
	append_unique(meta["bestiary_seen_ids"] as Array, boss_id)
	return next_count
