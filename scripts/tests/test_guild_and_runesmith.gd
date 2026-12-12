extends SceneTree
## Headless deterministic test suite for P2-T6: Guild Hall Upgrades, RunesmithModal & Profile/Run Save Split.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("clear_active_run_autosave")
		sm.call("delete_meta_progression")
	var gs_init: Node = root.get_node_or_null("GameState")
	if gs_init != null:
		gs_init.call("clear_banked_loot_stash")
	_run_all_tests()
	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_guild_and_runesmith.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)
	return true


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions_passed += 1
	else:
		_failures.append(msg)


func _run_all_tests() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P2T6-RUN")

	var hud_script: Script = load("res://scripts/ui/hud_overlay.gd") as Script
	var hud: CanvasLayer = hud_script.new() as CanvasLayer
	root.add_child(hud)
	var pause_script: Script = load("res://scripts/ui/pause_modal.gd") as Script
	var pause_modal: CanvasLayer = pause_script.new() as CanvasLayer
	root.add_child(pause_modal)
	var rune_scene: PackedScene = load("res://scenes/ui/runesmith_modal.tscn") as PackedScene
	var modal: RunesmithModal = rune_scene.instantiate() as RunesmithModal
	root.add_child(modal)

	var mgr: GuildHallManager = sm.call("get_guild_hall_manager") as GuildHallManager
	_test_guild_hall_upgrades(gs, im, mgr, modal, hud)
	_test_runesmith_keyboard_transfer_and_rules(gs, im, mgr, modal, pause_modal)
	_test_profile_vs_run_save_split(gs, sm, mgr)

	modal.queue_free()
	pause_modal.queue_free()
	hud.queue_free()


func _test_guild_hall_upgrades(gs: Node, im: Node, mgr: GuildHallManager, modal: RunesmithModal, hud: CanvasLayer) -> void:
	_assert(not modal.is_modal_open(), "RunesmithModal starts closed")
	_assert(mgr.get_station_level(GuildHallManager.STATION_ASTROLABE) == 0, "Astrolabe starts at Lv 0")
	_assert(mgr.forecast_overworld_chunks("GNOL-P2T6-RUN").is_empty(), "Astrolabe forecast locked at Lv 0")
	_assert(mgr.get_quartermaster_loadout_options().size() == 1, "Quartermaster rack starts with 1 starter weapon")

	_send_key(modal, KEY_G)
	_assert(modal.is_modal_open() and gs.call("get_top_modal") == &"runesmith_workbench", "Key G opens RunesmithModal on LIFO stack")
	_assert(modal.get_empty_button().visible and root.gui_get_focus_owner() == modal.get_empty_button(), "FocusGuard highlights empty button when no donor items exist")

	_send_key(modal, KEY_E)
	_assert(modal.get_active_tab() == &"UPGRADES" and root.gui_get_focus_owner() != null, "Key E switches to Guild Upgrades tab preserving focus")
	_send_key(modal, KEY_ENTER)
	_assert(mgr.get_station_level(GuildHallManager.STATION_ASTROLABE) == 0 and modal.get_status_text().contains("Archive Shards"), "Upgrade rejected when Archive Shards insufficient")

	mgr.add_guild_currency(100, 300, 50)
	modal.refresh_view()
	_send_key(modal, KEY_ENTER)
	_assert(mgr.get_station_level(GuildHallManager.STATION_ASTROLABE) == 1, "Enter upgrades Cartographer's Astrolabe to Lv 1")
	_assert(not mgr.forecast_overworld_chunks("GNOL-P2T6-RUN").is_empty(), "Astrolabe Lv 1 unlocks deterministic Overworld chunk forecast")
	_assert(bool(hud.call("is_toast_visible")), "Guild station upgrade displays localized unlock toast")

	im.call("toggle_preset")
	_send_key(modal, KEY_J)
	_send_key(modal, KEY_SPACE)
	_assert(mgr.get_station_level(GuildHallManager.STATION_RUNESMITH) == 1, "VIM J + Space upgrades Runesmith Workbench to Lv 1")
	_assert(mgr.get_transfer_shard_cost() == 12, "Runesmith Workbench Lv 1 reduces transfer cost to 12 Shards")

	_send_key(modal, KEY_J)
	_send_key(modal, KEY_ENTER)
	_assert(mgr.get_station_level(GuildHallManager.STATION_QUARTERMASTER) == 1, "Enter upgrades Quartermaster's Rack to Lv 1")
	_assert(mgr.get_quartermaster_loadout_options().size() == 2, "Quartermaster's Rack Lv 1 unlocks 2nd starter weapon")
	im.call("set_preset", &"STANDARD_WASD")


func _test_runesmith_keyboard_transfer_and_rules(gs: Node, _im: Node, mgr: GuildHallManager, modal: RunesmithModal, pause_modal: CanvasLayer) -> void:
	var gen: LootGenerator = LootGenerator.new(true)
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-P2T6-GEAR")

	var donor: ItemInstance = _make_weapon(gen, rng, 4, &"RARE", &"item_oak_push_staff", "inst_donor_staff", ["affix_knockback_boost", "affix_fire_ignite"])
	var target: ItemInstance = _make_weapon(gen, rng, 4, &"UNCOMMON", &"item_ashwood_gale_staff", "inst_target_staff", ["affix_wind_clear_smoke"])
	var full_wep: ItemInstance = _make_weapon(gen, rng, 7, &"MYTHIC", &"item_ashwood_gale_staff", "inst_full_staff", ["affix_wind_clear_smoke", "affix_wall_rebound", "affix_kinetic_chain"])
	var frost_wep: ItemInstance = _make_weapon(gen, rng, 5, &"RARE", &"item_glacier_ward_staff", "inst_frost_staff", ["affix_frost_chill"])
	var offhand: ItemInstance = gen.generate_item(rng, 3, &"UNCOMMON", &"offhand", &"item_guild_buckler")
	offhand.instance_id = "inst_offhand_shield"
	var junk: ItemInstance = gen.generate_item(rng, 2, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	junk.instance_id = "inst_junk_salvage"
	junk.affixes = [(gen.affixes_by_id["affix_extended_pull"] as Dictionary).duplicate(true)]
	junk.affix_ids = [&"affix_extended_pull"]

	for it: ItemInstance in [donor, target, full_wep, frost_wep, offhand, junk]:
		gs.call("add_inventory_item", it)

	_send_key(modal, KEY_Q)
	_assert(modal.get_active_tab() == &"TRANSFER" and modal.get_transfer_step() == RunesmithModal.TransferStep.DONOR, "Q switches back to Runesmith Transfer step 1")

	var shards_before_salvage: int = mgr.get_archive_shards()
	_select_entry_by_id(modal, "inst_junk_salvage")
	_send_key(modal, KEY_X)
	_assert(gs.call("find_inventory_item", "inst_junk_salvage") == null and mgr.get_archive_shards() > shards_before_salvage, "X salvages donor junk for Archive Shards")

	_select_entry_by_id(modal, "inst_donor_staff")
	_send_key(modal, KEY_ENTER)
	_assert(modal.get_transfer_step() == RunesmithModal.TransferStep.AFFIX and gs.call("get_top_modal") == &"runesmith_affix_step", "Enter on donor pushes affix step on LIFO stack")
	_send_key(modal, KEY_ESCAPE)
	_assert(modal.get_transfer_step() == RunesmithModal.TransferStep.DONOR and modal.is_modal_open(), "Esc pops affix step back to donor step without closing modal")

	_select_entry_by_id(modal, "inst_donor_staff")
	_send_key(modal, KEY_ENTER)
	_send_key(modal, KEY_ENTER)
	_assert(modal.get_transfer_step() == RunesmithModal.TransferStep.TARGET and gs.call("get_top_modal") == &"runesmith_target_step", "Enter on affix pushes target selection step")

	_select_entry_by_id(modal, "inst_full_staff")
	_send_key(modal, KEY_ENTER)
	_assert(full_wep.affix_ids.size() == 3 and modal.get_status_text().contains("3 TacticalAffixes"), "Runesmith rejects transfer exceeding 3 affixes Anti-Stat-Bloat cap")

	_select_entry_by_id(modal, "inst_offhand_shield")
	_send_key(modal, KEY_ENTER)
	_assert(modal.get_status_text().contains("Slot mismatch"), "Runesmith rejects slot mismatch transfer")

	var shards_pre_tx: int = mgr.get_archive_shards()
	_select_entry_by_id(modal, "inst_target_staff")
	_send_key(modal, KEY_ENTER)
	_assert(target.affix_ids.has(&"affix_knockback_boost") and target.affix_ids.size() == 2, "Runesmith transfers 1 TacticalAffix onto compatible target weapon")
	_assert(not donor.affix_ids.has(&"affix_knockback_boost") and donor.affix_ids.size() == 1, "Runesmith extracts TacticalAffix from donor weapon")
	_assert(mgr.get_archive_shards() == shards_pre_tx - mgr.get_transfer_shard_cost(), "Transfer deducts Archive Shards")
	_assert(modal.get_transfer_step() == RunesmithModal.TransferStep.DONOR and gs.call("get_top_modal") == &"runesmith_workbench", "Completed transfer returns cleanly to donor step")

	var conflict_res: Dictionary = mgr.can_transfer_affix(donor, 0, frost_wep)
	_assert(not bool(conflict_res.get("ok", true)), "Runesmith rejects conflicting elemental Fire->Frost transfer: " + str(conflict_res.get("reason", "")))

	_send_key(modal, KEY_ESCAPE)
	_assert(not modal.is_modal_open() and not pause_modal.visible and not bool(gs.call("has_open_modals")), "Esc closes RunesmithModal via LIFO stack without triggering PauseModal")


func _test_profile_vs_run_save_split(gs: Node, sm: Node, mgr: GuildHallManager) -> void:
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	MetaProgressionState.append_unique(meta["donated_relic_ids"] as Array, "relic_storm_conduit")
	MetaProgressionState.grant_reward(meta, "COSMETIC", "cosmetic_hat_beret", 40)
	MetaProgressionState.grant_reward(meta, "DYE_PALETTE", "dye_celestial_mint", 0)
	MetaProgressionState.increment_counter(meta, "pillar_slam_kills", 3)

	var banked_relic: ItemInstance = LootGenerator.new(true).generate_item(DeterministicRNG.new("GNOL-BANK"), 6, &"RELIC", &"weapon", &"item_storm_conduit_rod")
	banked_relic.instance_id = "inst_banked_meta_rod"
	(gs.get("banked_loot_stash") as Array).append(banked_relic)

	gs.set("current_turn", 9)
	gs.set("rift_floor", 4)
	var pending_item: ItemInstance = LootGenerator.new(true).generate_item(DeterministicRNG.new("GNOL-PEND"), 4, &"RARE", &"cloak")
	pending_item.instance_id = "inst_pending_rift_cloak"
	gs.call("add_rift_pending_loot", pending_item)
	_assert(bool(sm.call("autosave_turn_snapshot")) and FileAccess.file_exists("user://saves/autosave.json"), "Active run writes autosave.json")
	_assert(bool(sm.call("save_meta_progression")) and FileAccess.file_exists("user://saves/profile_meta.json"), "Permanent progress writes profile_meta.json")

	var expected_shards: int = mgr.get_archive_shards()
	var expected_fame: int = mgr.get_hideout_fame()
	var abandon_res: Dictionary = sm.call("finish_or_abandon_run", false, "GNOL-AFTER-ABANDON") as Dictionary
	_assert(bool(abandon_res.get("ok", false)) and not bool(sm.call("has_snapshot")), "Abandoning run clears autosave.json")
	_assert(not FileAccess.file_exists("user://saves/autosave.json") and FileAccess.file_exists("user://saves/profile_meta.json"), "autosave.json removed while profile_meta.json remains on disk")
	_assert(int(gs.get("current_turn")) == 0 and int(gs.get("rift_floor")) == 1 and (gs.get("inventory_items") as Array).is_empty(), "Run-only GameState fields reset after abandon")

	gs.set("meta_progression", {})
	gs.call("clear_banked_loot_stash")
	var reloaded: Dictionary = sm.call("load_meta_progression") as Dictionary
	_assert((reloaded["donated_relic_ids"] as Array).has("relic_storm_conduit"), "profile_meta.json preserves donated_relic_ids")
	_assert((reloaded["unlocked_cosmetic_ids"] as Array).has("cosmetic_hat_beret") and (reloaded["unlocked_dye_ids"] as Array).has("dye_celestial_mint"), "profile_meta.json preserves cosmetics & palettes")
	_assert(int(reloaded.get("hideout_fame", 0)) == expected_fame and int(reloaded.get("archive_shards", 0)) == expected_shards, "profile_meta.json preserves fame & archive_shards")
	_assert(int((reloaded["guild_upgrades"] as Dictionary).get("runesmith_workbench", 0)) == 1, "profile_meta.json preserves guild station upgrades")
	_assert(WaypointExtractor.get_banked_count(gs) == 1 and (gs.get("banked_loot_stash") as Array)[0].instance_id == "inst_banked_meta_rod", "profile_meta.json preserves banked_loot_stash across run abandon")

	gs.call("add_rift_pending_loot", pending_item)
	sm.call("autosave_turn_snapshot")
	sm.call("finish_or_abandon_run", true, "GNOL-AFTER-FINISH")
	_assert(not bool(sm.call("has_snapshot")) and WaypointExtractor.get_banked_count(gs) == 2, "Finishing run banks pending loot into profile_meta and clears autosave.json")


func _make_weapon(gen: LootGenerator, rng: DeterministicRNG, tier: int, rarity: StringName, base_id: StringName, inst_id: String, af_ids: Array[String]) -> ItemInstance:
	var item: ItemInstance = gen.generate_item(rng, tier, rarity, &"weapon", base_id)
	item.instance_id = inst_id
	item.affixes.clear()
	item.affix_ids.clear()
	for aid: String in af_ids:
		item.affix_ids.append(StringName(aid))
		item.affixes.append((gen.affixes_by_id[aid] as Dictionary).duplicate(true))
	return item


func _select_entry_by_id(modal: RunesmithModal, target_id: String) -> void:
	var count: int = maxi(1, modal.get_entry_buttons().size())
	for _i: int in range(count):
		if modal.get_selected_entry_id() == target_id:
			return
		_send_key(modal, KEY_S)


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
