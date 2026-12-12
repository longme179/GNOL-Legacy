extends SceneTree
## Headless deterministic test suite for P3-T1:
## 9-Slot Paper-Doll, PetFollower3D, 4x4 Spritesheets, TitleFrameBadge & cosmetics_catalog.json.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_run_all_tests()
	_assert(_assertions_passed >= 45, "Expected >= 45 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_paper_doll_9slot.gd: %d assertions passed." % _assertions_passed)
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
	var tm: Node = root.get_node("TurnManager")
	var th: Node = root.get_node("TranslationHelper")
	tm.call("set_paused", false)
	gs.call("reset_run", "GNOL-P3T1-TEST")

	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all(), "ResourceRegistry.load_all() succeeds cleanly")
	_assert(reg.load_errors.is_empty(), "ResourceRegistry has zero load_errors")

	_test_cosmetics_catalog(reg, th)
	_test_paper_doll_rig_and_actor(reg)
	_test_pet_follower(gs, tm, reg)
	_test_title_frame_badge(reg)
	_test_existing_main_scenes()


func _test_cosmetics_catalog(reg: ResourceRegistry, th: Node) -> void:
	var all_cos: Array[Dictionary] = reg.get_all_cosmetics()
	_assert(all_cos.size() >= 45, "cosmetics_catalog.json indexes >= 45 cosmetics (got %d)" % all_cos.size())
	for slot: StringName in ResourceRegistryCosmetics.VALID_SLOTS:
		var items: Array[Dictionary] = reg.get_cosmetics_for_slot(slot)
		_assert(items.size() >= 5, "Slot %s has >= 5 cosmetics (got %d)" % [String(slot), items.size()])

	var starter_ids: Array[String] = [
		"cosmetic_body_base", "cosmetic_armor_guild", "cosmetic_hair_archivist",
		"cosmetic_hat_beret", "cosmetic_cloak_traveler", "cosmetic_weapon_relic_staff",
	]
	for sid: String in starter_ids:
		var rec: Dictionary = reg.get_cosmetic(sid)
		_assert(not rec.is_empty(), "Preserved starter ID present: " + sid)
		_assert(str(rec.get("sprite_path", "")).begins_with("res://assets/sprites/sheets/"), "Starter %s uses 4x4 sheet" % sid)

	var all_ok_i18n: bool = true
	var all_ok_files: bool = true
	for rec: Dictionary in all_cos:
		var nk: StringName = StringName(str(rec.get("name_key", "")))
		var dk: StringName = StringName(str(rec.get("desc_key", "")))
		if not bool(th.call("has_key", nk)) or not bool(th.call("has_key", dk)):
			all_ok_i18n = false
		var sp: String = str(rec.get("sprite_path", ""))
		if sp.is_empty() or not ResourceLoader.exists(sp):
			all_ok_files = false
	_assert(all_ok_i18n, "Every cosmetic name_key & desc_key exists in translations.csv")
	_assert(all_ok_files, "Every cosmetic sprite_path exists on disk")


func _test_paper_doll_rig_and_actor(reg: ResourceRegistry) -> void:
	var actor_scene: PackedScene = load("res://scenes/actors/paper_doll_actor.tscn") as PackedScene
	_assert(actor_scene != null, "paper_doll_actor.tscn loads cleanly")
	var actor: Node3D = actor_scene.instantiate() as Node3D
	root.add_child(actor)
	var rig: PaperDollRig = actor.get_node_or_null("PaperDollRig") as PaperDollRig
	_assert(rig != null, "PaperDollRig exists inside paper_doll_actor.tscn")

	var visual_slots: Array[StringName] = [&"cloak_wings", &"body", &"armor", &"hair", &"hat", &"weapon", &"aura_vfx"]
	for slot: StringName in visual_slots:
		var sp: Sprite3D = rig.get_layer_sprite(slot)
		_assert(sp != null, "Layer sprite exists for slot " + String(slot))
		_assert(sp.hframes == 4 and sp.vframes == 4, "Layer %s auto-configured 4x4 frames" % String(slot))
		_assert(is_equal_approx(sp.pixel_size, GridCoords.PIXEL_SIZE), "Layer %s pixel_size == 0.03125" % String(slot))
		_assert(sp.offset == Vector2(0.0, 32.0), "Layer %s bottom-center offset == (0, 32)" % String(slot))

	var aura: Sprite3D = rig.get_layer_sprite(&"aura_vfx")
	_assert(is_equal_approx(aura.position.z, 0.010), "AuraVFX sits at z = +0.010")

	var dir_rows: Array[Dictionary] = [
		{"dir": GridCoords.DIR_SOUTH, "row": 0, "cloak_z": -0.006},
		{"dir": GridCoords.DIR_WEST, "row": 1, "cloak_z": -0.006},
		{"dir": GridCoords.DIR_EAST, "row": 2, "cloak_z": -0.006},
		{"dir": GridCoords.DIR_NORTH, "row": 3, "cloak_z": 0.007},
	]
	for entry: Dictionary in dir_rows:
		var dir: Vector2i = entry["dir"] as Vector2i
		rig.apply_facing(dir)
		var cloak: Sprite3D = rig.get_layer_sprite(&"cloak_wings")
		_assert(is_equal_approx(cloak.position.z, float(entry["cloak_z"])), "Cloak Z-order matches facing " + str(dir))
		var z_vals: Array[float] = []
		for slot: StringName in visual_slots:
			z_vals.append(rig.get_layer_sprite(slot).position.z)
		z_vals.sort()
		var no_z_fight: bool = true
		for i: int in range(1, z_vals.size()):
			if absf(z_vals[i] - z_vals[i - 1]) < 0.0005:
				no_z_fight = false
		_assert(no_z_fight, "Zero Z-fighting across all 7 layers for facing " + str(dir))

	var anim_cols: Dictionary = {&"idle": 0, &"walk": 1, &"action": 2, &"hit": 3}
	rig.apply_facing(GridCoords.DIR_EAST)
	for anim: StringName in anim_cols.keys():
		rig.set_anim_state(anim)
		var expected_coords: Vector2i = Vector2i(int(anim_cols[anim]), 2)
		var lockstep: bool = true
		for slot: StringName in visual_slots:
			if rig.get_layer_sprite(slot).frame_coords != expected_coords:
				lockstep = false
		_assert(lockstep, "All 7 layers frame_coords lockstep on anim " + String(anim))

	rig.apply_cosmetic_slots({
		"body": "cosmetic_body_scholar_robe",
		"armor": "cosmetic_armor_bastion_plate",
		"hair": "cosmetic_hair_silver_cascade",
		"hat": "cosmetic_hat_witch_brim",
		"cloak_wings": "cosmetic_cloak_wisp_wings",
		"weapon": "cosmetic_weapon_storm_rod",
		"aura_vfx": "cosmetic_aura_astral_sigil",
	}, reg)
	_assert(rig.get_layer_sprite(&"hat").texture.resource_path.ends_with("spr_hat_witch_brim.png"), "apply_cosmetic_slots swaps hat texture")
	_assert(rig.get_layer_material(&"hat").get_shader_parameter("albedo_texture") == rig.get_layer_sprite(&"hat").texture, "ShaderMaterial albedo_texture synced")
	rig.apply_slot_texture(&"hat", "res://assets/sprites/placeholders/spr_hat_beret.png", true)
	_assert(rig.get_layer_sprite(&"hat").hframes == 1 and rig.get_layer_sprite(&"hat").vframes == 1, "64x64 fallback sets 1x1 frames")
	rig.apply_cosmetic_slots({"body": "cosmetic_body_base", "aura_vfx": ""}, reg)
	_assert(not rig.get_layer_sprite(&"aura_vfx").visible, "Empty aura_vfx hides AuraVFX layer")

	rig.apply_palette_dict({"primary_hex": "#112233", "secondary_hex": "#445566", "accent_hex": "#778899", "metallic": 0.2, "roughness": 0.7, "glow": 0.1})
	rig.apply_palette_dict({"primary_hex": "#AA3344", "secondary_hex": "#BBCCDD", "accent_hex": "#FFEE11", "metallic": 0.8, "roughness": 0.2, "glow": 0.6}, &"hat")
	var armor_p: Color = rig.get_layer_material(&"armor").get_shader_parameter("dye_primary") as Color
	var hat_p: Color = rig.get_layer_material(&"hat").get_shader_parameter("dye_primary") as Color
	_assert(armor_p.is_equal_approx(Color("#112233")) and hat_p.is_equal_approx(Color("#AA3344")), "Per-slot dye override leaves other slots untouched")
	actor.queue_free()


func _test_pet_follower(gs: Node, tm: Node, reg: ResourceRegistry) -> void:
	var actor_scene: PackedScene = load("res://scenes/actors/paper_doll_actor.tscn") as PackedScene
	var actor: Node3D = actor_scene.instantiate() as Node3D
	root.add_child(actor)
	var pet: PetFollower3D = actor.get_node_or_null("PetFollower3D") as PetFollower3D
	_assert(pet != null, "PetFollower3D attached inside paper_doll_actor.tscn")
	_assert(pet.visible, "PetFollower3D is visible in EXPLORATION")
	_assert(pet.get_sprite().hframes == 4 and pet.get_sprite().vframes == 4, "PetFollower3D configures 128x128 4x4 sheet")
	_assert(pet.get_sprite().offset == Vector2(0.0, 16.0), "PetFollower3D sprite offset == (0, 16)")

	gs.set("player_cell", Vector2i(5, 5))
	tm.call("commit_player_turn", &"move", {"actor_id": &"player", "to_cell": Vector2i(6, 5), "facing": GridCoords.DIR_EAST})
	_assert(pet.trail_cell == Vector2i(5, 5), "Pet trails vacated cell (5,5) after player moves to (6,5)")
	tm.call("commit_player_turn", &"move", {"actor_id": &"player", "to_cell": Vector2i(6, 4), "facing": GridCoords.DIR_NORTH})
	_assert(pet.trail_cell == Vector2i(6, 5), "Pet trails vacated cell (6,5) after moving North to (6,4)")
	_assert(pet.get_sprite().frame_coords.y == 3, "Pet sprite row updates to North (row 3)")

	pet.apply_pet("cosmetic_pet_fox", reg)
	_assert(pet.get_sprite().texture.resource_path.ends_with("pet_ember_fox.png"), "PetFollower3D swaps pet texture via registry")

	var grid: TacticalGrid = TacticalGrid.new(6, 6, &"stone_floor")
	var p_actor: CombatActorState = CombatActorState.new(&"player", &"player", Vector2i(2, 2), 10, &"normal", PackedStringArray(["PLAYER"]))
	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, {&"player": p_actor}, DeterministicRNG.new("GNOL-PET-COMBAT"))
	tm.call("start_tactical_combat", pipe)
	_assert(not pet.visible, "PetFollower3D hides automatically in TACTICAL_COMBAT")
	tm.call("end_tactical_combat")
	_assert(pet.visible, "PetFollower3D becomes visible again when exiting TACTICAL_COMBAT")

	gs.set("current_mode", 2) # HIDEOUT_BUILD
	gs.set("player_cell", Vector2i(6, 4))
	pet.sync_mode(2)
	_assert(pet.visible, "PetFollower3D stays visible in HIDEOUT_BUILD")
	tm.call("commit_player_turn", &"move", {"actor_id": &"player", "to_cell": Vector2i(7, 4), "facing": GridCoords.DIR_EAST})
	_assert(pet.trail_cell == Vector2i(6, 4), "PetFollower3D trails vacated cell in HIDEOUT_BUILD")
	gs.set("current_mode", 0)
	actor.queue_free()


func _test_title_frame_badge(reg: ResourceRegistry) -> void:
	var badge: TitleFrameBadge = TitleFrameBadge.new()
	root.add_child(badge)
	badge.apply_showcase({
		"display_name": "Archivist Rowan",
		"title_key": "QUEST_TITLE_STORM_ARCHIVIST",
		"title_frame_id": "cosmetic_frame_storm_crest",
	}, reg)
	var summary: Dictionary = badge.get_rendered_summary()
	_assert(str(summary["display_name"]) == "Archivist Rowan", "TitleFrameBadge renders display_name")
	_assert(str(summary["title_text"]) == "Storm-Conducting Archivist", "TitleFrameBadge localizes title_key")
	_assert(str(summary["frame_id"]) == "cosmetic_frame_storm_crest" and bool(summary["has_texture"]), "TitleFrameBadge loads slot #9 frame texture")
	badge.queue_free()


func _test_existing_main_scenes() -> void:
	var scenes_to_check: Array[String] = [
		"res://scenes/main/phase0_sandbox.tscn",
		"res://scenes/main/phase1_combat_arena.tscn",
		"res://scenes/main/overworld_expedition.tscn",
		"res://scenes/main/archive_rift_run.tscn",
	]
	for spath: String in scenes_to_check:
		var packed: PackedScene = load(spath) as PackedScene
		_assert(packed != null, "Main scene loads cleanly: " + spath)
		if packed != null:
			var inst: Node = packed.instantiate()
			_assert(inst != null, "Main scene instantiates cleanly: " + spath)
			if inst != null:
				inst.queue_free()
