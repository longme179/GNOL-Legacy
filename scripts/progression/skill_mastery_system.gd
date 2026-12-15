class_name SkillMasterySystem
extends Node
## SkillMasterySystem — 4 Stardew-style Skill Mastery Tracks (Lv 1-10), XP curves & Lv3/Lv6 Perk choices (v4.2.0).

const MAX_LEVEL: int = 10
const TRACK_IDS: Array[String] = ["mining", "farming", "fishing", "combat"]
const TRACK_NAMES: Dictionary = {
	"mining": "Mining & Smithing",
	"farming": "Farming & Foraging",
	"fishing": "Fishing Mastery",
	"combat": "Combat Mastery",
}

var state: ProgressionState = null


func setup(p_state: ProgressionState) -> void:
	state = p_state


func _ready() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"boss_defeated", _on_boss_defeated)
		eb.connect(&"enemy_killed", _on_enemy_killed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		if eb.is_connected(&"boss_defeated", _on_boss_defeated): eb.disconnect(&"boss_defeated", _on_boss_defeated)
		if eb.is_connected(&"enemy_killed", _on_enemy_killed): eb.disconnect(&"enemy_killed", _on_enemy_killed)


static func xp_required_for_level(level: int) -> int:
	if level <= 1:
		return 0
	return 40 * (level - 1) * level


func get_xp(track_id: String) -> int:
	if state == null:
		return 0
	return maxi(0, int(state.skill_xp.get(track_id, 0)))


func get_level(track_id: String) -> int:
	var xp: int = get_xp(track_id)
	var lv: int = 1
	while lv < MAX_LEVEL and xp >= xp_required_for_level(lv + 1):
		lv += 1
	return lv


func get_level_progress(track_id: String) -> Dictionary:
	var xp: int = get_xp(track_id)
	var lv: int = get_level(track_id)
	var cur_floor: int = xp_required_for_level(lv)
	var next_req: int = xp_required_for_level(mini(MAX_LEVEL, lv + 1))
	return {
		"level": lv,
		"xp": xp,
		"into_level": xp - cur_floor,
		"needed": maxi(1, next_req - cur_floor),
		"is_max": lv >= MAX_LEVEL,
	}


func grant_xp(track_id: String, amount: int) -> int:
	if state == null or amount <= 0 or not TRACK_IDS.has(track_id):
		return get_level(track_id)
	var bonus_mult: float = 1.20 if (track_id == "mining" and has_perk("master_smelter")) else (1.50 if (track_id == "fishing" and has_perk("master_angler")) else 1.0)
	var gain: int = maxi(1, int(roundf(float(amount) * bonus_mult)))
	var old_lv: int = get_level(track_id)
	state.skill_xp[track_id] = get_xp(track_id) + gain
	var new_lv: int = get_level(track_id)
	if new_lv > old_lv:
		var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
		if eb != null:
			eb.emit_signal(&"skill_leveled_up", track_id, new_lv)
			var perk_note: String = " — Choose a Perk in [J] Journal!" if (new_lv == 3 or new_lv == 6) else ""
			eb.emit_signal(&"toast_requested", "%s reached Level %d!%s" % [str(TRACK_NAMES.get(track_id, track_id)), new_lv, perk_note], Color(0.98, 0.88, 0.42))
	return new_lv


func select_perk(track_id: String, tier_lv: int, perk_id: String) -> bool:
	if state == null or not TRACK_IDS.has(track_id) or (tier_lv != 3 and tier_lv != 6):
		return false
	if get_level(track_id) < tier_lv:
		return false
	state.selected_perks["%s_%d" % [track_id, tier_lv]] = perk_id
	return true


func get_selected_perk(track_id: String, tier_lv: int) -> String:
	if state == null:
		return ""
	return str(state.selected_perks.get("%s_%d" % [track_id, tier_lv], ""))


func has_perk(perk_id: String) -> bool:
	if state == null or perk_id.is_empty():
		return false
	for v: Variant in state.selected_perks.values():
		if str(v) == perk_id:
			return true
	return false


func get_mining_power_mult() -> float:
	return 1.0 + float(get_level("mining") - 1) * 0.04


func roll_prospector_double_ore() -> bool:
	return has_perk("prospector") and randf() < 0.20


func get_combat_damage_mult(weapon_class: String = "melee") -> float:
	var mult: float = 1.0 + float(get_level("combat") - 1) * 0.03
	if has_perk("vanguard") and (weapon_class == "melee" or weapon_class == "ranged"):
		mult += 0.12
	if has_perk("archmage") and weapon_class == "magic":
		mult += 0.15
	return mult


func get_defense_bonus() -> int:
	return 4 if has_perk("iron_will") else 0


func get_speed_bonus() -> float:
	return 11.0 if has_perk("delver") else 0.0


func get_minion_cap() -> int:
	var cap: int = 2
	if has_perk("wisp_lord"): cap += 1
	if state != null and state.has_defeated_boss("boss_frost_archon"): cap += 1
	return cap


func get_fishing_zone_bonus_px() -> float:
	var bonus: float = float(get_level("fishing") - 1) * 4.0
	if has_perk("quick_reel"): bonus += 12.0
	return bonus


func get_crop_sell_mult() -> float:
	return 1.0 + float(get_level("farming") - 1) * 0.05


func roll_botanist_bonus() -> bool:
	return has_perk("botanist") and randf() < 0.25


func on_tile_broken(res: Dictionary, floor_idx: int, world_pos: Vector2, spawn_drop_cb: Callable) -> void:
	if not bool(res.get("broken", false)):
		return
	var did: String = str(res.get("drop_id", ""))
	grant_xp("farming" if did == "mat_wood" else "mining", 8 if did.begins_with("ore_") else 5)
	if did.begins_with("ore_") and roll_prospector_double_ore() and spawn_drop_cb.is_valid():
		spawn_drop_cb.call(world_pos, did, int(res.get("qty", 1)))
	if floor_idx >= 3 and did.begins_with("ore_") and spawn_drop_cb.is_valid():
		if randf() < (0.08 if has_perk("gem_hunter") else 0.03):
			spawn_drop_cb.call(world_pos, "item_heart_crystal", 1)


func on_harvested(world_pos: Vector2, spawn_drop_cb: Callable) -> void:
	grant_xp("farming", 14)
	if roll_botanist_bonus() and spawn_drop_cb.is_valid():
		spawn_drop_cb.call(world_pos, "herb_sunblossom", 1)


func on_fish_caught(inv: InventoryComponent) -> void:
	grant_xp("fishing", 18)
	if inv != null and has_perk("treasure_hunter"):
		inv.gold += 15


func _on_enemy_killed(_enemy_id: String, _pos: Vector2) -> void:
	grant_xp("combat", 14)


func _on_boss_defeated(boss_id: String, boss_name: String) -> void:
	if boss_id.is_empty():
		return
	if state != null:
		state.record_boss_kill(boss_id, boss_name)
	grant_xp("combat", 85)
