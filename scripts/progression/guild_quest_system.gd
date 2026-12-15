class_name GuildQuestSystem
extends Node
## GuildQuestSystem — Daily Guild Board Quests, NPC Gifting & 3/6/10-Heart Milestones (v4.5.0).

const DAILY_QUEST_COUNT: int = 3
const MAX_GIFTS_PER_NPC_DAY: int = 2

var state: ProgressionState = null
var current_day: int = 1


func setup(p_state: ProgressionState) -> void:
	state = p_state


func sync_day(day: int) -> void:
	current_day = maxi(1, day)
	if state == null:
		return
	if state.completed_quests_day != current_day:
		state.completed_quests_day = current_day
		state.completed_quests_today.clear()
	if state.gifts_day != current_day:
		state.gifts_day = current_day
		state.gifts_today.clear()


func get_daily_quests(day: int = -1) -> Array[Dictionary]:
	var d: int = current_day if day < 0 else maxi(1, day)
	var gd: Node = _gd()
	var qdata: Dictionary = gd.call("get_quests_data") as Dictionary if gd != null else {}
	var all_q: Array = qdata.get("daily_quests", []) as Array
	if all_q.is_empty():
		return []
	var out: Array[Dictionary] = []
	var start_idx: int = ((d - 1) * 2) % all_q.size()
	for i: int in range(mini(DAILY_QUEST_COUNT, all_q.size())):
		var qd: Dictionary = all_q[(start_idx + i) % all_q.size()] as Dictionary
		out.append(qd)
	return out


func is_quest_completed(quest_id: String) -> bool:
	return state != null and state.completed_quests_today.has(quest_id)


func turn_in_quest(quest_id: String, inv: InventoryComponent, skills: SkillMasterySystem = null, paper_doll: PaperDoll2D = null) -> Dictionary:
	if state == null or inv == null or is_quest_completed(quest_id):
		return {"ok": false, "reason": "Already completed today!"}
	for q: Dictionary in get_daily_quests():
		if str(q.get("id", "")) != quest_id:
			continue
		var req_id: String = str(q.get("req_item", ""))
		var req_qty: int = maxi(1, int(q.get("req_qty", 1)))
		if inv.count_item(req_id) < req_qty:
			return {"ok": false, "reason": "Need %d more %s!" % [req_qty - inv.count_item(req_id), req_id]}
		inv.consume_item(req_id, req_qty)
		var g_rew: int = int(q.get("reward_gold", 60))
		inv.gold += g_rew
		state.completed_quests_today.append(quest_id)
		if skills != null:
			skills.grant_xp(str(q.get("reward_xp_track", "mining")), int(q.get("reward_xp", 40)))
		var nid: String = str(q.get("npc_id", "npc_guide_lyra"))
		var new_h: int = state.add_npc_friendship(nid, 80)
		_check_heart_rewards(nid, new_h, inv, paper_doll)
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal(&"inventory_changed")
			eb.emit_signal(&"toast_requested", "Quest Complete: %s (+%dg, +80 Friendship)!" % [str(q.get("title", quest_id)), g_rew], Color(0.62, 1.0, 0.72))
		return {"ok": true, "gold": g_rew, "hearts": new_h}
	return {"ok": false, "reason": "Quest not active today"}


func get_npc_profile(npc_id: String) -> Dictionary:
	var gd: Node = _gd()
	var qdata: Dictionary = gd.call("get_quests_data") as Dictionary if gd != null else {}
	var profiles: Dictionary = qdata.get("npc_profiles", {}) as Dictionary
	return profiles.get(npc_id, {}) as Dictionary


func get_shop_discount_mult(npc_id: String) -> float:
	if state != null and state.get_npc_hearts(npc_id) >= 3:
		return 0.85
	return 1.0


func gift_selected_item(npc_id: String, inv: InventoryComponent, paper_doll: PaperDoll2D = null) -> Dictionary:
	if state == null or inv == null or npc_id.is_empty():
		return {"ok": false, "reason": "Cannot gift right now"}
	var given: int = int(state.gifts_today.get(npc_id, 0))
	if given >= MAX_GIFTS_PER_NPC_DAY:
		return {"ok": false, "reason": "Already gifted %d times today!" % MAX_GIFTS_PER_NPC_DAY}
	var sl: Dictionary = inv.get_selected_slot()
	var iid: String = str(sl.get("id", ""))
	if iid.is_empty():
		return {"ok": false, "reason": "Select an item in your hotbar to gift!"}
	if not inv.consume_selected(1):
		return {"ok": false, "reason": "Unable to consume selected item"}
	var prof: Dictionary = get_npc_profile(npc_id)
	var loved: Array = prof.get("loved", []) as Array
	var liked: Array = prof.get("liked", []) as Array
	var pts: int = 50 if loved.has(iid) else (25 if liked.has(iid) else 12)
	var react: String = "LOVED it! (+50)" if pts == 50 else ("liked it! (+25)" if pts == 25 else "appreciated the gift (+12)")
	state.gifts_today[npc_id] = given + 1
	var new_h: int = state.add_npc_friendship(npc_id, pts)
	var reward_msg: String = _check_heart_rewards(npc_id, new_h, inv, paper_doll)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(&"toast_requested", "Gift %s  |  %d/10 Hearts%s" % [react, new_h, (" — " + reward_msg) if not reward_msg.is_empty() else ""], Color(1.0, 0.78, 0.88))
	return {"ok": true, "pts": pts, "hearts": new_h, "reward": reward_msg}


func _check_heart_rewards(npc_id: String, hearts: int, inv: InventoryComponent, paper_doll: PaperDoll2D) -> String:
	var prof: Dictionary = get_npc_profile(npc_id)
	if prof.is_empty():
		return ""
	var msg: String = ""
	if hearts >= 3 and not bool(state.claimed_heart_rewards.get(npc_id + ":3", false)):
		state.claimed_heart_rewards[npc_id + ":3"] = true
		msg = "15% Shop Discount Unlocked!"
	if hearts >= 6 and not bool(state.claimed_heart_rewards.get(npc_id + ":6", false)):
		state.claimed_heart_rewards[npc_id + ":6"] = true
		var gift_id: String = str(prof.get("lv6_gift", ""))
		if not gift_id.is_empty() and inv != null:
			inv.add_item(gift_id, 1)
		msg = str(prof.get("lv6_line", "6-Heart Gift Received!"))
	if hearts >= 10 and not bool(state.claimed_heart_rewards.get(npc_id + ":10", false)):
		state.claimed_heart_rewards[npc_id + ":10"] = true
		var dye_id: String = str(prof.get("lv10_dye", ""))
		if not dye_id.is_empty() and paper_doll != null:
			paper_doll.apply_dye_by_id(dye_id)
		msg = str(prof.get("lv10_line", "10-Heart Exclusive Dye Unlocked!"))
	return msg


func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
