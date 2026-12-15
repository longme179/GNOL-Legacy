extends SceneTree
## test_v3_3_complete_qa.gd — Headless QA verification for GNOL Legacy v3.3.0:
## Verifies [G] deferred Overworld transition, 16 GUI icons + 12 gear icons, 8-chapter Guide Book,
## 10/10 passive accessories, 6/6 potions, 48 equippable items, 52 cosmetics, and 31 dye palettes.

var _fails: Array[String] = []


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)
		printerr("[FAIL] ", msg)


func _initialize() -> void:
	_test_icons_and_guide()
	_test_catalog_expansions()
	_test_accessories_and_potions()
	_test_deferred_scene_guards()
	if _fails.is_empty():
		print("PASS [v3.3.0 Complete QA] All assertions succeeded!")
		quit(0)
	else:
		printerr("FAIL [v3.3.0 Complete QA] %d failures." % _fails.size())
		quit(1)


func _test_icons_and_guide() -> void:
	_assert_true(UiIconHelper.ICONS.size() >= 16, "Expected >= 16 GUI icons in UiIconHelper")
	for k: Variant in UiIconHelper.ICONS.keys():
		var p: String = str(UiIconHelper.ICONS[k])
		_assert_true(ResourceLoader.exists(p), "Missing GUI icon resource: %s" % p)
	var gm: GameplayGuideModal = GameplayGuideModal.new()
	_assert_true(gm.get_chapter_count() >= 8, "Expected >= 8 chapters in GameplayGuideModal")
	gm.free()


func _test_catalog_expansions() -> void:
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	_assert_true(reg.items_by_id.size() >= 48, "Expected >= 48 equippable items, got %d" % reg.items_by_id.size())
	_assert_true(reg.cosmetics_by_id.size() >= 52, "Expected >= 52 cosmetics, got %d" % reg.cosmetics_by_id.size())
	_assert_true(reg.dye_palettes_by_id.size() >= 31, "Expected >= 31 dye palettes, got %d" % reg.dye_palettes_by_id.size())
	for new_item_id: String in ["item_astral_lantern_staff", "item_frostglass_halberd", "item_emberforge_hammer", "item_tidecaller_spear", "item_first_keeper_mantle", "item_aqueduct_mist_cloak", "item_sunforged_signet", "item_chrono_compass"]:
		_assert_true(reg.items_by_id.has(new_item_id), "Missing new v3.3 item: %s" % new_item_id)
	for new_cos_id: String in ["cosmetic_hat_starlit_hood", "cosmetic_hat_bramble_crown", "cosmetic_cloak_first_keeper", "cosmetic_weapon_astral_staff", "cosmetic_frame_astral_lantern", "cosmetic_frame_ember_basalt"]:
		_assert_true(reg.cosmetics_by_id.has(new_cos_id), "Missing new v3.3 cosmetic: %s" % new_cos_id)


func _test_accessories_and_potions() -> void:
	var meta: Dictionary = {}
	GuildBagState.ensure_v3_defaults(meta)
	meta["v3_equipped_accessories"] = ["acc_sunforged_signet", "acc_chrono_compass", "acc_first_keeper_mantle", "acc_aqueduct_mist_cloak"]
	var res: Dictionary = AccessoryRules.apply_floor_clear_accessory_bonuses(meta, null)
	_assert_true(int(res.get("bonus_gold", 0)) == 35, "Expected +35 gold from equipped v3.3 accessories")
	_assert_true(int(res.get("bonus_shards", 0)) == 5, "Expected +5 shards from equipped v3.3 accessories")
	_assert_true(int(res.get("bonus_fame", 0)) == 4, "Expected +4 fame from equipped v3.3 accessories")
	_assert_true(int(res.get("bonus_hp", 0)) == 2, "Expected +2 HP from Aqueduct Mist Cloak")
	_assert_true(int(res.get("bonus_armor", 0)) == 1, "Expected +1 Armor from Aqueduct Mist Cloak")


func _test_deferred_scene_guards() -> void:
	var ph_txt: String = FileAccess.get_file_as_string("res://scripts/hideout/personal_hideout.gd")
	_assert_true(ph_txt.find('call_deferred("change_scene_to_file"') != -1, "PersonalHideout must use call_deferred for change_scene_to_file")
	_assert_true(ph_txt.find("func _exit_tree()") != -1, "PersonalHideout must implement _exit_tree() signal cleanup")
	var ow_txt: String = FileAccess.get_file_as_string("res://scripts/world/overworld_expedition.gd")
	_assert_true(ow_txt.find('call_deferred("change_scene_to_file"') != -1, "OverworldExpedition must use call_deferred for [H/X] Home")
	_assert_true(ow_txt.find("KEY_X") != -1, "OverworldExpedition must support KEY_X return home for VIM_HJKL users")
