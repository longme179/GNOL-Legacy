class_name HallOfFameTestHelper
extends RefCounted
## Helper test routines for test_hall_of_fame_visiting.gd (keeps every .gd <= 250 lines).


static func build_host_hideout_put(pid: String, reg: ResourceRegistry) -> Dictionary:
	var mgr: HideoutGridManager = HideoutGridManager.new(reg)
	mgr.grid_size = Vector2i(16, 16)
	mgr.share_code = "GNOL-HOST-0001"
	mgr.placed_furniture = [
		{"instance_id": "furn_001", "furniture_id": "furn_hearth_brazier", "layer": "WARM_LIGHT", "x": 2, "z": 2, "rot": 0, "footprint": [1, 1], "blocks_movement": true},
		{"instance_id": "furn_002", "furniture_id": "furn_oak_study_desk", "layer": "SOLID_FURNITURE", "x": 6, "z": 2, "rot": 0, "footprint": [2, 1], "blocks_movement": true},
	]
	mgr.relic_pedestals = [{
		"pedestal_id": "ped_host_1", "x": 4, "z": 4, "rot": 0,
		"displayed_item_id": "item_chronicle_hookblade", "displayed_tier": 7, "displayed_rarity": "RELIC",
		"affix_ids": ["affix_swap_on_hit"],
	}]
	mgr.mannequins = [{
		"mannequin_id": "man_host_1", "x": 8, "z": 4, "rot": 0, "label": "Host Parade",
		"dye_palette_id": "dye_celestial_mint",
		"equipped_cosmetics": {"body": "cosmetic_body_astral_novice", "hat": "cosmetic_hat_archivist_crown", "armor": "cosmetic_armor_starlight_mantle"},
	}]
	var showcase: Dictionary = {
		"player_id": pid, "display_name": "ArchivistLyra", "title_key": "QUEST_TITLE_STORM_ARCHIVIST",
		"title_frame_id": "cosmetic_frame_twilight_crown", "active_dye_palette_id": "dye_ember_gold",
		"equipped_cosmetics": {"body": "cosmetic_body_astral_novice", "hat": "cosmetic_hat_archivist_crown", "cloak_wings": "cosmetic_cloak_star_cape", "title_frame": "cosmetic_frame_twilight_crown"},
	}
	var out: Dictionary = HideoutSerializer.serialize_for_d1_put(mgr, showcase, reg)
	out["hideout_name"] = "Starlight Nook"
	return out


static func run_gallery_tests(suite: SceneTree, host_code: String) -> void:
	var tree_root: Window = suite.root
	var gallery: HallOfFameGallery = (load("res://scenes/main/hall_of_fame_gallery.tscn") as PackedScene).instantiate() as HallOfFameGallery
	gallery.launch_on_visit = false
	tree_root.add_child(gallery)
	var upd: Array = await suite.call("_await_signal", gallery, &"statues_updated", 1) as Array
	var plinths: Array[Dictionary] = gallery.get_plinths()
	var e1: Dictionary = plinths[0].get("entry", {}) as Dictionary
	var e2: Dictionary = plinths[1].get("entry", {}) as Dictionary
	var e3: Dictionary = plinths[2].get("entry", {}) as Dictionary
	suite.call("_assert", not upd.is_empty() and str(e1.get("display_name", "")) == "ArchivistLyra" and str(e2.get("display_name", "")) == "ScholarMira" and str(e3.get("display_name", "")) == "WardenKael", "HallOfFameGallery hydrated Top-3 live statues (#1..#3)")
	var rig1: PaperDollRig = plinths[0]["rig"] as PaperDollRig
	var hat_spr: Sprite3D = rig1.get_layer_sprite(&"hat") if rig1 != null else null
	suite.call("_assert", rig1 != null and not rig1.follow_global_events and hat_spr != null and hat_spr.texture != null and hat_spr.texture.resource_path.ends_with("spr_hat_archivist_crown.png"), "Statue #1 PaperDollRig renders non-default hat & follow_global_events=false")

	gallery.apply_leaderboard_entries([e1], false)
	suite.call("_assert", not bool(plinths[0]["is_empty"]) and bool(plinths[1]["is_empty"]) and bool(plinths[2]["is_empty"]), "Partial hydration marks #2 & #3 plinths empty")
	var empty_entry: Dictionary = gallery.inspect_slot(2)
	suite.call("_assert", empty_entry.is_empty() and "Unclaimed Champion Plinth #2" in gallery.get_inspection_text(), "Inspecting empty plinth #2 renders localized empty state")

	gallery.apply_leaderboard_entries([], false)
	suite.call("_assert", bool(plinths[0]["is_empty"]) and bool(plinths[1]["is_empty"]), "Empty leaderboard clears plinths cleanly")
	var fb_champs: Array[Dictionary] = gallery.apply_leaderboard_entries([], true)
	suite.call("_assert", fb_champs.size() == 3 and not bool(plinths[0]["is_empty"]), "Offline fallback populates 3 deterministic champion statues")

	gallery.apply_leaderboard_entries([e1, e2, e3], false)
	for _step: int in range(4):
		DailyWorkerTestHelper.push_key(tree_root, KEY_W); await suite.process_frame
	var visited: Array = []
	gallery.visit_launched.connect(func(sc: String, _en: Dictionary) -> void: visited.append(sc), CONNECT_ONE_SHOT)
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", gallery.is_inspecting() and host_code in gallery.get_inspection_text(), "Enter adjacent to statue #1 displays champion stats & share_code")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", visited.size() == 1 and str(visited[0]) == host_code, "2nd Enter on inspected statue launches visit for " + host_code)

	DailyWorkerTestHelper.push_key(tree_root, KEY_2); await suite.process_frame
	suite.call("_assert", gallery.get_inspected_slot() == 2 and "ScholarMira" in gallery.get_inspection_text(), "Key 2 inspects plinth #2")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not gallery.is_inspecting(), "Esc dismisses statue inspection cleanly")
	DailyWorkerTestHelper.push_key(tree_root, KEY_1); await suite.process_frame
	var g_hm: HallOfFameModal = gallery.get_node_or_null("HallOfFameModal") as HallOfFameModal
	DailyWorkerTestHelper.push_key(tree_root, KEY_V); await suite.process_frame
	suite.call("_assert", gallery.is_inspecting() and g_hm != null and g_hm.is_modal_open(), "Bug 3 setup: HallOfFameModal opens over active statue inspection")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", g_hm != null and not g_hm.is_modal_open() and gallery.is_inspecting(), "Bug 3 regression: Esc closes HallOfFameModal first keeping statue inspection intact")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not gallery.is_inspecting(), "2nd Esc dismisses statue inspection after modal closes")
	gallery.queue_free(); await suite.process_frame; await suite.process_frame


static func run_modal_tests(suite: SceneTree, ac: Node, gs: Node, host_code: String) -> void:
	var tree_root: Window = suite.root
	var host_wrap: Node = Node.new(); tree_root.add_child(host_wrap)
	var modal: HallOfFameModal = (load("res://scenes/ui/hall_of_fame_modal.tscn") as PackedScene).instantiate() as HallOfFameModal
	modal.launch_on_visit = false; host_wrap.add_child(modal)
	var pause_modal: CanvasLayer = (load("res://scripts/ui/pause_modal.gd") as GDScript).new() as CanvasLayer
	pause_modal.name = "PauseModal"; host_wrap.add_child(pause_modal)
	await suite.process_frame

	DailyWorkerTestHelper.push_key(tree_root, KEY_V)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2)
	await suite.process_frame
	suite.call("_assert", modal.is_modal_open() and gs.call("get_top_modal") == HallOfFameModal.MODAL_ID and tree_root.gui_get_focus_owner() != null, "Key V opens HallOfFameModal with FocusGuard")
	suite.call("_assert", modal.get_entries().size() >= 3 and str(modal.get_entries()[0].get("share_code", "")) == host_code, "DAILY_SEED leaderboard includes live host share_code")

	DailyWorkerTestHelper.push_key(tree_root, KEY_E)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2); await suite.process_frame
	suite.call("_assert", modal.get_active_category() == "ENDLESS_RIFT" and not modal.get_entries().is_empty(), "Key E switches to ENDLESS_RIFT and loads live entries")
	DailyWorkerTestHelper.push_key(tree_root, KEY_E)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2); await suite.process_frame
	suite.call("_assert", modal.get_active_category() == "RELIC_MASTERY" and not modal.get_entries().is_empty(), "Key E switches to RELIC_MASTERY and loads live entries")
	DailyWorkerTestHelper.push_key(tree_root, KEY_Q)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_Q)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2); await suite.process_frame
	suite.call("_assert", modal.get_active_category() == "DAILY_SEED", "Key Q cycles back to DAILY_SEED")

	DailyWorkerTestHelper.push_key(tree_root, KEY_S); await suite.process_frame
	suite.call("_assert", modal.get_selected_index() == 1 and str(modal.get_title_badge().get_rendered_summary().get("display_name", "")) == "ScholarMira", "Key S navigates runner list & updates TitleFrameBadge")
	DailyWorkerTestHelper.push_key(tree_root, KEY_RIGHT); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_LEFT); await suite.process_frame
	suite.call("_assert", tree_root.gui_get_focus_owner() != null and modal.get_selected_index() == 1, "Focus returns left from action_buttons back to selected runner row")
	DailyWorkerTestHelper.push_key(tree_root, KEY_W); await suite.process_frame
	suite.call("_assert", modal.get_selected_index() == 0, "Key W returns to #1 runner")

	var preview_rig: PaperDollRig = modal.get_preview_rig()
	DailyWorkerTestHelper.push_key(tree_root, KEY_R); await suite.process_frame # W
	DailyWorkerTestHelper.push_key(tree_root, KEY_R); await suite.process_frame # N
	var cloak_spr: Sprite3D = preview_rig.get_layer_sprite(&"cloak_wings") if preview_rig != null else null
	suite.call("_assert", cloak_spr != null and is_equal_approx(cloak_spr.position.z, PaperDollRig.CLOAK_Z_NORTH), "R rotation to North flips cloak Z to +0.007")
	DailyWorkerTestHelper.push_key(tree_root, KEY_R); await suite.process_frame # E
	DailyWorkerTestHelper.push_key(tree_root, KEY_R); await suite.process_frame # S

	var visits: Array = []
	modal.visit_requested.connect(func(sc: String, _en: Dictionary) -> void: visits.append(sc))
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", visits.size() == 1 and str(visits[0]) == host_code and not modal.is_modal_open(), "Enter on #1 runner emits visit_requested for " + host_code)

	DailyWorkerTestHelper.push_key(tree_root, KEY_V)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_C); await suite.process_frame
	suite.call("_assert", modal.is_editing_share_code() and tree_root.gui_get_focus_owner() == modal.get_share_code_input(), "Key C focuses share_code LineEdit")
	DailyWorkerTestHelper.push_key(tree_root, KEY_TAB); await suite.process_frame
	suite.call("_assert", tree_root.gui_get_focus_owner() == modal.get_share_code_input(), "Tab stays trapped inside share_code LineEdit")
	DailyWorkerTestHelper.push_text(tree_root, "GNOL-ARCH-0001"); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", visits.size() == 2 and str(visits[1]) == "GNOL-ARCH-0001" and not modal.is_modal_open(), "Share-code LineEdit Enter submits GNOL-ARCH-0001")

	DailyWorkerTestHelper.push_key(tree_root, KEY_V)
	await suite.call("_await_signal", ac, &"leaderboard_received", 2); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not modal.is_modal_open() and not bool(gs.call("is_paused")) and not pause_modal.visible, "Esc closes HallOfFameModal cleanly without opening PauseModal")
	host_wrap.queue_free(); await suite.process_frame


static func run_visit_readonly_and_offline_tests(suite: SceneTree, ac: Node, gs: Node, hideout: PersonalHideout, host_code: String) -> void:
	var tree_root: Window = suite.root
	var vctrl: AsyncVisitorController = hideout.get_visitor_controller()
	var vhud: HideoutVisitHud = hideout.get_visit_hud()
	suite.call("_assert", hideout.is_visiting() and vhud.visible and host_code in vhud.get_banner_text() and "Starlight Nook" in vhud.get_banner_text(), "PersonalHideout booted in Visit Mode with HideoutVisitHud banner")
	suite.call("_assert", hideout.grid_manager.grid_size == Vector2i(16, 16) and hideout.get_props_root().get_node_or_null("Pedestal_4_4") != null and hideout.get_props_root().get_node_or_null("Mannequin_8_4") != null, "Host 16x16 grid, pedestal (4,4), and mannequin (8,4) spawned")

	DailyWorkerTestHelper.push_key(tree_root, KEY_B); await suite.process_frame
	suite.call("_assert", int(gs.get("current_mode")) == 0 and not hideout.get_build_cursor().visible and "Build Mode" in vhud.get_status_text(), "Key B blocked cleanly in read-only Visit Mode")
	DailyWorkerTestHelper.push_key(tree_root, KEY_F5); await suite.process_frame
	suite.call("_assert", not FileAccess.file_exists(HideoutGridManager.SAVE_PATH) and "Quick Save" in vhud.get_status_text(), "Key F5 blocked without overwriting local hideout.json")

	gs.set("player_cell", Vector2i(4, 5)); gs.set("player_facing", GridCoords.DIR_NORTH)
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", hideout.is_inspecting() and "Hookblade" in hideout.get_catalog_bar().get_inspection_text() and "7" in hideout.get_catalog_bar().get_inspection_text(), "Enter inspects host RelicPedestal3D lore & Tier 7")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame

	gs.set("player_cell", Vector2i(8, 5)); gs.set("player_facing", GridCoords.DIR_NORTH)
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", hideout.is_inspecting() and "Celestial Mint" in hideout.get_catalog_bar().get_inspection_text(), "Enter inspects host TrophyMannequin3D outfit & Celestial Mint dye")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame

	for idx: int in range(4):
		DailyWorkerTestHelper.push_key(tree_root, (KEY_1 + idx) as Key); await suite.process_frame
		suite.call("_assert", vctrl.selected_emote_idx == idx, "Key %d selects emote index %d" % [idx + 1, idx])
	DailyWorkerTestHelper.push_key(tree_root, KEY_3); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_C); await suite.process_frame
	suite.call("_assert", vhud.is_picker_open() and tree_root.gui_get_focus_owner() == vhud.get_picker_buttons()[2], "Key C opens Commendation Picker focused on emote 3")
	DailyWorkerTestHelper.push_key(tree_root, KEY_ESCAPE); await suite.process_frame
	suite.call("_assert", not vhud.is_picker_open() and not bool(gs.call("is_paused")), "Esc closes Commendation Picker without pausing")
	DailyWorkerTestHelper.push_key(tree_root, KEY_C); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER)
	var comm_res: Array = await suite.call("_await_signal", vctrl, &"commend_finished", 5) as Array
	suite.call("_assert", comm_res.size() >= 5 and bool(comm_res[0]) and str(comm_res[2]) == "FASHION_ICON" and int(comm_res[3]) == 1 and bool(comm_res[4]), "Live Cozy Commendation FASHION_ICON succeeded (count=1)")
	suite.call("_assert", FileAccess.file_exists(AsyncClientHelper.COMMEND_PATH) and "1" in vhud.get_commend_count_text(), "Client persisted commendations.json and updated HUD count")

	DailyWorkerTestHelper.push_key(tree_root, KEY_C); await suite.process_frame
	DailyWorkerTestHelper.push_key(tree_root, KEY_ENTER); await suite.process_frame
	suite.call("_assert", "1/day" in vhud.get_status_text() and (ac.get("offline_queue") as Array).is_empty(), "2nd commend same day blocked client-side without queuing")

	if FileAccess.file_exists(AsyncClientHelper.COMMEND_PATH): DirAccess.remove_absolute(AsyncClientHelper.COMMEND_PATH)
	ac.call("commend_hideout", host_code, "RELIC_CURATOR")
	var srv_dup: Array = await suite.call("_await_signal", ac, &"hideout_commended", 4) as Array
	suite.call("_assert", srv_dup.size() >= 4 and bool(srv_dup[0]) and not bool(srv_dup[2]) and int(srv_dup[3]) == 1 and AsyncClientHelper.has_commended_today(host_code), "Server D1 PK enforces 1/day after client storage wipe and re-caches today")

	vctrl.exit_visit_mode(false); await suite.process_frame
	suite.call("_assert", not hideout.is_visiting() and not vhud.visible and hideout.grid_manager.grid_size == Vector2i(12, 12), "exit_visit_mode restores visitor's own 12x12 hideout")

	var live_url: String = str(ac.get("base_url"))
	ac.call("configure_endpoint", "")
	hideout.enter_visit_mode("GNOL-ARCH-0001"); await suite.process_frame
	suite.call("_assert", hideout.is_visiting() and vctrl.is_offline_sample and "Archivist Rowan" in vhud.get_banner_text(), "Offline GNOL-ARCH-0001 falls back cleanly to default_hideout.json")
	vctrl.exit_visit_mode(false); await suite.process_frame

	ac.call("configure_endpoint", live_url)
	hideout.enter_visit_mode("GNOL-ZZZZZZ")
	await suite.call("_await_signal", ac, &"hideout_received", 2)
	suite.call("_assert", not hideout.is_visiting() and str(ac.get("last_hideout_error")) == "HIDEOUT_NOT_FOUND" and "GNOL-ZZZZZZ" in vctrl.get_last_status(), "Live 404 GNOL-ZZZZZZ surfaces HIDEOUT_NOT_FOUND without entering Visit Mode")
	hideout.enter_visit_mode("BAD")
	await suite.call("_await_signal", ac, &"hideout_received", 2)
	suite.call("_assert", not hideout.is_visiting() and str(ac.get("last_hideout_error")) == "INVALID_SHARE_CODE", "Live 400 BAD share code surfaces INVALID_SHARE_CODE")
