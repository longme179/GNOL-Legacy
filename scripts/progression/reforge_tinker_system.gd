class_name ReforgeTinkerSystem
extends RefCounted
## ReforgeTinkerSystem — Pity-Capped Calibration Bench (5-roll guaranteed top tier), 5 Armor Sets & Tinker Combos (v4.6).

const PITY_THRESHOLD: int = 5
static var calibration_pity: int = 0


static func get_prefix_def(prefix_id: String) -> Dictionary:
	if prefix_id.is_empty(): return {}
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for p_v: Variant in pdata.get("reforge_prefixes", []) as Array:
		var pd: Dictionary = p_v as Dictionary
		if str(pd.get("id", "")) == prefix_id: return pd
	return {}


static func get_reforge_cost(item_def: Dictionary, state: ProgressionState = null) -> int:
	var base_cost: int = maxi(15, int(roundf(float(int(item_def.get("value", 40))) * 0.45)))
	if state != null and state.get_npc_hearts("npc_smith_borin") >= 3:
		base_cost = maxi(10, int(roundf(float(base_cost) * 0.85)))
	return base_cost


static func can_reforge_item(item_def: Dictionary) -> bool:
	var t: String = str(item_def.get("type", ""))
	return t == "weapon" or t == "accessory" or t == "tool"


static func reforge_selected_slot(inv: InventoryComponent, state: ProgressionState = null) -> Dictionary:
	if inv == null: return {"ok": false, "reason": "No inventory"}
	var sl: Dictionary = inv.get_selected_slot()
	var iid: String = str(sl.get("id", ""))
	if iid.is_empty(): return {"ok": false, "reason": "Select a Weapon, Tool or Accessory in your hotbar first!"}
	var gd: Node = _gd()
	var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
	if not can_reforge_item(def): return {"ok": false, "reason": "Only Weapons, Tools & Accessories can be reforged!"}
	var cost: int = get_reforge_cost(def, state)
	if inv.gold < cost: return {"ok": false, "reason": "Need %dg to calibrate %s!" % [cost, str(def.get("name", iid))]}
	var prev_p: String = str(sl.get("prefix", ""))
	calibration_pity += 1
	var guaranteed: bool = (calibration_pity >= PITY_THRESHOLD)
	var picked: Dictionary = _roll_top_prefix(prev_p) if guaranteed else _roll_weighted_prefix(prev_p)
	if picked.is_empty(): return {"ok": false, "reason": "No prefixes configured"}
	if guaranteed: calibration_pity = 0
	inv.gold -= cost
	var pid: String = str(picked.get("id", "keen"))
	var pname: String = str(picked.get("name", pid.capitalize()))
	inv.slots[inv.selected_hotbar]["prefix"] = pid
	var pity_tag: String = " [PITY MAX!]" if guaranteed else (" [Pity %d/%d]" % [calibration_pity, PITY_THRESHOLD])
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(&"inventory_changed")
		eb.emit_signal(&"toast_requested", "Calibrated: %s %s!%s (-%dg)" % [pname, str(def.get("name", iid)), pity_tag, cost], Color(0.98, 0.86, 0.44))
	return {"ok": true, "prefix_id": pid, "prefix_name": pname, "cost": cost, "guaranteed": guaranteed, "item_name": str(def.get("name", iid))}


static func evaluate_armor_set(inv: InventoryComponent) -> Dictionary:
	if inv == null: return {}
	var gd: Node = _gd()
	if gd == null: return {}
	var counts: Dictionary = {}
	for v: Variant in inv.armor.values():
		var aid: String = str(v)
		if aid.is_empty(): continue
		var d: Dictionary = gd.call("get_item", aid) as Dictionary
		var sid: String = str(d.get("set_id", ""))
		if not sid.is_empty(): counts[sid] = int(counts.get(sid, 0)) + 1
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary
	for s_v: Variant in pdata.get("armor_sets", []) as Array:
		var sdef: Dictionary = s_v as Dictionary
		if int(counts.get(str(sdef.get("id", "")), 0)) >= int(sdef.get("min_pieces", 2)):
			return sdef
	return {}


static func get_tinker_combos() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for c_v: Variant in pdata.get("tinker_combos", []) as Array:
		if c_v is Dictionary: out.append(c_v as Dictionary)
	return out


static func try_tinker_combine(combo_id: String, inv: InventoryComponent) -> Dictionary:
	if inv == null: return {"ok": false, "reason": "No inventory"}
	for combo: Dictionary in get_tinker_combos():
		if str(combo.get("id", "")) != combo_id: continue
		var inputs: Array = combo.get("inputs", []) as Array
		for req_v: Variant in inputs:
			if inv.count_item(str(req_v)) < 1: return {"ok": false, "reason": "Missing required accessory in backpack!"}
		for req_v2: Variant in inputs: inv.consume_item(str(req_v2), 1)
		var out_id: String = str(combo.get("output", ""))
		inv.add_item(out_id, 1)
		var eb: Node = _eb()
		if eb != null: eb.emit_signal(&"toast_requested", "Tinker's Bench Forged: %s!" % str(combo.get("name", out_id)), Color(0.66, 0.96, 1.0))
		return {"ok": true, "output_id": out_id, "name": str(combo.get("name", out_id))}
	return {"ok": false, "reason": "Unknown tinker combo"}


static func format_item_name(item_def: Dictionary, prefix_id: String) -> String:
	var base: String = str(item_def.get("name", "Item"))
	if prefix_id.is_empty(): return base
	var pdef: Dictionary = get_prefix_def(prefix_id)
	return "%s %s" % [str(pdef.get("name", prefix_id.capitalize())), base]


static func _roll_top_prefix(exclude_id: String) -> Dictionary:
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	var best: Dictionary = {}
	var best_score: float = -99.0
	for p_v: Variant in pdata.get("reforge_prefixes", []) as Array:
		var pd: Dictionary = p_v as Dictionary
		if str(pd.get("id", "")) == exclude_id: continue
		var sc: float = float(pd.get("dmg_mult", 1.0)) + float(pd.get("def", 0)) * 0.05 + float(pd.get("spd", 0.0)) * 0.01
		if sc > best_score:
			best_score = sc; best = pd
	return best


static func _roll_weighted_prefix(exclude_id: String) -> Dictionary:
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	var pool: Array[Dictionary] = []
	var total_w: int = 0
	for p_v: Variant in pdata.get("reforge_prefixes", []) as Array:
		var pd: Dictionary = p_v as Dictionary
		if str(pd.get("id", "")) == exclude_id and (pdata.get("reforge_prefixes", []) as Array).size() > 1: continue
		pool.append(pd); total_w += maxi(1, int(pd.get("weight", 5)))
	if pool.is_empty(): return {}
	var r: int = randi() % maxi(1, total_w)
	var acc: int = 0
	for pd2: Dictionary in pool:
		acc += maxi(1, int(pd2.get("weight", 5)))
		if r < acc: return pd2
	return pool[0]


static func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


static func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
