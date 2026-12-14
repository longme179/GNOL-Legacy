class_name MasteryTracker
extends RefCounted
## MasteryTracker — EventBus-driven tactical, monster & biome mastery tracker (P2-T5).

var registry: ResourceRegistry = null
var quests_by_id: Dictionary = {}
var quest_order: Array[String] = []
var _gs: Node = null
var _sm: Node = null
var _bus: Node = null
var _th: Node = null
var _connected_bus: Node = null


func _init(p_registry: ResourceRegistry = null) -> void:
	load_catalog(p_registry)


func bind_context(gs: Node, sm: Node, bus: Node, th: Node = null) -> void:
	_gs = gs
	_sm = sm
	_bus = bus
	_th = th


func connect_event_bus(bus: Node) -> void:
	if bus == null or _connected_bus == bus:
		return
	_connected_bus = bus
	_bus = bus
	if not bus.is_connected("combat_turn_resolved", _on_combat_turn_resolved):
		bus.connect("combat_turn_resolved", _on_combat_turn_resolved)
	if not bus.is_connected("biome_floor_cleared", _on_biome_floor_cleared):
		bus.connect("biome_floor_cleared", _on_biome_floor_cleared)
	if not bus.is_connected("relic_donated", _on_relic_donated):
		bus.connect("relic_donated", _on_relic_donated)


func load_catalog(p_registry: ResourceRegistry = null) -> bool:
	registry = p_registry if p_registry != null else ResourceRegistry.new()
	if registry.mastery_quests_by_id.is_empty() or registry.cosmetics_by_id.is_empty():
		registry.load_all()
	quests_by_id = registry.mastery_quests_by_id.duplicate(true)
	quest_order = registry.mastery_quest_order.duplicate()
	return not quest_order.is_empty()


func get_all_quests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for qid: String in quest_order:
		if quests_by_id.has(qid):
			out.append((quests_by_id[qid] as Dictionary).duplicate(true))
	return out


func get_meta_dict() -> Dictionary:
	if _gs == null:
		return MetaProgressionState.ensure_defaults({})
	var meta: Variant = _gs.get("meta_progression")
	if meta is Dictionary:
		return MetaProgressionState.ensure_defaults(meta as Dictionary)
	var fresh: Dictionary = MetaProgressionState.ensure_defaults({})
	_gs.set("meta_progression", fresh)
	return fresh


func get_counter(counter_key: String) -> int:
	return MetaProgressionState.get_counter(get_meta_dict(), counter_key)


func is_milestone_claimed(quest_id: String, tier_index: int) -> bool:
	return MetaProgressionState.is_milestone_claimed(get_meta_dict(), quest_id, tier_index)


func process_combat_report(report: Dictionary) -> Array[Dictionary]:
	var unlocked: Array[Dictionary] = []
	var events: Array = report.get("events", []) as Array
	var flood_targets: Dictionary = {}
	var saw_oil_ignite: bool = false
	var saw_ice_slide: bool = false
	var changed: bool = false

	for ev_v: Variant in events:
		if not (ev_v is Dictionary):
			continue
		var ev: Dictionary = ev_v as Dictionary
		var kind_str: String = str(ev.get("kind", "")).to_upper()
		var type_str: String = str(ev.get("type", "")).to_lower()
		var aid: String = str(ev.get("actor_id", ""))
		if type_str == "oil_ignited":
			saw_oil_ignite = true
		elif type_str == "ice_slide_step" or type_str == "ice_slide_blocked":
			saw_ice_slide = true
		if aid != "player":
			if (kind_str == "PILLAR_SLAM" or type_str == "pillar_slam" or type_str == "displacement_pillar_slam") and bool(ev.get("killed_actor", false)):
				MetaProgressionState.increment_counter(get_meta_dict(), "pillar_slam_kills", 1)
				changed = true
			elif type_str == "pillar_crush" and bool(ev.get("killed", false)):
				MetaProgressionState.increment_counter(get_meta_dict(), "pillar_slam_kills", 1)
				changed = true
			elif (kind_str == "CHASM_FALL" or type_str == "chasm_fall" or type_str == "displacement_chasm_fall") and bool(ev.get("killed_actor", false)):
				MetaProgressionState.increment_counter(get_meta_dict(), "chasm_kills", 1)
				changed = true
			if type_str == "lightning_hit" and str(ev.get("bfs_chain_kind", "")) == "FLOOD_LIGHTNING" and not aid.is_empty():
				flood_targets[aid] = true

	if flood_targets.size() >= 3:
		MetaProgressionState.increment_counter(get_meta_dict(), "wet_lightning_chain_3plus", 1)
		changed = true
	if saw_oil_ignite:
		MetaProgressionState.increment_counter(get_meta_dict(), "oil_ignite_triggers", 1)
		changed = true
	if saw_ice_slide:
		MetaProgressionState.increment_counter(get_meta_dict(), "ice_slide_triggers", 1)
		changed = true

	for kill_v: Variant in report.get("killed_enemies", []) as Array:
		if kill_v is Dictionary:
			MetaProgressionState.increment_counter(get_meta_dict(), "enemies_defeated_total", 1)
			changed = true
			var def_id: String = str((kill_v as Dictionary).get("def_id", "")).strip_edges()
			if not def_id.is_empty():
				MetaProgressionState.increment_counter(get_meta_dict(), "kills_" + def_id, 1)

	if changed:
		unlocked = evaluate_all_quests()
	return unlocked


func record_biome_clear(biome_id: StringName, floor_index: int = 1) -> Array[Dictionary]:
	var clean_biome: String = String(biome_id).strip_edges()
	if clean_biome.is_empty():
		return []
	var meta: Dictionary = get_meta_dict()
	MetaProgressionState.increment_counter(meta, "biome_clears_" + clean_biome, 1)
	MetaProgressionState.increment_counter(meta, "rift_floors_cleared", 1)
	var counters: Dictionary = meta["mastery_counters"] as Dictionary
	var safe_floor: int = maxi(1, floor_index)
	if safe_floor > int(counters.get("max_rift_floor_reached", 0)):
		counters["max_rift_floor_reached"] = safe_floor
	if ResonancePrestigeModifier.get_active_heat(meta) > 0:
		MetaProgressionState.increment_counter(meta, "prestige_clears", 1)
	return evaluate_all_quests()


func evaluate_all_quests() -> Array[Dictionary]:
	var meta: Dictionary = get_meta_dict()
	var newly_unlocked: Array[Dictionary] = []
	for qid: String in quest_order:
		var quest: Dictionary = quests_by_id.get(qid, {}) as Dictionary
		var ckey: String = str(quest.get("stat_counter_key", ""))
		var current_val: int = MetaProgressionState.get_counter(meta, ckey)
		for ms_v: Variant in quest.get("milestones", []) as Array:
			if not (ms_v is Dictionary):
				continue
			var ms: Dictionary = ms_v as Dictionary
			var tier_idx: int = int(ms.get("tier_index", 1))
			var target: int = maxi(1, int(ms.get("target_count", 1)))
			if current_val < target or MetaProgressionState.is_milestone_claimed(meta, qid, tier_idx):
				continue
			MetaProgressionState.mark_milestone_claimed(meta, qid, tier_idx)
			var r_type: String = str(ms.get("reward_type", ""))
			var r_id: String = str(ms.get("reward_id", ""))
			var fame: int = maxi(0, int(ms.get("fame", 0)))
			var reward_res: Dictionary = MetaProgressionState.grant_reward(meta, r_type, r_id, fame)
			reward_res["quest_id"] = qid
			reward_res["tier_index"] = tier_idx
			newly_unlocked.append(reward_res)
			_persist_and_notify_milestone(quest, tier_idx, reward_res)
	return newly_unlocked


func _persist_and_notify_milestone(quest: Dictionary, tier_idx: int, reward_res: Dictionary) -> void:
	if _sm != null and _sm.has_method("save_meta_progression"):
		_sm.call("save_meta_progression")
	var th: Node = _resolve_translation_helper()
	var bus: Node = _resolve_event_bus()
	if bus == null:
		return
	var qid: StringName = StringName(str(quest.get("id", "")))
	bus.emit_signal("mastery_milestone_unlocked", qid, tier_idx, reward_res)
	var title_txt: String = MetaProgressionState.translate_key(th, &"TOAST_MASTERY_UNLOCKED_TITLE")
	var quest_name: String = MetaProgressionState.translate_key(th, StringName(str(quest.get("i18n_name_key", ""))))
	var reward_label: String = MetaProgressionState.format_reward_label(
		registry, th, str(reward_res.get("reward_type", "")), str(reward_res.get("reward_id", "")), int(reward_res.get("fame_added", 0))
	)
	var body_txt: String = MetaProgressionState.translate_key(th, &"TOAST_MASTERY_UNLOCKED_BODY", {
		"quest": quest_name,
		"tier": tier_idx,
		"reward": reward_label,
	})
	bus.emit_signal("unlock_toast_requested", title_txt, body_txt, &"MASTERY")


func _resolve_translation_helper() -> Node:
	if _th != null:
		return _th
	if _sm != null and _sm.is_inside_tree():
		return _sm.get_node_or_null("/root/TranslationHelper")
	return null


func _resolve_event_bus() -> Node:
	if _bus != null:
		return _bus
	if _sm != null and _sm.is_inside_tree():
		return _sm.get_node_or_null("/root/EventBus")
	return null


func _on_combat_turn_resolved(report: Dictionary) -> void:
	process_combat_report(report)


func _on_biome_floor_cleared(biome_id: StringName, floor_index: int) -> void:
	record_biome_clear(biome_id, floor_index)


func _on_relic_donated(_relic_id: StringName, _item_id: String, _rewards: Dictionary) -> void:
	MetaProgressionState.increment_counter(get_meta_dict(), "relics_donated", 1)
	evaluate_all_quests()
