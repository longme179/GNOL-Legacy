extends SceneTree
## Headless integration test for GNOL-Legacy v3.0 ("The Living Guild & Sandbox Frontier" — Pillars A, B, C, D).

func _init() -> void:
	var failed: int = 0
	var meta: Dictionary = {}
	GuildBagState.ensure_v3_defaults(meta)

	# Pillar A: Atomic Crafting + Gatherer Tool Ladder
	var cat: Dictionary = CraftingSystem.load_catalog()
	if (cat.get("recipes", []) as Array).size() < 20:
		push_error("Expected >= 20 crafting recipes"); failed += 1
	GuildBagState.add_material(meta, "mat_heartwood", 4)
	GuildBagState.add_material(meta, "mat_silt_iron", 4)
	var tool_rec: Dictionary = CraftingSystem.get_recipes_for_station("ANVIL", cat)[0]
	var craft_res: Dictionary = CraftingSystem.craft_recipe(meta, tool_rec)
	if not bool(craft_res.get("ok", false)) or int(meta.get("v3_tool_tier", 1)) != 2:
		push_error("Atomic tool crafting failed"); failed += 1

	# Pillar B: Expedition-Synced Farming + Fishing + Stardew Archive Bundles
	var pl: Dictionary = HideoutFarmSystem.plant_first_available_seed(meta)
	if not bool(pl.get("ok", false)):
		push_error("Starter seed planting failed"); failed += 1
	HideoutFarmSystem.advance_all_plots(meta, 3)
	var harv: Dictionary = HideoutFarmSystem.harvest_all_ready(meta)
	if not bool(harv.get("ok", false)) or GuildBagState.get_material_count(meta, "herb_sunblossom") < 2:
		push_error("Expedition-synced crop harvest failed"); failed += 1
	var bundles: Array[Dictionary] = ArchiveBundleSystem.get_bundles()
	if bundles.size() != 5:
		push_error("Expected 5 Archive Bundles"); failed += 1
	var don: Dictionary = ArchiveBundleSystem.donate_item(meta, bundles[0], "herb_sunblossom")
	if not bool(don.get("ok", false)):
		push_error("Archive Bundle donation failed"); failed += 1

	# Pillar C: Boss Summoners + Accessories + Secret Boss in Registry
	var reg: ResourceRegistry = ResourceRegistry.new(); reg.load_all()
	if not reg.enemies_by_id.has("boss_hollow_archivist"):
		push_error("Secret Boss boss_hollow_archivist missing from ResourceRegistry"); failed += 1
	GuildBagState.add_summoner(meta, "sum_hollow_archivist", 1)
	var sum_res: Dictionary = AccessoryRules.activate_boss_summoner(meta, "sum_hollow_archivist")
	if not bool(sum_res.get("ok", false)) or AccessoryRules.consume_pending_boss_summon(meta) != "boss_hollow_archivist":
		push_error("Boss summoner arm/consume failed"); failed += 1

	# Pillar D: Validate ALL 4 NPC Dialogue Graphs + 4 Overworld Mystery Event Graphs
	var dlg_data: Dictionary = DialogueGraphRunner.load_all_data()
	for npc_v: Variant in dlg_data.get("npcs", []) as Array:
		var errs: Array[String] = DialogueGraphRunner.validate_graph((npc_v as Dictionary).get("dialogue", {}) as Dictionary)
		if not errs.is_empty():
			push_error("NPC dialogue graph invalid: " + str(errs)); failed += 1
	for ev_v: Variant in dlg_data.get("mystery_events", []) as Array:
		var errs: Array[String] = DialogueGraphRunner.validate_graph(ev_v as Dictionary)
		if not errs.is_empty():
			push_error("Mystery event graph invalid: " + str(errs)); failed += 1

	if failed == 0:
		print("PASS [test_v3_living_guild] All 4 Pillars (A+B+C+D) & Dialogue Graphs verified!")
		quit(0)
	else:
		push_error("FAIL [test_v3_living_guild] %d check(s) failed." % failed)
		quit(1)
