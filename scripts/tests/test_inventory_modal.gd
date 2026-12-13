extends SceneTree
## Headless deterministic test suite for P2-T2: InventoryModal, ItemCompareCard, FocusGuard & Rune Sockets.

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
	_run_all_tests()
	_assert(_assertions_passed >= 35, "Expected >= 35 assertions, got " + str(_assertions_passed))
	if _failures.is_empty():
		print("[PASS] test_inventory_modal.gd: %d assertions passed." % _assertions_passed)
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
	tm.call("set_paused", false)
	im.call("set_preset", &"STANDARD_WASD")
	gs.call("reset_run", "GNOL-INV-TEST")

	var gen: LootGenerator = LootGenerator.new(true)
	var rng: DeterministicRNG = DeterministicRNG.new("GNOL-INV-ITEMS")

	var starter_staff: ItemInstance = gen.generate_item(rng, 1, &"COMMON", &"weapon", &"item_oak_push_staff")
	starter_staff.instance_id = "inst_starter_t1"
	var t2_rod: ItemInstance = gen.generate_item(rng, 2, &"COMMON", &"weapon", &"item_copper_arc_rod")
	t2_rod.instance_id = "inst_t2_rod"
	var t4_hook: ItemInstance = gen.generate_item(rng, 4, &"RARE", &"weapon", &"item_chronicle_hookblade")
	t4_hook.instance_id = "inst_t4_hook"
	t4_hook.affixes = [
		(gen.affixes_by_id["affix_wet_lightning_arc"] as Dictionary).duplicate(true),
		(gen.affixes_by_id["affix_slide_ice_trail"] as Dictionary).duplicate(true),
	]
	t4_hook.affix_ids = [&"affix_wet_lightning_arc", &"affix_slide_ice_trail"]
	var t5_cloak: ItemInstance = gen.generate_item(rng, 5, &"RELIC", &"cloak")
	t5_cloak.instance_id = "inst_t5_cloak"
	var t3_buckler: ItemInstance = gen.generate_item(rng, 3, &"UNCOMMON", &"offhand")
	t3_buckler.instance_id = "inst_t3_buckler"
	var t1_charm: ItemInstance = gen.generate_item(rng, 1, &"COMMON", &"trinket")
	t1_charm.instance_id = "inst_t1_charm"

	gs.call("add_inventory_item", starter_staff)
	gs.call("equip_inventory_item", starter_staff.instance_id)
	gs.call("add_inventory_item", t2_rod)
	gs.call("add_inventory_item", t4_hook)
	gs.call("add_inventory_item", t5_cloak)
	gs.call("add_inventory_item", t3_buckler)
	gs.call("add_inventory_item", t1_charm)
	gs.call("add_rune", &"rune_gale", 2)
	gs.call("add_rune", &"rune_frost", 1)

	var pause_scene: Script = load("res://scripts/ui/pause_modal.gd") as Script
	var pause_modal: CanvasLayer = pause_scene.new() as CanvasLayer
	root.add_child(pause_modal)

	var inv_scene: PackedScene = load("res://scenes/ui/inventory_modal.tscn") as PackedScene
	var modal: InventoryModal = inv_scene.instantiate() as InventoryModal
	root.add_child(modal)
	_assert(not modal.is_modal_open(), "InventoryModal starts closed")

	# 1. Open with I, verify modal stack & FocusGuard initial focus
	_send_key(modal, KEY_I)
	_assert(modal.is_modal_open() and gs.call("get_top_modal") == &"inventory", "Key I opens InventoryModal on LIFO stack")
	_assert(root.gui_get_focus_owner() != null and modal.get_selected_item().instance_id == "inst_t2_rod", "FocusGuard focuses first item in grid")

	# 2. WASD grid navigation (D -> inst_t4_hook [col 1, row 0], S -> inst_t1_charm [col 1, row 1], W -> inst_t4_hook, A -> inst_t2_rod)
	_send_key(modal, KEY_D)
	_assert(modal.get_selected_item().instance_id == "inst_t4_hook", "WASD D moves selection East to inst_t4_hook")
	_send_key(modal, KEY_S)
	_assert(modal.get_selected_item().instance_id == "inst_t1_charm", "WASD S moves selection South across 3-col grid")
	_send_key(modal, KEY_W)
	_assert(modal.get_selected_item().instance_id == "inst_t4_hook", "WASD W moves selection North back to inst_t4_hook")
	_send_key(modal, KEY_A)
	_assert(modal.get_selected_item().instance_id == "inst_t2_rod", "WASD A moves selection West back to inst_t2_rod")

	# 3. Toggle VIM_HJKL via F3 and navigate with H/J/K/L
	im.call("toggle_preset")
	_assert(im.get("current_preset") == &"VIM_HJKL", "InputManager toggles to VIM_HJKL")
	_send_key(modal, KEY_L)
	_assert(modal.get_selected_item().instance_id == "inst_t4_hook", "VIM L moves East to inst_t4_hook")

	# 4. ItemCompareCard Spatial Verb highlight
	var cmp: ItemCompareCard = modal.get_compare_card()
	var new_verbs: Array[StringName] = cmp.get_newly_unlocked_verbs()
	_assert(new_verbs.has(&"PULL_OR_SWAP") and new_verbs.has(&"WET_LIGHTNING_ARC"), "ItemCompareCard detects newly unlocked Spatial Verbs")
	_assert(cmp.get_new_verbs_text().contains("PULL_OR_SWAP"), "ItemCompareCard highlights new Spatial Verbs in readout")

	# 5. Rune Socket: T1-T2 rejection vs T3+ acceptance + LIFO Esc cancel
	_send_key(modal, KEY_H)
	_assert(modal.get_selected_item().instance_id == "inst_t2_rod", "VIM H moves West back to T2 rod")
	_send_key(modal, KEY_R)
	_assert(not modal.is_rune_picker_open() and t2_rod.socketed_runes.is_empty(), "T1-T2 item rejects Resonance Rune socketing")
	_assert(modal.get_status_text().contains("Tier 1-2"), "T1-T2 rejection explains T3+ requirement")

	_send_key(modal, KEY_L)
	_send_key(modal, KEY_R)
	_assert(modal.is_rune_picker_open() and gs.call("get_top_modal") == &"rune_picker", "R on T4 item opens Rune Picker on LIFO stack")
	_send_key(modal, KEY_ESCAPE)
	_assert(not modal.is_rune_picker_open() and modal.is_modal_open() and gs.call("get_top_modal") == &"inventory", "Esc pops Rune Picker without closing InventoryModal")

	_send_key(modal, KEY_R)
	_send_key(modal, KEY_J)
	_send_key(modal, KEY_ENTER)
	_assert(not modal.is_rune_picker_open() and t4_hook.socketed_runes.size() == 1, "Enter in Rune Picker sockets rune into T4 item")
	_assert(t4_hook.socketed_runes[0] == &"rune_frost" and int(gs.call("get_rune_count", &"rune_frost")) == 0, "Socketing consumes 1 rune_frost from pouch")
	_assert(cmp.get_newly_unlocked_verbs().has(&"FREEZE_ICE"), "Socketing rune_frost highlights newly unlocked FREEZE_ICE Spatial Verb")
	_send_key(modal, KEY_R)
	_assert(not modal.is_rune_picker_open(), "Full T4 socket (1/1) blocks 2nd rune")

	# 6. Equip / Swap weapon with Enter
	_send_key(modal, KEY_ENTER)
	var eq_weapon: ItemInstance = gs.call("get_equipped_item", &"weapon") as ItemInstance
	_assert(eq_weapon != null and eq_weapon.instance_id == "inst_t4_hook", "Enter equips selected T4 weapon")
	_assert(gs.call("find_inventory_item", "inst_starter_t1") != null, "Previous equipped starter weapon swaps back to inventory")

	# 7. Q/E Tab switching & Filter + Drop Last Item FocusGuard preservation
	_send_key(modal, KEY_E)
	_assert(modal.get_active_tab() == &"weapon", "E advances tab to weapon")
	_send_key(modal, KEY_E)
	_assert(modal.get_active_tab() == &"offhand" and modal.get_visible_item_ids().size() == 1, "E advances to offhand tab (1 item)")

	_send_key(modal, KEY_F)
	_send_key(modal, KEY_F)
	_assert(modal.get_active_filter() == &"RELIC_MYTHIC" and modal.get_visible_item_ids().is_empty(), "F cycles to RELIC_MYTHIC leaving 0 offhand items")
	_assert(modal.get_empty_slot_button().visible and root.gui_get_focus_owner() == modal.get_empty_slot_button(), "FocusGuard preserves visible focus highlight when filter empties list")
	_assert(modal.get_empty_slot_button().has_focus() and modal.get_empty_slot_button().has_theme_stylebox_override("focus"), "Empty slot button retains visible focus StyleBox highlight")

	_send_key(modal, KEY_F)
	_assert(modal.get_active_filter() == &"ALL" and modal.get_visible_item_ids().size() == 1, "F resets filter to ALL")
	_send_key(modal, KEY_X)
	_assert(modal.get_visible_item_ids().is_empty() and gs.call("find_inventory_item", "inst_t3_buckler") == null, "X drops the last item in offhand tab")
	_assert(modal.get_empty_slot_button().visible and root.gui_get_focus_owner() == modal.get_empty_slot_button(), "FocusGuard keeps visible focus highlight after dropping last item")
	_assert(modal.get_empty_slot_button().has_focus() and modal.get_empty_slot_button().has_theme_stylebox_override("focus"), "FocusGuard focus StyleBox remains active after dropping last item")

	_send_key(modal, KEY_Q)
	_assert(modal.get_active_tab() == &"weapon", "Q steps back to weapon tab")
	_send_key(modal, KEY_BACKSPACE)
	_assert(modal.get_visible_item_ids().size() == 1, "Backspace drops selected weapon item")

	# 8. Esc LIFO close vs PauseModal
	_send_key(pause_modal, KEY_ESCAPE)
	_send_key(modal, KEY_ESCAPE)
	_assert(not modal.is_modal_open() and not bool(gs.call("has_open_modals")), "Esc closes InventoryModal on LIFO stack")
	_assert(not bool(gs.call("is_paused")), "PauseModal does not open while InventoryModal handled Esc")
	_send_key(pause_modal, KEY_ESCAPE)
	_assert(bool(gs.call("is_paused")), "Next Esc with empty modal stack opens PauseModal")
	_send_key(pause_modal, KEY_ESCAPE)
	_assert(not bool(gs.call("is_paused")), "Esc closes PauseModal cleanly")

	# 9. GameState & SaveManager snapshot roundtrip
	_assert(bool(sm.call("autosave_turn_snapshot")), "SaveManager saves inventory/gear/runes snapshot")
	gs.call("reset_run", "WIPED-INV")
	_assert((gs.get("inventory_items") as Array).is_empty() and gs.call("get_equipped_item", &"weapon") == null, "reset_run clears inventory and equipped gear")
	sm.call("apply_snapshot", sm.call("load_latest_snapshot") as Dictionary)
	var rest_eq: ItemInstance = gs.call("get_equipped_item", &"weapon") as ItemInstance
	_assert(rest_eq != null and rest_eq.instance_id == "inst_t4_hook", "Snapshot roundtrip restores equipped T4 hookblade")
	_assert(rest_eq != null and rest_eq.socketed_runes.size() == 1 and rest_eq.socketed_runes[0] == &"rune_frost", "Snapshot roundtrip preserves socketed rune_frost")
	_assert(int(gs.call("get_rune_count", &"rune_gale")) == 2 and gs.call("find_inventory_item", "inst_starter_t1") != null, "Snapshot roundtrip restores rune_counts and inventory_items")

	# 10. Closing InventoryModal while RunePicker is open clears FocusGuard._active_root
	gs.call("reset_run", "GNOL-RP-CLOSE")
	var t3_rp: ItemInstance = gen.generate_item(rng, 3, &"UNCOMMON", &"weapon", &"item_oak_push_staff")
	t3_rp.instance_id = "inst_t3_rp"
	gs.call("add_inventory_item", t3_rp)
	gs.call("add_rune", &"rune_gale", 1)
	modal.open_modal()
	_assert(modal.try_open_rune_picker() and modal.is_rune_picker_open() and modal.get_focus_guard().get("_active_root") != null, "RunePicker open sets FocusGuard._active_root")
	modal.close_modal()
	_assert(not modal.is_modal_open() and not modal.is_rune_picker_open() and modal.get_focus_guard().get("_active_root") == null and root.gui_get_focus_owner() == null, "close_modal() with open RunePicker clears FocusGuard._active_root")

	modal.queue_free()
	pause_modal.queue_free()


func _send_key(target: Node, keycode: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.keycode = keycode
	ev.physical_keycode = keycode
	target.call("_unhandled_input", ev)
