class_name ProgressionState
extends RefCounted
## ProgressionState — Persisted v4.2.0 world milestones, Mine Elevators, Heart/Starlight Crystals, Skills & NPC Hearts.

const HEART_CRYSTAL_CAP: int = 10
const HEART_CRYSTAL_HP: int = 20
const STARLIGHT_CRYSTAL_CAP: int = 5
const STARLIGHT_CRYSTAL_MANA: int = 20
const ELEVATOR_CHECKPOINTS: Array[int] = [5, 10, 15, 20, 25, 30]
const BOSS_ELEVATOR_UNLOCK: Dictionary = {
	"boss_briar_stag": 5,
	"boss_tide_automaton": 10,
	"boss_frost_archon": 15,
	"boss_ember_titan": 20,
	"boss_astral_wyrm": 30,
}

var bosses_defeated: Array[String] = []
var boss_kill_counts: Dictionary = {}
var mine_elevator_max: int = 0
var max_mine_floor_reached: int = 0
var eclipse_awakened: bool = false
var heart_crystals_used: int = 0
var mana_crystals_used: int = 0
var skill_xp: Dictionary = {"mining": 0, "farming": 0, "fishing": 0, "combat": 0}
var selected_perks: Dictionary = {}
var npc_hearts: Dictionary = {}
var completed_bundles: Array[String] = []
var bundle_donations: Dictionary = {} # bundle_id -> {item_id: int}
var claimed_heart_rewards: Dictionary = {} # "npc_id:6" -> true
var completed_quests_day: int = 0
var completed_quests_today: Array[String] = []
var gifts_day: int = 0
var gifts_today: Dictionary = {} # npc_id -> int count


func record_boss_kill(boss_id: String, boss_name: String) -> Dictionary:
	if boss_id.is_empty():
		return {}
	var first_kill: bool = not bosses_defeated.has(boss_id)
	if first_kill:
		bosses_defeated.append(boss_id)
	boss_kill_counts[boss_id] = int(boss_kill_counts.get(boss_id, 0)) + 1
	var unlocked_elev: int = 0
	if BOSS_ELEVATOR_UNLOCK.has(boss_id):
		var target_fl: int = int(BOSS_ELEVATOR_UNLOCK[boss_id])
		if target_fl > mine_elevator_max:
			mine_elevator_max = target_fl
			unlocked_elev = target_fl
	var triggered_eclipse: bool = false
	if boss_id == "boss_ember_titan" and not eclipse_awakened:
		eclipse_awakened = true
		triggered_eclipse = true
	var eb: Node = _eb()
	if eb != null:
		if first_kill:
			eb.emit_signal(&"milestone_unlocked", "boss_" + boss_id, "Defeated %s!" % boss_name)
		if unlocked_elev > 0:
			eb.emit_signal(&"milestone_unlocked", "elev_%d" % unlocked_elev, "Mine Elevator Floor %d Unlocked! [J]" % unlocked_elev)
		if triggered_eclipse:
			eb.emit_signal(&"milestone_unlocked", "eclipse_awakening", "ECLIPSE AWAKENING! Astral Archive Wyrm stirs!")
	return {"first_kill": first_kill, "unlocked_elevator": unlocked_elev, "triggered_eclipse": triggered_eclipse}


func record_mine_floor(floor_idx: int) -> int:
	if floor_idx > max_mine_floor_reached:
		max_mine_floor_reached = floor_idx
	var newly_unlocked: int = 0
	for cp: int in ELEVATOR_CHECKPOINTS:
		if floor_idx >= cp and cp > mine_elevator_max:
			mine_elevator_max = cp
			newly_unlocked = cp
	if newly_unlocked > 0:
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal(&"milestone_unlocked", "elev_%d" % newly_unlocked, "Mine Elevator Checkpoint F%d Unlocked! [J]" % newly_unlocked)
			eb.emit_signal(&"toast_requested", "Mine Elevator F%d Unlocked! Open [J] Journal to warp." % newly_unlocked, Color(0.65, 0.94, 1.0))
	return newly_unlocked


func get_unlocked_elevators() -> Array[int]:
	var out: Array[int] = [0, 1]
	for cp: int in ELEVATOR_CHECKPOINTS:
		if mine_elevator_max >= cp:
			out.append(cp)
	return out


func use_heart_crystal() -> Dictionary:
	if heart_crystals_used >= HEART_CRYSTAL_CAP:
		return {"ok": false, "reason": "Max Heart Crystals reached (%d/%d)!" % [heart_crystals_used, HEART_CRYSTAL_CAP]}
	heart_crystals_used += 1
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(&"milestone_unlocked", "heart_%d" % heart_crystals_used, "+%d Permanent Max HP (%d/%d)" % [HEART_CRYSTAL_HP, heart_crystals_used, HEART_CRYSTAL_CAP])
	return {"ok": true, "used": heart_crystals_used, "cap": HEART_CRYSTAL_CAP, "bonus_hp": HEART_CRYSTAL_HP}


func use_starlight_crystal() -> Dictionary:
	if mana_crystals_used >= STARLIGHT_CRYSTAL_CAP:
		return {"ok": false, "reason": "Max Starlight Crystals reached (%d/%d)!" % [mana_crystals_used, STARLIGHT_CRYSTAL_CAP]}
	mana_crystals_used += 1
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(&"milestone_unlocked", "mana_%d" % mana_crystals_used, "+%d Permanent Max Mana (%d/%d)" % [STARLIGHT_CRYSTAL_MANA, mana_crystals_used, STARLIGHT_CRYSTAL_CAP])
	return {"ok": true, "used": mana_crystals_used, "cap": STARLIGHT_CRYSTAL_CAP, "bonus_mana": STARLIGHT_CRYSTAL_MANA}


func add_npc_friendship(npc_id: String, delta_pts: int) -> int:
	if npc_id.is_empty():
		return 0
	var prev_pts: int = int(npc_hearts.get(npc_id, 0))
	var next_pts: int = clampi(prev_pts + delta_pts, 0, 1000)
	npc_hearts[npc_id] = next_pts
	var prev_h: int = int(prev_pts / 100)
	var next_h: int = int(next_pts / 100)
	if next_h > prev_h:
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal(&"npc_friendship_changed", npc_id, next_h)
	return next_h


func get_npc_hearts(npc_id: String) -> int:
	return clampi(int(int(npc_hearts.get(npc_id, 0)) / 100), 0, 10)


func get_perm_hp_bonus() -> int: return heart_crystals_used * HEART_CRYSTAL_HP
func get_perm_mana_bonus() -> int: return mana_crystals_used * STARLIGHT_CRYSTAL_MANA
func has_defeated_boss(boss_id: String) -> bool: return bosses_defeated.has(boss_id)


func to_dict() -> Dictionary:
	return {
		"bosses_defeated": bosses_defeated.duplicate(),
		"boss_kill_counts": boss_kill_counts.duplicate(true),
		"mine_elevator_max": mine_elevator_max,
		"max_mine_floor_reached": max_mine_floor_reached,
		"eclipse_awakened": eclipse_awakened,
		"heart_crystals_used": heart_crystals_used,
		"mana_crystals_used": mana_crystals_used,
		"skill_xp": skill_xp.duplicate(true),
		"selected_perks": selected_perks.duplicate(true),
		"npc_hearts": npc_hearts.duplicate(true),
		"completed_bundles": completed_bundles.duplicate(),
		"bundle_donations": bundle_donations.duplicate(true),
		"claimed_heart_rewards": claimed_heart_rewards.duplicate(true),
		"completed_quests_day": completed_quests_day,
		"completed_quests_today": completed_quests_today.duplicate(),
		"gifts_day": gifts_day,
		"gifts_today": gifts_today.duplicate(true),
	}


func apply_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	bosses_defeated.clear()
	for b: Variant in d.get("bosses_defeated", []) as Array:
		bosses_defeated.append(str(b))
	if d.get("boss_kill_counts", null) is Dictionary:
		boss_kill_counts = (d["boss_kill_counts"] as Dictionary).duplicate(true)
	mine_elevator_max = maxi(0, int(d.get("mine_elevator_max", 0)))
	max_mine_floor_reached = maxi(0, int(d.get("max_mine_floor_reached", 0)))
	eclipse_awakened = bool(d.get("eclipse_awakened", false))
	heart_crystals_used = clampi(int(d.get("heart_crystals_used", 0)), 0, HEART_CRYSTAL_CAP)
	mana_crystals_used = clampi(int(d.get("mana_crystals_used", 0)), 0, STARLIGHT_CRYSTAL_CAP)
	if d.get("skill_xp", null) is Dictionary:
		var raw_xp: Dictionary = d["skill_xp"] as Dictionary
		for tk: String in ["mining", "farming", "fishing", "combat"]:
			skill_xp[tk] = maxi(0, int(raw_xp.get(tk, 0)))
	if d.get("selected_perks", null) is Dictionary:
		selected_perks = (d["selected_perks"] as Dictionary).duplicate(true)
	if d.get("npc_hearts", null) is Dictionary:
		npc_hearts = (d["npc_hearts"] as Dictionary).duplicate(true)
	completed_bundles.clear()
	for cb: Variant in d.get("completed_bundles", []) as Array:
		completed_bundles.append(str(cb))
	if d.get("bundle_donations", null) is Dictionary:
		bundle_donations = (d["bundle_donations"] as Dictionary).duplicate(true)
	if d.get("claimed_heart_rewards", null) is Dictionary:
		claimed_heart_rewards = (d["claimed_heart_rewards"] as Dictionary).duplicate(true)
	completed_quests_day = int(d.get("completed_quests_day", 0))
	completed_quests_today.clear()
	for qid: Variant in d.get("completed_quests_today", []) as Array:
		completed_quests_today.append(str(qid))
	gifts_day = int(d.get("gifts_day", 0))
	if d.get("gifts_today", null) is Dictionary:
		gifts_today = (d["gifts_today"] as Dictionary).duplicate(true)


func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
