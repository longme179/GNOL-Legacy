extends SceneTree
## Phase 2 Exit Gate Iteration 4 twin-container & equipped-relic regression suite:
## 1. Equipped extracted relic blocked from find_donatable_item_for_relic() / donate_relic(), allowed after unequip.
## 2. Cold-reboot GuildHallManager.transfer_affix() + I -> X drop + 2nd cold reboot syncs banked_loot_stash twin.
## 3. Cold-reboot InventoryModal rune socketing + 2nd cold reboot syncs banked_loot_stash & autosave.json.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_reset_all_state("GNOL-TWIN-INIT")

	_test_equipped_relic_donation_guard()
	_test_cold_reboot_transfer_affix_twin_sync()
	_test_cold_reboot_rune_socketing_twin_sync()

	_assert(_assertions_passed >= 30, "Expected >= 30 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_phase2_twin_sync_regressions.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)
	return true


func _assert(cond: bool, msg: String) -> void:
	if cond: _assertions_passed += 1
	else: _failures.append(msg)

func _test_equipped_relic_donation_guard() -> void:
	_reset_all_state("GNOL-TWIN-EQ")
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var bus: Node = root.get_node("EventBus")
	var th: Node = root.get_node("TranslationHelper")
	var archive_mgr: RelicArchiveManager = sm.call("get_relic_archive_manager") as RelicArchiveManager
	var gen: LootGenerator = LootGenerator.new(true)

	var hook: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-TWIN-HOOK"), 7, &"RELIC", &"weapon", &"item_chronicle_hookblade")
	hook.instance_id = "inst_twin_eq_hook"
	gs.call("add_inventory_item", hook)
	gs.call("add_rift_pending_loot", hook)
	WaypointExtractor.extract_and_bank(gs, sm, 3)

	var inv_modal: InventoryModal = (load("res://scenes/ui/inventory_modal.tscn") as PackedScene).instantiate() as InventoryModal
	root.add_child(inv_modal)
	_push_keys([KEY_I, KEY_ENTER, KEY_ESCAPE])
	_dispose_node(inv_modal)
	_assert(gs.call("get_equipped_item", &"weapon") == hook and (gs.get("inventory_items") as Array).is_empty(), "Equipped extracted relic moves to equipped_gear")
	_assert(WaypointExtractor.get_banked_count(gs) == 1, "Stash twin remains banked after equip")

	_assert(archive_mgr.find_donatable_item_for_relic("relic_chronicle_hookblade", gs).is_empty(), "find_donatable_item_for_relic skips stash twin of equipped relic")
	_assert(not archive_mgr.can_donate_relic("relic_chronicle_hookblade", gs), "can_donate_relic returns false when only equipped twin exists")
	var direct_res: Dictionary = archive_mgr.donate_relic("relic_chronicle_hookblade", gs, sm, bus, th)
	_assert(not bool(direct_res.get("ok", true)) and str(direct_res.get("reason", "")) == "EQUIPPED_RELIC", "donate_relic rejects equipped relic with EQUIPPED_RELIC")

	var codex: ArchiveCodexModal = (load("res://scenes/ui/archive_codex_modal.tscn") as PackedScene).instantiate() as ArchiveCodexModal
	root.add_child(codex)
	_push_key(KEY_C)
	for _i: int in range(archive_mgr.relic_order.size()):
		if codex.get_selected_entry_id() == "relic_chronicle_hookblade":
			break
		_push_key(KEY_S)
	_push_keys([KEY_ENTER, KEY_ESCAPE])
	_dispose_node(codex)
	_assert(not archive_mgr.is_relic_donated("relic_chronicle_hookblade", gs), "UI C -> Enter does not donate equipped relic")
	_assert(gs.call("get_equipped_item", &"weapon") == hook and WaypointExtractor.get_banked_count(gs) == 1, "Rejected donation keeps equipped relic and stash intact")

	# Adding a separate unequipped copy donates ONLY the unequipped copy while keeping the equipped relic
	var unequipped_hook: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-TWIN-HOOK-2"), 7, &"RELIC", &"weapon", &"item_chronicle_hookblade")
	unequipped_hook.instance_id = "inst_twin_unequipped_hook"
	gs.call("add_inventory_item", unequipped_hook)
	var found_unseq: Dictionary = archive_mgr.find_donatable_item_for_relic("relic_chronicle_hookblade", gs)
	_assert(not found_unseq.is_empty() and (found_unseq["item"] as ItemInstance).instance_id == "inst_twin_unequipped_hook", "find_donatable_item_for_relic selects unequipped copy over equipped twin")
	var unseq_res: Dictionary = archive_mgr.donate_relic("relic_chronicle_hookblade", gs, sm, bus, th)
	_assert(bool(unseq_res.get("ok", false)) and gs.call("get_equipped_item", &"weapon") == hook, "Donating separate unequipped copy preserves equipped relic")
	_assert(gs.call("find_inventory_item", "inst_twin_unequipped_hook") == null and WaypointExtractor.get_banked_count(gs) == 1, "Donating separate copy leaves equipped twin in stash")

	# Unequipping a relic allows donation and clears both inventory and stash twins
	gs.call("unequip_slot", &"weapon")
	var rod: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-TWIN-ROD"), 4, &"RARE", &"weapon", &"item_storm_conduit_rod")
	rod.instance_id = "inst_twin_eq_rod"
	gs.call("add_inventory_item", rod)
	gs.call("add_rift_pending_loot", rod)
	WaypointExtractor.extract_and_bank(gs, sm, 3)
	gs.call("equip_inventory_item", "inst_twin_eq_rod")
	var rod_eq_res: Dictionary = archive_mgr.donate_relic("relic_storm_conduit", gs, sm, bus, th)
	_assert(not bool(rod_eq_res.get("ok", true)) and str(rod_eq_res.get("reason", "")) == "EQUIPPED_RELIC", "Equipped rod rejected with EQUIPPED_RELIC")
	gs.call("unequip_slot", &"weapon")
	_assert(archive_mgr.can_donate_relic("relic_storm_conduit", gs), "Unequipping rod makes it donatable")
	var after_uneq: Dictionary = archive_mgr.donate_relic("relic_storm_conduit", gs, sm, bus, th)
	_assert(bool(after_uneq.get("ok", false)) and archive_mgr.is_relic_donated("relic_storm_conduit", gs), "donate_relic succeeds once rod is unequipped")
	_assert(gs.call("find_inventory_item", "inst_twin_eq_rod") == null and _find_stash_item(gs, "inst_twin_eq_rod") == null, "Donating unequipped rod clears both inventory and stash twins")


func _test_cold_reboot_transfer_affix_twin_sync() -> void:
	_reset_all_state("GNOL-TWIN-TX")
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var mgr: GuildHallManager = sm.call("get_guild_hall_manager") as GuildHallManager
	var gen: LootGenerator = LootGenerator.new(true)
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-TWIN-TX-GEAR")

	var donor: ItemInstance = _make_weapon(gen, rng, 4, &"RARE", &"item_oak_push_staff", "inst_twin_tx_donor", ["affix_knockback_boost", "affix_fire_ignite"])
	var target: ItemInstance = _make_weapon(gen, rng, 4, &"UNCOMMON", &"item_ashwood_gale_staff", "inst_twin_tx_target", ["affix_wind_clear_smoke"])
	gs.call("add_inventory_item", donor)
	gs.call("add_rift_pending_loot", donor)
	gs.call("add_inventory_item", target)
	gs.call("add_rift_pending_loot", target)
	WaypointExtractor.extract_and_bank(gs, sm, 3)
	mgr.add_guild_currency(50, 0, 0)

	_simulate_cold_reboot()
	var inv_donor: ItemInstance = gs.call("find_inventory_item", "inst_twin_tx_donor") as ItemInstance
	var stash_donor: ItemInstance = _find_stash_item(gs, "inst_twin_tx_donor")
	var inv_target: ItemInstance = gs.call("find_inventory_item", "inst_twin_tx_target") as ItemInstance
	var stash_target: ItemInstance = _find_stash_item(gs, "inst_twin_tx_target")
	_assert(inv_donor != null and stash_donor != null and inv_donor != stash_donor, "Cold reboot creates distinct donor ItemInstances in inventory and stash")
	_assert(inv_target != null and stash_target != null and inv_target != stash_target, "Cold reboot creates distinct target ItemInstances in inventory and stash")

	var tx_res: Dictionary = mgr.transfer_affix(inv_donor, 0, inv_target)
	_assert(bool(tx_res.get("ok", false)), "Post-reboot transfer_affix succeeds")
	_assert(inv_donor.affixes.size() == 1 and stash_donor.affixes.size() == 1 and not stash_donor.affix_ids.has(&"affix_knockback_boost"), "transfer_affix removes transferred affix from stash donor twin")
	_assert(inv_target.affixes.size() == 2 and stash_target.affixes.size() == 2 and stash_target.affix_ids.has(&"affix_knockback_boost"), "transfer_affix adds transferred affix to stash target twin")

	var inv_modal: InventoryModal = (load("res://scenes/ui/inventory_modal.tscn") as PackedScene).instantiate() as InventoryModal
	root.add_child(inv_modal)
	_push_key(KEY_I)
	for _i: int in range(4):
		if inv_modal.get_selected_item() != null and inv_modal.get_selected_item().instance_id == "inst_twin_tx_donor":
			break
		_push_key(KEY_D)
	_push_keys([KEY_X, KEY_ESCAPE])
	_dispose_node(inv_modal)
	_assert(gs.call("find_inventory_item", "inst_twin_tx_donor") == null, "I -> X drops donor from run inventory")

	_simulate_cold_reboot()
	var stash_donor2: ItemInstance = _find_stash_item(gs, "inst_twin_tx_donor")
	var inv_target2: ItemInstance = gs.call("find_inventory_item", "inst_twin_tx_target") as ItemInstance
	var stash_target2: ItemInstance = _find_stash_item(gs, "inst_twin_tx_target")
	_assert(gs.call("find_inventory_item", "inst_twin_tx_donor") == null, "Second cold reboot keeps dropped donor out of inventory")
	_assert(stash_donor2 != null and stash_donor2.affixes.size() == 1 and not stash_donor2.affix_ids.has(&"affix_knockback_boost"), "Second cold reboot keeps transferred affix removed on stash donor twin")
	_assert(inv_target2 != null and inv_target2.affixes.size() == 2 and stash_target2 != null and stash_target2.affixes.size() == 2, "Second cold reboot preserves transferred affix on both inventory and stash target twins")


func _test_cold_reboot_rune_socketing_twin_sync() -> void:
	_reset_all_state("GNOL-TWIN-RUNE")
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var gen: LootGenerator = LootGenerator.new(true)

	var wep: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-TWIN-RUNE-W"), 4, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	wep.instance_id = "inst_twin_rune_wep"
	gs.call("add_inventory_item", wep)
	gs.call("add_rift_pending_loot", wep)
	gs.call("add_rune", &"rune_gale", 1)
	WaypointExtractor.extract_and_bank(gs, sm, 3)

	_simulate_cold_reboot()
	var inv_wep: ItemInstance = gs.call("find_inventory_item", "inst_twin_rune_wep") as ItemInstance
	var stash_wep: ItemInstance = _find_stash_item(gs, "inst_twin_rune_wep")
	_assert(inv_wep != null and stash_wep != null and inv_wep != stash_wep, "Cold reboot creates distinct weapon twins for rune socketing")

	var inv_modal: InventoryModal = (load("res://scenes/ui/inventory_modal.tscn") as PackedScene).instantiate() as InventoryModal
	root.add_child(inv_modal)
	_push_keys([KEY_I, KEY_R, KEY_ENTER, KEY_ESCAPE])
	_dispose_node(inv_modal)
	_assert(inv_wep.socketed_runes.size() == 1 and inv_wep.socketed_runes[0] == &"rune_gale", "I -> R -> Enter sockets rune_gale into inventory weapon")
	_assert(stash_wep.socketed_runes.size() == 1 and stash_wep.socketed_runes[0] == &"rune_gale", "Rune socketing immediately syncs socketed_runes onto stash twin")

	_simulate_cold_reboot()
	var inv_wep2: ItemInstance = gs.call("find_inventory_item", "inst_twin_rune_wep") as ItemInstance
	var stash_wep2: ItemInstance = _find_stash_item(gs, "inst_twin_rune_wep")
	_assert(inv_wep2 != null and inv_wep2.socketed_runes.size() == 1 and inv_wep2.socketed_runes[0] == &"rune_gale", "Second cold reboot persists socketed rune in autosave.json")
	_assert(stash_wep2 != null and stash_wep2.socketed_runes.size() == 1 and stash_wep2.socketed_runes[0] == &"rune_gale", "Second cold reboot persists socketed rune in profile_meta.json")

	_assert(bool(gs.call("drop_inventory_item", "inst_twin_rune_wep")), "Dropping socketed weapon from run inventory succeeds")
	_simulate_cold_reboot()
	var stash_wep3: ItemInstance = _find_stash_item(gs, "inst_twin_rune_wep")
	_assert(gs.call("find_inventory_item", "inst_twin_rune_wep") == null and stash_wep3 != null and stash_wep3.socketed_runes.size() == 1 and stash_wep3.socketed_runes[0] == &"rune_gale", "Third cold reboot keeps socketed rune on stash copy after inventory drop")
	sm.set("restored_from_disk", false)


func _make_weapon(gen: LootGenerator, rng: DeterministicRNG, tier: int, rarity: StringName, base_id: StringName, inst_id: String, af_ids: Array[String]) -> ItemInstance:
	var item: ItemInstance = gen.generate_item(rng, tier, rarity, &"weapon", base_id)
	item.instance_id = inst_id
	item.affixes.clear()
	item.affix_ids.clear()
	for aid: String in af_ids:
		item.affix_ids.append(StringName(aid))
		item.affixes.append((gen.affixes_by_id[aid] as Dictionary).duplicate(true))
	return item


func _find_stash_item(gs: Node, instance_id: String) -> ItemInstance:
	for st_v: Variant in gs.get("banked_loot_stash") as Array:
		var st: ItemInstance = st_v as ItemInstance
		if st != null and st.instance_id == instance_id: return st
	return null

func _reset_all_state(seed_text: String) -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	tm.call("set_paused", false); tm.call("end_tactical_combat"); im.call("set_preset", &"STANDARD_WASD")
	sm.call("clear_active_run_autosave"); sm.call("delete_meta_progression")
	gs.call("clear_banked_loot_stash"); gs.call("reset_run", seed_text)

func _simulate_cold_reboot() -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	root.get_node("TurnManager").call("end_tactical_combat")
	gs.set("meta_progression", {}); gs.call("clear_banked_loot_stash"); gs.call("reset_run", "WIPE-REBOOT")
	sm.call("load_meta_progression")
	sm.call("apply_snapshot", sm.call("load_latest_snapshot") as Dictionary)
	sm.set("restored_from_disk", true)


func _push_keys(keys: Array[Key]) -> void:
	for k: Key in keys:
		_push_key(k)

func _push_key(keycode: Key) -> void:
	for is_pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.pressed = is_pressed
		ev.keycode = keycode
		ev.physical_keycode = keycode
		root.push_input(ev)

func _dispose_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
