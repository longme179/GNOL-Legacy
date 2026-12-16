class_name StratumSaveManager
extends RefCounted
## StratumSaveManager — Stage C: Per-Stratum Persistence (stratum_n.dat), Re-Fracture & 100%-Refundable Gear Infusion (v4.7.0).

const STRATUM_DIR: String = "user://gnol_strata"
const INFUSION_BONUS_PER_LEVEL: float = 0.14
const MAX_INFUSION_LEVEL: int = 5


static func save_stratum_deltas(floor_idx: int, floor_delta: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(STRATUM_DIR)
	var path: String = "%s/stratum_%d.dat" % [STRATUM_DIR, floor_idx]
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(floor_delta))
	return true


static func load_stratum_deltas(floor_idx: int) -> Dictionary:
	var path: String = "%s/stratum_%d.dat" % [STRATUM_DIR, floor_idx]
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


static func refracture_stratum(chunk_mgr: ChunkManager2D, floor_idx: int, new_seed_offset: int) -> bool:
	if chunk_mgr == null or floor_idx <= 0:
		return false
	# Wipe only the target underground stratum delta while keeping Surface (Floor 0) & Core Vault 100% untouched!
	var fk: String = "f%d" % floor_idx
	chunk_mgr.clear_floor_delta(fk)
	var path: String = "%s/stratum_%d.dat" % [STRATUM_DIR, floor_idx]
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if chunk_mgr.generator != null:
		chunk_mgr.generator.stratum_seed_offsets[floor_idx] = new_seed_offset
	if chunk_mgr.active_floor == floor_idx:
		chunk_mgr.switch_floor(floor_idx, Vector2i(0, 2))
	var eb: Node = Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
	if eb != null:
		eb.emit_signal(&"toast_requested", "Stratum F%d Re-Fractured with fresh ore veins & boulders!" % floor_idx, Color(0.96, 0.78, 0.44))
	return true


static func infuse_slot(inv: InventoryComponent, slot_idx: int) -> bool:
	if inv == null or slot_idx < 0 or slot_idx >= inv.slots.size():
		return false
	var sl: Dictionary = inv.slots[slot_idx]
	var iid: String = str(sl.get("id", ""))
	if iid.is_empty():
		return false
	var gd: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null
	if gd != null:
		var itype: String = str((gd.call("get_item", iid) as Dictionary).get("type", ""))
		if itype != "weapon" and itype != "tool":
			return false
	var cur_lvl: int = int(sl.get("infuse_lvl", 0))
	if cur_lvl >= MAX_INFUSION_LEVEL:
		return false
	var cost: int = cur_lvl + 1
	if inv.count_item("item_infusion_core") < cost:
		return false
	if not inv.consume_item("item_infusion_core", cost):
		return false
	sl["infuse_lvl"] = cur_lvl + 1
	sl["infused_cores"] = int(sl.get("infused_cores", 0)) + cost
	var eb: Node = Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
	if eb != null:
		eb.emit_signal(&"inventory_changed")
		eb.emit_signal(&"toast_requested", "Infused to +%d (%.0f%% power)!" % [cur_lvl + 1, (1.0 + float(cur_lvl + 1) * INFUSION_BONUS_PER_LEVEL) * 100.0], Color(0.84, 0.66, 0.98))
	return true


static func deinfuse_slot(inv: InventoryComponent, slot_idx: int) -> int:
	if inv == null or slot_idx < 0 or slot_idx >= inv.slots.size():
		return 0
	var sl: Dictionary = inv.slots[slot_idx]
	var invested: int = int(sl.get("infused_cores", 0))
	if invested <= 0:
		return 0
	var eb: Node = Engine.get_main_loop().root.get_node_or_null("/root/EventBus") if Engine.get_main_loop() is SceneTree else null
	var added: int = inv.add_item("item_infusion_core", invested)
	if added <= 0:
		if eb != null:
			eb.emit_signal(&"toast_requested", "Backpack full — free a slot to De-Infuse!", Color(0.96, 0.46, 0.42))
		return 0
	sl["infused_cores"] = invested - added
	if int(sl["infused_cores"]) <= 0:
		sl["infuse_lvl"] = 0
		sl["infused_cores"] = 0
	if eb != null:
		eb.emit_signal(&"inventory_changed")
		eb.emit_signal(&"toast_requested", "100%% Refund: +%d Infusion Core(s) recovered!" % added, Color(0.58, 0.92, 0.72))
	return added


static func export_offsets(gen: WorldGenerator2D) -> Dictionary:
	var out: Dictionary = {}
	if gen == null: return out
	for k_v: Variant in gen.stratum_seed_offsets.keys():
		out[str(k_v)] = int(gen.stratum_seed_offsets[k_v])
	return out


static func apply_offsets(gen: WorldGenerator2D, saved: Dictionary) -> void:
	if gen == null: return
	gen.stratum_seed_offsets.clear()
	for k_v: Variant in saved.keys():
		gen.stratum_seed_offsets[int(str(k_v))] = int(saved[k_v])


static func get_infusion_mult(slot_dict: Dictionary) -> float:
	var lvl: int = clampi(int(slot_dict.get("infuse_lvl", 0)), 0, MAX_INFUSION_LEVEL)
	return 1.0 + float(lvl) * INFUSION_BONUS_PER_LEVEL
