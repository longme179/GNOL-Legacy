class_name ArchiveBundleSystem
extends Node
## ArchiveBundleSystem — 4 Stardew-style Guild Archive Bundles with partial donations & permanent world unlocks (v4.3.0).

var state: ProgressionState = null


func setup(p_state: ProgressionState) -> void:
	state = p_state


func get_bundle_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for b_v: Variant in pdata.get("archive_bundles", []) as Array:
		if b_v is Dictionary:
			out.append(b_v as Dictionary)
	return out


func is_completed(bundle_id: String) -> bool:
	return state != null and state.completed_bundles.has(bundle_id)


func has_greenhouse() -> bool: return is_completed("bundle_meadow_harvest")
func has_waystones() -> bool: return is_completed("bundle_guild_smelter")
func has_quality_tackle() -> bool: return is_completed("bundle_anglers_ledger")
func has_guild_blessing() -> bool: return is_completed("bundle_arcane_relic")


func get_donated_qty(bundle_id: String, item_id: String) -> int:
	if state == null:
		return 0
	var bmap: Dictionary = state.bundle_donations.get(bundle_id, {}) as Dictionary
	return maxi(0, int(bmap.get(item_id, 0)))


func donate_for_bundle(bundle_id: String, inv: InventoryComponent) -> Dictionary:
	if state == null or inv == null:
		return {"ok": false, "donated": 0, "completed": false}
	if is_completed(bundle_id):
		return {"ok": false, "donated": 0, "completed": true}
	var bdef: Dictionary = _find_bundle(bundle_id)
	if bdef.is_empty():
		return {"ok": false, "donated": 0, "completed": false}
	var reqs: Dictionary = bdef.get("requirements", {}) as Dictionary
	var bmap: Dictionary = (state.bundle_donations.get(bundle_id, {}) as Dictionary).duplicate()
	var total_donated: int = 0
	var all_done: bool = true
	for iid_v: Variant in reqs.keys():
		var iid: String = str(iid_v)
		var need: int = int(reqs[iid_v])
		var cur: int = int(bmap.get(iid, 0))
		if cur < need:
			var have: int = inv.count_item(iid)
			var give: int = mini(need - cur, have)
			if give > 0 and inv.consume_item(iid, give):
				cur += give
				bmap[iid] = cur
				total_donated += give
		if cur < need:
			all_done = false
	state.bundle_donations[bundle_id] = bmap
	var completed_now: bool = false
	if all_done and not state.completed_bundles.has(bundle_id):
		state.completed_bundles.append(bundle_id)
		completed_now = true
		var rtxt: String = str(bdef.get("reward_text", "Archive Reward Unlocked!"))
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal(&"bundle_completed", bundle_id, rtxt)
			eb.emit_signal(&"milestone_unlocked", bundle_id, "%s Completed!" % str(bdef.get("name", bundle_id)))
			eb.emit_signal(&"toast_requested", "%s Complete! %s" % [str(bdef.get("name", bundle_id)), rtxt], Color(0.62, 1.0, 0.74))
	elif total_donated > 0:
		var eb2: Node = _eb()
		if eb2 != null:
			eb2.emit_signal(&"toast_requested", "Donated %d item(s) to %s!" % [total_donated, str(bdef.get("name", bundle_id))], Color(0.96, 0.88, 0.56))
	return {"ok": total_donated > 0 or completed_now, "donated": total_donated, "completed": completed_now}


func get_waystones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for w_v: Variant in pdata.get("waystones", []) as Array:
		if w_v is Dictionary:
			out.append(w_v as Dictionary)
	return out


func _find_bundle(bundle_id: String) -> Dictionary:
	for b: Dictionary in get_bundle_defs():
		if str(b.get("id", "")) == bundle_id:
			return b
	return {}


func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
