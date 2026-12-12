extends SceneTree
## Headless deterministic test suite for P2-T1: LootGenerator, ItemInstance, AffixHookDispatcher & 10k Anti-Bloat Gate.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0


func _initialize() -> void:
	var th_script: GDScript = load("res://scripts/autoload/translation_helper.gd") as GDScript
	var th_node: Node = th_script.new() as Node
	th_node.name = "TranslationHelper"
	root.add_child(th_node)
	th_node.call("_ready")

	var gen: LootGenerator = LootGenerator.new(true)
	_test_catalog_and_i18n_contracts(gen)
	_test_item_instance_sockets_and_json(gen)
	_test_10000_loot_anti_bloat_and_determinism(gen)
	_test_combat_affix_knockback_and_wall_rebound(gen)
	_test_combat_affix_swap_wet_lightning_and_ice_trail(gen)

	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_loot_and_affixes.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions_passed += 1
	else:
		_failures.append(msg)


func _test_catalog_and_i18n_contracts(gen: LootGenerator) -> void:
	_assert(gen.loaded, "LootGenerator loads items_catalog.json and tactical_affixes.json")
	_assert(gen.base_items.size() >= 25, "items_catalog.json contains >= 25 base items (%d)" % gen.base_items.size())
	_assert(gen.affixes.size() >= 24, "tactical_affixes.json contains >= 24 affixes (%d)" % gen.affixes.size())

	var slots_seen: Dictionary = {}
	for item_d: Dictionary in gen.base_items:
		slots_seen[str(item_d.get("equip_slot", ""))] = true
		_assert(int(item_d.get("base_damage", 99)) <= 3, "Catalog item %s base_damage <= 3" % str(item_d.get("id", "")))
		var nkey: String = str(item_d.get("name_key", ""))
		_assert(TranslationServer.translate(nkey) != nkey, "i18n translates item key " + nkey)
	_assert(slots_seen.size() == 4, "Base items cover all 4 equip slots (weapon, offhand, cloak, trinket)")

	var pools_seen: Dictionary = {}
	for af_d: Dictionary in gen.affixes:
		pools_seen[str(af_d.get("pool", ""))] = true
		_assert(not LootGenerator.has_percentage_bloat(af_d), "Affix %s has zero %% bloat" % str(af_d.get("id", "")))
	_assert(pools_seen.size() == 5, "Affixes cover all 5 pools A..E")
	for req_id: String in ["affix_knockback_boost", "affix_wall_rebound", "affix_swap_on_hit", "affix_wet_lightning_arc", "affix_slide_ice_trail"]:
		_assert(gen.affixes_by_id.has(req_id), "Required core affix present: " + req_id)


func _test_item_instance_sockets_and_json(gen: LootGenerator) -> void:
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-SOCKETS")
	var t1: ItemInstance = gen.generate_item(rng, 1, &"COMMON", &"weapon")
	var t4: ItemInstance = gen.generate_item(rng, 4, &"RARE", &"weapon")
	var t10: ItemInstance = gen.generate_item(rng, 10, &"MYTHIC", &"weapon")
	var t12: ItemInstance = gen.generate_item(rng, 12, &"MYTHIC", &"weapon")
	_assert(t1.rune_socket_count == 0 and t1.affix_ids.is_empty(), "T1 COMMON has 0 sockets and 0 affixes")
	_assert(t4.rune_socket_count == 1 and t4.affix_ids.size() <= 2, "T4 RARE has 1 socket and <= 2 affixes")
	_assert(t10.rune_socket_count == 2 and t10.has_mythic_keystone_socket, "T10 MYTHIC has 2 rune sockets + keystone socket")
	_assert(t12.tier == 12 and t12.base_damage <= 3 and t12.affix_ids.size() <= 3, "T10+ (T12) respects damage & affix caps")
	_assert(t4.socket_rune(&"rune_gale") and not t4.socket_rune(&"rune_overflow"), "Rune socket capacity enforced")

	var parsed: Variant = JSON.parse_string(JSON.stringify(t10.to_dict()))
	_assert(parsed is Dictionary, "ItemInstance JSON roundtrips to Dictionary")
	var restored: ItemInstance = ItemInstance.from_dict(parsed as Dictionary)
	_assert(restored.tier is int and restored.tier == 10 and restored.base_damage is int, "Restored ItemInstance normalizes JSON ints")
	_assert(restored.affix_ids == t10.affix_ids and restored.validate().is_empty(), "Restored ItemInstance validates cleanly")


func _test_10000_loot_anti_bloat_and_determinism(gen: LootGenerator) -> void:
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-LOOT-10K")
	var dmg_violations: int = 0
	var affix_count_violations: int = 0
	var conflict_violations: int = 0
	var bloat_violations: int = 0
	var validation_errors: int = 0

	for i: int in range(10000):
		var tier: int = (i % 10) + 1
		var inst: ItemInstance = gen.generate_item(rng, tier)
		if inst.base_damage > 3 or inst.base_damage < 0:
			dmg_violations += 1
		if inst.affix_ids.size() > 3:
			affix_count_violations += 1
		if not inst.validate().is_empty():
			validation_errors += 1
		if LootGenerator.has_percentage_bloat(inst.to_dict()):
			bloat_violations += 1
		for a_idx: int in range(inst.affixes.size()):
			for b_idx: int in range(a_idx + 1, inst.affixes.size()):
				if not LootGenerator.are_affixes_compatible(inst.affixes[a_idx], inst.affixes[b_idx], gen.incompatible_tag_pairs):
					conflict_violations += 1

	_assert(dmg_violations == 0, "10,000 items: 0 exceed base_damage <= 3 (%d)" % dmg_violations)
	_assert(affix_count_violations == 0, "10,000 items: 0 exceed max affixes <= 3 (%d)" % affix_count_violations)
	_assert(conflict_violations == 0, "10,000 items: 0 carry conflicting affix tags (%d)" % conflict_violations)
	_assert(bloat_violations == 0, "10,000 items: 0 carry %% stat bloat (%d)" % bloat_violations)
	_assert(validation_errors == 0, "10,000 items: 0 ItemInstance validation errors (%d)" % validation_errors)

	var r1: DeterministicRNG = DeterministicRNG.new("GNOL-LOOT-REPEAT")
	var r2: DeterministicRNG = DeterministicRNG.new("GNOL-LOOT-REPEAT")
	var r3: DeterministicRNG = DeterministicRNG.new("GNOL-LOOT-OTHER")
	var seq1: String = JSON.stringify(gen.generate_item(r1, 7, &"RELIC").to_dict())
	var seq2: String = JSON.stringify(gen.generate_item(r2, 7, &"RELIC").to_dict())
	var seq3: String = JSON.stringify(gen.generate_item(r3, 7, &"RELIC").to_dict())
	_assert(seq1 == seq2, "Identical loot_stream seed yields identical ItemInstance JSON")
	_assert(seq1 != seq3, "Different loot_stream seed yields distinct ItemInstance JSON")


func _test_combat_affix_knockback_and_wall_rebound(gen: LootGenerator) -> void:
	# 1) affix_knockback_boost via pipe.set_equipped_items + PlayerSkillKit-compatible push: Push 1->2 + Pillar Slam +1 bonus DMG
	var g1: TacticalGrid = TacticalGrid.new(7, 3)
	g1.set_base_terrain(Vector2i(4, 1), &"ruin_pillar", 2)
	var a1: Dictionary = {
		&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10),
		&"e1": CombatActorState.new(&"e1", &"enemy", Vector2i(2, 1), 6),
	}
	g1.set_occupant(Vector2i(1, 1), &"player")
	g1.set_occupant(Vector2i(2, 1), &"e1")
	var pipe1: CombatTurnPipeline = CombatTurnPipeline.new(g1, a1, DeterministicRNG.new("GNOL-AF-KB"))
	var kb_item: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-KB-ITEM"), 1, &"COMMON", &"weapon", &"item_oak_push_staff")
	kb_item.affixes = [(gen.affixes_by_id["affix_knockback_boost"] as Dictionary).duplicate(true)]
	kb_item.affix_ids = [&"affix_knockback_boost"]
	pipe1.set_equipped_items([kb_item])
	var rep1: Dictionary = pipe1.execute_turn(1, AffixPostEffects.build_item_attack_action(kb_item, Vector2i(2, 1), GridCoords.DIR_EAST))
	var e1: CombatActorState = a1[&"e1"] as CombatActorState
	_assert(e1.cell == Vector2i(3, 1) and e1.hp == 2, "affix_knockback_boost extends Push 1->2 into pillar (1 skill + 2 pillar + 1 bonus = 4 DMG, 6->2, got hp=%d)" % e1.hp)
	_assert(_has_event_match(rep1.get("events", []) as Array, "affix_triggered", "affix_id", "affix_knockback_boost"), "affix_knockback_boost emits affix_triggered")

	# 2) affix_wall_rebound: Push East into wall at (5,1) rebounds to (3,1) and staggers neighbor at (3,0)
	var g2: TacticalGrid = TacticalGrid.new(6, 3)
	g2.set_base_terrain(Vector2i(5, 1), &"solid_wall")
	var a2: Dictionary = {
		&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10),
		&"e_main": CombatActorState.new(&"e_main", &"enemy", Vector2i(2, 1), 6),
		&"e_adj": CombatActorState.new(&"e_adj", &"enemy", Vector2i(3, 0), 4),
	}
	g2.set_occupant(Vector2i(1, 1), &"player")
	g2.set_occupant(Vector2i(2, 1), &"e_main")
	g2.set_occupant(Vector2i(3, 0), &"e_adj")
	var pipe2: CombatTurnPipeline = CombatTurnPipeline.new(g2, a2, DeterministicRNG.new("GNOL-AF-REB"))
	var rep2: Dictionary = pipe2.execute_turn(1, {"type": "skill_reb", "target_cell": Vector2i(2, 1), "dir": GridCoords.DIR_EAST, "damage": 1, "push_distance": 3, "affixes": [gen.affixes_by_id["affix_wall_rebound"]]})
	var e_main: CombatActorState = a2[&"e_main"] as CombatActorState
	_assert(e_main.cell == Vector2i(3, 1) and e_main.hp == 4, "affix_wall_rebound bounces target 1 cell back from wall (4,1 -> 3,1) with 2 total DMG (6->4, got hp=%d)" % e_main.hp)
	_assert(_has_event_match(rep2.get("events", []) as Array, "affix_triggered", "staggered_neighbor", "e_adj"), "affix_wall_rebound transfers Stagger to adjacent enemy at (3,0)")


func _test_combat_affix_swap_wet_lightning_and_ice_trail(gen: LootGenerator) -> void:
	# 3) affix_swap_on_hit: swaps player & hit target after strike
	var g3: TacticalGrid = TacticalGrid.new(6, 3)
	var a3: Dictionary = {
		&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10),
		&"e_swap": CombatActorState.new(&"e_swap", &"enemy", Vector2i(3, 1), 5),
	}
	g3.set_occupant(Vector2i(1, 1), &"player")
	g3.set_occupant(Vector2i(3, 1), &"e_swap")
	var pipe3: CombatTurnPipeline = CombatTurnPipeline.new(g3, a3, DeterministicRNG.new("GNOL-AF-SWAP"))
	pipe3.execute_turn(1, {"type": "skill_hit", "target_cell": Vector2i(3, 1), "dir": GridCoords.DIR_EAST, "damage": 1, "affixes": [gen.affixes_by_id["affix_swap_on_hit"]]})
	_assert((a3[&"player"] as CombatActorState).cell == Vector2i(3, 1) and (a3[&"e_swap"] as CombatActorState).cell == Vector2i(1, 1), "affix_swap_on_hit swaps player and target coordinates")

	# 4) affix_wet_lightning_arc: Physical hit in shallow_water arcs Lightning BFS across connected water
	var g4: TacticalGrid = TacticalGrid.new(7, 3)
	g4.set_base_terrain(Vector2i(2, 1), &"shallow_water")
	g4.set_base_terrain(Vector2i(3, 1), &"shallow_water")
	g4.set_base_terrain(Vector2i(4, 1), &"shallow_water")
	var a4: Dictionary = {
		&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10),
		&"w1": CombatActorState.new(&"w1", &"enemy", Vector2i(2, 1), 5),
		&"w2": CombatActorState.new(&"w2", &"enemy", Vector2i(4, 1), 4),
	}
	g4.set_occupant(Vector2i(1, 1), &"player")
	g4.set_occupant(Vector2i(2, 1), &"w1")
	g4.set_occupant(Vector2i(4, 1), &"w2")
	var pipe4: CombatTurnPipeline = CombatTurnPipeline.new(g4, a4, DeterministicRNG.new("GNOL-AF-WET"))
	pipe4.execute_turn(1, {"type": "skill_1", "target_cell": Vector2i(2, 1), "dir": GridCoords.DIR_EAST, "damage": 1, "affixes": [gen.affixes_by_id["affix_wet_lightning_arc"]]})
	_assert((a4[&"w1"] as CombatActorState).hp == 3 and (a4[&"w2"] as CombatActorState).hp == 3, "affix_wet_lightning_arc shocks both targets across shallow_water")
	_assert((a4[&"w2"] as CombatActorState).has_status("shocked"), "affix_wet_lightning_arc applies shocked via BFS flood")

	# 5) affix_slide_ice_trail: Displacing unit freezes traversed cells into sheet_ice (ttl=2) and triggers momentum slide into wall
	var g5: TacticalGrid = TacticalGrid.new(7, 3)
	g5.set_base_terrain(Vector2i(5, 1), &"solid_wall")
	var a5: Dictionary = {
		&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10),
		&"e_ice": CombatActorState.new(&"e_ice", &"enemy", Vector2i(2, 1), 6),
	}
	g5.set_occupant(Vector2i(1, 1), &"player")
	g5.set_occupant(Vector2i(2, 1), &"e_ice")
	var pipe5: CombatTurnPipeline = CombatTurnPipeline.new(g5, a5, DeterministicRNG.new("GNOL-AF-ICE"))
	var rep5: Dictionary = pipe5.execute_turn(1, {"type": "skill_1", "target_cell": Vector2i(2, 1), "dir": GridCoords.DIR_EAST, "damage": 1, "push_distance": 2, "affixes": [gen.affixes_by_id["affix_slide_ice_trail"]]})
	var e_ice: CombatActorState = a5[&"e_ice"] as CombatActorState
	_assert(g5.get_tile(Vector2i(3, 1)).surface_state == &"sheet_ice" and g5.get_tile(Vector2i(4, 1)).surface_state == &"sheet_ice", "affix_slide_ice_trail freezes traversed cells to sheet_ice")
	_assert(g5.get_tile(Vector2i(4, 1)).ttl == 2, "affix_slide_ice_trail sets sheet_ice ttl=2")
	_assert(e_ice.cell == Vector2i(4, 1) and e_ice.hp == 4, "affix_slide_ice_trail triggers momentum slide into wall at (5,1) for +1 slam DMG (6->4, got hp=%d)" % e_ice.hp)
	_assert(_has_event_match(rep5.get("events", []) as Array, "wall_slam", "staggered", true), "affix_slide_ice_trail wall slam applies staggered")

	# 6) Also test PlayerSkillKit skill_3 Vault with affix_slide_ice_trail equipped on pipeline
	var g6: TacticalGrid = TacticalGrid.new(6, 3)
	var a6: Dictionary = {
		&"player": CombatActorState.new(&"player", &"player", Vector2i(1, 1), 10),
		&"pivot": CombatActorState.new(&"pivot", &"enemy", Vector2i(2, 1), 4),
	}
	g6.set_occupant(Vector2i(1, 1), &"player")
	g6.set_occupant(Vector2i(2, 1), &"pivot")
	var pipe6: CombatTurnPipeline = CombatTurnPipeline.new(g6, a6, DeterministicRNG.new("GNOL-AF-VAULT"))
	var ice_cloak: ItemInstance = gen.generate_item(DeterministicRNG.new("GNOL-ICE-CLOAK"), 3, &"UNCOMMON", &"cloak")
	ice_cloak.affixes = [(gen.affixes_by_id["affix_slide_ice_trail"] as Dictionary).duplicate(true)]
	ice_cloak.affix_ids = [&"affix_slide_ice_trail"]
	pipe6.set_equipped_items([ice_cloak])
	pipe6.execute_turn(1, PlayerSkillKit.build_pipeline_action(&"skill_3", Vector2i(2, 1), GridCoords.DIR_EAST))
	_assert((a6[&"player"] as CombatActorState).cell == Vector2i(3, 1) and g6.get_tile(Vector2i(1, 1)).surface_state == &"sheet_ice", "PlayerSkillKit Vault with affix_slide_ice_trail freezes vacated cell to sheet_ice")


func _has_event_match(events: Array, ev_type: String, key: String, expected: Variant) -> bool:
	for ev_v: Variant in events:
		if ev_v is Dictionary:
			var ev: Dictionary = ev_v as Dictionary
			if str(ev.get("type", "")) == ev_type and ev.get(key) == expected:
				return true
	return false
