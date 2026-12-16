class_name InventoryComponent
extends RefCounted
## InventoryComponent — 40-slot Inventory, Armor, 5 Passive Accessories, Singular Off-Hand & Magnet Radius (v4.8.0).

const SLOT_COUNT: int = 40
const HOTBAR_SIZE: int = 10
const ACCESSORY_SLOTS: int = 5
const MAX_DODGE_CAP: float = 0.90

var slots: Array[Dictionary] = []
var armor: Dictionary = {"head": "", "body": "", "legs": ""}
var equip: Dictionary = {"offhand": "off_dash_feather"}
var accessories: Array[String] = ["", "", "", "", ""]
var acc_prefixes: Array[String] = ["", "", "", "", ""]
var selected_hotbar: int = 0
var gold: int = 50


func _init() -> void:
	slots.clear()
	for _i: int in range(SLOT_COUNT):
		slots.append({})


func give_starter_kit() -> void:
	add_item("tool_wood_pick", 1); add_item("tool_wood_axe", 1); add_item("wpn_copper_blade", 1)
	add_item("tool_hoe", 1); add_item("tool_watering_can", 1); add_item("tool_fishing_rod", 1)
	add_item("place_torch", 8); add_item("seed_sunblossom", 4); add_item("pot_hearth_tea", 2)
	add_item("mat_wood_wall", 12); add_item("mat_scrap_parts", 6)


func get_selected_slot() -> Dictionary:
	return slots[clampi(selected_hotbar, 0, HOTBAR_SIZE - 1)]


func select_hotbar(idx: int) -> void:
	selected_hotbar = posmod(idx, HOTBAR_SIZE)
	_emit_change(true)


func add_item(item_id: String, qty: int = 1) -> int:
	if item_id.is_empty() or qty <= 0: return 0
	var gd: Node = _gd()
	var def: Dictionary = gd.call("get_item", item_id) as Dictionary if gd != null else {}
	var max_stack: int = maxi(1, int(def.get("max_stack", 99)))
	var rem: int = qty
	for i: int in range(SLOT_COUNT):
		if rem <= 0: break
		var sl: Dictionary = slots[i]
		if str(sl.get("id", "")) == item_id and int(sl.get("qty", 0)) < max_stack:
			var add_n: int = mini(rem, max_stack - int(sl.get("qty", 0)))
			sl["qty"] = int(sl["qty"]) + add_n; rem -= add_n
	for i: int in range(SLOT_COUNT):
		if rem <= 0: break
		if slots[i].is_empty():
			var add_n: int = mini(rem, max_stack)
			slots[i] = {"id": item_id, "qty": add_n}; rem -= add_n
	if rem != qty: _emit_change(false)
	return qty - rem


func count_item(item_id: String) -> int:
	var total: int = 0
	for sl: Dictionary in slots:
		if str(sl.get("id", "")) == item_id: total += int(sl.get("qty", 0))
	return total


func consume_item(item_id: String, qty: int = 1) -> bool:
	if count_item(item_id) < qty: return false
	var rem: int = qty
	for i: int in range(SLOT_COUNT):
		if rem <= 0: break
		var sl: Dictionary = slots[i]
		if str(sl.get("id", "")) == item_id:
			var take: int = mini(rem, int(sl.get("qty", 0)))
			sl["qty"] = int(sl["qty"]) - take; rem -= take
			if int(sl["qty"]) <= 0: slots[i] = {}
	_emit_change(false)
	return true


func consume_selected(qty: int = 1) -> bool:
	var sl: Dictionary = get_selected_slot()
	if sl.is_empty() or int(sl.get("qty", 0)) < qty: return false
	sl["qty"] = int(sl["qty"]) - qty
	if int(sl["qty"]) <= 0: slots[selected_hotbar] = {}
	_emit_change(false)
	return true


func equip_from_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= SLOT_COUNT: return false
	var sl: Dictionary = slots[slot_idx]
	if sl.is_empty(): return false
	var item_id: String = str(sl.get("id", ""))
	var gd: Node = _gd()
	var def: Dictionary = gd.call("get_item", item_id) as Dictionary if gd != null else {}
	var itype: String = str(def.get("type", ""))
	if itype == "armor":
		var aslot: String = str(def.get("armor_slot", "body"))
		var prev: String = str(armor.get(aslot, ""))
		armor[aslot] = item_id
		slots[slot_idx] = {"id": prev, "qty": 1} if not prev.is_empty() else {}
		_emit_change(false); return true
	if itype == "offhand":
		var prev_o: String = str(equip.get("offhand", ""))
		equip["offhand"] = item_id
		slots[slot_idx] = {"id": prev_o, "qty": 1} if not prev_o.is_empty() else {}
		_emit_change(false); return true
	if itype == "accessory":
		var target_i: int = accessories.find("")
		if target_i < 0: target_i = 0
		var prev_a: String = accessories[target_i]
		var prev_p: String = acc_prefixes[target_i] if target_i < acc_prefixes.size() else ""
		accessories[target_i] = item_id
		acc_prefixes[target_i] = str(sl.get("prefix", ""))
		if not prev_a.is_empty():
			var out_sl: Dictionary = {"id": prev_a, "qty": 1}
			if not prev_p.is_empty(): out_sl["prefix"] = prev_p
			slots[slot_idx] = out_sl
		else:
			slots[slot_idx] = {}
		_emit_change(false); return true
	return false


func compute_stat_bonuses() -> Dictionary:
	var defense: int = 0; var max_hp: int = 0; var max_mana: int = 0; var dmg: int = 0
	var speed: float = 0.0; var dodge: float = 0.0; var magnet_radius: float = 0.0
	var mining_mult: float = 1.0; var magic_mult: float = 1.0
	var minion_bonus: int = 0; var thorns: int = 0
	var set_name: String = ""; var set_desc: String = ""
	var gd: Node = _gd()
	if gd == null:
		return {"defense": 0, "max_hp": 0, "max_mana": 0, "damage": 0, "speed": 0.0, "dodge": 0.0, "magnet_radius": 0.0, "mining_mult": 1.0, "magic_mult": 1.0, "minion_bonus": 0, "thorns": 0, "set_name": "", "set_desc": ""}
	var ids: Array[String] = []
	for k: Variant in armor.values():
		if not str(k).is_empty(): ids.append(str(k))
	for i: int in range(accessories.size()):
		if not accessories[i].is_empty():
			ids.append(accessories[i])
			var ap: String = acc_prefixes[i] if i < acc_prefixes.size() else ""
			if not ap.is_empty():
				var pdef: Dictionary = ReforgeTinkerSystem.get_prefix_def(ap)
				defense += int(pdef.get("def", 0)); max_mana += int(pdef.get("mana", 0)); speed += float(pdef.get("spd", 0.0))
	for iid: String in ids:
		var d: Dictionary = gd.call("get_item", iid) as Dictionary
		defense += int(d.get("defense", 0)); max_hp += int(d.get("max_hp_bonus", 0))
		max_mana += int(d.get("max_mana_bonus", 0)); dmg += int(d.get("damage_bonus", 0))
		speed += float(d.get("speed_bonus", 0.0)); dodge += float(d.get("dodge_bonus", 0.0))
		magnet_radius += float(d.get("magnet_radius", 0.0))
	var aset: Dictionary = ReforgeTinkerSystem.evaluate_armor_set(self)
	if not aset.is_empty():
		defense += int(aset.get("defense", 0)); max_hp += int(aset.get("max_hp", 0))
		max_mana += int(aset.get("max_mana", 0)); dmg += int(aset.get("damage", 0))
		speed += float(aset.get("speed", 0.0)); mining_mult *= float(aset.get("mining_mult", 1.0))
		magic_mult *= float(aset.get("magic_mult", 1.0)); minion_bonus += int(aset.get("minion_bonus", 0))
		thorns += int(aset.get("thorns", 0)); set_name = str(aset.get("name", "")); set_desc = str(aset.get("desc", ""))
	return {
		"defense": defense, "max_hp": max_hp, "max_mana": max_mana, "damage": dmg,
		"speed": speed, "dodge": minf(MAX_DODGE_CAP, dodge), "magnet_radius": magnet_radius, "mining_mult": mining_mult,
		"magic_mult": magic_mult, "minion_bonus": minion_bonus, "thorns": thorns, "set_name": set_name, "set_desc": set_desc
	}


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true), "armor": armor.duplicate(true), "equip": equip.duplicate(true), "accessories": accessories.duplicate(), "acc_prefixes": acc_prefixes.duplicate(), "selected": selected_hotbar, "gold": gold}


func apply_dict(d: Dictionary) -> void:
	var raw_s: Variant = d.get("slots", null)
	if raw_s is Array and (raw_s as Array).size() == SLOT_COUNT:
		slots.clear()
		for entry: Variant in raw_s as Array:
			slots.append(entry as Dictionary if entry is Dictionary else {})
	if d.get("armor", null) is Dictionary: armor = (d["armor"] as Dictionary).duplicate(true)
	if d.get("equip", null) is Dictionary: equip = (d["equip"] as Dictionary).duplicate(true)
	if str(equip.get("offhand", "")).is_empty(): equip["offhand"] = "off_dash_feather"
	if d.get("accessories", null) is Array:
		accessories.clear()
		for a: Variant in d["accessories"] as Array: accessories.append(str(a))
		while accessories.size() < ACCESSORY_SLOTS: accessories.append("")
	acc_prefixes = ["", "", "", "", ""]
	if d.get("acc_prefixes", null) is Array:
		var raw_p: Array = d["acc_prefixes"] as Array
		for i: int in range(mini(ACCESSORY_SLOTS, raw_p.size())): acc_prefixes[i] = str(raw_p[i])
	selected_hotbar = clampi(int(d.get("selected", 0)), 0, HOTBAR_SIZE - 1)
	gold = int(d.get("gold", 50))
	_emit_change(true)


func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null


func _emit_change(emit_hotbar: bool) -> void:
	var eb: Node = Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
	if eb != null:
		eb.emit_signal(&"inventory_changed")
		if emit_hotbar: eb.emit_signal(&"hotbar_selected", selected_hotbar)
