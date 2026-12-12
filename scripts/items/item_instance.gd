class_name ItemInstance
extends RefCounted
## ItemInstance — static typed tiered loot instance (T1–T10+) with rune sockets & JSON roundtrip (P2-T1).

const MAX_BASE_DAMAGE: int = 3
const MAX_AFFIX_COUNT: int = 3
const VALID_RARITIES: Array[StringName] = [&"COMMON", &"UNCOMMON", &"RARE", &"RELIC", &"MYTHIC"]
const VALID_SLOTS: Array[StringName] = [&"weapon", &"offhand", &"cloak", &"trinket"]

var instance_id: String = ""
var base_item_id: StringName = &""
var base_id: StringName = &""
var name_key: StringName = &""
var desc_key: StringName = &""
var equip_slot: StringName = &"weapon"
var category: StringName = &"STAFF"
var tier: int = 1
var rarity: StringName = &"COMMON"
var base_damage: int = 1
var element: StringName = &"PHYSICAL"
var range_min: int = 1
var range_max: int = 1
var cooldown_turns: int = 0
var tactical_action: Dictionary = {}
var affix_ids: Array[StringName] = []
var affixes: Array[Dictionary] = []
var rune_socket_count: int = 0
var socketed_runes: Array[StringName] = []
var has_mythic_keystone_socket: bool = false
var mythic_keystone_id: StringName = &""
var unique_relic_rule: StringName = &""
var cosmetic_visual_id: StringName = &""
var tags: PackedStringArray = PackedStringArray()
var generated_seed: String = ""


static func compute_rune_socket_count(p_tier: int) -> int:
	if p_tier < 3:
		return 0
	if p_tier <= 6:
		return 1
	return 2


static func max_affixes_for_rarity(p_rarity: StringName) -> int:
	match p_rarity:
		&"COMMON":
			return 0
		&"UNCOMMON":
			return 1
		&"RARE", &"RELIC":
			return 2
		&"MYTHIC":
			return 3
	return 0


func get_spatial_verbs() -> Array[StringName]:
	var verbs: Array[StringName] = []
	var base_verb: String = str(tactical_action.get("verb", "")).strip_edges()
	if not base_verb.is_empty():
		verbs.append(StringName(base_verb))
	for af: Dictionary in affixes:
		var sm: Dictionary = af.get("spatial_modifier", {}) as Dictionary
		var mod_type: String = str(sm.get("modifier_type", "")).strip_edges()
		if not mod_type.is_empty():
			var mv: StringName = StringName(mod_type)
			if not verbs.has(mv):
				verbs.append(mv)
	return verbs


func can_socket_rune() -> bool:
	return socketed_runes.size() < rune_socket_count


func socket_rune(rune_id: StringName) -> bool:
	if not can_socket_rune() or rune_id == &"":
		return false
	socketed_runes.append(rune_id)
	return true


func validate() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	if base_item_id == &"":
		errors.append("ItemInstance.base_item_id must not be empty.")
	if not VALID_SLOTS.has(equip_slot):
		errors.append("Invalid equip_slot: %s" % String(equip_slot))
	if not VALID_RARITIES.has(rarity):
		errors.append("Invalid rarity: %s" % String(rarity))
	if tier < 1:
		errors.append("Tier must be >= 1, got %d" % tier)
	if base_damage < 0 or base_damage > MAX_BASE_DAMAGE:
		errors.append("base_damage=%d violates Anti-Stat-Bloat cap (0..%d)" % [base_damage, MAX_BASE_DAMAGE])
	if affix_ids.size() > MAX_AFFIX_COUNT:
		errors.append("affix_ids count=%d exceeds max %d" % [affix_ids.size(), MAX_AFFIX_COUNT])
	if socketed_runes.size() > rune_socket_count:
		errors.append("socketed_runes exceeds rune_socket_count")
	return errors


func to_dict() -> Dictionary:
	var str_affixes: Array[String] = []
	for aid: StringName in affix_ids:
		str_affixes.append(String(aid))
	var str_runes: Array[String] = []
	for rid: StringName in socketed_runes:
		str_runes.append(String(rid))
	var tag_list: Array[String] = []
	for t: String in tags:
		tag_list.append(t)
	return {
		"schema_version": 1,
		"instance_id": instance_id,
		"base_item_id": String(base_item_id),
		"base_id": String(base_id),
		"name_key": String(name_key),
		"desc_key": String(desc_key),
		"equip_slot": String(equip_slot),
		"category": String(category),
		"tier": tier,
		"rarity": String(rarity),
		"base_damage": base_damage,
		"element": String(element),
		"range_min": range_min,
		"range_max": range_max,
		"cooldown_turns": cooldown_turns,
		"tactical_action": CombatActorState._normalize_dict_numbers(tactical_action),
		"affix_ids": str_affixes,
		"affixes": _normalize_affix_array(affixes),
		"rune_socket_count": rune_socket_count,
		"socketed_runes": str_runes,
		"has_mythic_keystone_socket": has_mythic_keystone_socket,
		"mythic_keystone_id": String(mythic_keystone_id),
		"unique_relic_rule": String(unique_relic_rule),
		"cosmetic_visual_id": String(cosmetic_visual_id),
		"tags": tag_list,
		"generated_seed": generated_seed,
	}


static func from_dict(data: Dictionary) -> ItemInstance:
	var norm: Dictionary = CombatActorState._normalize_dict_numbers(data)
	var item: ItemInstance = ItemInstance.new()
	item.instance_id = str(norm.get("instance_id", ""))
	item.base_item_id = StringName(str(norm.get("base_item_id", norm.get("id", ""))))
	item.base_id = StringName(str(norm.get("base_id", "")))
	item.name_key = StringName(str(norm.get("name_key", "")))
	item.desc_key = StringName(str(norm.get("desc_key", "")))
	item.equip_slot = StringName(str(norm.get("equip_slot", "weapon")))
	item.category = StringName(str(norm.get("category", "STAFF")))
	item.tier = maxi(1, int(norm.get("tier", 1)))
	var raw_rarity: StringName = StringName(str(norm.get("rarity", "COMMON")).to_upper())
	item.rarity = raw_rarity if VALID_RARITIES.has(raw_rarity) else &"COMMON"
	item.base_damage = clampi(int(norm.get("base_damage", 1)), 0, MAX_BASE_DAMAGE)
	item.element = StringName(str(norm.get("element", "PHYSICAL")).to_upper())
	item.range_min = clampi(int(norm.get("range_min", 1)), 0, 6)
	item.range_max = clampi(int(norm.get("range_max", 1)), maxi(1, item.range_min), 6)
	item.cooldown_turns = clampi(int(norm.get("cooldown_turns", 0)), 0, 5)
	var raw_ta: Variant = norm.get("tactical_action", {})
	item.tactical_action = (raw_ta as Dictionary).duplicate(true) if raw_ta is Dictionary else {}
	item.rune_socket_count = clampi(int(norm.get("rune_socket_count", compute_rune_socket_count(item.tier))), 0, 2)
	item.has_mythic_keystone_socket = bool(norm.get("has_mythic_keystone_socket", item.tier >= 9 and item.rarity == &"MYTHIC"))
	item.mythic_keystone_id = StringName(str(norm.get("mythic_keystone_id", "")))
	item.unique_relic_rule = StringName(str(norm.get("unique_relic_rule", "")))
	item.cosmetic_visual_id = StringName(str(norm.get("cosmetic_visual_id", "")))
	item.generated_seed = str(norm.get("generated_seed", ""))
	for aid_v: Variant in norm.get("affix_ids", []) as Array:
		if item.affix_ids.size() < MAX_AFFIX_COUNT:
			item.affix_ids.append(StringName(str(aid_v)))
	for af_v: Variant in norm.get("affixes", []) as Array:
		if af_v is Dictionary and item.affixes.size() < MAX_AFFIX_COUNT:
			item.affixes.append(CombatActorState._normalize_dict_numbers(af_v as Dictionary))
	for rid_v: Variant in norm.get("socketed_runes", []) as Array:
		if item.socketed_runes.size() < item.rune_socket_count:
			item.socketed_runes.append(StringName(str(rid_v)))
	for t_v: Variant in norm.get("tags", []) as Array:
		item.tags.append(str(t_v))
	return item


static func _normalize_affix_array(src: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in src:
		out.append(CombatActorState._normalize_dict_numbers(entry))
	return out
