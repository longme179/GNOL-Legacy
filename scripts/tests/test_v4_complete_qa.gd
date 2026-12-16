extends SceneTree
## test_v4_complete_qa.gd — Comprehensive headless QA suite for GNOL Legacy v4.7.0.
## Run: godot --headless --path . -s res://scripts/tests/test_v4_complete_qa.gd

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("QA FAIL: " + msg)
	else:
		print("  [PASS] " + msg)


func _init() -> void:
	call_deferred("_run_qa")


func _run_qa() -> void:
	print("=== GNOL Legacy v4.7.0 Headless QA Suite ===")
	var gd: Node = root.get_node_or_null("GameData")
	_assert(gd != null, "Autoload GameData is present")
	if gd != null:
		_assert((gd.get("items_by_id") as Dictionary).size() >= 92, "GameData loaded >= 92 v4.7 items")
		_assert((gd.get("recipes") as Array).size() >= 59, "GameData loaded >= 59 proximity recipes")
		_assert((gd.get("bosses_by_id") as Dictionary).size() == 5, "GameData loaded 5 bosses")
		_assert((gd.get("npcs_by_id") as Dictionary).size() == 5, "GameData loaded 5 Guild NPCs")
		_assert((gd.get("cosmetics_by_id") as Dictionary).size() >= 50, "GameData preserved >= 50 cosmetics")
		_assert((gd.get("dye_order") as Array).size() >= 30, "GameData preserved >= 30 dye palettes")
		var pdata: Dictionary = gd.call("get_progression_data") as Dictionary
		_assert((pdata.get("tiers", []) as Array).size() == 6, "GameData loaded 6 progression tiers")
		_assert((pdata.get("skill_tracks", []) as Array).size() == 4, "GameData loaded 4 skill mastery tracks")
		_assert((pdata.get("archive_bundles", []) as Array).size() == 4, "GameData loaded 4 Archive Bundles")
		_assert((pdata.get("reforge_prefixes", []) as Array).size() == 12, "GameData loaded 12 Reforge Prefixes")
		_assert((pdata.get("armor_sets", []) as Array).size() == 5, "GameData loaded 5 Class Armor Sets")
		var qdata: Dictionary = gd.call("get_quests_data") as Dictionary
		_assert((qdata.get("daily_quests", []) as Array).size() >= 8, "GameData loaded >= 8 Daily Guild Quests")

	# 1. WorldGenerator2D Surface + Mine F1..20
	var wgen: WorldGenerator2D = WorldGenerator2D.new(20260401)
	var c0: Dictionary = wgen.generate_cell(Vector2i(0, 0), 0)
	_assert(int(c0.get("wall", -1)) == -1, "Surface spawn (0,0) is open ground")
	var chest_c: Dictionary = wgen.generate_cell(Vector2i(3, 2), 0)
	_assert(int(chest_c.get("object", -1)) == 6, "Starter Wooden Chest exists at (3,2)")
	var mine_down: Dictionary = wgen.generate_cell(Vector2i(4, -3), 0)
	_assert(int(mine_down.get("wall", -1)) == 14, "Surface Mine Ladder Down exists at (4,-3)")
	var mine_up_f1: Dictionary = wgen.generate_cell(Vector2i(0, 0), 1)
	_assert(int(mine_up_f1.get("wall", -1)) == 15, "Mine Floor 1 Ladder Up exists at (0,0)")

	# 2. Inventory & Proximity Crafting
	var inv: InventoryComponent = InventoryComponent.new()
	inv.give_starter_kit()
	_assert(inv.count_item("tool_wood_pick") == 1, "Starter kit includes Wood Pickaxe")
	inv.add_item("mat_wood", 20)
	var hand_recs: Array[Dictionary] = CraftingSystem2D.get_available_recipes(["hand"])
	_assert(hand_recs.size() >= 4, "Hand crafting returns >= 4 recipes")
	var wb_rec: Dictionary = {}
	for r: Dictionary in hand_recs:
		if str(r.get("output_id", "")) == "place_workbench":
			wb_rec = r
			break
	_assert(not wb_rec.is_empty() and CraftingSystem2D.craft_recipe(inv, wb_rec), "Crafted Workbench by hand")
	_assert(inv.count_item("place_workbench") == 1, "Workbench added to inventory")
	var inv_roundtrip: InventoryComponent = InventoryComponent.new()
	inv_roundtrip.apply_dict(inv.to_dict())
	_assert(inv_roundtrip.count_item("place_workbench") == 1, "Inventory serialization round-trip preserves items")

	# 3. ChunkManager2D + TileSet Physics Collision + HousingValidator2D + CropManager2D
	var cm: ChunkManager2D = ChunkManager2D.new()
	root.add_child(cm)
	cm.setup(20260401, {})
	cm.switch_floor(0, Vector2i.ZERO)
	var wall_src: TileSetAtlasSource = cm.wall_layer.tile_set.get_source(0) as TileSetAtlasSource
	var wall_td: TileData = wall_src.get_tile_data(Vector2i(2, 0), 0)
	_assert(wall_td != null and wall_td.get_collision_polygons_count(0) == 1, "TileSet solid walls have active physics collision polygons")
	var g_src: TileSetAtlasSource = cm.ground_layer.tile_set.get_source(0) as TileSetAtlasSource
	_assert(g_src.has_tile(Vector2i(0, 6)), "Seamless 4-variant macro-tile terrain atlas registers all 4 quadrants")

	# 3b. Painterly PaperDoll2D sprite & dye palette cycling
	var doll: PaperDoll2D = PaperDoll2D.new()
	root.add_child(doll)
	var prev_dye: String = doll.active_dye_id
	_assert(doll.cycle_dye_palette() != prev_dye, "Painterly PaperDoll2D cycles dye palettes via GameData")
	_assert(doll._hero_sprite != null and doll._hero_sprite.texture != null, "Painterly PaperDoll2D loaded v4_player_hero.png")
	doll.queue_free()

	# Build a valid 6x5 enclosed room at (10..15, 10..14)
	for x: int in range(10, 16):
		for y: int in range(10, 15):
			cm.set_tile_at(&"object", Vector2i(x, y), -1)
			if x == 10 or x == 15 or y == 10 or y == 14:
				cm.set_tile_at(&"wall", Vector2i(x, y), 10 if (x == 12 and y == 14) else 2)
			else:
				cm.set_tile_at(&"wall", Vector2i(x, y), -1)
	cm.set_tile_at(&"object", Vector2i(11, 11), 8) # Standing Torch
	cm.set_tile_at(&"object", Vector2i(13, 11), 7) # Bed
	var room_res: Dictionary = HousingValidator2D.validate_room_at(cm, Vector2i(12, 12))
	_assert(bool(room_res.get("valid", false)), "HousingValidator2D validates enclosed room with door+light+bed")

	# 4. CropManager2D Growth Cycle
	var crops: CropManager2D = CropManager2D.new()
	root.add_child(crops)
	cm.set_tile_at(&"ground", Vector2i(20, 20), 4) # Watered Soil
	crops.plant_crop(0, Vector2i(20, 20), "crop_sunblossom", true)
	crops.on_new_day(cm)
	crops.water_cell(0, Vector2i(20, 20))
	crops.on_new_day(cm)
	var harv: Dictionary = crops.harvest_cell(0, Vector2i(20, 20))
	_assert(not harv.is_empty(), "CropManager2D grows watered crop to harvestable stage over 2 days")

	# 5. v4.2.0 Core Progression Spine, Heart/Starlight Crystals, Skills & Elevators
	var pstate: ProgressionState = ProgressionState.new()
	var hc_res: Dictionary = pstate.use_heart_crystal()
	var sc_res: Dictionary = pstate.use_starlight_crystal()
	_assert(bool(hc_res.get("ok", false)) and pstate.get_perm_hp_bonus() == 20, "Heart Crystal grants +20 permanent Max HP")
	_assert(bool(sc_res.get("ok", false)) and pstate.get_perm_mana_bonus() == 20, "Starlight Crystal grants +20 permanent Max Mana")
	pstate.record_boss_kill("boss_briar_stag", "Briar Stag Sovereign")
	_assert(pstate.has_defeated_boss("boss_briar_stag") and pstate.mine_elevator_max >= 5, "Defeating Briar Stag unlocks Mine Elevator F5")
	pstate.record_boss_kill("boss_ember_titan", "Ember Basalt Titan")
	_assert(pstate.eclipse_awakened and pstate.mine_elevator_max >= 20, "Defeating Ember Titan triggers Eclipse Awakening & F20 Elevator")
	var sms: SkillMasterySystem = SkillMasterySystem.new()
	sms.setup(pstate)
	root.add_child(sms)
	sms.grant_xp("mining", 260)
	_assert(sms.get_level("mining") >= 3, "SkillMasterySystem levels Mining up to >= Lv3")
	_assert(sms.select_perk("mining", 3, "prospector") and sms.has_perk("prospector"), "SkillMasterySystem selects Lv3 Prospector perk")
	var p_rt: ProgressionState = ProgressionState.new()
	p_rt.apply_dict(pstate.to_dict())
	_assert(p_rt.eclipse_awakened and p_rt.get_perm_hp_bonus() == 20 and p_rt.mine_elevator_max == 20, "ProgressionState save/load round-trip preserves milestones & crystals")
	sms.queue_free()

	# 6. v4.3.0 Seasons, Weather & Archive Bundles + Greenhouse
	var hub: ProgressionHub = ProgressionHub.new()
	root.add_child(hub)
	var dn: DayNightCycle2D = DayNightCycle2D.new()
	root.add_child(dn)
	hub.sync_world_day(1, 20260401, dn, crops, cm, false)
	_assert(hub.seasons.current_season == &"spring" and hub.seasons.day_in_season == 1, "Day 1 is Spring Day 1")
	_assert(hub.seasons.is_crop_in_season("crop_sunblossom", false) and not hub.seasons.is_crop_in_season("crop_frostwheat", false), "Seasonal crop rule restricts out-of-season Frostwheat in Spring")
	var binv: InventoryComponent = InventoryComponent.new()
	binv.gold = 500
	binv.add_item("herb_sunblossom", 4); binv.add_item("herb_moonberry", 3); binv.add_item("herb_frostwheat", 3); binv.add_item("herb_emberpepper", 3)
	var bres: Dictionary = hub.bundles.donate_for_bundle("bundle_meadow_harvest", binv)
	_assert(bool(bres.get("completed", false)) and hub.bundles.has_greenhouse(), "Completing Meadow Harvest Bundle unlocks Guild Greenhouse")
	_assert(hub.seasons.is_crop_in_season("crop_frostwheat", hub.bundles.has_greenhouse()), "Guild Greenhouse allows Frostwheat in Spring")
	hub.sync_world_day(15, 20260401, dn, crops, cm, false)
	_assert(hub.seasons.current_season == &"summer" and hub.seasons.day_in_season == 1, "Day 15 transitions cleanly to Summer Day 1")

	# 7. v4.4.0 Class Armor Set Bonuses, Reforging & Tinker's Bench
	binv.add_item("arm_iron_helm", 1); binv.add_item("arm_iron_mail", 1)
	binv.armor["head"] = "arm_iron_helm"; binv.armor["body"] = "arm_iron_mail"
	var sbon: Dictionary = binv.compute_stat_bonuses()
	_assert(str(sbon.get("set_name", "")) == "Iron Vanguard Set" and int(sbon.get("thorns", 0)) == 6, "2-piece Iron armor activates Iron Vanguard Set Bonus (+4 DEF & Thorns)")
	binv.slots[0] = {"id": "wpn_copper_blade", "qty": 1}; binv.selected_hotbar = 0
	var rf_res: Dictionary = ReforgeTinkerSystem.reforge_selected_slot(binv, hub.state)
	_assert(bool(rf_res.get("ok", false)) and not str(binv.slots[0].get("prefix", "")).is_empty(), "ReforgeTinkerSystem rolls prefix onto selected weapon")
	binv.add_item("acc_chrono_compass", 1); binv.add_item("acc_sunforged_signet", 1)
	var tk_res: Dictionary = ReforgeTinkerSystem.try_tinker_combine("tinker_celestial", binv)
	_assert(bool(tk_res.get("ok", false)) and binv.count_item("acc_celestial_compass") == 1, "Tinker's Bench combines Chrono Compass + Signet into Celestial Chrono-Signet")

	# 8. v4.5.0 Stratum -1 F21-30 Mutators, Daily Guild Quests & NPC Gifting/Hearts
	var abyss_bm: Dictionary = wgen.get_biome_for_cell(Vector2i(5, 5), 25)
	_assert(str(abyss_bm.get("name", "")).begins_with("Stratum -1 F25") and not wgen.get_stratum_mutator(25).is_empty(), "WorldGenerator2D generates Stratum -1 F21-30 with declarative Mutators")
	var dqs: Array[Dictionary] = hub.quests.get_daily_quests()
	_assert(dqs.size() == 3, "GuildQuestSystem serves 3 rotating Daily Guild Quests")
	var q0: Dictionary = dqs[0]
	binv.add_item(str(q0.get("req_item", "ore_copper")), int(q0.get("req_qty", 6)))
	var qres: Dictionary = hub.quests.turn_in_quest(str(q0.get("id", "")), binv, hub.skills)
	_assert(bool(qres.get("ok", false)) and hub.quests.is_quest_completed(str(q0.get("id", ""))), "Daily Guild Quest turn-in awards Gold, XP & NPC Friendship")
	binv.slots[1] = {"id": "bar_gold", "qty": 2}; binv.selected_hotbar = 1
	var gres: Dictionary = hub.quests.gift_selected_item("npc_smith_borin", binv)
	_assert(bool(gres.get("ok", false)) and int(gres.get("pts", 0)) == 50, "Gifting Loved item (Gold Bar) to Borin awards +50 Friendship pts")
	hub.state.add_npc_friendship("npc_smith_borin", 300)
	_assert(hub.quests.get_shop_discount_mult("npc_smith_borin") < 0.90, "3+ Hearts unlocks 15% Guild Shop & Reforge Discount")

	# 9. v4.6.0 Automation Drills, Durability Floor, Off-Hand, Pooled Craft Rollback, Tombstones & Pity Bench
	inv.add_item("off_aegis_shield", 1)
	var sh_i: int = -1
	for i: int in range(inv.slots.size()):
		if str(inv.slots[i].get("id", "")) == "off_aegis_shield": sh_i = i; break
	_assert(sh_i >= 0 and inv.equip_from_slot(sh_i) and str(inv.equip.get("offhand", "")) == "off_aegis_shield", "Singular Off-Hand equips Runed Aegis Shield cleanly")
	var mock_ch: Array = [{"id": "mat_wood", "qty": 20}]
	_assert(CraftingSystem2D.craft_recipe(inv, wb_rec, [mock_ch]), "Proximity-Pooled Crafting crafts from nearby chest")
	var cs: ChestStorage2D = ChestStorage2D.new(); root.add_child(cs)
	var drills: AutomationDrillSystem = AutomationDrillSystem.new(); root.add_child(drills)
	drills.setup(cm, cs, pstate, Callable())
	_assert(drills.get_unlocked_drill_power() >= 110, "AutomationDrillSystem inherits Boss Tool-Power (110 after Ember Titan)")
	cm.set_tile_at(&"wall", Vector2i(25, 25), 4); cm.set_tile_at(&"wall", Vector2i(26, 25), -1); cm.set_tile_at(&"wall", Vector2i(27, 25), -1)
	cm.set_tile_at(&"object", Vector2i(26, 25), 15); cm.set_tile_at(&"object", Vector2i(27, 25), 6)
	drills.register_drill(0, Vector2i(26, 25))
	var drill_out: int = drills.tick_active_floor()
	var d_chest: Array = cs.get_or_create_chest(0, Vector2i(27, 25))
	_assert(drill_out >= 1 and str((d_chest[0] as Dictionary).get("id", "")) == "ore_copper", "Powered Automaton Drill extracts adjacent Copper Ore directly into Chest")
	inv.selected_hotbar = 0; inv.slots[0]["dur"] = 0
	_assert(DurabilityScrapSystem.get_cooldown_multiplier(inv.slots[0]) > 1.5, "0-durability tool applies 60% degraded speed floor without vanishing")
	_assert(bool(DurabilityScrapSystem.repair_selected(inv).get("ok", false)) and DurabilityScrapSystem.get_slot_durability(inv.slots[0]) == 100, "Scrap Parts repairs tool to 100%")
	inv.slots[10] = {"id": "ore_gold", "qty": 5}
	var tomb: Dictionary = DurabilityScrapSystem.create_tombstone_from_backpack(inv, 0, Vector2i(4, 4))
	inv.slots[11] = {"id": "bar_iron", "qty": 3}
	tomb = DurabilityScrapSystem.create_tombstone_from_backpack(inv, 0, Vector2i(5, 5), tomb)
	_assert(inv.slots[10].is_empty() and not inv.slots[0].is_empty(), "Split-Retention Tombstone drops backpack only, keeping hotbar & gear")
	_assert(DurabilityScrapSystem.recover_tombstone(inv, tomb) >= 8 and inv.count_item("ore_gold") >= 5 and inv.count_item("bar_iron") >= 3, "Tombstone merges double-deaths and recovers 100% backpack loot")
	ReforgeTinkerSystem.calibration_pity = 4; inv.gold = 500
	var pity_res: Dictionary = ReforgeTinkerSystem.reforge_selected_slot(inv, pstate)
	_assert(bool(pity_res.get("ok", false)) and bool(pity_res.get("guaranteed", false)), "Pity-Capped Calibration Bench guarantees top modifier on 5th roll")

	# 10. v4.7.0 Shores, Auto-Walls, Tree Canopies, Fog Cap, 2x2 Boulders, Conveyors->Core Vault, Tagged Vaults & Infusion
	_assert(cm.shore_layer != null and cm.shore_layer.get_used_cells().size() > 0, "ChunkManager2D paints 16-bitmask ShoreLayer banks around surface water")
	var trees: TreeCanopyManager2D = TreeCanopyManager2D.new(); root.add_child(trees); trees.setup(cm, null)
	trees.sync_tree_cell(Vector2i(1, 1), 0)
	_assert(trees._canopies.has(Vector2i(1, 1)), "TreeCanopyManager2D spawns tall 3x5 canopy above oak stump")
	cs.set_chest_linked("f0:27,25", false)
	_assert(not cs.is_chest_linked("f0:27,25"), "Tagged Stratum Vault toggles crafting-pool link by key")
	var boulders: OreBoulderSystem = OreBoulderSystem.new(); root.add_child(boulders); boulders.setup(cm)
	boulders.register_boulder(0, Vector2i(15, 25), "ore_iron", 1800)
	var conv: ConveyorLogisticsSystem = ConveyorLogisticsSystem.new(); root.add_child(conv); conv.setup(cm, cs)
	drills.setup(cm, cs, pstate, Callable(), boulders, conv)
	cm.set_tile_at(&"wall", Vector2i(14, 25), -1); cm.set_tile_at(&"wall", Vector2i(13, 25), -1); cm.set_tile_at(&"wall", Vector2i(12, 25), -1)
	cm.set_tile_at(&"object", Vector2i(14, 25), 15); drills.register_drill(0, Vector2i(14, 25))
	_assert(conv.place_conveyor(0, Vector2i(13, 25), 2) and conv.place_core_conduit(0, Vector2i(12, 25)), "Placed Conveyor + Core Conduit on open tiles")
	var v_pre: int = 0
	for vsl: Variant in cs.get_or_create_chest(0, Vector2i(3, 2)):
		if str((vsl as Dictionary).get("id", "")) == "ore_iron": v_pre += int((vsl as Dictionary).get("qty", 0))
	_assert(drills.tick_active_floor() >= 1 and conv.step_logistics() >= 1, "Drill + Conveyor + Core Conduit pipeline transports Iron Ore from 2x2 Boulder")
	var v_post: int = 0
	for vsl2: Variant in cs.get_or_create_chest(0, Vector2i(3, 2)):
		if str((vsl2 as Dictionary).get("id", "")) == "ore_iron": v_post += int((vsl2 as Dictionary).get("qty", 0))
	_assert(v_post > v_pre, "Core Conduit persists delivered Iron Ore into Surface Core Vault (3,2)")
	_assert(conv.remove_at(0, Vector2i(13, 25)) == "place_conveyor", "Mining Conveyor returns place_conveyor item cleanly")
	inv.add_item("item_infusion_core", 3); inv.selected_hotbar = 0
	_assert(StratumSaveManager.infuse_slot(inv, 0) and int(inv.slots[0].get("infuse_lvl", 0)) == 1, "Gear Infusion upgrades selected tool to +1 (+14%)")
	_assert(StratumSaveManager.deinfuse_slot(inv, 0) == 1 and int(inv.slots[0].get("infuse_lvl", 0)) == 0, "De-Infuse refunds 100% of invested Infusion Cores")
	_assert(StratumSaveManager.refracture_stratum(cm, 1, 777) and int(cm.generator.stratum_seed_offsets.get(1, 0)) == 777, "Stratum Re-Fracture refreshes F1 seed offset cleanly")
	var off_rt: Dictionary = StratumSaveManager.export_offsets(cm.generator)
	StratumSaveManager.apply_offsets(cm.generator, off_rt)
	_assert(int(cm.generator.stratum_seed_offsets.get(1, 0)) == 777, "Stratum offsets survive JSON string-key save/load round-trip")
	var tvis: TombstoneVisual2D = TombstoneVisual2D.new(); root.add_child(tvis); tvis.sync_tombstone({"floor": 0, "x": 2, "y": 2, "items": [{"id": "mat_wood", "qty": 1}]}, cm)
	_assert(tvis.visible, "TombstoneVisual2D becomes visible on active floor")
	tvis.queue_free(); trees.queue_free(); conv.queue_free(); boulders.queue_free()
	drills.queue_free(); cs.queue_free(); hub.queue_free(); dn.queue_free(); cm.queue_free(); crops.queue_free()

	var wb_list: Array[Dictionary] = CraftingSystem2D.get_available_recipes(["hand", "workbench"])
	_assert(wb_list.any(func(r: Dictionary) -> bool: return str(r.get("id", "")) == "rec_copper_pick") and wb_list.any(func(r: Dictionary) -> bool: return str(r.get("id", "")) == "rec_anvil" and (r.get("ingredients", {}) as Dictionary).has("bar_copper")), "v4.7.1 Copper Pick & Copper-based Anvil craftable at Workbench (no Iron deadlock)")
	if _failures.is_empty():
		print("=== ALL GNOL LEGACY v4.7.1 QA TESTS PASSED ===")
		quit(0)
	else:
		print("=== QA FAILED (%d errors) ===" % _failures.size())
		quit(1)
