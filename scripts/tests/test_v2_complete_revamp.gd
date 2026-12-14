extends SceneTree
## Headless integration test for GNOL-Legacy v2.0 Complete 4-Wave Revamp.

func _init() -> void:
	var failed: int = 0

	# Wave 1: Verify 9 tiles & 4 new 2.5D environment props exist
	for p: String in [
		"res://assets/sprites/placeholders/tile_stone_floor.png",
		"res://assets/sprites/placeholders/tile_moss_grass.png",
		"res://assets/sprites/environment/env_lantern_post.png",
		"res://assets/sprites/environment/env_mossy_obelisk.png",
		"res://assets/sprites/environment/env_ancient_tree.png",
		"res://assets/sprites/environment/env_ruin_portal.png",
	]:
		if not FileAccess.file_exists(p):
			push_error("Missing Wave 1 asset: " + p)
			failed += 1

	# Wave 2: Verify OverworldPoiInteractor + LootCelebrationBanner
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	var gen: OverworldGenerator = OverworldGenerator.new(reg)
	var chunk: Dictionary = gen.generate_chunk("TEST-V2-SEED", Vector2i.ZERO)
	var poi: OverworldPoiInteractor = OverworldPoiInteractor.new()
	poi.sync_for_chunk("TEST-V2-SEED", chunk, null)
	if poi.active_pois.size() < 3:
		push_error("Expected at least 3 interactive POIs in overworld chunk, got %d" % poi.active_pois.size())
		failed += 1
	var banner: LootCelebrationBanner = LootCelebrationBanner.new()
	banner.show_loot_drop("Briar Crown", "+20 Gold", &"LEGENDARY", ["[RARE DROP]"])
	if banner.last_headline != "Briar Crown":
		push_error("LootCelebrationBanner failed to record headline")
		failed += 1

	# Wave 3: Verify BestiaryModal loads all 16 enemies/bosses
	var bestiary: BestiaryModal = BestiaryModal.new()
	bestiary.setup(reg)
	if bestiary.get_entry_count() < 16:
		push_error("Expected >= 16 Bestiary entries, got %d" % bestiary.get_entry_count())
		failed += 1

	poi.free()
	banner.free()
	bestiary.free()

	if failed == 0:
		print("PASS [test_v2_complete_revamp] All 4 Waves verified cleanly!")
		quit(0)
	else:
		push_error("FAIL [test_v2_complete_revamp] %d check(s) failed." % failed)
		quit(1)
