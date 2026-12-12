class_name RelicArchiveManager
extends RefCounted
## RelicArchiveManager — relic catalog, donation from inventory/stash & immediate meta persistence (P2-T5).

var registry: ResourceRegistry = null
var relics_by_id: Dictionary = {}
var relic_order: Array[String] = []
var _gs: Node = null
var _sm: Node = null
var _bus: Node = null
var _th: Node = null


func _init(p_registry: ResourceRegistry = null) -> void:
	load_catalog(p_registry)


func bind_context(gs: Node, sm: Node, bus: Node, th: Node = null) -> void:
	_gs = gs
	_sm = sm
	_bus = bus
	_th = th


func load_catalog(p_registry: ResourceRegistry = null) -> bool:
	registry = p_registry if p_registry != null else ResourceRegistry.new()
	if registry.relics_by_id.is_empty() or registry.cosmetics_by_id.is_empty():
		registry.load_all()
	relics_by_id = registry.relics_by_id.duplicate(true)
	relic_order = registry.relic_order.duplicate()
	return not relic_order.is_empty()


func get_all_relics() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rid: String in relic_order:
		if relics_by_id.has(rid):
			out.append((relics_by_id[rid] as Dictionary).duplicate(true))
	return out


func get_relic_entry(relic_id: String) -> Dictionary:
	return (relics_by_id.get(relic_id, {}) as Dictionary).duplicate(true)


func get_meta_dict(gs_override: Node = null) -> Dictionary:
	var gs: Node = gs_override if gs_override != null else _gs
	if gs == null:
		return MetaProgressionState.ensure_defaults({})
	var meta: Variant = gs.get("meta_progression")
	if meta is Dictionary:
		return MetaProgressionState.ensure_defaults(meta as Dictionary)
	var fresh: Dictionary = MetaProgressionState.ensure_defaults({})
	gs.set("meta_progression", fresh)
	return fresh


func is_relic_donated(relic_id: String, gs_override: Node = null) -> bool:
	var meta: Dictionary = get_meta_dict(gs_override)
	return (meta.get("donated_relic_ids", []) as Array).has(relic_id)


func get_donated_count(gs_override: Node = null) -> int:
	var meta: Dictionary = get_meta_dict(gs_override)
	return (meta.get("donated_relic_ids", []) as Array).size()


func item_matches_relic(item: ItemInstance, entry: Dictionary) -> bool:
	if item == null or entry.is_empty():
		return false
	var target_item: String = str(entry.get("item_id", ""))
	var target_base: String = str(entry.get("base_id", ""))
	var min_tier: int = maxi(1, int(entry.get("min_tier", 1)))
	if item.tier < min_tier:
		return false
	if not target_item.is_empty() and String(item.base_item_id) == target_item:
		return true
	if not target_base.is_empty() and String(item.base_id) == target_base:
		return true
	return String(item.unique_relic_rule) == str(entry.get("id", ""))


func find_matching_relic_for_item(item: ItemInstance) -> Dictionary:
	for rid: String in relic_order:
		var entry: Dictionary = relics_by_id.get(rid, {}) as Dictionary
		if item_matches_relic(item, entry):
			return entry.duplicate(true)
	return {}


func find_donatable_item_for_relic(relic_id: String, gs_override: Node = null) -> Dictionary:
	var gs: Node = gs_override if gs_override != null else _gs
	var entry: Dictionary = relics_by_id.get(relic_id, {}) as Dictionary
	if gs == null or entry.is_empty():
		return {}
	var inv: Variant = gs.get("inventory_items")
	if inv is Array:
		var inv_arr: Array = inv as Array
		for i: int in range(inv_arr.size()):
			var it: ItemInstance = inv_arr[i] as ItemInstance
			if item_matches_relic(it, entry) and not RunesmithTransferLogic.is_item_equipped(gs, it):
				return {"item": it, "source": "inventory", "index": i}
	var stash: Variant = gs.get("banked_loot_stash")
	if stash is Array:
		var stash_arr: Array = stash as Array
		for j: int in range(stash_arr.size()):
			var st: ItemInstance = stash_arr[j] as ItemInstance
			if item_matches_relic(st, entry) and not RunesmithTransferLogic.is_item_equipped(gs, st):
				return {"item": st, "source": "stash", "index": j}
	return {}


func can_donate_relic(relic_id: String, gs_override: Node = null) -> bool:
	if not relics_by_id.has(relic_id) or is_relic_donated(relic_id, gs_override):
		return false
	return not find_donatable_item_for_relic(relic_id, gs_override).is_empty()


func donate_relic(
	relic_id: String,
	gs_override: Node = null,
	sm_override: Node = null,
	bus_override: Node = null,
	th_override: Node = null
) -> Dictionary:
	var gs: Node = gs_override if gs_override != null else _gs
	var sm: Node = sm_override if sm_override != null else _sm
	var bus: Node = bus_override if bus_override != null else _bus
	var th: Node = th_override if th_override != null else _th
	if not relics_by_id.has(relic_id):
		return {"ok": false, "reason": "UNKNOWN_RELIC"}
	if is_relic_donated(relic_id, gs):
		return {"ok": false, "reason": "ALREADY_DONATED"}
	var match_info: Dictionary = find_donatable_item_for_relic(relic_id, gs)
	if match_info.is_empty():
		var eq_reason: String = "EQUIPPED_RELIC" if _has_equipped_matching_relic(gs, relics_by_id[relic_id] as Dictionary) else "MISSING_MATCHING_ITEM"
		return {"ok": false, "reason": eq_reason}

	var entry: Dictionary = relics_by_id[relic_id] as Dictionary
	var item: ItemInstance = match_info["item"] as ItemInstance
	if RunesmithTransferLogic.is_item_equipped(gs, item):
		return {"ok": false, "reason": "EQUIPPED_RELIC"}
	var source: String = str(match_info["source"])
	var erase_res: Dictionary = RunesmithTransferLogic.erase_item_from_all_lists(gs, item)
	var run_modified: bool = bool(erase_res.get("run_modified", false))

	var meta: Dictionary = get_meta_dict(gs)
	MetaProgressionState.append_unique(meta["donated_relic_ids"] as Array, relic_id)
	var rewards: Dictionary = _apply_relic_rewards(meta, entry)
	var persisted: bool = false
	if sm != null and sm.has_method("save_meta_progression"):
		persisted = bool(sm.call("save_meta_progression"))
	if run_modified and sm != null and sm.has_method("autosave_turn_snapshot") and sm.has_method("has_snapshot") and bool(sm.call("has_snapshot")):
		sm.call("autosave_turn_snapshot")

	if bus != null:
		bus.emit_signal("inventory_changed")
		bus.emit_signal("relic_donated", StringName(relic_id), item.instance_id, rewards)
		_emit_toast(bus, th, entry, rewards)

	return {
		"ok": true,
		"relic_id": relic_id,
		"source": source,
		"item_instance_id": item.instance_id,
		"rewards": rewards,
		"persisted": persisted,
	}


func _has_equipped_matching_relic(gs: Node, entry: Dictionary) -> bool:
	if gs == null or not gs.has_method("get_equipped_item"):
		return false
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq: ItemInstance = gs.call("get_equipped_item", slot) as ItemInstance
		if item_matches_relic(eq, entry):
			return true
	return false


func _apply_relic_rewards(meta: Dictionary, entry: Dictionary) -> Dictionary:
	var fame: int = maxi(0, int(entry.get("fame_reward", 0)))
	var cos_id: String = str(entry.get("reward_cosmetic_id", "")).strip_edges()
	var dye_id: String = str(entry.get("reward_dye_id", "")).strip_edges()
	var exp_id: String = str(entry.get("hideout_expansion_id", "")).strip_edges()
	if not cos_id.is_empty():
		MetaProgressionState.grant_reward(meta, "COSMETIC", cos_id, 0)
	if not dye_id.is_empty():
		MetaProgressionState.grant_reward(meta, "DYE_PALETTE", dye_id, 0)
	if not exp_id.is_empty():
		MetaProgressionState.grant_reward(meta, "HIDEOUT_EXPANSION", exp_id, 0)
	var total_fame: int = MetaProgressionState.add_fame(meta, fame)
	return {
		"fame": fame,
		"total_fame": total_fame,
		"cosmetic_id": cos_id,
		"dye_id": dye_id,
		"hideout_expansion_id": exp_id,
	}


func _emit_toast(bus: Node, th: Node, entry: Dictionary, rewards: Dictionary) -> void:
	var title_txt: String = MetaProgressionState.translate_key(_resolve_th(th), &"TOAST_RELIC_DONATED_TITLE")
	var relic_name: String = MetaProgressionState.translate_key(_resolve_th(th), StringName(str(entry.get("i18n_name_key", ""))))
	var reward_label: String = _pick_primary_reward_label(_resolve_th(th), rewards)
	var body_txt: String = MetaProgressionState.translate_key(_resolve_th(th), &"TOAST_RELIC_DONATED_BODY", {
		"relic": relic_name,
		"fame": int(rewards.get("fame", 0)),
		"reward": reward_label,
	})
	bus.emit_signal("unlock_toast_requested", title_txt, body_txt, &"RELIC")


func _resolve_th(th_override: Node) -> Node:
	if th_override != null:
		return th_override
	if _sm != null and _sm.is_inside_tree():
		return _sm.get_node_or_null("/root/TranslationHelper")
	return null


func _pick_primary_reward_label(th: Node, rewards: Dictionary) -> String:
	var cos_id: String = str(rewards.get("cosmetic_id", ""))
	if not cos_id.is_empty():
		return MetaProgressionState.format_reward_label(registry, th, "COSMETIC", cos_id, 0)
	var dye_id: String = str(rewards.get("dye_id", ""))
	if not dye_id.is_empty():
		return MetaProgressionState.format_reward_label(registry, th, "DYE_PALETTE", dye_id, 0)
	var exp_id: String = str(rewards.get("hideout_expansion_id", ""))
	if not exp_id.is_empty():
		return MetaProgressionState.format_reward_label(registry, th, "HIDEOUT_EXPANSION", exp_id, 0)
	return MetaProgressionState.translate_key(th, &"TOAST_FAME_ONLY", {"fame": int(rewards.get("fame", 0))})
