class_name DurabilityScrapSystem
extends RefCounted
## DurabilityScrapSystem — Non-Destructive Durability Floor (60% speed penalty at 0), Scrap Recycling & Split-Retention Tombstones (v4.6).

const MAX_DURABILITY: int = 100
const DEGRADED_COOLDOWN_MULT: float = 1.60


static func get_slot_durability(sl: Dictionary) -> int:
	return clampi(int(sl.get("dur", MAX_DURABILITY)), 0, MAX_DURABILITY)


static func get_cooldown_multiplier(sl: Dictionary) -> float:
	# Bridge #1: 0-durability gear never vanishes and retains Tool-Power, suffering only 60% slower cadence.
	return DEGRADED_COOLDOWN_MULT if get_slot_durability(sl) <= 0 else 1.0


static func wear_selected_tool(inv: InventoryComponent, amount: int = 1) -> int:
	if inv == null or amount <= 0: return MAX_DURABILITY
	var sl: Dictionary = inv.get_selected_slot()
	if sl.is_empty(): return MAX_DURABILITY
	var cur: int = get_slot_durability(sl)
	var next_d: int = maxi(0, cur - amount)
	sl["dur"] = next_d
	if cur > 0 and next_d == 0:
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal(&"toast_requested", "Tool worn to 0%%! Swing speed -60%% (keeps power). Repair with Scrap Parts [R]!", Color(1.0, 0.72, 0.36))
	return next_d


static func repair_selected(inv: InventoryComponent) -> Dictionary:
	if inv == null: return {"ok": false, "reason": "No inventory"}
	var sl: Dictionary = inv.get_selected_slot()
	if sl.is_empty(): return {"ok": false, "reason": "Select a tool or weapon to repair."}
	if get_slot_durability(sl) >= MAX_DURABILITY:
		return {"ok": false, "reason": "Selected gear is already at 100% durability."}
	var used_scrap: bool = false
	if inv.count_item("mat_scrap_parts") >= 2:
		inv.consume_item("mat_scrap_parts", 2)
		used_scrap = true
	elif inv.gold >= 10:
		inv.gold -= 10
	else:
		return {"ok": false, "reason": "Need 2 Scrap Parts or 10g to repair!"}
	sl["dur"] = MAX_DURABILITY
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(&"inventory_changed")
		eb.emit_signal(&"toast_requested", "Repaired to 100%%! (%s)" % ("-2 Scrap Parts" if used_scrap else "-10g"), Color(0.62, 1.0, 0.74))
	return {"ok": true, "used_scrap": used_scrap}


static func salvage_slot(inv: InventoryComponent, slot_idx: int) -> Dictionary:
	if inv == null or slot_idx < 0 or slot_idx >= inv.slots.size():
		return {"ok": false, "reason": "Invalid slot"}
	var sl: Dictionary = inv.slots[slot_idx]
	var iid: String = str(sl.get("id", ""))
	if iid.is_empty(): return {"ok": false, "reason": "Empty slot"}
	var gd: Node = _gd()
	var def: Dictionary = gd.call("get_item", iid) as Dictionary if gd != null else {}
	var itype: String = str(def.get("type", ""))
	if not (itype in ["weapon", "tool", "armor", "accessory", "offhand"]):
		return {"ok": false, "reason": "Only gear can be salvaged into Scrap Parts."}
	var yield_n: int = maxi(2, int(int(def.get("value", 20)) / 15))
	inv.slots[slot_idx] = {}
	inv.add_item("mat_scrap_parts", yield_n)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(&"toast_requested", "Salvaged %s -> +%d Scrap Parts" % [str(def.get("name", iid)), yield_n], Color(0.88, 0.84, 0.62))
	return {"ok": true, "scrap": yield_n}


static func create_tombstone_from_backpack(inv: InventoryComponent, floor_idx: int, cell: Vector2i, existing: Dictionary = {}) -> Dictionary:
	# Layer 7 Split-Retention Corpse Recovery: keep armor, accessories, Off-Hand & 10-slot hotbar (0..9).
	# Only backpack loot (slots 10..39) is placed inside the permanent map-marked tombstone.
	var stored: Array[Dictionary] = []
	if not existing.is_empty():
		for prev_v: Variant in existing.get("items", []) as Array:
			if prev_v is Dictionary and not (prev_v as Dictionary).is_empty():
				stored.append((prev_v as Dictionary).duplicate(true))
	var moved_new: bool = false
	if inv != null:
		for i: int in range(InventoryComponent.HOTBAR_SIZE, inv.slots.size()):
			if not inv.slots[i].is_empty():
				stored.append(inv.slots[i].duplicate(true))
				inv.slots[i] = {}
				moved_new = true
		if moved_new:
			var eb: Node = _eb()
			if eb != null: eb.emit_signal(&"inventory_changed")
	if stored.is_empty():
		return {}
	return {"floor": floor_idx, "x": cell.x, "y": cell.y, "items": stored}


static func recover_tombstone(inv: InventoryComponent, tomb: Dictionary) -> int:
	if inv == null or tomb.is_empty(): return 0
	var items: Array = tomb.get("items", []) as Array
	var remaining: Array[Dictionary] = []
	var recovered: int = 0
	for it_v: Variant in items:
		if not (it_v is Dictionary): continue
		var it: Dictionary = (it_v as Dictionary).duplicate(true)
		var iid: String = str(it.get("id", ""))
		var qty: int = int(it.get("qty", 1))
		if iid.is_empty() or qty <= 0: continue
		if it.has("prefix") or it.has("dur"):
			var placed: bool = false
			for s_i: int in range(inv.slots.size()):
				if inv.slots[s_i].is_empty():
					inv.slots[s_i] = it; recovered += qty; placed = true; break
			if not placed: remaining.append(it)
		else:
			var added: int = inv.add_item(iid, qty)
			recovered += added
			if added < qty:
				it["qty"] = qty - added
				remaining.append(it)
	if remaining.is_empty():
		tomb.clear()
	else:
		tomb["items"] = remaining
	if recovered > 0:
		var eb: Node = _eb()
		if eb != null: eb.emit_signal(&"inventory_changed")
	return recovered


static func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


static func _eb() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
