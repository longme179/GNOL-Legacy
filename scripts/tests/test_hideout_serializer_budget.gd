extends SceneTree
## Headless deterministic test suite for P3-T4:
## RelicPedestal3D, TrophyMannequin3D, and < 3.6 KB / <= 4 KB HideoutSerializer.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran: return true
	_ran = true
	_clean_saves()
	_run_all_tests()
	_clean_saves()
	_assert(_assertions_passed >= 40, "Expected >= 40 assertions, got %d" % _assertions_passed)
	if _failures.is_empty():
		print("[PASS] test_hideout_serializer_budget.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures: push_error("[FAIL] " + msg)
		quit(1)
	return true


func _assert(cond: bool, msg: String) -> void:
	if cond: _assertions_passed += 1
	else: _failures.append(msg)


func _clean_saves() -> void:
	for p: String in [HideoutGridManager.SAVE_PATH, HideoutGridManager.SAVE_TMP]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)


func _run_all_tests() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var tm: Node = root.get_node("TurnManager")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P3T4-TEST")
	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all() and reg.load_errors.is_empty(), "ResourceRegistry loads all catalogs cleanly")

	_test_max_capacity_byte_budget(reg, gs)
	_test_default_hideout_roundtrip(reg)
	_test_pedestal_and_mannequin_isolation(reg, gs)
	_test_personal_hideout_enter_inspection(gs)


func _test_max_capacity_byte_budget(reg: ResourceRegistry, gs: Node) -> void:
	var all_furn: Array[Dictionary] = reg.get_all_furniture()
	var all_items: Array[String] = []; for k: Variant in reg.items_by_id.keys(): all_items.append(str(k))
	all_items.sort()
	var all_affixes: Array[String] = []; for k: Variant in reg.affixes_by_id.keys(): all_affixes.append(str(k))
	all_affixes.sort()
	var all_dyes: Array[String] = []; for k: Variant in reg.dye_palettes_by_id.keys(): all_dyes.append(str(k))
	all_dyes.sort()

	var furn_list: Array[Dictionary] = []
	for i: int in range(80):
		var fdef: Dictionary = all_furn[i % all_furn.size()]
		furn_list.append({"instance_id": "furn_%03d" % (i + 1), "furniture_id": str(fdef["id"]), "x": 10 + (i % 14), "z": 10 + (i / 14), "rot": (i % 4) * 90})

	var ped_list: Array[Dictionary] = []
	for p: int in range(12):
		ped_list.append({
			"pedestal_id": "ped_%03d" % (p + 1), "x": 10 + p, "z": 20, "rot": (p % 4) * 90,
			"displayed_item_id": all_items[p % all_items.size()], "displayed_tier": 10, "displayed_rarity": "MYTHIC",
			"affix_ids": [all_affixes[p % all_affixes.size()], all_affixes[(p + 3) % all_affixes.size()], all_affixes[(p + 7) % all_affixes.size()]],
		})

	var man_list: Array[Dictionary] = []
	for m: int in range(6):
		var cos_map: Dictionary = {}
		for s_idx: int in range(ResourceRegistryCosmetics.VALID_SLOTS.size()):
			var slot_sn: StringName = ResourceRegistryCosmetics.VALID_SLOTS[s_idx]
			var c_opts: Array[Dictionary] = reg.get_cosmetics_for_slot(slot_sn)
			cos_map[String(slot_sn)] = str(c_opts[(m + s_idx) % c_opts.size()]["id"])
		man_list.append({
			"mannequin_id": "man_%03d" % (m + 1), "x": 10 + m, "z": 22, "rot": (m % 4) * 90,
			"preset_index": m % 5, "dye_palette_id": all_dyes[m % all_dyes.size()], "equipped_cosmetics": cos_map,
		})

	var max_doc: Dictionary = {
		"schema_version": 1, "hideout_name": "Grand Archive Sanctuary", "theme_id": "COZY_GUILD_OAK",
		"grid_size": [24, 24], "furniture": furn_list, "relic_pedestals": ped_list, "mannequins": man_list,
	}
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, reg)
	var d1_put: Dictionary = HideoutSerializer.serialize_for_d1_put(max_doc, showcase, reg)
	var budget: Dictionary = HideoutSerializer.verify_byte_budget(d1_put)
	print("[BUDGET] 24x24 max layout=%d B | showcase=%d B | total_d1_put=%d B" % [int(budget["layout_bytes"]), int(budget["owner_showcase_bytes"]), int(budget["total_bytes"])])

	_assert(bool(budget["layout_under_3600"]), "24x24 (80 furn + 12 peds + 6 9-slot mans) layout < 3600 B (got %d B)" % int(budget["layout_bytes"]))
	_assert(bool(budget["showcase_under_4096"]), "owner_showcase <= 4096 B")
	_assert(bool(budget["total_under_4096"]), "Full D1 PUT body <= 4096 B (got %d B)" % int(budget["total_bytes"]))
	_assert(bool(budget["ok"]), "verify_byte_budget returns ok=true")

	var hydrated: Dictionary = HideoutSerializer.hydrate_dict(d1_put, reg)
	_assert((hydrated["grid_size"] as Array) == [24, 24], "Roundtrip preserves 24x24 grid size")
	_assert((hydrated["furniture"] as Array).size() == 80, "Roundtrip preserves all 80 furniture items")
	_assert((hydrated["relic_pedestals"] as Array).size() == 12, "Roundtrip preserves all 12 pedestals")
	_assert((hydrated["mannequins"] as Array).size() == 6, "Roundtrip preserves all 6 mannequins")
	var p5: Dictionary = (hydrated["relic_pedestals"] as Array)[5] as Dictionary
	_assert(str(p5["displayed_item_id"]) == str(ped_list[5]["displayed_item_id"]) and int(p5["displayed_tier"]) == 10 and str(p5["displayed_rarity"]) == "MYTHIC", "Pedestal #5 item/tier/rarity survive roundtrip")
	_assert((p5["affix_ids"] as Array) == (ped_list[5]["affix_ids"] as Array), "Pedestal #5 3 affixes survive roundtrip")
	var m4: Dictionary = (hydrated["mannequins"] as Array)[4] as Dictionary
	_assert(str(m4["dye_palette_id"]) == str(man_list[4]["dye_palette_id"]) and (m4["equipped_cosmetics"] as Dictionary).size() == 9, "Mannequin #4 dye & all 9 cosmetic slots survive roundtrip")


func _test_default_hideout_roundtrip(reg: ResourceRegistry) -> void:
	var def_doc: Dictionary = reg.get_default_hideout()
	var d1_def: Dictionary = HideoutSerializer.serialize_for_d1_put(def_doc, null, reg)
	var mgr: HideoutGridManager = HideoutGridManager.new(reg)
	mgr.apply_dict(d1_def)
	_assert(mgr.grid_size == Vector2i(12, 12), "Hydrates default_hideout via D1 envelope to 12x12")
	_assert(mgr.placed_furniture.size() == 4, "Hydrates 4 furniture items from default_hideout")
	_assert(mgr.relic_pedestals.size() == 2, "Hydrates 2 relic pedestals from default_hideout")
	_assert(mgr.mannequins.size() == 1, "Hydrates 1 trophy mannequin from default_hideout")
	_assert(str(mgr.mannequins[0]["dye_palette_id"]) == "dye_ember_gold", "Preserves founder mannequin dye_ember_gold")
	_assert(str(mgr.owner_showcase.get("player_id", "")) == "plr_archivist_0001", "Preserves owner_showcase player_id")


func _test_pedestal_and_mannequin_isolation(reg: ResourceRegistry, gs: Node) -> void:
	var ped_scene: PackedScene = load("res://scenes/hideout/relic_pedestal.tscn") as PackedScene
	var ped: RelicPedestal3D = ped_scene.instantiate() as RelicPedestal3D
	root.add_child(ped)
	var def_doc: Dictionary = reg.get_default_hideout()
	ped.configure((def_doc["relic_pedestals"] as Array)[0] as Dictionary, reg)
	_assert(not ped.is_empty_pedestal() and ped.displayed_tier == 7 and ped.displayed_rarity == "RELIC", "RelicPedestal3D configures hookblade T7 RELIC")
	var ped_txt: String = ped.get_inspection_text()
	_assert(ped_txt.contains("Tier 7") and ped_txt.contains("Phase-Shift Anchor") and ped_txt.contains("cartographers"), "Pedestal inspection text renders localized name, tier, affixes, and lore")
	ped.configure({"x": 1, "z": 1, "rot": 0}, reg)
	_assert(ped.is_empty_pedestal() and not ped.get_relic_sprite().visible, "Empty RelicPedestal3D hides floating sprite cleanly")
	ped.free()

	var man_scene: PackedScene = load("res://scenes/hideout/trophy_mannequin.tscn") as PackedScene
	var man: TrophyMannequin3D = man_scene.instantiate() as TrophyMannequin3D
	root.add_child(man)
	var rig: PaperDollRig = man.get_rig()
	_assert(rig != null and not rig.follow_global_events, "TrophyMannequin3D PaperDollRig has follow_global_events == false")
	_assert(man.get_node_or_null("PetFollower3D") == null, "TrophyMannequin3D embeds no PetFollower3D or GridActorController")
	man.configure((def_doc["mannequins"] as Array)[0] as Dictionary, reg)
	var hat_before: Texture2D = rig.get_layer_sprite(&"hat").texture
	var dye_before: Color = rig.get_layer_material(&"armor").get_shader_parameter("dye_primary") as Color
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	MetaProgressionState.grant_reward(meta, "COSMETIC", "cosmetic_hat_archivist_crown", 0)
	gs.call("cycle_dye_palette")
	_assert(TransmogProfile.set_slot_cosmetic(gs, &"hat", "cosmetic_hat_archivist_crown", reg), "Equips unlocked crown into TransmogProfile Preset 1")
	var dye_after: Color = rig.get_layer_material(&"armor").get_shader_parameter("dye_primary") as Color
	_assert(rig.get_layer_sprite(&"hat").texture == hat_before and dye_after == dye_before, "Global dye/transmog events do NOT mutate TrophyMannequin3D")
	man.apply_transmog_preset(gs, 0, reg)
	var man_txt: String = man.get_inspection_text()
	_assert(man_txt.contains("Preset 1") and man_txt.contains("Grand Archivist Diadem"), "Mannequin applies TransmogProfile preset and generates localized inspection text")
	man.set_facing_rot(180)
	_assert(rig.get_layer_sprite(&"cloak_wings").position.z > 0.0, "Mannequin rot=180 faces North and flips Cloak Z-order in front")
	man.free()


func _test_personal_hideout_enter_inspection(gs: Node) -> void:
	var scene: PersonalHideout = (load("res://scenes/main/personal_hideout.tscn") as PackedScene).instantiate() as PersonalHideout
	root.add_child(scene)
	var ped_node: Node = scene.get_props_root().get_node_or_null("Pedestal_3_3")
	var man_node: Node = scene.get_props_root().get_node_or_null("Mannequin_9_5")
	_assert(ped_node is RelicPedestal3D, "PersonalHideout spawns real RelicPedestal3D node")
	_assert(man_node is TrophyMannequin3D, "PersonalHideout spawns real TrophyMannequin3D node")

	gs.set("player_cell", Vector2i(4, 3))
	gs.set("player_facing", GridCoords.DIR_WEST)
	_push_key(KEY_ENTER)
	_assert(scene.is_inspecting() and scene.get_catalog_bar().get_inspection_text().contains("Tier 7"), "Pressing Enter adjacent to RelicPedestal3D opens inspection panel")
	_push_key(KEY_ENTER)
	_assert(not scene.is_inspecting(), "Pressing Enter again dismisses inspection panel")

	gs.set("player_cell", Vector2i(8, 5))
	gs.set("player_facing", GridCoords.DIR_EAST)
	_push_key(KEY_ENTER)
	_assert(scene.is_inspecting() and scene.get_catalog_bar().get_inspection_text().contains("Ember"), "Pressing Enter adjacent to TrophyMannequin3D inspects its outfit & dye")
	_push_key(KEY_ESCAPE)
	_assert(not scene.is_inspecting() and not bool(gs.call("is_paused")), "Esc closes inspection panel cleanly without opening PauseModal")

	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	MetaProgressionState.append_unique(meta["donated_relic_ids"] as Array, "relic_oak_push_staff")
	MetaProgressionState.append_unique(meta["donated_relic_ids"] as Array, "relic_chronicle_hookblade")
	_push_key(KEY_B)
	var cursor: HideoutBuildCursor = scene.get_build_cursor()
	cursor.cursor_cell = Vector2i(4, 7)
	var ped_before: int = scene.grid_manager.relic_pedestals.size()
	_push_key(KEY_1)
	_assert(scene.grid_manager.relic_pedestals.size() == ped_before + 1, "Key 1 in HIDEOUT_BUILD places new RelicPedestal3D")
	_push_key(KEY_F)
	_assert(str(scene.grid_manager.relic_pedestals.back()["relic_id"]) == "relic_chronicle_hookblade", "Key F cycles donated relics on pedestal")
	_push_key(KEY_R)
	_assert(int(scene.grid_manager.relic_pedestals.back()["rot"]) == 90, "Key R rotates placed pedestal 90 deg")
	_push_key(KEY_X)
	_assert(scene.grid_manager.relic_pedestals.size() == ped_before, "Key X stows placed pedestal")

	var man_before: int = scene.grid_manager.mannequins.size()
	_push_key(KEY_2)
	_assert(scene.grid_manager.mannequins.size() == man_before + 1, "Key 2 in HIDEOUT_BUILD places new TrophyMannequin3D")
	_push_key(KEY_F)
	_assert(int(scene.grid_manager.mannequins.back()["preset_index"]) == 1, "Key F cycles Outfit Preset on mannequin")
	_push_key(KEY_X)
	_assert(scene.grid_manager.mannequins.size() == man_before, "Key X stows placed mannequin")
	_push_key(KEY_ESCAPE)
	_assert(int(gs.get("current_mode")) == 0, "Esc exits HIDEOUT_BUILD cleanly")
	scene.free()


func _push_key(keycode: Key) -> void:
	for is_pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.pressed = is_pressed; ev.keycode = keycode; ev.physical_keycode = keycode
		root.push_input(ev)
