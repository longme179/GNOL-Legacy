class_name RunesmithTransferLogic
extends RefCounted
## RunesmithTransferLogic — static affix extraction, compatibility & craftable item helpers (P2-T6).


static func collect_craftable_items(gs: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if gs == null:
		return out
	var seen: Dictionary = {}
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq: ItemInstance = gs.call("get_equipped_item", slot) as ItemInstance
		if eq != null and not seen.has(eq.instance_id):
			seen[eq.instance_id] = true
			out.append({"item": eq, "source": "equipped"})
	for it_v: Variant in gs.get("inventory_items") as Array:
		var it: ItemInstance = it_v as ItemInstance
		if it != null and not seen.has(it.instance_id):
			seen[it.instance_id] = true
			out.append({"item": it, "source": "inventory"})
	for st_v: Variant in gs.get("banked_loot_stash") as Array:
		var st: ItemInstance = st_v as ItemInstance
		if st != null and not seen.has(st.instance_id):
			seen[st.instance_id] = true
			out.append({"item": st, "source": "stash"})
	return out


static func can_transfer_affix(
	donor: ItemInstance,
	affix_index: int,
	target: ItemInstance,
	tag_pairs: Array[Array],
	shard_cost: int,
	available_shards: int,
	check_shards: bool = true
) -> Dictionary:
	if donor == null or target == null or donor == target or donor.instance_id == target.instance_id:
		return {"ok": false, "reason": "RUNESMITH_ERR_INVALID_PAIR"}
	if affix_index < 0 or affix_index >= donor.affixes.size():
		return {"ok": false, "reason": "RUNESMITH_ERR_NO_AFFIX"}
	if donor.equip_slot != target.equip_slot:
		return {"ok": false, "reason": "RUNESMITH_ERR_SLOT_MISMATCH"}
	var af_dict: Dictionary = donor.affixes[affix_index]
	var af_id: StringName = StringName(str(af_dict.get("id", "")))
	var allowed: Array = af_dict.get("allowed_categories", []) as Array
	if not allowed.is_empty() and not allowed.has(String(target.category)):
		return {"ok": false, "reason": "RUNESMITH_ERR_CATEGORY_MISMATCH"}
	if target.affix_ids.size() >= ItemInstance.MAX_AFFIX_COUNT:
		return {"ok": false, "reason": "RUNESMITH_ERR_MAX_AFFIXES"}
	if target.affix_ids.has(af_id):
		return {"ok": false, "reason": "RUNESMITH_ERR_DUPLICATE_AFFIX"}
	var target_tags: Array = []
	for t: String in target.tags:
		target_tags.append(t)
	if LootGenerator.tags_conflict(target_tags, af_dict.get("tags", []) as Array, tag_pairs):
		return {"ok": false, "reason": "RUNESMITH_ERR_TAG_CONFLICT"}
	for existing: Dictionary in target.affixes:
		if not LootGenerator.are_affixes_compatible(existing, af_dict, tag_pairs):
			return {"ok": false, "reason": "RUNESMITH_ERR_AFFIX_CONFLICT"}
	if check_shards and available_shards < shard_cost:
		return {"ok": false, "reason": "RUNESMITH_ERR_NEED_SHARDS", "cost_shards": shard_cost}
	return {"ok": true, "reason": "", "affix_id": String(af_id), "cost_shards": shard_cost}


static func execute_transfer(
	donor: ItemInstance,
	affix_index: int,
	target: ItemInstance,
	meta: Dictionary,
	tag_pairs: Array[Array],
	shard_cost: int
) -> Dictionary:
	var avail: int = maxi(0, int(meta.get("archive_shards", 0)))
	var check: Dictionary = can_transfer_affix(donor, affix_index, target, tag_pairs, shard_cost, avail, true)
	if not bool(check.get("ok", false)):
		return check
	var extracted: Dictionary = donor.affixes[affix_index].duplicate(true)
	var af_id: StringName = StringName(str(extracted.get("id", "")))
	donor.affixes.remove_at(affix_index)
	if affix_index < donor.affix_ids.size():
		donor.affix_ids.remove_at(affix_index)
	target.affix_ids.append(af_id)
	target.affixes.append(extracted)
	meta["archive_shards"] = maxi(0, avail - shard_cost)
	return {"ok": true, "affix_id": String(af_id), "cost_shards": shard_cost, "donor_id": donor.instance_id, "target_id": target.instance_id}


static func erase_pending_loot_by_id(gs: Node, instance_id: String) -> void:
	if gs == null or instance_id.is_empty():
		return
	_erase_by_id(gs.get("rift_pending_loot"), instance_id)


static func is_item_equipped(gs: Node, item: ItemInstance) -> bool:
	if gs == null or item == null:
		return false
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq: ItemInstance = gs.call("get_equipped_item", slot) as ItemInstance
		if eq != null and (eq == item or (not item.instance_id.is_empty() and eq.instance_id == item.instance_id)):
			return true
	return false


static func erase_item_from_all_lists(gs: Node, item: ItemInstance) -> Dictionary:
	if gs == null or item == null:
		return {"removed": false, "run_modified": false, "stash_modified": false}
	var inv_rm: bool = _erase_by_id_or_ref(gs.get("inventory_items"), item)
	var pend_rm: bool = _erase_by_id_or_ref(gs.get("rift_pending_loot"), item)
	var stash_rm: bool = _erase_by_id_or_ref(gs.get("banked_loot_stash"), item)
	return {
		"removed": inv_rm or pend_rm or stash_rm,
		"run_modified": inv_rm or pend_rm,
		"stash_modified": stash_rm,
	}


static func on_inventory_item_dropped(gs: Node, instance_id: String) -> void:
	erase_pending_loot_by_id(gs, instance_id)
	if gs != null and gs.is_inside_tree():
		var sm: Node = gs.get_node_or_null("/root/SaveManager")
		if sm != null and sm.has_method("has_snapshot") and bool(sm.call("has_snapshot")) and sm.has_method("autosave_turn_snapshot"):
			sm.call("autosave_turn_snapshot")


static func salvage_from_game_state(gs: Node, item: ItemInstance) -> bool:
	if item == null or gs == null or is_item_equipped(gs, item):
		return false
	var res: Dictionary = erase_item_from_all_lists(gs, item)
	return bool(res.get("removed", false))


static func sync_twin_item_copies(gs: Node, source_item: ItemInstance) -> bool:
	if gs == null or source_item == null or source_item.instance_id.is_empty():
		return false
	_sync_item_list(gs.get("inventory_items"), source_item)
	_sync_item_list(gs.get("rift_pending_loot"), source_item)
	if gs.has_method("get_equipped_item"):
		for slot: StringName in ItemInstance.VALID_SLOTS:
			var eq: ItemInstance = gs.call("get_equipped_item", slot) as ItemInstance
			if eq != null and eq != source_item and eq.instance_id == source_item.instance_id:
				_copy_mutable_item_state(eq, source_item)
	return _sync_item_list(gs.get("banked_loot_stash"), source_item)


static func on_rune_socketed(gs: Node, instance_id: String) -> void:
	if gs == null or instance_id.is_empty() or not gs.has_method("find_any_item"):
		return
	var item: ItemInstance = gs.call("find_any_item", instance_id) as ItemInstance
	var stash_updated: bool = sync_twin_item_copies(gs, item)
	if gs.is_inside_tree():
		var sm: Node = gs.get_node_or_null("/root/SaveManager")
		if sm != null:
			if stash_updated and sm.has_method("save_meta_progression"):
				sm.call("save_meta_progression")
			if sm.has_method("has_snapshot") and bool(sm.call("has_snapshot")) and sm.has_method("autosave_turn_snapshot"):
				sm.call("autosave_turn_snapshot")


static func _sync_item_list(arr_v: Variant, source_item: ItemInstance) -> bool:
	if not (arr_v is Array) or source_item == null:
		return false
	var updated: bool = false
	for entry: Variant in arr_v as Array:
		var twin: ItemInstance = entry as ItemInstance
		if twin != null and twin != source_item and twin.instance_id == source_item.instance_id:
			_copy_mutable_item_state(twin, source_item)
			updated = true
	return updated


static func _copy_mutable_item_state(dst: ItemInstance, src: ItemInstance) -> void:
	dst.affix_ids = src.affix_ids.duplicate()
	var copied_affixes: Array[Dictionary] = []
	for af: Dictionary in src.affixes:
		copied_affixes.append(af.duplicate(true))
	dst.affixes = copied_affixes
	dst.rune_socket_count = src.rune_socket_count
	dst.socketed_runes = src.socketed_runes.duplicate()
	dst.mythic_keystone_id = src.mythic_keystone_id


static func _erase_by_id(arr_v: Variant, instance_id: String) -> bool:
	if not (arr_v is Array) or instance_id.is_empty():
		return false
	var arr: Array = arr_v as Array
	var removed: bool = false
	for i: int in range(arr.size() - 1, -1, -1):
		var it: ItemInstance = arr[i] as ItemInstance
		if it != null and it.instance_id == instance_id:
			arr.remove_at(i)
			removed = true
	return removed


static func _erase_by_id_or_ref(arr_v: Variant, item: ItemInstance) -> bool:
	if not (arr_v is Array) or item == null:
		return false
	var arr: Array = arr_v as Array
	var removed: bool = false
	for i: int in range(arr.size() - 1, -1, -1):
		var it: ItemInstance = arr[i] as ItemInstance
		if it != null and (it == item or (not item.instance_id.is_empty() and it.instance_id == item.instance_id)):
			arr.remove_at(i)
			removed = true
	return removed
