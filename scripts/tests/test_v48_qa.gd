extends SceneTree
## test_v48_qa.gd — Dedicated Headless QA Suite for GNOL Legacy v4.8.0 ("Living Ruins & The Archive Core").
## Run: godot --headless --path . -s res://scripts/tests/test_v48_qa.gd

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
	print("=== GNOL Legacy v4.8.0 Headless QA Suite ===")
	var gd: Node = root.get_node_or_null("GameData")
	_assert(gd != null, "Autoload GameData is present")
	if gd != null:
		_assert((gd.get("items_by_id") as Dictionary).size() >= 100, "GameData loaded >= 100 v4.8 items")
		_assert((gd.get("recipes") as Array).size() >= 63, "GameData loaded >= 63 recipes")
		for rid: String in ["acc_hermes_boots", "acc_magnet_band", "wpn_chakram_blade", "off_grappling_hook", "meal_delvers_stew", "meal_vanguard_feast", "meal_starlit_broth", "meal_zephyr_skewer"]:
			var d: Dictionary = gd.call("get_item", rid) as Dictionary
			_assert(not d.is_empty() and gd.call("get_item_icon", rid) != null, "Item & icon loaded: " + rid)

	# 1. Central Archive Core Monument
	var cm: ChunkManager2D = ChunkManager2D.new()
	root.add_child(cm)
	cm.setup(20260401, {})
	var pstate: ProgressionState = ProgressionState.new()
	var core: ArchiveCore2D = ArchiveCore2D.new()
	root.add_child(core)
	core.setup(cm, pstate)
	var m0: String = core.inspect_core()
	_assert(m0.contains("0/5") and m0.contains("Briar Stag"), "ArchiveCore2D reports 0/5 lit & next boss Briar Stag")
	pstate.record_boss_kill("boss_briar_stag", "Briar Stag Sovereign")
	var m1: String = core.inspect_core()
	_assert(m1.contains("1/5") and m1.contains("Sunken Tide"), "ArchiveCore2D lights socket 1/5 & updates next target to Tide Automaton")
	_assert(core.is_interact_target(Vector2i(0, -6), Vector2i(0, -5)), "ArchiveCore2D detects [E] interaction near (0,-6)")

	# 2. Lyra Dynamic Progression Advisor
	var inv: InventoryComponent = InventoryComponent.new()
	inv.give_starter_kit()
	var h0: Dictionary = LyraGuidanceSystem.get_next_hint(inv, ProgressionState.new(), 1)
	_assert(str(h0.get("step", "")) == "copper_ore", "LyraGuidanceSystem guides fresh player to mine Copper & Furnace")
	inv.add_item("tool_copper_pick", 1)
	var h1: Dictionary = LyraGuidanceSystem.get_next_hint(inv, ProgressionState.new(), 1)
	_assert(str(h1.get("step", "")) == "npc_housing", "LyraGuidanceSystem guides Copper Pick player to build Guild NPC Housing")
	var h2: Dictionary = LyraGuidanceSystem.get_next_hint(inv, pstate, 2)
	_assert(str(h2.get("step", "")) == "iron_pick", "LyraGuidanceSystem guides post-Briar player to Iron Pickaxe")

	# 3. Ruined Guild Vaults & Pre-Stocked Exploration Relics
	var cs: ChestStorage2D = ChestStorage2D.new()
	root.add_child(cs)
	var structs: StructureManager2D = StructureManager2D.new()
	root.add_child(structs)
	structs.setup(cm, cs, null, null)
	structs.ensure_floor_structures(0)
	_assert(structs.stamped_vaults.has("vault_r1"), "StructureManager2D stamps Surface Ring 1 Ruined Guild Vault")
	var r1_chest: Array = cs.get_or_create_chest(0, Vector2i(26, -18))
	_assert(str((r1_chest[0] as Dictionary).get("id", "")) == "acc_hermes_boots", "Ring 1 Ruined Vault chest contains non-craftable Windstride Boots")
	var s_rt: Dictionary = structs.to_dict()
	var structs2: StructureManager2D = StructureManager2D.new()
	structs2.apply_dict(s_rt)
	_assert(structs2.stamped_vaults.has("vault_r1"), "StructureManager2D save/load round-trip preserves stamped vaults")
	structs2.free()

	# 4. Lodestone Magnet Band & Sun-Brass Chakram Boomerang
	inv.accessories[0] = "acc_magnet_band"
	var bonuses: Dictionary = inv.compute_stat_bonuses()
	_assert(float(bonuses.get("magnet_radius", 0.0)) >= 140.0, "Lodestone Magnet Band adds +140px magnet_radius in InventoryComponent")
	var boom: Projectile2D = Projectile2D.new()
	root.add_child(boom)
	boom.setup_boomerang(Vector2.ZERO, Vector2.RIGHT, 250.0, 26, 95.0, null)
	_assert(boom.is_boomerang and boom._pierce_left == 4, "Sun-Brass Chakram initializes as piercing (4) returning boomerang")
	boom.queue_free()

	# 5. Core Keeper 2-Ingredient Timed Meal Buffs
	var fb: FoodBuffSystem = FoodBuffSystem.new()
	root.add_child(fb)
	_assert(fb.apply_meal_buff("delver") and fb.get_mining_mult() >= 1.24, "Delver's Stew grants +25% Mining Power buff")
	_assert(fb.get_hud_text().contains("Delver"), "FoodBuffSystem formats live HUD countdown string")
	var fb_rt: FoodBuffSystem = FoodBuffSystem.new()
	fb_rt.apply_dict(fb.to_dict())
	_assert(fb_rt.active_buff_id == "delver" and fb_rt.remaining_sec > 290.0, "FoodBuffSystem save/load round-trip preserves active meal & timer")
	fb_rt.free()

	# 6. 2-Ingredient Meal Recipe Craftability
	inv.add_item("herb_sunblossom", 4); inv.add_item("fish_guild_carp", 2)
	var wb_recs: Array[Dictionary] = CraftingSystem2D.get_available_recipes(["hand", "workbench"])
	var stew_rec: Dictionary = {}
	for r: Dictionary in wb_recs:
		if str(r.get("id", "")) == "rec_meal_delvers_stew":
			stew_rec = r
			break
	_assert(not stew_rec.is_empty() and CraftingSystem2D.craft_recipe(inv, stew_rec), "Crafted 2-ingredient Delver's Stew at Workbench")
	_assert(inv.count_item("meal_delvers_stew") == 2, "Delver's Stew recipe outputs 2 meals")

	fb.queue_free(); structs.queue_free(); cs.queue_free(); core.queue_free(); cm.queue_free()
	if _failures.is_empty():
		print("=== ALL GNOL LEGACY v4.8.0 QA TESTS PASSED ===")
		quit(0)
	else:
		print("=== v4.8.0 QA FAILED (%d errors) ===" % _failures.size())
		quit(1)
