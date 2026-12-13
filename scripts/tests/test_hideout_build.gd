extends SceneTree
## Headless deterministic test suite for P3-T3:
## Personal Corner Hideout (12x12->24x24), furniture_catalog.json (30+), & HIDEOUT_BUILD.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_clean_saves()
	_run_all_tests()
	_clean_saves()
	_assert(_assertions_passed >= 45, "Expected >= 45 assertions, got %d" % _assertions_passed)
	if _failures.is_empty():
		print("[PASS] test_hideout_build.gd: %d assertions passed." % _assertions_passed)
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


func _clean_saves() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
		sm.call("delete_meta_progression")
	for p: String in [HideoutGridManager.SAVE_PATH, HideoutGridManager.SAVE_TMP]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _run_all_tests() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var tm: Node = root.get_node("TurnManager")
	var th: Node = root.get_node("TranslationHelper")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P3T3-TEST")

	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all() and reg.load_errors.is_empty(), "ResourceRegistry loads furniture_catalog.json cleanly")
	_test_catalog_and_input(reg, im, th)
	_test_grid_tiers_and_placement(reg)
	_test_scene_and_push_input(gs, im)


func _test_catalog_and_input(reg: ResourceRegistry, im: Node, th: Node) -> void:
	var all_furn: Array[Dictionary] = reg.get_all_furniture()
	_assert(all_furn.size() >= 30, "furniture_catalog.json has >= 30 items (got %d)" % all_furn.size())
	for lyr: String in HideoutGridManager.LAYERS:
		var by_lyr: Array[Dictionary] = reg.get_furniture_by_layer(lyr)
		_assert(by_lyr.size() >= 7, "Layer %s has >= 7 items (got %d)" % [lyr, by_lyr.size()])
	var codes: Dictionary = {}
	var all_ok: bool = true
	for item: Dictionary in all_furn:
		var sc: String = str(item.get("short_code", ""))
		if sc.length() < 2 or sc.length() > 4 or codes.has(sc) or reg.get_furniture_by_short_code(sc).is_empty():
			all_ok = false
		codes[sc] = true
		var sp: String = str(item.get("sprite_path", ""))
		if not ResourceLoader.exists(sp):
			all_ok = false
		if not bool(th.call("has_key", StringName(str(item.get("name_key", ""))))) or not bool(th.call("has_key", StringName(str(item.get("desc_key", ""))))):
			all_ok = false
		if str(item.get("layer", "")) == "WARM_LIGHT" and float(item.get("light_energy", 0.0)) <= 0.0:
			all_ok = false
	_assert(all_ok, "All catalog items have unique 2-4 char short_codes, existing prop PNGs, valid i18n keys, and light_energy")
	for req_id: String in ["furn_oak_study_desk", "furn_archive_rug_crimson", "furn_brass_wall_lantern", "furn_hearth_brazier", "furn_relic_bookshelf", "furn_woven_guild_rug"]:
		_assert(not reg.get_furniture(req_id).is_empty(), "Catalog includes required item: " + req_id)

	var bindings: Dictionary = im.call("get_bindings", &"STANDARD_WASD") as Dictionary
	for act: StringName in [&"action_hideout_build", &"action_rotate_furniture", &"action_stow_furniture", &"action_catalog_prev", &"action_catalog_next"]:
		_assert(bindings.has(act), "InputManager binds " + String(act))
	_assert(bindings.get(&"action_toggle_mute", []) == [KEY_M], "InputManager binds action_toggle_mute exclusively to KEY_M")
	var other_uses_m: bool = false
	for k: Variant in bindings.keys():
		if k != &"action_toggle_mute" and (bindings[k] as Array).has(KEY_M):
			other_uses_m = true
	_assert(not other_uses_m, "No action other than action_toggle_mute uses KEY_M")


func _test_grid_tiers_and_placement(reg: ResourceRegistry) -> void:
	_assert(HideoutGridManager.compute_grid_size({}) == Vector2i(12, 12), "Tier 1 default size is 12x12")
	_assert(HideoutGridManager.compute_grid_size({"hideout_fame": 50}) == Vector2i(16, 16), "Fame 50 unlocks 16x16")
	_assert(HideoutGridManager.compute_grid_size({"unlocked_hideout_expansions": ["hideout_tier_2_16x16"]}) == Vector2i(16, 16), "Expansion ID unlocks 16x16")
	_assert(HideoutGridManager.compute_grid_size({"hideout_fame": 150}) == Vector2i(20, 20), "Fame 150 unlocks 20x20")
	_assert(HideoutGridManager.compute_grid_size({"unlocked_hideout_expansions": ["hideout_tier_3_20x20"]}) == Vector2i(20, 20), "Expansion ID unlocks 20x20")
	_assert(HideoutGridManager.compute_grid_size({"hideout_fame": 300}) == Vector2i(24, 24), "Fame 300 unlocks 24x24")
	_assert(HideoutGridManager.compute_grid_size({"unlocked_hideout_expansions": ["hideout_tier_4_24x24"]}) == Vector2i(24, 24), "Expansion ID unlocks 24x24")

	_assert(HideoutGridManager.get_effective_footprint(Vector2i(3, 2), 0) == Vector2i(3, 2), "0 deg preserves 3x2")
	_assert(HideoutGridManager.get_effective_footprint(Vector2i(3, 2), 90) == Vector2i(2, 3), "90 deg swaps 3x2 -> 2x3")
	_assert(HideoutGridManager.get_effective_footprint(Vector2i(3, 2), 270) == Vector2i(2, 3), "270 deg swaps 3x2 -> 2x3")

	var mgr: HideoutGridManager = HideoutGridManager.new(reg)
	_assert(mgr.load_hideout({}), "Loads default_hideout.json when user://saves/hideout.json absent")
	_assert(mgr.grid_size == Vector2i(12, 12), "Default hideout starts at 12x12")

	var desk_under_rug: Dictionary = mgr.place_furniture("furn_archive_rug_crimson", Vector2i(2, 1), 0)
	_assert(bool(desk_under_rug["ok"]), "FLOOR_RUG may overlap SOLID_FURNITURE (rug under desk)")
	var rug_on_rug: Dictionary = mgr.place_furniture("furn_conservatory_moss_mat", Vector2i(2, 1), 0)
	_assert(not bool(rug_on_rug["ok"]) and rug_on_rug["reason_key"] == &"HIDEOUT_ERR_RUG_OVERLAP", "FLOOR_RUG cannot overlap another FLOOR_RUG")

	var wall_mid: Dictionary = mgr.can_place_furniture("furn_guild_crest_banner", Vector2i(5, 5), 0)
	_assert(not bool(wall_mid["ok"]) and wall_mid["reason_key"] == &"HIDEOUT_ERR_WALL_PERIMETER", "WALL_DECOR rejected away from perimeter")
	var wall_ok: Dictionary = mgr.place_furniture("furn_guild_crest_banner", Vector2i(4, 0), 0)
	_assert(bool(wall_ok["ok"]), "WALL_DECOR accepted on north wall z=0")

	var door_block: Dictionary = mgr.can_place_furniture("furn_guild_oak_chair", mgr.get_doorway_cell(), 0)
	_assert(not bool(door_block["ok"]) and door_block["reason_key"] == &"HIDEOUT_ERR_DOORWAY_BLOCKED", "Rejects placing solid directly on doorway")
	_assert(bool(mgr.place_furniture("furn_guild_oak_chair", Vector2i(5, 11), 0)["ok"]), "Places chair west of doorway")
	_assert(bool(mgr.place_furniture("furn_guild_oak_chair", Vector2i(7, 11), 0)["ok"]), "Places chair east of doorway")
	var seal_door: Dictionary = mgr.can_place_furniture("furn_guild_oak_chair", Vector2i(6, 10), 0)
	_assert(not bool(seal_door["ok"]) and seal_door["reason_key"] == &"HIDEOUT_ERR_DOORWAY_BLOCKED", "4-dir BFS rejects sealing doorway from spawn")


func _test_scene_and_push_input(gs: Node, im: Node) -> void:
	var scene: PersonalHideout = (load("res://scenes/main/personal_hideout.tscn") as PackedScene).instantiate() as PersonalHideout
	root.add_child(scene)
	var cursor: HideoutBuildCursor = scene.get_build_cursor()
	var bar: HideoutCatalogBar = scene.get_catalog_bar()
	var initial_lights: int = scene.get_spawned_lights().size()
	_assert(initial_lights >= 1, "PersonalHideout spawns OmniLight3D for default hearth brazier (got %d)" % initial_lights)
	_assert(not cursor.visible and not bar.visible, "Starts in EXPLORATION with build cursor & catalog bar hidden")

	var start_cell: Vector2i = gs.get("player_cell") as Vector2i
	_push_key(KEY_W)
	_assert((gs.get("player_cell") as Vector2i) == start_cell + GridCoords.DIR_NORTH, "WASD walks north in EXPLORATION")

	_push_key(KEY_B)
	_assert(int(gs.get("current_mode")) == 2, "Key B toggles into HIDEOUT_BUILD")
	_assert(cursor.visible and bar.visible, "Build cursor & catalog bar become visible in HIDEOUT_BUILD")

	var cur0: Vector2i = cursor.cursor_cell
	_push_key(KEY_D)
	_assert(cursor.cursor_cell == cur0 + GridCoords.DIR_EAST, "WASD moves build cursor east")
	im.call("set_preset", &"VIM_HJKL")
	_push_key(KEY_K)
	_assert(cursor.cursor_cell == cur0 + GridCoords.DIR_EAST + GridCoords.DIR_NORTH, "VIM_HJKL K moves build cursor north")
	im.call("set_preset", &"STANDARD_WASD")

	_push_key(KEY_E) # SOLID_FURNITURE
	_assert(cursor.get_active_layer() == "SOLID_FURNITURE", "Key E switches layer tab to SOLID_FURNITURE")
	_push_key(KEY_E); _push_key(KEY_E) # WARM_LIGHT
	_assert(cursor.get_active_layer() == "WARM_LIGHT", "Key E advances to WARM_LIGHT")
	var item_before: String = str(cursor.get_selected_item().get("id", ""))
	_push_key(KEY_BRACKETRIGHT)
	_assert(str(cursor.get_selected_item().get("id", "")) != item_before, "Key ] cycles to next furniture item")
	_push_key(KEY_BRACKETLEFT)
	_assert(str(cursor.get_selected_item().get("id", "")) == item_before, "Key [ cycles back to previous furniture item")

	_push_key(KEY_R)
	_assert(cursor.cursor_rot == 90, "Key R rotates cursor 90 deg")

	var target_cell: Vector2i = Vector2i(2, 7)
	cursor.cursor_cell = target_cell
	cursor.move_cursor(GridCoords.DIR_SOUTH) # moves to (2, 8) & revalidates
	_assert(cursor.is_valid and cursor.get_cursor_color() == HideoutBuildCursor.TEAL_VALID, "Valid placement shows teal cursor")
	var count_before: int = scene.grid_manager.placed_furniture.size()
	_push_key(KEY_ENTER)
	_assert(scene.grid_manager.placed_furniture.size() == count_before + 1, "Enter places WARM_LIGHT item")
	_assert(scene.get_spawned_lights().size() == initial_lights + 1, "Placing WARM_LIGHT spawns new OmniLight3D")
	_assert(not cursor.is_valid and cursor.get_cursor_color() == HideoutBuildCursor.AMBER_INVALID, "Overlapping placement shows amber invalid cursor")

	_push_key(KEY_X)
	_assert(scene.grid_manager.placed_furniture.size() == count_before, "Key X stows placed item back to storage")
	_assert(scene.get_spawned_lights().size() == initial_lights, "Stowing WARM_LIGHT removes its OmniLight3D")

	_push_key(KEY_Q); _push_key(KEY_Q) # SOLID_FURNITURE
	cursor.cursor_cell = Vector2i(2, 8)
	cursor.cursor_rot = 0
	cursor.move_cursor(GridCoords.DIR_EAST) # (3, 8)
	_push_key(KEY_ENTER) # place solid furniture
	_assert(scene.grid_manager.placed_furniture.size() == count_before + 1, "Placed SOLID_FURNITURE at (3,8)")

	_push_key(KEY_ESCAPE)
	_assert(int(gs.get("current_mode")) == 0 and not bool(gs.call("is_paused")), "Esc exits HIDEOUT_BUILD cleanly without opening PauseModal")
	_assert(FileAccess.file_exists(HideoutGridManager.SAVE_PATH), "Exiting HIDEOUT_BUILD atomically saves user://saves/hideout.json")

	var reload_mgr: HideoutGridManager = HideoutGridManager.new(scene.grid_manager.get_registry())
	_assert(reload_mgr.load_hideout({}), "Cold reload reads user://saves/hideout.json")
	_assert(reload_mgr.placed_furniture.size() == count_before + 1, "Cold reload preserves newly placed furniture count")
	_assert(not reload_mgr.find_item_at(Vector2i(3, 8), "SOLID_FURNITURE").is_empty(), "Cold reload restores furniture at (3,8)")

	_push_key(KEY_ESCAPE)
	_assert(bool(gs.call("is_paused")), "Esc in EXPLORATION opens PauseModal")
	_push_key(KEY_ESCAPE)
	_assert(not bool(gs.call("is_paused")), "Esc closes PauseModal")

	_push_key(KEY_U)
	_assert(bool(gs.call("has_open_modals")), "Key U opens WardrobeModal inside PersonalHideout")
	_push_key(KEY_ESCAPE)
	_assert(not bool(gs.call("has_open_modals")), "Esc closes WardrobeModal cleanly")

	scene.free()


func _push_key(keycode: Key) -> void:
	for is_pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.pressed = is_pressed
		ev.keycode = keycode
		ev.physical_keycode = keycode
		root.push_input(ev)
