extends SceneTree
## Headless deterministic test suite for P2-T5: Relic Archive, Mastery Tracker & ArchiveCodexModal.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
		sm.call("delete_meta_progression")
	var gs_init: Node = root.get_node_or_null("GameState")
	if gs_init != null:
		gs_init.call("clear_banked_loot_stash")
	_run_all_tests()
	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_archive_and_mastery.gd: %d assertions passed." % _assertions_passed)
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
	var bus: Node = root.get_node("EventBus")
	var th: Node = root.get_node("TranslationHelper")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P2T5-TEST")

	_test_catalogs_and_i18n(th)
	var hud_script: Script = load("res://scripts/ui/hud_overlay.gd") as Script
	var hud: CanvasLayer = hud_script.new() as CanvasLayer
	root.add_child(hud)
	_test_combat_mastery_pillar_chain_and_chasm(gs, sm, tm, bus, hud)
	_test_codex_modal_keyboard_and_donations(gs, im, sm, hud)
	_test_meta_persistence_across_run_reset(gs, sm)


func _test_catalogs_and_i18n(th: Node) -> void:
	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all(), "ResourceRegistry loads all catalogs including P2-T5 progression JSONs")
	_assert(reg.relic_order.size() >= 10, "relic_archive.json defines >= 10 relic entries")
	_assert(reg.mastery_quest_order.size() >= 10, "mastery_quests.json defines >= 10 mastery quests")
	var raw_relic: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ResourceRegistry.RELIC_ARCHIVE_PATH)) as Dictionary
	var raw_quest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ResourceRegistry.MASTERY_QUESTS_PATH)) as Dictionary
	_assert(int(raw_relic.get("schema_version", 0)) == 1, "relic_archive.json has schema_version == 1")
	_assert(int(raw_quest.get("schema_version", 0)) == 1, "mastery_quests.json has schema_version == 1")
	for rid: String in reg.relic_order:
		var r: Dictionary = reg.get_relic(rid)
		var nk: StringName = StringName(str(r.get("i18n_name_key", "")))
		var dk: StringName = StringName(str(r.get("i18n_desc_key", "")))
		_assert(bool(th.call("has_key", nk)) and bool(th.call("has_key", dk)), "Relic i18n keys exist for " + rid)
	for qid: String in reg.mastery_quest_order:
		var q: Dictionary = reg.get_mastery_quest(qid)
		var nk: StringName = StringName(str(q.get("i18n_name_key", "")))
		var dk: StringName = StringName(str(q.get("i18n_desc_key", "")))
		_assert(bool(th.call("has_key", nk)) and bool(th.call("has_key", dk)), "Quest i18n keys exist for " + qid)


func _test_combat_mastery_pillar_chain_and_chasm(gs: Node, sm: Node, tm: Node, bus: Node, hud: CanvasLayer) -> void:
	var tracker: MasteryTracker = sm.call("get_mastery_tracker") as MasteryTracker
	var grid: TacticalGrid = TacticalGrid.new(10, 10, &"stone_floor")
	grid.set_base_terrain(Vector2i(4, 2), &"ruin_pillar", 2)
	grid.set_base_terrain(Vector2i(1, 5), &"chasm_pit")
	for wx: int in [5, 6, 7]:
		grid.set_base_terrain(Vector2i(wx, 6), &"shallow_water")

	var actors: Dictionary = {}
	var player: CombatActorState = CombatActorState.new(&"player", &"player", Vector2i(2, 2), 14, &"normal", PackedStringArray(["PLAYER"]))
	player.facing = GridCoords.DIR_EAST
	actors[&"player"] = player
	grid.set_occupant(player.cell, &"player")

	var beetle: CombatActorState = CombatActorState.new(&"e_beetle", &"enemy", Vector2i(3, 2), 2, &"normal", PackedStringArray(["enemy_ruin_beetle"]))
	actors[&"e_beetle"] = beetle
	grid.set_occupant(beetle.cell, &"e_beetle")

	var chasm_foe: CombatActorState = CombatActorState.new(&"e_chasm", &"enemy", Vector2i(2, 5), 4, &"normal", PackedStringArray(["enemy_tether_hooker"]))
	actors[&"e_chasm"] = chasm_foe
	grid.set_occupant(chasm_foe.cell, &"e_chasm")

	for idx: int in range(3):
		var wid: StringName = StringName("e_wisp_%d" % idx)
		var wcell: Vector2i = Vector2i(5 + idx, 6)
		var wisp: CombatActorState = CombatActorState.new(wid, &"enemy", wcell, 3, &"flying", PackedStringArray(["enemy_conduit_wisp"]))
		actors[wid] = wisp
		grid.set_occupant(wcell, wid)

	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-P2T5-COMBAT"))
	tm.call("start_tactical_combat", pipe)

	# 1. Pillar-slam kill via skill_1 Push Staff
	tm.call("commit_player_turn", &"skill", PlayerSkillKit.build_pipeline_action(&"skill_1", Vector2i(3, 2), GridCoords.DIR_EAST))
	_assert(not beetle.alive, "Pillar slam kills 2 HP Ruin Beetle")
	_assert(tracker.get_counter("pillar_slam_kills") == 1, "MasteryTracker records pillar_slam_kills == 1 via EventBus")
	_assert(tracker.get_counter("kills_enemy_ruin_beetle") == 1, "MasteryTracker records monster kill for enemy_ruin_beetle")
	_assert(tracker.is_milestone_claimed("quest_pillar_breaker", 1), "Pillar Breaker Tier 1 milestone unlocks immediately")
	_assert((gs.get("meta_progression")["unlocked_dye_ids"] as Array).has("dye_ember_gold"), "Pillar Breaker grants dye_ember_gold")
	_assert(bool(hud.call("is_toast_visible")) and str(hud.call("get_last_toast_text")).contains("Mastery Unlocked"), "HUDOverlay displays localized mastery unlock toast")
	_assert(FileAccess.file_exists("user://saves/profile_meta.json"), "Mastery milestone immediately persists profile_meta.json to disk")

	# 2. >= 3 target Wet-Lightning chain via skill_2 Storm Bolt
	player.cell = Vector2i(4, 6)
	grid.clear_occupant(Vector2i(2, 2))
	grid.set_occupant(player.cell, &"player")
	tm.call("commit_player_turn", &"skill", PlayerSkillKit.build_pipeline_action(&"skill_2", Vector2i(5, 6), GridCoords.DIR_EAST))
	_assert(tracker.get_counter("wet_lightning_chain_3plus") == 1, "MasteryTracker records >=3 target Wet-Lightning chain")
	_assert(tracker.is_milestone_claimed("quest_archive_conductor", 1), "Archive Conductor Tier 1 unlocks on 3-target chain")
	_assert((gs.get("meta_progression")["unlocked_dye_ids"] as Array).has("dye_celestial_mint"), "Archive Conductor grants dye_celestial_mint")

	# 3. Chasm kill + biome clear
	player.cell = Vector2i(3, 5)
	grid.clear_occupant(Vector2i(4, 6))
	grid.set_occupant(player.cell, &"player")
	tm.call("commit_player_turn", &"skill", PlayerSkillKit.build_pipeline_action(&"skill_1", Vector2i(2, 5), GridCoords.DIR_WEST))
	_assert(not chasm_foe.alive and tracker.get_counter("chasm_kills") == 1, "MasteryTracker records chasm_kills == 1")
	_assert(tracker.is_milestone_claimed("quest_chasm_tactician", 1), "Chasm Tactician Tier 1 unlocks immediately")

	bus.emit_signal("biome_floor_cleared", &"sunken_aqueducts", 3)
	_assert(tracker.get_counter("biome_clears_sunken_aqueducts") == 1, "MasteryTracker records biome_clears_sunken_aqueducts")
	_assert(tracker.is_milestone_claimed("quest_biome_sunken_aqueducts", 1), "Biome mastery Tier 1 unlocks on biome clear")
	tm.call("end_tactical_combat")


func _test_codex_modal_keyboard_and_donations(gs: Node, im: Node, sm: Node, hud: CanvasLayer) -> void:
	var gen: LootGenerator = LootGenerator.new(true)
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-P2T5-RELICS")
	var rod: ItemInstance = gen.generate_item(rng, 4, &"RARE", &"weapon", &"item_storm_conduit_rod")
	rod.instance_id = "inst_conduit_inv"
	gs.call("add_inventory_item", rod)

	var hook: ItemInstance = gen.generate_item(rng, 7, &"RELIC", &"weapon", &"item_chronicle_hookblade")
	hook.instance_id = "inst_hook_stash"
	(gs.get("banked_loot_stash") as Array).append(hook)

	var pause_script: Script = load("res://scripts/ui/pause_modal.gd") as Script
	var pause_modal: CanvasLayer = pause_script.new() as CanvasLayer
	root.add_child(pause_modal)
	var codex_scene: PackedScene = load("res://scenes/ui/archive_codex_modal.tscn") as PackedScene
	var codex: ArchiveCodexModal = codex_scene.instantiate() as ArchiveCodexModal
	root.add_child(codex)
	_assert(not codex.is_modal_open(), "ArchiveCodexModal starts closed")

	# Open via C key
	_send_key(codex, KEY_C)
	_assert(codex.is_modal_open() and gs.call("get_top_modal") == &"archive_codex", "Key C opens ArchiveCodexModal on LIFO stack")
	_assert(codex.get_active_tab() == &"RELICS", "Codex opens on RELICS tab")
	_assert(root.gui_get_focus_owner() != null and codex.get_selected_index() == 0, "FocusGuard focuses first relic row")

	# WASD S -> select second entry (relic_storm_conduit)
	_send_key(codex, KEY_S)
	_assert(codex.get_selected_entry_id() == "relic_storm_conduit", "WASD S selects relic_storm_conduit")
	_assert(codex.get_detail_text().contains("Sunken Aqueducts"), "Relic detail displays localized biome")

	# Enter donates relic_storm_conduit from inventory
	_send_key(codex, KEY_ENTER)
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	_assert((meta["donated_relic_ids"] as Array).has("relic_storm_conduit"), "Enter donates relic_storm_conduit")
	_assert(gs.call("find_inventory_item", "inst_conduit_inv") == null, "Donating removes item from inventory")
	_assert((meta["unlocked_cosmetic_ids"] as Array).has("cosmetic_hat_beret"), "Relic donation grants cosmetic_hat_beret")
	_assert((meta["unlocked_hideout_expansions"] as Array).has("hideout_pedestal_alcove"), "Relic donation grants hideout expansion")
	_assert(bool(hud.call("is_toast_visible")) and str(hud.call("get_last_toast_text")).contains("Relic Cataloged"), "Relic donation displays localized unlock toast")

	# Duplicate donation blocked cleanly
	var prev_fame: int = int(meta["hideout_fame"])
	_send_key(codex, KEY_ENTER)
	_assert(int((gs.get("meta_progression") as Dictionary)["hideout_fame"]) == prev_fame, "Re-donating same relic grants no duplicate fame")

	# Switch to VIM_HJKL and step J to relic_chronicle_hookblade (in banked stash), Space donates
	im.call("toggle_preset")
	_send_key(codex, KEY_J)
	_assert(codex.get_selected_entry_id() == "relic_chronicle_hookblade", "VIM J moves to relic_chronicle_hookblade")
	_send_key(codex, KEY_SPACE)
	_assert((gs.get("meta_progression")["donated_relic_ids"] as Array).has("relic_chronicle_hookblade"), "Space donates relic from banked_loot_stash")
	_assert(not (gs.get("banked_loot_stash") as Array).has(hook) and (gs.get("banked_loot_stash") as Array).is_empty(), "Donating from stash removes item from banked_loot_stash")

	# Q/E tabs switch between Relics and Mastery with FocusGuard preserved
	_send_key(codex, KEY_E)
	_assert(codex.get_active_tab() == &"MASTERY" and root.gui_get_focus_owner() != null, "E switches to MASTERY tab preserving focus")
	_assert(codex.get_detail_text().contains("[UNLOCKED]"), "Mastery tab detail shows unlocked tier status")
	_send_key(codex, KEY_Q)
	_assert(codex.get_active_tab() == &"RELICS" and root.gui_get_focus_owner() != null, "Q switches back to RELICS tab preserving focus")

	# Esc closes Codex via LIFO modal stack without opening PauseModal
	_send_key(codex, KEY_ESCAPE)
	_assert(not codex.is_modal_open() and not pause_modal.visible and gs.call("get_top_modal") == &"", "Esc closes ArchiveCodexModal via LIFO stack")
	im.call("set_preset", &"STANDARD_WASD")
	_assert(sm.call("save_meta_progression"), "Meta progression saves cleanly")


func _test_meta_persistence_across_run_reset(gs: Node, sm: Node) -> void:
	var expected_fame: int = int((gs.get("meta_progression") as Dictionary)["hideout_fame"])
	gs.call("reset_run", "GNOL-NEW-RUN")
	sm.call("delete_run_snapshot")
	gs.set("meta_progression", {})
	var loaded: Dictionary = sm.call("load_meta_progression") as Dictionary
	_assert((loaded["donated_relic_ids"] as Array).has("relic_storm_conduit"), "profile_meta.json retains donated_relic_ids after run reset")
	_assert((loaded["donated_relic_ids"] as Array).has("relic_chronicle_hookblade"), "profile_meta.json retains stash-donated relic")
	_assert(int(loaded.get("hideout_fame", 0)) == expected_fame and expected_fame > 0, "profile_meta.json retains hideout_fame=" + str(expected_fame))
	_assert((loaded["unlocked_cosmetic_ids"] as Array).has("cosmetic_hat_beret"), "profile_meta.json retains unlocked cosmetics")
	_assert((loaded["unlocked_dye_ids"] as Array).has("dye_celestial_mint"), "profile_meta.json retains unlocked dye palettes")
	_assert(MetaProgressionState.get_counter(loaded, "pillar_slam_kills") == 1, "profile_meta.json retains mastery_counters")
	_assert(MetaProgressionState.is_milestone_claimed(loaded, "quest_archive_conductor", 1), "profile_meta.json retains claimed milestones")


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	target.call("_unhandled_input", ev)
