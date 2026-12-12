class_name GuildHallManager
extends RefCounted
## GuildHallManager — Guild Hall station upgrades, salvage & Runesmith affix transfer (P2-T6).

const STATION_ASTROLABE: StringName = &"cartographers_astrolabe"
const STATION_RUNESMITH: StringName = &"runesmith_workbench"
const STATION_QUARTERMASTER: StringName = &"quartermasters_rack"
const MAX_STATION_LEVEL: int = 3
const STATION_ORDER: Array[StringName] = [STATION_ASTROLABE, STATION_RUNESMITH, STATION_QUARTERMASTER]
const QUARTERMASTER_STARTERS: Array[StringName] = [
	&"item_oak_push_staff", &"item_copper_arc_rod", &"item_iron_tether_hook", &"item_quarry_maul",
]
const STATION_DEFS: Dictionary = {
	&"cartographers_astrolabe": {
		"name_key": &"GUILD_STATION_ASTROLABE_NAME",
		"desc_key": &"GUILD_STATION_ASTROLABE_DESC",
		"costs": [{"shards": 15, "gold": 50, "fame": 0}, {"shards": 30, "gold": 120, "fame": 25}, {"shards": 50, "gold": 250, "fame": 75}],
	},
	&"runesmith_workbench": {
		"name_key": &"GUILD_STATION_RUNESMITH_NAME",
		"desc_key": &"GUILD_STATION_RUNESMITH_DESC",
		"costs": [{"shards": 20, "gold": 60, "fame": 0}, {"shards": 40, "gold": 150, "fame": 30}, {"shards": 65, "gold": 300, "fame": 80}],
	},
	&"quartermasters_rack": {
		"name_key": &"GUILD_STATION_QUARTERMASTER_NAME",
		"desc_key": &"GUILD_STATION_QUARTERMASTER_DESC",
		"costs": [{"shards": 15, "gold": 40, "fame": 0}, {"shards": 35, "gold": 130, "fame": 25}, {"shards": 55, "gold": 260, "fame": 60}],
	},
}

var registry: ResourceRegistry = null
var loot_generator: LootGenerator = null
var _gs: Node = null
var _sm: Node = null
var _bus: Node = null
var _th: Node = null


func _init(p_registry: ResourceRegistry = null, p_loot: LootGenerator = null) -> void:
	registry = p_registry if p_registry != null else ResourceRegistry.new()
	if registry.items_by_id.is_empty() or registry.biomes_by_id.is_empty():
		registry.load_all()
	loot_generator = p_loot if p_loot != null else LootGenerator.new(true)


func bind_context(gs: Node, sm: Node, bus: Node, th: Node = null) -> void:
	_gs = gs; _sm = sm; _bus = bus; _th = th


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


func get_archive_shards() -> int: return maxi(0, int(get_meta_dict().get("archive_shards", 0)))
func get_guild_gold() -> int: return maxi(0, int(get_meta_dict().get("guild_gold", 0)))
func get_hideout_fame() -> int: return maxi(0, int(get_meta_dict().get("hideout_fame", 0)))


func add_guild_currency(shards: int, gold: int, fame: int = 0) -> void:
	var meta: Dictionary = get_meta_dict()
	meta["archive_shards"] = maxi(0, int(meta.get("archive_shards", 0)) + shards)
	meta["guild_gold"] = maxi(0, int(meta.get("guild_gold", 0)) + gold)
	if fame > 0:
		MetaProgressionState.add_fame(meta, fame)
	_persist_meta()


func get_station_level(station_id: StringName) -> int:
	var upg: Dictionary = get_meta_dict().get("guild_upgrades", {}) as Dictionary
	return clampi(int(upg.get(String(station_id), 0)), 0, MAX_STATION_LEVEL)


func get_station_def(station_id: StringName) -> Dictionary:
	return (STATION_DEFS.get(station_id, {}) as Dictionary).duplicate(true)


func get_next_upgrade_cost(station_id: StringName) -> Dictionary:
	var lvl: int = get_station_level(station_id)
	if lvl >= MAX_STATION_LEVEL or not STATION_DEFS.has(station_id):
		return {}
	var costs: Array = (STATION_DEFS[station_id] as Dictionary).get("costs", []) as Array
	return (costs[lvl] as Dictionary).duplicate(true) if lvl < costs.size() else {}


func can_upgrade_station(station_id: StringName) -> Dictionary:
	if not STATION_DEFS.has(station_id):
		return {"ok": false, "reason": "GUILD_ERR_UNKNOWN_STATION"}
	var lvl: int = get_station_level(station_id)
	if lvl >= MAX_STATION_LEVEL:
		return {"ok": false, "reason": "GUILD_ERR_MAX_LEVEL"}
	var cost: Dictionary = get_next_upgrade_cost(station_id)
	if get_archive_shards() < int(cost.get("shards", 0)):
		return {"ok": false, "reason": "GUILD_ERR_NEED_SHARDS", "cost": cost}
	if get_guild_gold() < int(cost.get("gold", 0)):
		return {"ok": false, "reason": "GUILD_ERR_NEED_GOLD", "cost": cost}
	if get_hideout_fame() < int(cost.get("fame", 0)):
		return {"ok": false, "reason": "GUILD_ERR_NEED_FAME", "cost": cost}
	return {"ok": true, "reason": "", "next_level": lvl + 1, "cost": cost}


func upgrade_station(station_id: StringName) -> Dictionary:
	var check: Dictionary = can_upgrade_station(station_id)
	if not bool(check.get("ok", false)):
		return check
	var cost: Dictionary = check["cost"] as Dictionary
	var meta: Dictionary = get_meta_dict()
	meta["archive_shards"] = maxi(0, get_archive_shards() - int(cost.get("shards", 0)))
	meta["guild_gold"] = maxi(0, get_guild_gold() - int(cost.get("gold", 0)))
	var next_lvl: int = int(check["next_level"])
	(meta["guild_upgrades"] as Dictionary)[String(station_id)] = next_lvl
	var persisted: bool = _persist_meta()
	if _bus != null:
		_bus.emit_signal("guild_station_upgraded", station_id, next_lvl)
		var name_key: StringName = (STATION_DEFS[station_id] as Dictionary)["name_key"] as StringName
		var th: Node = _resolve_th()
		_bus.emit_signal("unlock_toast_requested", MetaProgressionState.translate_key(th, &"TOAST_GUILD_UPGRADE_TITLE"), MetaProgressionState.translate_key(th, &"TOAST_GUILD_UPGRADE_BODY", {"station": MetaProgressionState.translate_key(th, name_key), "level": next_lvl}), &"GUILD")
	return {"ok": true, "station_id": String(station_id), "new_level": next_lvl, "persisted": persisted}


func get_transfer_shard_cost() -> int: return maxi(6, 15 - 3 * get_station_level(STATION_RUNESMITH))


func get_salvage_yield(item: ItemInstance) -> Dictionary:
	if item == null:
		return {"shards": 0, "gold": 0}
	return {"shards": 10 + item.tier * 5 + get_station_level(STATION_RUNESMITH) * 2, "gold": 10 + item.tier * 5}


func salvage_item(item: ItemInstance) -> Dictionary:
	if item == null:
		return {"ok": false, "reason": "RUNESMITH_ERR_NO_ITEM"}
	if not RunesmithTransferLogic.salvage_from_game_state(_gs, item):
		return {"ok": false, "reason": "RUNESMITH_ERR_EQUIPPED_SALVAGE"}
	var gain: Dictionary = get_salvage_yield(item)
	add_guild_currency(int(gain["shards"]), int(gain["gold"]))
	if _sm != null and _sm.has_method("autosave_turn_snapshot") and _sm.has_method("has_snapshot") and bool(_sm.call("has_snapshot")):
		_sm.call("autosave_turn_snapshot")
	if _bus != null:
		_bus.emit_signal("inventory_changed")
	return {"ok": true, "shards": int(gain["shards"]), "gold": int(gain["gold"])}


func forecast_overworld_chunks(run_seed: String, center_chunk: Vector2i = Vector2i.ZERO) -> Array[Dictionary]:
	var lvl: int = get_station_level(STATION_ASTROLABE)
	if lvl <= 0:
		return []
	var ow: OverworldGenerator = OverworldGenerator.new(registry)
	var radius: int = mini(lvl, 2)
	var out: Array[Dictionary] = []
	for dz: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var coord: Vector2i = center_chunk + Vector2i(dx, dz)
			var biome_id: StringName = ow.select_biome_for_chunk(run_seed, coord)
			var bdef: Dictionary = registry.get_biome(String(biome_id))
			out.append({"chunk": coord, "biome_id": biome_id, "name_key": str(bdef.get("i18n_name_key", biome_id))})
	return out


func get_quartermaster_loadout_options() -> Array[Dictionary]:
	var unlocked_count: int = mini(QUARTERMASTER_STARTERS.size(), 1 + get_station_level(STATION_QUARTERMASTER))
	var out: Array[Dictionary] = []
	for i: int in range(unlocked_count):
		var def: Dictionary = registry.get_item(String(QUARTERMASTER_STARTERS[i]))
		if not def.is_empty():
			out.append(def.duplicate(true))
	return out


func collect_craftable_items() -> Array[Dictionary]:
	return RunesmithTransferLogic.collect_craftable_items(_gs)


func can_transfer_affix(donor: ItemInstance, affix_index: int, target: ItemInstance, check_shards: bool = true) -> Dictionary:
	return RunesmithTransferLogic.can_transfer_affix(donor, affix_index, target, loot_generator.incompatible_tag_pairs, get_transfer_shard_cost(), get_archive_shards(), check_shards)


func transfer_affix(donor: ItemInstance, affix_index: int, target: ItemInstance) -> Dictionary:
	var res: Dictionary = RunesmithTransferLogic.execute_transfer(donor, affix_index, target, get_meta_dict(), loot_generator.incompatible_tag_pairs, get_transfer_shard_cost())
	if not bool(res.get("ok", false)):
		return res
	RunesmithTransferLogic.sync_twin_item_copies(_gs, donor)
	RunesmithTransferLogic.sync_twin_item_copies(_gs, target)
	_persist_meta()
	if _sm != null and _sm.has_method("autosave_turn_snapshot") and _sm.has_method("has_snapshot") and bool(_sm.call("has_snapshot")):
		_sm.call("autosave_turn_snapshot")
	if _bus != null:
		_bus.emit_signal("inventory_changed")
		_bus.emit_signal("affix_transferred", donor.instance_id, target.instance_id, StringName(str(res["affix_id"])))
	return res


func _persist_meta() -> bool:
	return bool(_sm.call("save_meta_progression")) if _sm != null and _sm.has_method("save_meta_progression") else false


func _resolve_th() -> Node:
	if _th != null:
		return _th
	return _sm.get_node_or_null("/root/TranslationHelper") if _sm != null and _sm.is_inside_tree() else null
