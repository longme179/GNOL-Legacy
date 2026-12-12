extends SceneTree
## Headless deterministic test suite for P3-T2:
## WardrobeModal, TransmogProfile (5 presets), 4 Dye Finishes, dye_palettes.json, & Shader Shimmer.

var _failures: PackedStringArray = PackedStringArray()
var _assertions_passed: int = 0
var _ran: bool = false
var _transmog_events: Array[Dictionary] = []

func _process(_delta: float) -> bool:
	if _ran: return true
	_ran = true
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null: sm.call("delete_run_snapshot"); sm.call("delete_meta_progression")
	_run_all_tests()
	_assert(_assertions_passed >= 45, "Expected >= 45 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_wardrobe_transmog.gd: %d assertions passed." % _assertions_passed)
		quit(0)
	else:
		for msg: String in _failures: push_error("[FAIL] " + msg)
		quit(1)
	return true

func _assert(cond: bool, msg: String) -> void:
	if cond: _assertions_passed += 1
	else: _failures.append(msg)

func _run_all_tests() -> void:
	var gs: Node = root.get_node("GameState")
	var im: Node = root.get_node("InputManager")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var th: Node = root.get_node("TranslationHelper")
	var bus: Node = root.get_node("EventBus")
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-P3T2-TEST")
	bus.connect(&"transmog_changed", func(sc: Dictionary) -> void: _transmog_events.append(sc))
	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all() and reg.load_errors.is_empty(), "ResourceRegistry loads dye_palettes.json cleanly")
	_test_dye_catalog_and_shader(reg, th)
	_test_transmog_persistence_and_decoupling(gs, sm, reg)
	_test_wardrobe_modal_push_input(gs, sm, reg)
	sm.call("delete_run_snapshot"); sm.call("delete_meta_progression")

func _test_dye_catalog_and_shader(reg: ResourceRegistry, th: Node) -> void:
	var all_pal: Array[Dictionary] = reg.get_all_dye_palettes()
	_assert(all_pal.size() >= 20, "dye_palettes.json has >= 20 palettes (got %d)" % all_pal.size())
	for finish: String in ["matte", "metallic", "glow", "celestial"]:
		var list: Array[Dictionary] = reg.get_dye_palettes_by_finish(finish)
		_assert(list.size() >= 5, "Finish %s has >= 5 palettes (got %d)" % [finish, list.size()])
	for sid: String in ["dye_guild_classic", "dye_ember_gold", "dye_celestial_mint", "dye_twilight_archive"]:
		_assert(not reg.get_dye_palette(sid).is_empty(), "Starter dye preserved: " + sid)
	var i18n_ok: bool = true
	var celestial_ok: bool = true
	for pal: Dictionary in all_pal:
		if not bool(th.call("has_key", StringName(str(pal.get("name_key", ""))))) or not bool(th.call("has_key", StringName(str(pal.get("desc_key", ""))))):
			i18n_ok = false
		if str(pal.get("material_finish", "")) == "celestial" and float(pal.get("glow_strength", 0.0)) < 0.55:
			celestial_ok = false
	_assert(i18n_ok, "All dye palette name_key & desc_key entries exist in translations.csv")
	_assert(celestial_ok, "All celestial palettes have glow_strength >= 0.55")
	var shader_src: String = FileAccess.get_file_as_string("res://assets/shaders/paper_doll_dye.gdshader")
	for token: String in ["render_mode depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;", "uniform bool enable_dye", "uniform vec4 dye_primary", "uniform float metallic_finish", "uniform float roughness_finish", "uniform float glow_strength", "0.85 + 0.15 * sin(TIME * 2.4 + UV.y * 8.0)"]:
		_assert(shader_src.contains(token), "Shader preserves contract token: " + token)

func _test_transmog_persistence_and_decoupling(gs: Node, sm: Node, reg: ResourceRegistry) -> void:
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	TransmogProfile.ensure_in_meta(meta)
	MetaProgressionState.grant_reward(meta, "COSMETIC", "cosmetic_weapon_relic_staff", 10)
	MetaProgressionState.grant_reward(meta, "COSMETIC", "cosmetic_hat_beret", 10)
	MetaProgressionState.grant_reward(meta, "DYE_PALETTE", "dye_ember_gold", 10)
	MetaProgressionState.grant_reward(meta, "DYE_PALETTE", "dye_twilight_archive", 10)
	TransmogProfile.set_active_preset(gs, 2, reg)
	_assert(TransmogProfile.set_slot_cosmetic(gs, &"weapon", "cosmetic_weapon_relic_staff", reg), "Equips unlocked relic staff in Preset 3")
	_assert(TransmogProfile.set_slot_cosmetic(gs, &"hat", "cosmetic_hat_beret", reg), "Equips unlocked beret in Preset 3")
	_assert(TransmogProfile.set_global_dye(gs, "dye_ember_gold", reg), "Applies global metallic dye to Preset 3")
	_assert(TransmogProfile.set_slot_dye(gs, &"hat", "dye_twilight_archive", reg), "Applies per-slot celestial dye override on hat")
	_assert(not TransmogProfile.set_slot_cosmetic(gs, &"hat", "cosmetic_hat_archivist_crown", reg), "Blocks locked cosmetic")
	_assert(not TransmogProfile.set_global_dye(gs, "dye_starlight_sovereign", reg), "Blocks locked dye")
	_assert(bool(sm.call("save_meta_progression")), "Saves transmog_profile to profile_meta.json")
	gs.set("meta_progression", {})
	sm.call("load_meta_progression")
	_assert(TransmogProfile.get_active_preset_index(gs) == 2, "Cold reload restores active_preset_index == 2")
	var restored: Dictionary = TransmogProfile.get_preset(gs, 2)
	_assert(str((restored["cosmetics"] as Dictionary)["weapon"]) == "cosmetic_weapon_relic_staff", "Cold reload preserves Preset 3 weapon")
	_assert(str(restored["global_dye_id"]) == "dye_ember_gold" and str((restored["slot_dyes"] as Dictionary)["hat"]) == "dye_twilight_archive", "Cold reload preserves global + per-slot dyes")
	var actor: Node3D = (load("res://scenes/actors/paper_doll_actor.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(actor)
	var rig: PaperDollRig = actor.get_node("PaperDollRig") as PaperDollRig
	TransmogProfile.apply_to_rig(rig, gs, reg)
	_assert((rig.get_layer_material(&"armor").get_shader_parameter("dye_primary") as Color).is_equal_approx(Color("#9E2A2B")), "Global dye applied to armor")
	_assert((rig.get_layer_material(&"hat").get_shader_parameter("dye_primary") as Color).is_equal_approx(Color("#4A306D")), "Per-slot override applied to hat")
	var gen: LootGenerator = LootGenerator.new(true)
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-DECOUPLE")
	var item1: ItemInstance = gen.generate_item(rng, 1, &"COMMON", &"weapon", &"item_oak_push_staff")
	item1.instance_id = "inst_decouple_1"
	var item2: ItemInstance = gen.generate_item(rng, 4, &"RARE", &"weapon", &"item_chronicle_hookblade")
	item2.instance_id = "inst_decouple_2"
	gs.call("add_inventory_item", item1); gs.call("add_inventory_item", item2)
	gs.call("equip_inventory_item", "inst_decouple_1"); gs.call("equip_inventory_item", "inst_decouple_2")
	_assert(str((TransmogProfile.get_preset(gs)["cosmetics"] as Dictionary)["weapon"]) == "cosmetic_weapon_relic_staff", "Combat gear swap NEVER overwrites TransmogProfile weapon")
	_assert(rig.get_layer_sprite(&"weapon").texture.resource_path.ends_with("spr_weapon_relic_staff.png"), "World PaperDollRig weapon stays decoupled")
	var meta_after: Dictionary = gs.get("meta_progression") as Dictionary
	meta_after["active_title_key"] = "QUEST_TITLE_STORM_ARCHIVIST"
	var showcase: Dictionary = TransmogProfile.build_showcase_payload(gs, reg)
	var byte_len: int = JSON.stringify(showcase).to_utf8_buffer().size()
	_assert(byte_len > 0 and byte_len < 512, "PlayerShowcasePayload < 512 B (got %d B)" % byte_len)
	actor.free()

func _test_wardrobe_modal_push_input(gs: Node, sm: Node, reg: ResourceRegistry) -> void:
	var pause_modal: CanvasLayer = (load("res://scripts/ui/pause_modal.gd") as Script).new() as CanvasLayer
	var world_actor: Node3D = (load("res://scenes/actors/paper_doll_actor.tscn") as PackedScene).instantiate() as Node3D
	var modal: WardrobeModal = (load("res://scenes/ui/wardrobe_modal.tscn") as PackedScene).instantiate() as WardrobeModal
	root.add_child(pause_modal); root.add_child(world_actor); root.add_child(modal)
	var world_rig: PaperDollRig = world_actor.get_node("PaperDollRig") as PaperDollRig
	_assert(not modal.is_modal_open(), "wardrobe_modal.tscn boots closed")
	_push_key(KEY_U)
	_assert(modal.is_modal_open() and gs.call("get_top_modal") == &"wardrobe", "Key U opens WardrobeModal on LIFO stack")
	_assert(root.gui_get_focus_owner() is Button, "FocusGuard focuses first entry button")
	_push_key(KEY_4)
	_assert(modal.get_active_preset_index() == 3, "Key 4 switches to Outfit Preset 4 (index 3)")
	_push_key(KEY_1)
	_assert(modal.get_active_preset_index() == 0, "Key 1 switches to Outfit Preset 1 (index 0)")
	_push_key(KEY_Q)
	_assert(modal.get_active_tab() == &"dye_studio", "Q cycles backward into dye_studio")
	_push_key(KEY_E)
	_assert(modal.get_active_tab() == &"body", "E cycles forward to body slot")
	_push_key(KEY_R)
	_assert(modal.get_preview_facing() == GridCoords.DIR_WEST, "R #1 rotates preview S -> W")
	_push_key(KEY_R)
	_assert(modal.get_preview_facing() == GridCoords.DIR_NORTH and is_equal_approx(modal.get_preview_rig().get_layer_sprite(&"cloak_wings").position.z, 0.007), "R #2 rotates W -> N with North Cloak Z=+0.007")
	_push_key(KEY_R)
	_assert(modal.get_preview_facing() == GridCoords.DIR_EAST, "R #3 rotates N -> E")
	_push_key(KEY_R)
	_assert(modal.get_preview_facing() == GridCoords.DIR_SOUTH and is_equal_approx(modal.get_preview_rig().get_layer_sprite(&"cloak_wings").position.z, -0.006), "R #4 completes S->W->N->E->S rotation")
	_push_key(KEY_F)
	_assert(modal.get_active_tab() == &"dye_studio" and modal.get_active_finish_filter() == &"matte", "F enters Dye Studio with matte filter")
	_push_key(KEY_F); _push_key(KEY_F); _push_key(KEY_F)
	_assert(modal.get_active_finish_filter() == &"celestial", "F cycles matte -> metallic -> glow -> celestial")
	_assert(modal.get_visible_entry_ids().size() >= 5, "Celestial filter lists celestial palettes")
	_push_key(KEY_F)
	_assert(modal.get_active_finish_filter() == &"all" and modal.get_visible_entry_ids().size() >= 20, "F cycles back to all (>= 20 palettes)")
	var first_id: String = modal.get_selected_entry_id()
	_push_key(KEY_S)
	_assert(modal.get_selected_entry_id() != first_id, "KEY_S browses down dye list")
	_push_key(KEY_J)
	var after_j: String = modal.get_selected_entry_id()
	_assert(after_j != first_id, "KEY_J browses down in STANDARD_WASD too")
	_push_key(KEY_K)
	_assert(modal.get_selected_entry_id() != after_j, "KEY_K browses up")
	_push_key(KEY_D)
	_assert(modal.get_dye_target_slot() == &"armor", "KEY_D switches Dye Target to per-slot armor override")
	_push_key(KEY_F); _push_key(KEY_F); _push_key(KEY_F); _push_key(KEY_F) # back to celestial
	_push_key(KEY_S) # dye_aurora_veil (unlocked starter celestial)
	var sel_cel: String = modal.get_selected_entry_id()
	var ev_before: int = _transmog_events.size()
	_push_key(KEY_ENTER)
	_assert(_transmog_events.size() == ev_before + 1, "Enter emits EventBus.transmog_changed")
	_assert(str((TransmogProfile.get_preset(gs)["slot_dyes"] as Dictionary).get("armor", "")) == sel_cel, "Enter applies per-slot celestial dye override")
	var expected_hex: String = str(reg.get_dye_palette(sel_cel).get("primary_hex", ""))
	_assert((world_rig.get_layer_material(&"armor").get_shader_parameter("dye_primary") as Color).is_equal_approx(Color(expected_hex)), "World PaperDollRig armor updates live from WardrobeModal")
	_push_key(KEY_A)
	_assert(modal.get_dye_target_slot() == &"FULL_BODY", "KEY_A returns Dye Target to FULL_BODY")
	_push_key(KEY_ENTER)
	_assert(str(TransmogProfile.get_preset(gs)["global_dye_id"]) == sel_cel and (TransmogProfile.get_preset(gs)["slot_dyes"] as Dictionary).is_empty(), "Enter on FULL_BODY applies global dye and clears overrides")
	gs.set("meta_progression", {}); sm.call("load_meta_progression")
	_assert(str(TransmogProfile.get_preset(gs)["global_dye_id"]) == sel_cel, "WardrobeModal auto-persists changes to profile_meta.json")
	_push_key(KEY_ESCAPE)
	_assert(not modal.is_modal_open() and not bool(gs.call("has_open_modals")) and not bool(gs.call("is_paused")), "Esc closes WardrobeModal via LIFO without opening PauseModal")
	modal.free(); world_actor.free(); pause_modal.free()

func _push_key(keycode: Key) -> void:
	for is_pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.pressed = is_pressed; ev.keycode = keycode; ev.physical_keycode = keycode
		root.push_input(ev)
