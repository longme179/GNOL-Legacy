extends SceneTree
## Headless deterministic verification suite for P4-T6:
## Rich Offline Content Expansion, Biome Drop Tables, Lore Codex, Mastery Hooks & i18n Integrity.

var _failures: PackedStringArray = PackedStringArray()
var _assertions: int = 0
var _started: bool = false


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_run_suite()
	return false


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions += 1
	else:
		_failures.append(msg)


func _clean_saves() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
		sm.call("delete_meta_progression")


func _make_key(kc: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = kc
	ev.physical_keycode = kc
	return ev


func _check_i18n(th: Node, key: String, ctx: String) -> void:
	var sk: StringName = StringName(key)
	_assert(not key.is_empty() and bool(th.call("has_key", sk)), "Missing i18n key '%s' (%s)" % [key, ctx])
	var tr_txt: String = str(th.call("t", sk))
	_assert(not tr_txt.is_empty() and not tr_txt.contains("%"), "Invalid/%% i18n value for '%s' (%s)" % [key, ctx])


func _run_suite() -> void:
	_clean_saves()
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var im: Node = root.get_node("InputManager")
	var th: Node = root.get_node("TranslationHelper")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P4T6-TEST")

	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all() and reg.load_errors.is_empty(), "ResourceRegistry loads all catalogs with 0 errors")
	_test_catalog_counts_and_items(reg, th)
	_test_enemies_palettes_and_rifts(reg, th)
	_test_rarity_floor_enforcement(reg)
	_test_drop_tables_and_lore(reg, th)
	_test_mastery_and_story_quests(gs, sm, th)
	_test_codex_four_tabs(gs, sm)

	_clean_saves()
	_assert(_assertions >= 80, "Expected >= 80 assertions, got %d" % _assertions)
	if _failures.is_empty():
		print("[PASS] test_p4_t6_content_ci.gd: %d assertions passed." % _assertions)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _test_catalog_counts_and_items(reg: ResourceRegistry, th: Node) -> void:
	var gen: LootGenerator = LootGenerator.new(true)
	_assert(gen.base_items.size() >= 40, "items_catalog.json >= 40 items (%d)" % gen.base_items.size())
	_assert(reg.enemies_by_id.size() >= 12, "sample_enemies.json >= 12 enemies (%d)" % reg.enemies_by_id.size())
	_assert(reg.rift_squad_synergies_by_id.size() >= 11, "rift_modifiers.json >= 11 squad_synergies")
	_assert(reg.mastery_quest_order.size() >= 20, "mastery_quests.json >= 20 quests")
	_assert(reg.relic_order.size() >= 16, "relic_archive.json >= 16 relics")
	_assert(reg.lore_order.size() >= 12, "lore_entries.json >= 12 lore entries")
	_assert(reg.drop_tables_by_biome.size() == 4, "drop_tables.json has 4 biome pools")
	_assert(reg.rift_drop_bands.size() >= 5, "drop_tables.json has >= 5 rift tier bands")

	var slot_counts: Dictionary = {"weapon": 0, "offhand": 0, "cloak": 0, "trinket": 0}
	for item_d: Dictionary in gen.base_items:
		var iid: String = str(item_d.get("id", ""))
		var slot: String = str(item_d.get("equip_slot", ""))
		_assert(ItemInstance.VALID_SLOTS.has(StringName(slot)), "Valid slot for " + iid)
		slot_counts[slot] = int(slot_counts.get(slot, 0)) + 1
		var bd: int = int(item_d.get("base_damage", -1))
		_assert(bd >= 0 and bd <= 3, "Anti-Stat-Bloat base_damage 0..3 for " + iid)
		_assert(not LootGenerator.has_percentage_bloat(item_d), "Zero %% bloat on " + iid)
		var cid: String = str(item_d.get("cosmetic_visual_id", ""))
		var cdef: Dictionary = reg.get_cosmetic(cid)
		_assert(not cdef.is_empty() and str(cdef.get("slot", "")) != "pet", "Valid 256x256 sheet cosmetic for " + iid)
		_check_i18n(th, str(item_d.get("name_key", "")), iid)
		_check_i18n(th, str(item_d.get("desc_key", "")), iid)
	for s: String in ["weapon", "offhand", "cloak", "trinket"]:
		_assert(int(slot_counts[s]) >= 8, "Slot %s expanded >= 8 (%d)" % [s, int(slot_counts[s])])


func _test_enemies_palettes_and_rifts(reg: ResourceRegistry, th: Node) -> void:
	var biomes_seen: Dictionary = {}
	for k: Variant in reg.enemies_by_id.keys():
		var eid: String = str(k)
		var ed: Dictionary = reg.get_enemy(eid)
		var hp: int = int(ed.get("max_hp", 0))
		var arm: int = int(ed.get("armor", -1))
		var mv: int = int(ed.get("move_range", -1))
		var is_boss: bool = BossEncounterRules.is_boss_dict(ed)
		_assert((hp >= 12 and hp <= 40) if is_boss else (hp >= 2 and hp <= 10), "Enemy HP valid for " + eid)
		_assert(arm >= 0 and arm <= 2, "Enemy armor 0..2 for " + eid)
		_assert(mv >= 1 and mv <= 4, "Enemy move_range 1..4 for " + eid)
		_assert(EnemyActor.ENEMY_PALETTES.has(StringName(eid)), "EnemyActor palette exists for " + eid)
		biomes_seen[str(ed.get("biome_id", ""))] = true
		_check_i18n(th, str(ed.get("name_key", "")), eid)
		_check_i18n(th, str(ed.get("desc_key", "")), eid)
		for pat_v: Variant in ed.get("intent_patterns", []) as Array:
			var pat: Dictionary = pat_v as Dictionary
			_assert(EnemyIntentResolver.INTENT_FAMILIES.has(StringName(str(pat.get("intent_family", "")))), "Valid intent_family on " + eid)
			_assert(EnemyIntentResolver.LOCK_MODES.has(StringName(str(pat.get("lock_mode", "")))), "Valid lock_mode on " + eid)
			_check_i18n(th, str(pat.get("name_key", "")), eid)
	for bid: String in ["mossy_guildlands", "sunken_aqueducts", "ember_basalt_ruins", "frostglass_conservatory"]:
		_assert(biomes_seen.has(bid), "Enemies cover biome " + bid)

	var rfg: RiftFloorGenerator = RiftFloorGenerator.new(reg)
	var gen: LootGenerator = LootGenerator.new(true)
	for f: int in [1, 6, 18, 35]:
		var fd: Dictionary = rfg.generate_floor("GNOL-P4T6-RIFT", f)
		var drop: ItemInstance = rfg.generate_floor_reward(fd, gen)
		_assert(drop != null and drop.validate().is_empty(), "Rift floor %d drop valid" % f)


func _test_drop_tables_and_lore(reg: ResourceRegistry, th: Node) -> void:
	var gen: LootGenerator = LootGenerator.new(true)
	var pooled_items: Dictionary = {}
	for bid: String in ["mossy_guildlands", "sunken_aqueducts", "ember_basalt_ruins", "frostglass_conservatory"]:
		var pool: Dictionary = reg.get_drop_pool(bid)
		_assert(not pool.is_empty(), "Drop pool exists for " + bid)
		_check_i18n(th, str(pool.get("i18n_name_key", "")), bid)
		_check_i18n(th, str(pool.get("i18n_desc_key", "")), bid)
		var pool_ids: Dictionary = {}
		for wv: Variant in pool.get("weighted_items", []) as Array:
			var iid: String = str((wv as Dictionary).get("item_id", ""))
			pool_ids[iid] = true
			pooled_items[iid] = true
		var rng_a: DeterministicRNG = DeterministicRNG.new("GNOL-DROP-" + bid)
		var rng_b: DeterministicRNG = DeterministicRNG.new("GNOL-DROP-" + bid)
		var item_a: ItemInstance = gen.generate_item(rng_a, 8, &"RARE", &"", &"", 0, StringName(bid))
		var item_b: ItemInstance = gen.generate_item(rng_b, 8, &"RARE", &"", &"", 0, StringName(bid))
		_assert(pool_ids.has(String(item_a.base_item_id)), "Biome %s drop picked from biome pool (%s)" % [bid, String(item_a.base_item_id)])
		_assert(JSON.stringify(item_a.to_dict()) == JSON.stringify(item_b.to_dict()), "Deterministic biome drop for " + bid)

	for item_d: Dictionary in gen.base_items:
		var iid: String = str(item_d.get("id", ""))
		_assert(pooled_items.has(iid), "Drop tables cover item " + iid)

	for rid: String in reg.relic_order:
		var rdef: Dictionary = reg.get_relic(rid)
		_assert(not reg.get_item(str(rdef.get("item_id", ""))).is_empty(), "Relic item_id resolves: " + rid)
		_check_i18n(th, str(rdef.get("i18n_name_key", "")), rid)
		_check_i18n(th, str(rdef.get("i18n_lore_key", "")), rid)

	for lid: String in reg.lore_order:
		var ldef: Dictionary = reg.get_lore_entry(lid)
		_check_i18n(th, str(ldef.get("i18n_name_key", "")), lid)
		_check_i18n(th, str(ldef.get("i18n_desc_key", "")), lid)
		_check_i18n(th, str(ldef.get("i18n_lore_key", "")), lid)


func _test_mastery_and_story_quests(gs: Node, sm: Node, th: Node) -> void:
	var tracker: MasteryTracker = sm.call("get_mastery_tracker") as MasteryTracker
	for qid: String in tracker.quest_order:
		var q: Dictionary = tracker.quests_by_id[qid] as Dictionary
		_check_i18n(th, str(q.get("i18n_name_key", "")), qid)
		_check_i18n(th, str(q.get("i18n_desc_key", "")), qid)

	var meta: Dictionary = tracker.get_meta_dict()
	ResonancePrestigeModifier.set_active_heat(meta, 1)
	tracker.process_combat_report({
		"events": [
			{"type": "oil_ignited", "actor_id": "e1"},
			{"type": "ice_slide_step", "actor_id": "e1"},
		],
		"killed_enemies": [{"def_id": "enemy_briar_charger"}],
	})
	tracker.record_biome_clear(&"mossy_guildlands", 12)
	_assert(tracker.get_counter("oil_ignite_triggers") == 1, "Tracks oil_ignite_triggers")
	_assert(tracker.get_counter("ice_slide_triggers") == 1, "Tracks ice_slide_triggers")
	_assert(tracker.get_counter("kills_enemy_briar_charger") == 1, "Tracks kills_enemy_briar_charger")
	_assert(tracker.get_counter("enemies_defeated_total") == 1, "Tracks enemies_defeated_total")
	_assert(tracker.get_counter("rift_floors_cleared") == 1, "Tracks rift_floors_cleared")
	_assert(tracker.get_counter("max_rift_floor_reached") == 12, "Tracks max_rift_floor_reached")
	_assert(tracker.get_counter("prestige_clears") == 1, "Tracks prestige_clears")
	_assert(tracker.is_milestone_claimed("quest_story_guild_charter", 1), "Unlocks Guild Charter Tier 1")
	_assert(tracker.is_milestone_claimed("quest_story_descent_deep", 1), "Unlocks Deep Descent Tier 1")
	_assert(tracker.is_milestone_claimed("quest_story_resonance_trial", 1), "Unlocks Resonance Trial Tier 1")
	_assert((gs.get("meta_progression")["unlocked_dye_ids"] as Array).has("dye_starlight_sovereign"), "Grants quest dye")


func _test_codex_four_tabs(gs: Node, sm: Node) -> void:
	var codex_scene: PackedScene = load("res://scenes/ui/archive_codex_modal.tscn") as PackedScene
	var codex: ArchiveCodexModal = codex_scene.instantiate() as ArchiveCodexModal
	root.add_child(codex)
	codex.open_modal()
	_assert(codex.get_active_tab() == &"RELICS" and codex.get_entry_buttons().size() >= 16, "Codex RELICS shows >= 16 relics")
	codex._unhandled_input(_make_key(KEY_E))
	_assert(codex.get_active_tab() == &"MASTERY" and codex.get_entry_buttons().size() >= 20, "Codex MASTERY shows >= 20 quests")
	codex._unhandled_input(_make_key(KEY_E))
	_assert(codex.get_active_tab() == &"LORE" and codex.get_entry_buttons().size() >= 12, "Codex LORE tab shows >= 12 entries")
	_assert(codex.get_detail_text().contains("Mossy Guildlands"), "Codex LORE detail renders localized lore")
	codex._unhandled_input(_make_key(KEY_E))
	_assert(codex.get_active_tab() == &"DROPS" and codex.get_entry_buttons().size() >= 9, "Codex DROPS tab shows 4 pools + 5 bands")
	_assert(codex.get_detail_text().contains("Weighted Drops:"), "Codex DROPS detail renders weighted drop pool")
	codex.close_modal()
	root.remove_child(codex)
	codex.free()
	var _unused_sm: Node = sm
	var _unused_gs: Node = gs


func _test_rarity_floor_enforcement(reg: ResourceRegistry) -> void:
	var rfg: RiftFloorGenerator = RiftFloorGenerator.new(reg)
	var gen: LootGenerator = LootGenerator.new(true)
	var floors: Array[int] = [1, 6, 16, 31, 51]
	for b_idx: int in range(floors.size()):
		var f_num: int = floors[b_idx]
		var band: Dictionary = reg.rift_drop_bands[b_idx]
		var min_rarity: StringName = StringName(str(band.get("guaranteed_rarity_floor", "COMMON")))
		var min_rank: int = ItemInstance.VALID_RARITIES.find(min_rarity)
		var violations: int = 0
		for s_idx: int in range(50):
			var fd: Dictionary = rfg.generate_floor("RARITY-CHK-%d" % s_idx, f_num, 0)
			var drop: ItemInstance = rfg.generate_floor_reward(fd, gen)
			if ItemInstance.VALID_RARITIES.find(fd.get("reward_rarity", &"") as StringName) < min_rank or ItemInstance.VALID_RARITIES.find(drop.rarity) < min_rank:
				violations += 1
		_assert(min_rank >= 0 and violations == 0, "Floor %d enforces guaranteed_rarity_floor %s across 50 seeds (violations=%d)" % [f_num, String(min_rarity), violations])
