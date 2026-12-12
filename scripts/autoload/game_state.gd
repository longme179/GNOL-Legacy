extends Node
## GameState — single source of truth for the current run (Autoload #2).
## Pure data + tiny mutators; serialized via SaveManager.

enum Mode { EXPLORATION, TACTICAL_COMBAT, HIDEOUT_BUILD, PAUSED }

const SNAPSHOT_SCHEMA_VERSION: int = 1
const PLAYER_ACTOR_ID: StringName = &"player"
const DEFAULT_RUN_SEED: String = "GNOL-PHASE0-SEED"
const DEFAULT_PLAYER_CELL: Vector2i = Vector2i(5, 5)
const DEFAULT_PLAYER_FACING: Vector2i = Vector2i(0, 1)
const DYE_PALETTE_IDS: Array[StringName] = [&"DYE_GUILD_CLASSIC", &"DYE_EMBER_GOLD", &"DYE_CELESTIAL_MINT", &"DYE_TWILIGHT_ARCHIVE"]

var current_mode: Mode = Mode.EXPLORATION
var mode_before_pause: Mode = Mode.EXPLORATION
var run_seed: String = DEFAULT_RUN_SEED
var current_turn: int = 0
var player_cell: Vector2i = DEFAULT_PLAYER_CELL
var player_facing: Vector2i = DEFAULT_PLAYER_FACING
var active_dye_index: int = 0
var move_used_this_turn: bool = false
var combat_snapshot: Dictionary = {}
var rng_snapshot: Dictionary = {}
var inventory_items: Array[ItemInstance] = []
var equipped_gear: Dictionary = {}
var rune_counts: Dictionary = {}
var modal_stack: Array[StringName] = []
var rift_floor: int = 1
var rift_max_floor_reached: int = 1
var rift_extractions_count: int = 0
var rift_pending_loot: Array[ItemInstance] = []
var banked_loot_stash: Array[ItemInstance] = []
var meta_progression: Dictionary = MetaProgressionState.ensure_defaults({})

func cycle_dye_palette() -> StringName:
	active_dye_index = (active_dye_index + 1) % DYE_PALETTE_IDS.size()
	var palette_id: StringName = DYE_PALETTE_IDS[active_dye_index]
	EventBus.dye_palette_changed.emit(active_dye_index, palette_id)
	return palette_id

func get_active_dye_id() -> StringName:
	return DYE_PALETTE_IDS[clampi(active_dye_index, 0, DYE_PALETTE_IDS.size() - 1)]

func set_paused_mode(paused: bool) -> void:
	if paused:
		if current_mode != Mode.PAUSED:
			mode_before_pause = current_mode
		current_mode = Mode.PAUSED
	elif current_mode == Mode.PAUSED:
		current_mode = mode_before_pause

func is_paused() -> bool:
	return current_mode == Mode.PAUSED

func reset_run(seed_text: String = DEFAULT_RUN_SEED) -> void:
	current_mode = Mode.EXPLORATION
	mode_before_pause = Mode.EXPLORATION
	run_seed = seed_text
	current_turn = 0
	player_cell = DEFAULT_PLAYER_CELL
	player_facing = DEFAULT_PLAYER_FACING
	move_used_this_turn = false
	combat_snapshot = {}
	rng_snapshot = {}
	inventory_items.clear()
	equipped_gear.clear()
	rune_counts.clear()
	modal_stack.clear()
	rift_floor = 1
	rift_pending_loot.clear()
	_broadcast_restored_state()

func push_modal(modal_id: StringName) -> void:
	if modal_id == &"":
		return
	modal_stack.erase(modal_id)
	modal_stack.append(modal_id)
	EventBus.modal_stack_changed.emit(get_top_modal())

func pop_modal(modal_id: StringName = &"") -> StringName:
	if modal_stack.is_empty():
		return &""
	var removed: StringName = &""
	if modal_id == &"" or modal_stack[modal_stack.size() - 1] == modal_id:
		removed = modal_stack.pop_back() as StringName
	elif modal_stack.has(modal_id):
		modal_stack.erase(modal_id)
		removed = modal_id
	if removed != &"":
		EventBus.modal_stack_changed.emit(get_top_modal())
	return removed

func get_top_modal() -> StringName:
	return &"" if modal_stack.is_empty() else modal_stack[modal_stack.size() - 1]

func has_open_modals() -> bool:
	return not modal_stack.is_empty()

func clear_modal_stack() -> void:
	if not modal_stack.is_empty():
		modal_stack.clear()
		EventBus.modal_stack_changed.emit(&"")

func add_inventory_item(item: ItemInstance) -> bool:
	if item == null or item.instance_id.is_empty() or find_any_item(item.instance_id) != null:
		return false
	inventory_items.append(item)
	EventBus.inventory_changed.emit()
	return true

func find_inventory_item(instance_id: String) -> ItemInstance:
	var idx: int = InventoryState.find_item_index(inventory_items, instance_id)
	return inventory_items[idx] if idx >= 0 else null

func find_any_item(instance_id: String) -> ItemInstance:
	return InventoryState.find_any_item(inventory_items, equipped_gear, instance_id)

func get_equipped_item(slot: StringName) -> ItemInstance:
	var val: Variant = equipped_gear.get(slot, null)
	return val as ItemInstance if val is ItemInstance else null

func get_equipped_items_array() -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq: ItemInstance = get_equipped_item(slot)
		if eq != null:
			out.append(eq)
	return out

func equip_inventory_item(instance_id: String) -> bool:
	var slot: StringName = InventoryState.equip_item(inventory_items, equipped_gear, instance_id)
	if slot == &"":
		return false
	EventBus.item_equipped.emit(slot, instance_id)
	EventBus.inventory_changed.emit()
	return true

func unequip_slot(slot: StringName) -> bool:
	var current: ItemInstance = get_equipped_item(slot)
	if current == null:
		return false
	equipped_gear.erase(slot)
	inventory_items.append(current)
	EventBus.item_equipped.emit(slot, "")
	EventBus.inventory_changed.emit()
	return true

func drop_inventory_item(instance_id: String) -> bool:
	var idx: int = InventoryState.find_item_index(inventory_items, instance_id)
	if idx < 0:
		return false
	inventory_items.remove_at(idx)
	EventBus.item_dropped.emit(instance_id)
	EventBus.inventory_changed.emit()
	return true

func add_rune(rune_id: StringName, amount: int = 1) -> void:
	if not InventoryState.is_valid_rune(rune_id) or amount <= 0:
		return
	rune_counts[rune_id] = maxi(0, int(rune_counts.get(rune_id, 0))) + amount
	EventBus.inventory_changed.emit()

func get_rune_count(rune_id: StringName) -> int:
	return maxi(0, int(rune_counts.get(rune_id, 0)))

func socket_rune_on_item(instance_id: String, rune_id: StringName) -> bool:
	if not InventoryState.socket_rune(inventory_items, equipped_gear, rune_counts, instance_id, rune_id):
		return false
	EventBus.rune_socketed.emit(instance_id, rune_id)
	EventBus.inventory_changed.emit()
	return true

func add_rift_pending_loot(item: ItemInstance) -> bool:
	if item == null or item.instance_id.is_empty():
		return false
	rift_pending_loot.append(item)
	return true

func clear_banked_loot_stash() -> void:
	banked_loot_stash.clear(); rift_extractions_count = 0; rift_max_floor_reached = 1
	meta_progression["banked_stash"] = []

func to_snapshot_dict() -> Dictionary:
	var saved_mode: Mode = mode_before_pause if current_mode == Mode.PAUSED else current_mode
	var snapshot: Dictionary = {
		"schema_version": SNAPSHOT_SCHEMA_VERSION,
		"run_seed": run_seed,
		"current_turn": current_turn,
		"mode": str(Mode.keys()[saved_mode]),
		"player_cell": [player_cell.x, player_cell.y],
		"player_facing": [player_facing.x, player_facing.y],
		"active_dye_index": active_dye_index,
		"move_used_this_turn": move_used_this_turn,
	}
	if not combat_snapshot.is_empty():
		snapshot["combat_snapshot"] = combat_snapshot.duplicate(true)
	if not rng_snapshot.is_empty():
		snapshot["rng_snapshot"] = rng_snapshot.duplicate(true)
	InventoryState.write_snapshot_fields(snapshot, inventory_items, equipped_gear, rune_counts)
	WaypointExtractor.write_rift_snapshot(snapshot, rift_floor, rift_max_floor_reached, rift_extractions_count, rift_pending_loot, banked_loot_stash)
	return snapshot

func apply_snapshot_dict(data: Dictionary) -> void:
	if int(data.get("schema_version", 0)) != SNAPSHOT_SCHEMA_VERSION:
		push_warning("GameState: unsupported snapshot schema_version, ignoring snapshot.")
		return
	run_seed = str(data.get("run_seed", DEFAULT_RUN_SEED))
	current_turn = maxi(0, int(data.get("current_turn", 0)))
	var mode_name: String = str(data.get("mode", "EXPLORATION"))
	var mode_index: int = Mode.keys().find(mode_name)
	current_mode = Mode.EXPLORATION if mode_index < 0 or mode_index == Mode.PAUSED else mode_index as Mode
	mode_before_pause = current_mode
	player_cell = _read_vec2i(data.get("player_cell", null), DEFAULT_PLAYER_CELL)
	player_facing = _read_vec2i(data.get("player_facing", null), DEFAULT_PLAYER_FACING)
	if absi(player_facing.x) + absi(player_facing.y) != 1:
		player_facing = DEFAULT_PLAYER_FACING
	active_dye_index = posmod(int(data.get("active_dye_index", 0)), DYE_PALETTE_IDS.size())
	move_used_this_turn = bool(data.get("move_used_this_turn", false))
	var raw_combat: Variant = data.get("combat_snapshot", {})
	combat_snapshot = (raw_combat as Dictionary).duplicate(true) if raw_combat is Dictionary else {}
	var raw_rng: Variant = data.get("rng_snapshot", {})
	rng_snapshot = (raw_rng as Dictionary).duplicate(true) if raw_rng is Dictionary else {}
	var restored_inv: Dictionary = InventoryState.deserialize_inventory(data)
	inventory_items = restored_inv["inventory_items"] as Array[ItemInstance]
	equipped_gear = restored_inv["equipped_gear"] as Dictionary
	rune_counts = restored_inv["rune_counts"] as Dictionary
	var restored_rift: Dictionary = WaypointExtractor.read_rift_snapshot(data)
	rift_floor = int(restored_rift["rift_floor"])
	rift_max_floor_reached = int(restored_rift["rift_max_floor_reached"])
	rift_extractions_count = int(restored_rift["rift_extractions_count"])
	rift_pending_loot = restored_rift["rift_pending_loot"] as Array[ItemInstance]
	if data.has("banked_loot_stash"):
		banked_loot_stash = restored_rift["banked_loot_stash"] as Array[ItemInstance]
	modal_stack.clear()
	_broadcast_restored_state()

func _broadcast_restored_state() -> void:
	EventBus.dye_palette_changed.emit(active_dye_index, get_active_dye_id())
	EventBus.actor_moved.emit(PLAYER_ACTOR_ID, player_cell, player_cell, player_facing)
	EventBus.inventory_changed.emit()

func _read_vec2i(value: Variant, fallback: Vector2i) -> Vector2i:
	if value is Vector2i:
		return value as Vector2i
	if value is Array:
		var arr: Array = value as Array
		if arr.size() >= 2:
			return Vector2i(int(arr[0]), int(arr[1]))
	return fallback
