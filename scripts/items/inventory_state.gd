class_name InventoryState
extends RefCounted
## InventoryState — Resonance Rune catalog, Spatial-Verb comparison & inventory snapshot codec (P2-T2).

const RUNE_ORDER: Array[StringName] = [
	&"rune_gale",
	&"rune_ember",
	&"rune_frost",
	&"rune_arc",
	&"rune_phase",
]

const RUNE_DEFS: Dictionary = {
	&"rune_gale": {
		"id": &"rune_gale",
		"name_key": &"RUNE_GALE_NAME",
		"desc_key": &"RUNE_GALE_DESC",
		"element": &"WIND",
		"spatial_verb": &"GALE_PUSH",
	},
	&"rune_ember": {
		"id": &"rune_ember",
		"name_key": &"RUNE_EMBER_NAME",
		"desc_key": &"RUNE_EMBER_DESC",
		"element": &"FIRE",
		"spatial_verb": &"IGNITE_EMBER",
	},
	&"rune_frost": {
		"id": &"rune_frost",
		"name_key": &"RUNE_FROST_NAME",
		"desc_key": &"RUNE_FROST_DESC",
		"element": &"FROST",
		"spatial_verb": &"FREEZE_ICE",
	},
	&"rune_arc": {
		"id": &"rune_arc",
		"name_key": &"RUNE_ARC_NAME",
		"desc_key": &"RUNE_ARC_DESC",
		"element": &"LIGHTNING",
		"spatial_verb": &"CONDUCT_WATER",
	},
	&"rune_phase": {
		"id": &"rune_phase",
		"name_key": &"RUNE_PHASE_NAME",
		"desc_key": &"RUNE_PHASE_DESC",
		"element": &"ARCANE",
		"spatial_verb": &"PHASE_SWAP",
	},
}


static func get_rune_def(rune_id: StringName) -> Dictionary:
	if RUNE_DEFS.has(rune_id):
		return (RUNE_DEFS[rune_id] as Dictionary).duplicate(true)
	return {}


static func is_valid_rune(rune_id: StringName) -> bool:
	return RUNE_DEFS.has(rune_id)


static func collect_spatial_verbs(item: ItemInstance) -> Array[StringName]:
	var verbs: Array[StringName] = []
	if item == null:
		return verbs
	for base_verb: StringName in item.get_spatial_verbs():
		if base_verb != &"" and not verbs.has(base_verb):
			verbs.append(base_verb)
	for rune_id: StringName in item.socketed_runes:
		if RUNE_DEFS.has(rune_id):
			var r_def: Dictionary = RUNE_DEFS[rune_id] as Dictionary
			var r_verb: StringName = r_def.get("spatial_verb", &"") as StringName
			if r_verb != &"" and not verbs.has(r_verb):
				verbs.append(r_verb)
	return verbs


static func compute_compare_diff(candidate: ItemInstance, equipped: ItemInstance) -> Dictionary:
	var cand_verbs: Array[StringName] = collect_spatial_verbs(candidate)
	var eq_verbs: Array[StringName] = collect_spatial_verbs(equipped)
	var newly_unlocked: Array[StringName] = []
	var lost_verbs: Array[StringName] = []
	for v: StringName in cand_verbs:
		if not eq_verbs.has(v):
			newly_unlocked.append(v)
	for v: StringName in eq_verbs:
		if not cand_verbs.has(v):
			lost_verbs.append(v)

	var eq_dmg: int = equipped.base_damage if equipped != null else 0
	var eq_range: int = equipped.range_max if equipped != null else 0
	var eq_cd: int = equipped.cooldown_turns if equipped != null else 0
	var eq_sockets: int = equipped.rune_socket_count if equipped != null else 0
	var eq_elem: StringName = equipped.element if equipped != null else &""
	var empty_affixes: Array[StringName] = []
	var eq_affixes: Array[StringName] = equipped.affix_ids if equipped != null else empty_affixes

	var new_affixes: Array[StringName] = []
	if candidate != null:
		for aid: StringName in candidate.affix_ids:
			if not eq_affixes.has(aid):
				new_affixes.append(aid)

	return {
		"candidate_verbs": cand_verbs,
		"equipped_verbs": eq_verbs,
		"newly_unlocked_verbs": newly_unlocked,
		"lost_verbs": lost_verbs,
		"damage_delta": (candidate.base_damage if candidate != null else 0) - eq_dmg,
		"range_delta": (candidate.range_max if candidate != null else 0) - eq_range,
		"cooldown_delta": (candidate.cooldown_turns if candidate != null else 0) - eq_cd,
		"socket_delta": (candidate.rune_socket_count if candidate != null else 0) - eq_sockets,
		"element_changed": candidate != null and (equipped == null or candidate.element != eq_elem),
		"new_affix_ids": new_affixes,
	}


static func serialize_inventory(items: Array[ItemInstance], equipped: Dictionary, runes: Dictionary) -> Dictionary:
	var out_items: Array[Dictionary] = []
	for item: ItemInstance in items:
		if item != null:
			out_items.append(item.to_dict())
	var out_equipped: Dictionary = {}
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq_val: Variant = equipped.get(slot, null)
		if eq_val is ItemInstance:
			out_equipped[String(slot)] = (eq_val as ItemInstance).to_dict()
	var out_runes: Dictionary = {}
	for rk_v: Variant in runes.keys():
		var rk: StringName = StringName(str(rk_v))
		var cnt: int = int(runes.get(rk_v, 0))
		if rk != &"" and cnt > 0:
			out_runes[String(rk)] = cnt
	return {
		"inventory_items": out_items,
		"equipped_gear": out_equipped,
		"rune_counts": out_runes,
	}


static func deserialize_inventory(data: Dictionary) -> Dictionary:
	var items: Array[ItemInstance] = []
	var raw_items: Variant = data.get("inventory_items", [])
	if raw_items is Array:
		for entry: Variant in raw_items as Array:
			if entry is Dictionary:
				items.append(ItemInstance.from_dict(entry as Dictionary))

	var equipped: Dictionary = {}
	var raw_eq: Variant = data.get("equipped_gear", {})
	if raw_eq is Dictionary:
		var eq_dict: Dictionary = raw_eq as Dictionary
		for slot: StringName in ItemInstance.VALID_SLOTS:
			var slot_key: String = String(slot)
			if eq_dict.has(slot_key) and eq_dict[slot_key] is Dictionary:
				equipped[slot] = ItemInstance.from_dict(eq_dict[slot_key] as Dictionary)

	var runes: Dictionary = {}
	var raw_runes: Variant = data.get("rune_counts", {})
	if raw_runes is Dictionary:
		var r_dict: Dictionary = raw_runes as Dictionary
		for rk_v: Variant in r_dict.keys():
			var rk: StringName = StringName(str(rk_v))
			var cnt: int = maxi(0, int(r_dict.get(rk_v, 0)))
			if rk != &"" and cnt > 0:
				runes[rk] = cnt

	return {
		"inventory_items": items,
		"equipped_gear": equipped,
		"rune_counts": runes,
	}


static func find_item_index(items: Array[ItemInstance], instance_id: String) -> int:
	for i: int in range(items.size()):
		if items[i] != null and items[i].instance_id == instance_id:
			return i
	return -1


static func find_any_item(items: Array[ItemInstance], equipped: Dictionary, instance_id: String) -> ItemInstance:
	var idx: int = find_item_index(items, instance_id)
	if idx >= 0:
		return items[idx]
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq: Variant = equipped.get(slot, null)
		if eq is ItemInstance and (eq as ItemInstance).instance_id == instance_id:
			return eq as ItemInstance
	return null


static func equip_item(items: Array[ItemInstance], equipped: Dictionary, instance_id: String) -> StringName:
	var idx: int = find_item_index(items, instance_id)
	if idx < 0:
		return &""
	var candidate: ItemInstance = items[idx]
	var slot: StringName = candidate.equip_slot
	var prev: Variant = equipped.get(slot, null)
	items.remove_at(idx)
	if prev is ItemInstance:
		items.insert(idx, prev as ItemInstance)
	equipped[slot] = candidate
	return slot


static func write_snapshot_fields(snapshot: Dictionary, items: Array[ItemInstance], equipped: Dictionary, runes: Dictionary) -> void:
	var blob: Dictionary = serialize_inventory(items, equipped, runes)
	for key: String in ["inventory_items", "equipped_gear", "rune_counts"]:
		var val: Variant = blob.get(key)
		if (val is Array and not (val as Array).is_empty()) or (val is Dictionary and not (val as Dictionary).is_empty()):
			snapshot[key] = val


static func socket_rune(items: Array[ItemInstance], equipped: Dictionary, runes: Dictionary, instance_id: String, rune_id: StringName) -> bool:
	var cnt: int = maxi(0, int(runes.get(rune_id, 0)))
	if not is_valid_rune(rune_id) or cnt <= 0:
		return false
	var item: ItemInstance = find_any_item(items, equipped, instance_id)
	if item == null or item.tier < 3 or not item.can_socket_rune() or not item.socket_rune(rune_id):
		return false
	if cnt - 1 > 0:
		runes[rune_id] = cnt - 1
	else:
		runes.erase(rune_id)
	return true

