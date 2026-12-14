class_name GuildBagState
extends RefCounted
## GuildBagState — Typed v3.0 Living Guild persistence helpers over MetaProgressionState.

const MAX_EQUIPPED_ACCESSORIES: int = 2
const FARM_PLOT_COUNT: int = 6


static func ensure_v3_defaults(meta: Dictionary) -> Dictionary:
	MetaProgressionState.ensure_defaults(meta)
	if not (meta.get("v3_materials", null) is Dictionary):
		meta["v3_materials"] = {"seed_sunblossom": 2, "seed_moonleaf": 1}
	if not (meta.get("v3_potions", null) is Dictionary):
		meta["v3_potions"] = {"pot_hearth_tea": 1}
	if not (meta.get("v3_unlocked_accessories", null) is Array):
		meta["v3_unlocked_accessories"] = []
	if not (meta.get("v3_equipped_accessories", null) is Array):
		meta["v3_equipped_accessories"] = []
	if not (meta.get("v3_summoners", null) is Dictionary):
		meta["v3_summoners"] = {}
	if not (meta.get("v3_farm_plots", null) is Array) or (meta["v3_farm_plots"] as Array).size() != FARM_PLOT_COUNT:
		var plots: Array[Dictionary] = []
		for i: int in range(FARM_PLOT_COUNT):
			plots.append({"crop_id": "", "stage": 0, "max_stages": 2})
		meta["v3_farm_plots"] = plots
	if not (meta.get("v3_donated_bundles", null) is Dictionary):
		meta["v3_donated_bundles"] = {}
	if not (meta.get("v3_claimed_bundles", null) is Array):
		meta["v3_claimed_bundles"] = []
	if not (meta.get("v3_npc_affinity", null) is Dictionary):
		meta["v3_npc_affinity"] = {}
	meta["v3_tool_tier"] = clampi(int(meta.get("v3_tool_tier", 1)), 1, 3)
	if not meta.has("v3_pending_boss_summon"):
		meta["v3_pending_boss_summon"] = ""
	return meta


static func get_material_count(meta: Dictionary, item_id: String) -> int:
	ensure_v3_defaults(meta)
	return maxi(0, int((meta["v3_materials"] as Dictionary).get(item_id, 0)))


static func add_material(meta: Dictionary, item_id: String, amount: int) -> int:
	ensure_v3_defaults(meta)
	var bag: Dictionary = meta["v3_materials"] as Dictionary
	var next_val: int = maxi(0, int(bag.get(item_id, 0)) + amount)
	bag[item_id] = next_val
	return next_val


static func consume_materials(meta: Dictionary, reqs: Dictionary) -> bool:
	ensure_v3_defaults(meta)
	for k: Variant in reqs.keys():
		if get_material_count(meta, str(k)) < int(reqs[k]):
			return false
	for k: Variant in reqs.keys():
		add_material(meta, str(k), -int(reqs[k]))
	return true


static func add_potion(meta: Dictionary, potion_id: String, amount: int) -> int:
	ensure_v3_defaults(meta)
	var belt: Dictionary = meta["v3_potions"] as Dictionary
	var next_val: int = maxi(0, int(belt.get(potion_id, 0)) + amount)
	belt[potion_id] = next_val
	return next_val


static func get_potion_count(meta: Dictionary, potion_id: String) -> int:
	ensure_v3_defaults(meta)
	return maxi(0, int((meta["v3_potions"] as Dictionary).get(potion_id, 0)))


static func add_summoner(meta: Dictionary, summoner_id: String, amount: int) -> int:
	ensure_v3_defaults(meta)
	var sums: Dictionary = meta["v3_summoners"] as Dictionary
	var next_val: int = maxi(0, int(sums.get(summoner_id, 0)) + amount)
	sums[summoner_id] = next_val
	return next_val


static func has_accessory_equipped(meta: Dictionary, acc_id: String) -> bool:
	ensure_v3_defaults(meta)
	return (meta["v3_equipped_accessories"] as Array).has(acc_id)


static func toggle_equip_accessory(meta: Dictionary, acc_id: String) -> bool:
	ensure_v3_defaults(meta)
	var unlocked: Array = meta["v3_unlocked_accessories"] as Array
	if not unlocked.has(acc_id):
		return false
	var eq: Array = meta["v3_equipped_accessories"] as Array
	if eq.has(acc_id):
		eq.erase(acc_id)
		return false
	if eq.size() >= MAX_EQUIPPED_ACCESSORIES:
		eq.pop_front()
	eq.append(acc_id)
	return true
