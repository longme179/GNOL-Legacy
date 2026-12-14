extends SceneTree
## Headless verification for GNOL Legacy Bosses, HD-2D Enemy Sprites & Conditional/RNG Drop Tables.

func _init() -> void:
	var registry: ResourceRegistry = ResourceRegistry.new()
	assert(registry.load_all(), "ResourceRegistry.load_all() failed")

	# 1. Verify all 4 Biome Bosses loaded with BOSS tag
	for boss_id: String in ["boss_briar_stag", "boss_tide_automaton", "boss_cinder_colossus", "boss_clockwork_warden"]:
		assert(registry.enemies_by_id.has(boss_id), "Missing boss in enemies_by_id: " + boss_id)
		var b: Dictionary = registry.enemies_by_id[boss_id] as Dictionary
		assert((b.get("tags", []) as Array).has("BOSS"), "Boss missing BOSS tag: " + boss_id)

	# 2. Verify all 10 new enemy/boss sprite files exist on disk
	var expected_sprites: Array[String] = [
		"res://assets/sprites/enemies/spr_enemy_ruin_beetle.png",
		"res://assets/sprites/enemies/spr_enemy_conduit_wisp.png",
		"res://assets/sprites/enemies/spr_enemy_archive_golem.png",
		"res://assets/sprites/enemies/spr_enemy_mortar_sentinel.png",
		"res://assets/sprites/enemies/spr_enemy_tether_hooker.png",
		"res://assets/sprites/enemies/spr_enemy_rune_cantor.png",
		"res://assets/sprites/bosses/spr_boss_briar_stag.png",
		"res://assets/sprites/bosses/spr_boss_tide_automaton.png",
		"res://assets/sprites/bosses/spr_boss_cinder_colossus.png",
		"res://assets/sprites/bosses/spr_boss_clockwork_warden.png",
	]
	for sp: String in expected_sprites:
		assert(FileAccess.file_exists(sp), "Missing sprite PNG: " + sp)

	# 3. Verify conditional drop (no_damage_clear) + pity threshold + guaranteed first clear
	var meta: Dictionary = MetaProgressionState.ensure_defaults({})
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261214

	var drops_normal: Array[Dictionary] = LootDropTables.roll_enemy_and_conditional_drops("boss_clockwork_warden", [], meta, rng)
	assert(drops_normal.any(func(d: Dictionary) -> bool: return str(d.get("drop_id", "")) == "drop_warden_archive_shards"), "Expected guaranteed shards")
	assert(not drops_normal.any(func(d: Dictionary) -> bool: return str(d.get("drop_id", "")) == "drop_warden_nohit_cosmetic"), "No-hit drop should require tag")

	(meta["drop_pity_counters"] as Dictionary)["drop_warden_mythic_key"] = 15
	var drops_nohit: Array[Dictionary] = LootDropTables.roll_enemy_and_conditional_drops("boss_clockwork_warden", ["no_damage_clear"], meta, rng)
	assert(drops_nohit.any(func(d: Dictionary) -> bool: return str(d.get("drop_id", "")) == "drop_warden_nohit_cosmetic"), "Expected no-hit cosmetic drop")
	assert(drops_nohit.any(func(d: Dictionary) -> bool: return str(d.get("drop_id", "")) == "drop_warden_mythic_key"), "Expected pity-guaranteed mythic drop")

	# 4. Verify Biome Boss spawning on Milestone Floor 3 (not Floor 1) with full HP
	var rfg: RiftFloorGenerator = RiftFloorGenerator.new(registry)
	var f1: Dictionary = rfg.generate_floor("GNOL-BOSS-TEST", 1)
	var f1_has_boss: bool = false
	for e1: Variant in f1.get("enemies", []) as Array:
		if e1 is Dictionary and BossEncounterRules.is_boss_dict(e1 as Dictionary):
			f1_has_boss = true
	assert(not f1_has_boss, "Floor 1 must not spawn a Biome Boss")
	var f3: Dictionary = rfg.generate_floor("GNOL-BOSS-TEST", 3)
	var f3_boss_hp: int = 0
	for e3: Variant in f3.get("enemies", []) as Array:
		if e3 is Dictionary and BossEncounterRules.is_boss_dict(e3 as Dictionary):
			f3_boss_hp = int((e3 as Dictionary).get("max_hp", 0))
	assert(f3_boss_hp >= 22, "Milestone Floor 3 must spawn Biome Boss with full HP >= 22")

	print("[PASS] test_bosses_and_conditional_drops: All 4 Biome Bosses, 10 HD-2D sprites, Rift boss spawn, conditional drops & pity verified.")
	quit(0)
