extends SceneTree
## test_v49_qa.gd — Headless QA suite for GNOL Legacy v4.9.0 (Audio SFX, Combat Feel, Biome Ambience, Lava Shores, Enemy Art & Secret Micro-POIs).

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
	print("=== GNOL Legacy v4.9.0 Headless QA Suite ===")
	var gd: Node = root.get_node_or_null("GameData")
	_assert(gd != null, "GameData autoload present")

	# 1. Polyphonic Procedural SFX Synth (AudioDirector.synth)
	var ad: Node = root.get_node_or_null("AudioDirector")
	_assert(ad != null, "AudioDirector autoload present")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4904
	var sfx_dict: Dictionary = ad.get("SFX") as Dictionary
	var wav: AudioStreamWAV = ad.call("synth", sfx_dict["parry"] as Array, rng) as AudioStreamWAV
	_assert(wav != null and wav.data.size() > 1000, "AudioDirector.synth bakes valid 16-bit PCM AudioStreamWAV")
	_assert(sfx_dict.size() >= 19, "AudioDirector registers >= 19 procedural SFX profiles")

	# 2. Custom Enemy Sprites, Weights, Scales & Tints + Double-Death Drop Guard
	var enemies: Dictionary = gd.get("enemies_by_id") as Dictionary
	var slime_def: Dictionary = enemies.get("enemy_moss_slime", {}) as Dictionary
	var bat_def: Dictionary = enemies.get("enemy_cave_bat", {}) as Dictionary
	var jelly_def: Dictionary = enemies.get("enemy_aqueduct_jelly", {}) as Dictionary
	var golem_def: Dictionary = enemies.get("enemy_ember_golem", {}) as Dictionary
	_assert(str(slime_def.get("sprite", "")).ends_with("v4_enemy_moss_slime.png"), "Mossy Guild Slime uses custom v4_enemy_moss_slime.png")
	_assert(str(bat_def.get("sprite", "")).ends_with("v4_enemy_cave_bat.png"), "Hollow Cave Bat uses custom v4_enemy_cave_bat.png")
	_assert(str(jelly_def.get("sprite", "")).ends_with("v4_enemy_mist_jelly.png"), "Aqueduct Mist Jelly uses custom v4_enemy_mist_jelly.png")
	_assert(float(golem_def.get("weight", 1.0)) >= 2.0 and float(bat_def.get("weight", 1.0)) <= 0.6, "Enemy knockback weights differentiate heavy golems vs light bats")

	var drop_calls: Array[int] = [0]
	var e: EnemyAI2D = EnemyAI2D.new()
	e.setup({"id": "enemy_moss_slime", "hp": 20, "damage": 6, "speed": 40.0, "weight": 0.75, "drops": [{"id": "mat_gel", "chance": 1.0, "min": 1, "max": 1}]}, Vector2.ZERO, func(_p: Vector2, _id: String, _q: int) -> void: drop_calls[0] += 1, Callable())
	root.add_child(e)
	e.take_damage(50, Vector2(100, 0), true)
	e.take_damage(50, Vector2(100, 0), true)
	_assert(drop_calls[0] == 1, "EnemyAI2D double-death guard spawns drops exactly once")

	# 3. BiomeAmbience2D Presets & Depth-Banded DayNightCycle2D.mine_tint
	_assert(BiomeAmbience2D.preset_for("mossy_guildlands", 0, false) == "mossy_day", "BiomeAmbience2D selects mossy_day on sunlit surface")
	_assert(BiomeAmbience2D.preset_for("mossy_guildlands", 0, true) == "mossy_night", "BiomeAmbience2D selects mossy_night fireflies at night")
	_assert(BiomeAmbience2D.preset_for("frostglass_hollow", 0, false) == "frost", "BiomeAmbience2D selects frost snowdrifts in Ring 3")
	_assert(BiomeAmbience2D.preset_for("ember_caldera", 0, false) == "ember", "BiomeAmbience2D selects ember ash in Ring 4")
	_assert(BiomeAmbience2D.preset_for("ember_caldera", 22, false) == "abyss", "BiomeAmbience2D selects abyss void spores in F21-30")
	_assert(DayNightCycle2D.mine_tint(2) != DayNightCycle2D.mine_tint(12) and DayNightCycle2D.mine_tint(12) != DayNightCycle2D.mine_tint(24), "DayNightCycle2D.mine_tint differentiates depth bands")

	# 4. Lava Shorelines (Rows 2-3) & Charred Ember Trees
	var cm: ChunkManager2D = ChunkManager2D.new()
	root.add_child(cm)
	cm.setup(20260401, {})
	cm.switch_floor(0, Vector2i.ZERO)
	cm.set_tile_at(&"ground", Vector2i(2, 2), 13)
	var shore_atlas: Vector2i = cm.shore_layer.get_cell_atlas_coords(Vector2i(2, 2))
	_assert(shore_atlas.y >= 2, "ChunkManager2D paints lava basalt/molten shores on rows 2-3 for tile 13")

	var trees: TreeCanopyManager2D = TreeCanopyManager2D.new()
	root.add_child(trees)
	trees.setup(cm, null)
	trees.sync_tree_cell(Vector2i(220, 0), 1)
	var ember_sp: Sprite2D = trees._canopies.get(Vector2i(220, 0), null) as Sprite2D
	_assert(ember_sp != null and ember_sp.texture == trees._tex_ember, "TreeCanopyManager2D renders v4_tree_ember_tall.png in Ember Caldera")

	# 5. Secret Micro-POIs (6 landmarks, claim loot + gold + save/load round-trip)
	var p: PlayerController2D = PlayerController2D.new()
	root.add_child(p)
	p.inventory.give_starter_kit()
	var pois: MicroPoiManager2D = MicroPoiManager2D.new()
	root.add_child(pois)
	pois.setup(cm, null, p)
	pois.ensure_floor_pois(0)
	var g_before: int = p.inventory.gold
	var claimed_ok: bool = pois.try_interact_poi(Vector2i(-24, 18), Vector2i(-24, 19))
	_assert(claimed_ok and p.inventory.gold == g_before + 60 and p.inventory.count_item("meal_delvers_stew") >= 2, "Secret Micro-POI Overgrown Wayfarer Camp awards gold + hidden stash on [E]")
	var poi_rt: MicroPoiManager2D = MicroPoiManager2D.new()
	poi_rt.apply_dict(pois.to_dict())
	_assert(poi_rt.claimed_pois.has("poi_wayfarer_camp"), "MicroPoiManager2D persists claimed POIs across save/load")
	poi_rt.free()

	# 6. SwingTrail2D & ActorShadow instantiation
	var trail: SwingTrail2D = SwingTrail2D.new()
	trail.setup(Vector2.ZERO, Vector2.RIGHT, 20.0, 8.0, 2.6, Color.GOLD, 0.10, false)
	var sh: Sprite2D = ActorShadow.make(16.0, 1.0)
	_assert(trail != null and sh != null and sh.texture != null, "SwingTrail2D & ActorShadow construct cleanly")
	trail.free(); sh.free(); pois.queue_free(); p.queue_free(); trees.queue_free(); cm.queue_free()

	if _failures.is_empty():
		print("=== ALL GNOL LEGACY v4.9.0 QA TESTS PASSED ===")
		quit(0)
	else:
		print("=== QA FAILED (%d errors) ===" % _failures.size())
		quit(1)
