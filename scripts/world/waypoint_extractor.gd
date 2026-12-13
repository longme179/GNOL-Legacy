class_name WaypointExtractor
extends RefCounted
## WaypointExtractor — Archive Waypoint extraction every 3 floors (floor % 3 == 0) (P2-T4).

const WAYPOINT_INTERVAL: int = 3


static func is_waypoint_floor(floor_index: int) -> bool:
	return floor_index > 0 and (floor_index % WAYPOINT_INTERVAL == 0)


static func can_extract_at_floor(floor_index: int) -> bool:
	return is_waypoint_floor(floor_index)


static func extract_and_bank(
	game_state: Node,
	save_manager: Node,
	floor_index: int,
	extra_items: Array[ItemInstance] = []
) -> Dictionary:
	if not can_extract_at_floor(floor_index):
		return {
			"ok": false,
			"reason": "NOT_WAYPOINT_FLOOR",
			"floor_index": floor_index,
			"banked_count": 0,
			"total_banked": get_banked_count(game_state),
			"autosaved": false,
		}

	var banked_now: int = 0
	if game_state != null:
		var pending: Array[ItemInstance] = game_state.get("rift_pending_loot") as Array[ItemInstance]
		var stash: Array[ItemInstance] = game_state.get("banked_loot_stash") as Array[ItemInstance]
		var seen_ids: Dictionary = {}
		for existing: ItemInstance in stash:
			if existing != null:
				seen_ids[existing.instance_id] = true

		for item: ItemInstance in pending:
			if item != null and not seen_ids.has(item.instance_id):
				stash.append(item)
				seen_ids[item.instance_id] = true
				banked_now += 1
		pending.clear()

		for extra: ItemInstance in extra_items:
			if extra != null and not seen_ids.has(extra.instance_id):
				stash.append(extra)
				seen_ids[extra.instance_id] = true
				banked_now += 1

		var max_f: int = maxi(floor_index, int(game_state.get("rift_max_floor_reached")))
		game_state.set("rift_max_floor_reached", max_f)
		game_state.set("rift_extractions_count", int(game_state.get("rift_extractions_count")) + 1)

	var total_banked: int = get_banked_count(game_state)
	var autosaved: bool = false
	if save_manager != null and save_manager.has_method("autosave_turn_snapshot"):
		autosaved = bool(save_manager.call("autosave_turn_snapshot"))
	if save_manager != null and save_manager.has_method("save_meta_progression"):
		save_manager.call("save_meta_progression")

	var bus: Node = _resolve_event_bus(game_state, save_manager)
	if bus != null:
		bus.emit_signal("waypoint_extracted", floor_index, banked_now, total_banked)

	return {
		"ok": true,
		"floor_index": floor_index,
		"loot_tier": RiftSquadPlanner.compute_loot_tier_for_floor(floor_index),
		"banked_count": banked_now,
		"total_banked": total_banked,
		"autosaved": autosaved,
	}


static func descend_deeper(
	game_state: Node,
	save_manager: Node,
	current_floor: int
) -> Dictionary:
	var next_floor: int = maxi(1, current_floor + 1)
	var next_tier: int = RiftSquadPlanner.compute_loot_tier_for_floor(next_floor)
	var is_wp: bool = is_waypoint_floor(next_floor)

	var tm: Node = _resolve_autoload(game_state, save_manager, "TurnManager")
	if tm != null and tm.has_method("end_tactical_combat"):
		tm.call("end_tactical_combat")
	if game_state != null:
		game_state.set("combat_snapshot", {})
		game_state.set("rng_snapshot", {})
		game_state.set("move_used_this_turn", false)
		game_state.set("rift_floor", next_floor)
		game_state.set("rift_max_floor_reached", maxi(next_floor, int(game_state.get("rift_max_floor_reached"))))

	var autosaved: bool = false
	if save_manager != null and save_manager.has_method("autosave_turn_snapshot"):
		autosaved = bool(save_manager.call("autosave_turn_snapshot"))

	var bus: Node = _resolve_event_bus(game_state, save_manager)
	if bus != null:
		bus.emit_signal("rift_floor_changed", next_floor, next_tier, is_wp)

	return {
		"ok": true,
		"floor_index": next_floor,
		"loot_tier": next_tier,
		"is_waypoint_floor": is_wp,
		"autosaved": autosaved,
	}


static func get_banked_count(game_state: Node) -> int:
	if game_state == null:
		return 0
	var stash: Variant = game_state.get("banked_loot_stash")
	return (stash as Array).size() if stash is Array else 0


static func write_rift_snapshot(
	snapshot: Dictionary,
	rift_floor: int,
	max_floor: int,
	extractions: int,
	pending_loot: Array[ItemInstance]
) -> void:
	snapshot["rift_floor"] = maxi(1, rift_floor)
	snapshot["rift_max_floor_reached"] = maxi(1, max_floor)
	snapshot["rift_extractions_count"] = maxi(0, extractions)
	if not pending_loot.is_empty():
		var p_arr: Array[Dictionary] = []
		for item: ItemInstance in pending_loot:
			if item != null:
				p_arr.append(item.to_dict())
		snapshot["rift_pending_loot"] = p_arr
	if DailyRunSession.is_active_for_seed(str(snapshot.get("run_seed", ""))):
		snapshot["daily_run_state"] = DailyRunSession.export_snapshot_state()


static func read_rift_snapshot(data: Dictionary) -> Dictionary:
	var pending: Array[ItemInstance] = []
	var raw_pending: Variant = data.get("rift_pending_loot", [])
	if raw_pending is Array:
		for entry: Variant in raw_pending as Array:
			if entry is Dictionary:
				pending.append(ItemInstance.from_dict(entry as Dictionary))
	var raw_daily: Variant = data.get("daily_run_state", null)
	if raw_daily is Dictionary and not (raw_daily as Dictionary).is_empty():
		DailyRunSession.import_snapshot_state(raw_daily as Dictionary)
	elif not DailyRunSession.is_active_for_seed(str(data.get("run_seed", ""))):
		DailyRunSession.clear_active_run()

	return {
		"rift_floor": maxi(1, int(data.get("rift_floor", 1))),
		"rift_max_floor_reached": maxi(1, int(data.get("rift_max_floor_reached", 1))),
		"rift_extractions_count": maxi(0, int(data.get("rift_extractions_count", 0))),
		"rift_pending_loot": pending,
	}


static func _resolve_event_bus(game_state: Node, save_manager: Node) -> Node:
	return _resolve_autoload(game_state, save_manager, "EventBus")


static func _resolve_autoload(game_state: Node, save_manager: Node, node_name: String) -> Node:
	var ctx: Node = game_state if game_state != null else save_manager
	if ctx != null and ctx.is_inside_tree():
		return ctx.get_node_or_null("/root/" + node_name)
	return null
