extends SceneTree
## test_v481_qa.gd — Headless QA Suite for GNOL Legacy v4.8.1 ("Sovereigns & Steel": 3-Phase Bosses, Telegraphs, Parry & Crits).
## Run: godot --headless --path . -s res://scripts/tests/test_v481_qa.gd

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
	print("=== GNOL Legacy v4.8.1 Headless QA Suite ===")

	# 1. Unique Boss Pattern Profiles across all 5 Gatekeepers
	var all_bosses: Array[String] = ["boss_briar_stag", "boss_tide_automaton", "boss_frost_archon", "boss_ember_titan", "boss_astral_wyrm"]
	var unique_firsts: Dictionary = {}
	for bid: String in all_bosses:
		var prof: Dictionary = BossPatternsV4.get_profile(bid)
		var pats: Array = prof.get("patterns", []) as Array
		_assert(pats.size() == 3, "Boss %s has 3 unique signature patterns" % bid)
		unique_firsts[str(pats[0])] = true
		_assert(BossPatternsV4.pick_pattern(bid, 3, 2) == str(pats[2]), "Boss %s unlocks 3rd pattern in Phase 2/3" % bid)
	_assert(unique_firsts.size() >= 4, "Gatekeeper bosses use distinct opening patterns (not identical clones)")

	# 2. 3-Phase Boss Transitions & Telegraph Spawning
	var b: BossStateMachine2D = BossStateMachine2D.new()
	b.setup({"id": "boss_frost_archon", "name": "Frostglass Archon", "hp": 1000, "damage": 30, "speed": 80.0, "drops": []}, Vector2.ZERO, Callable(), Callable())
	root.add_child(b)
	_assert(b.phase == 1, "Boss starts in Phase 1")
	b.take_damage(420, Vector2.ZERO, true)
	_assert(b.phase == 2, "Boss shifts to Enraged Phase 2 at <= 60% HP")
	b.take_damage(360, Vector2.ZERO, true)
	_assert(b.phase == 3, "Boss shifts to Desperation Phase 3 at <= 25% HP")
	var lane: Line2D = BossPatternsV4.spawn_lane_telegraph(b, Vector2.RIGHT, 120.0, Color.CYAN, 0.5)
	var ring: Polygon2D = BossPatternsV4.spawn_ring_telegraph(b, Vector2(30, 0), 40.0, Color.CYAN, 0.5)
	_assert(lane != null and ring != null, "BossPatternsV4 spawns lane and AoE ring ground telegraphs cleanly")
	b.queue_free()

	# 3. Perfect Parry (0 Damage + Stamina/Mana Restore)
	var p: PlayerController2D = PlayerController2D.new()
	root.add_child(p)
	p.inventory.give_starter_kit()
	p.inventory.equip["offhand"] = "off_aegis_shield"
	p.hp = 100; p.mana = 20; p.stamina = 60.0
	p._parry_window = PlayerController2D.PARRY_WINDOW_SEC
	p.take_damage(40, Vector2.LEFT * 100.0)
	_assert(p.hp == 100 and p.mana == 30 and p.stamina == 75.0, "Perfect Parry negates 100% damage and restores +10 MP & +15 Stamina")
	p.queue_free()

	# 4. VfxDirector2D Micro-Hitstop Safety
	var vfx: VfxDirector2D = VfxDirector2D.new()
	root.add_child(vfx)
	vfx.trigger_hitstop(0.036)
	_assert(Engine.time_scale < 0.5, "VfxDirector2D.trigger_hitstop slows time_scale cleanly")
	vfx.queue_free()
	Engine.time_scale = 1.0

	# 5. Guide Book Chapter 11 loaded
	var gfile: FileAccess = FileAccess.open("res://data/v4/guide_v4.json", FileAccess.READ)
	var gjson: Dictionary = JSON.parse_string(gfile.get_as_text()) as Dictionary if gfile != null else {}
	_assert((gjson.get("chapters", []) as Array).size() >= 11, "Guide Book JSON has >= 11 chapters")

	if _failures.is_empty():
		print("=== ALL GNOL LEGACY v4.8.1 QA TESTS PASSED ===")
		quit(0)
	else:
		print("=== v4.8.1 QA FAILED (%d errors) ===" % _failures.size())
		quit(1)
