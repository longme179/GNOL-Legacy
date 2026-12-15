class_name SandboxWorld
extends Node2D
## SandboxWorld — Master Pure 2D Terraria x Stardew Valley scene controller (v4.0).

var chunk_mgr: ChunkManager2D = null
var entities_root: Node2D = null
var player: PlayerController2D = null
var day_night: DayNightCycle2D = null
var crop_mgr: CropManager2D = null
var chest_storage: ChestStorage2D = null
var spawner: WorldSpawner2D = null
var tile_break: TileBreakSystem = TileBreakSystem.new()

var hud: Hud2D = null
var inv_ui: InventoryCraftUI = null
var chest_shop_ui: ChestShopUI = null
var guide_ui: GuideBookV4UI = null
var fishing_ui: FishingController2D = null
var pause_ui: PauseMenuV4 = null
var _last_biome_id: StringName = &""

func _ready() -> void:
	_build_scene_tree()
	_load_or_init_world()
	_connect_signals()
	player.emit_stats()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal("inventory_changed")
		eb.emit_signal("toast_requested", "Welcome to GNOL Legacy v4.0! Press [F1] for Guide, [I] for Craft.", Color(0.75, 0.96, 1.0))

func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected("fishing_requested", _on_fishing_requested):
		eb.disconnect("fishing_requested", _on_fishing_requested)

func _process(_delta: float) -> void:
	if player == null or chunk_mgr == null: return
	var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position)
	chunk_mgr.stream_around_cell(pcell)
	var bm: Dictionary = chunk_mgr.generator.get_biome_for_cell(pcell, chunk_mgr.active_floor)
	var bid: StringName = StringName(str(bm.get("id", "mossy_guildlands")))
	if bid != _last_biome_id:
		_last_biome_id = bid
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal("biome_changed", bid, str(bm.get("name", "Mossy Guildlands")))

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	var kc: int = (event as InputEventKey).keycode
	if kc == KEY_ESCAPE:
		if _close_any_overlay(): return
		_toggle_pause()
	elif kc == KEY_I or kc == KEY_TAB:
		if not get_tree().paused and not fishing_ui.is_active():
			if chest_shop_ui.visible: chest_shop_ui.close_ui()
			if guide_ui.visible: guide_ui.close_ui()
			inv_ui.toggle_open(); _sync_ui_block()
	elif kc == KEY_F1:
		if not fishing_ui.is_active():
			if inv_ui.visible: inv_ui.close_ui()
			if chest_shop_ui.visible: chest_shop_ui.close_ui()
			guide_ui.toggle_open(); _sync_ui_block()
	elif kc == KEY_H and not player.ui_blocks_world:
		_check_housing_here()
	elif kc == KEY_F5:
		save_world()
	elif kc == KEY_M:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("toggle_mute")

func _on_player_action(kind: StringName, target_cell: Vector2i, aim_dir: Vector2, item_def: Dictionary) -> void:
	var dmg: int = int(item_def.get("damage", 10)) + player.get_damage_bonus()
	if kind == &"tool":
		tile_break.use_tool_at(chunk_mgr, target_cell, item_def, spawner.spawn_drop, crop_mgr)
	elif kind == &"place":
		var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position)
		if target_cell == pcell and str(item_def.get("place_layer", "")) == "wall":
			return
		if tile_break.place_item_at(chunk_mgr, target_cell, item_def, crop_mgr):
			player.inventory.consume_selected(1)
			var ad: Node = get_node_or_null("/root/AudioDirector")
			if ad != null: ad.call("play_mine_hit")
	elif kind == &"weapon":
		spawner.handle_weapon_attack(aim_dir, dmg, item_def)
	elif kind == &"summon_boss":
		var bid: String = str(item_def.get("boss_id", "boss_briar_stag"))
		if spawner.spawn_boss(bid, player.global_position):
			player.inventory.consume_selected(1)

func _on_player_interact(target_cell: Vector2i) -> void:
	var t_world: Vector2 = chunk_mgr.cell_to_world_center(target_cell)
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if n is NpcActor2D and (n as Node2D).visible and (n as Node2D).global_position.distance_to(t_world) <= 28.0:
			(n as NpcActor2D).interact(); _sync_ui_block(); return
	var res: Dictionary = tile_break.interact_tile(chunk_mgr, target_cell, chest_storage, crop_mgr, spawner.spawn_drop)
	var act: String = str(res.get("action", "none"))
	if act == "mine_down":
		_change_floor(mini(20, chunk_mgr.active_floor + 1))
	elif act == "mine_up":
		_change_floor(maxi(0, chunk_mgr.active_floor - 1))
	elif act == "bed" or act == "sleep":
		day_night.sleep_until_morning()
		player.hp = player.get_max_hp(); player.mana = player.get_max_mana()
		player.respawn_cell = target_cell; player.emit_stats(); save_world()
	elif act == "altar" or act == "boss_altar":
		var bm: Dictionary = chunk_mgr.generator.get_biome_for_cell(target_cell, chunk_mgr.active_floor)
		spawner.spawn_boss(str(bm.get("boss_id", "boss_briar_stag")), player.global_position)
	_sync_ui_block()

func _change_floor(new_floor: int) -> void:
	var dest_cell: Vector2i = Vector2i(4, -2) if new_floor == 0 else Vector2i(0, 2)
	chunk_mgr.switch_floor(new_floor, dest_cell)
	player.global_position = chunk_mgr.cell_to_world_center(dest_cell)
	day_night.in_mine = (new_floor > 0)
	spawner.clear_floor_entities(new_floor == 0)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		var label: String = "Surface Overworld" if new_floor == 0 else "Underground Mine Floor %d" % new_floor
		eb.emit_signal("toast_requested", "Entered %s" % label, Color(0.85, 0.90, 1.0))
	save_world()

func _on_player_died() -> void:
	if chunk_mgr.active_floor != 0:
		chunk_mgr.switch_floor(0, player.respawn_cell)
		day_night.in_mine = false
		spawner.clear_floor_entities(true)
	player.global_position = chunk_mgr.cell_to_world_center(player.respawn_cell)

func _check_housing_here() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if chunk_mgr.active_floor != 0:
		if eb != null: eb.emit_signal("toast_requested", "Guild NPC Housing must be built on the Surface!", Color(1.0, 0.55, 0.45))
		return
	var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position)
	var res: Dictionary = HousingValidator2D.validate_room_at(chunk_mgr, pcell)
	if not bool(res.get("valid", false)):
		if eb != null: eb.emit_signal("toast_requested", "Housing: %s" % str(res.get("reason", "Invalid")), Color(1.0, 0.55, 0.45))
		return
	var moved_in: String = spawner.try_assign_npc_to_room(pcell)
	if eb != null:
		var msg: String = "%s moved into this room!" % moved_in if not moved_in.is_empty() else "Valid Guild Room (%d tiles)!" % int(res.get("area", 12))
		eb.emit_signal("toast_requested", msg, Color(0.55, 1.0, 0.65))

func save_world() -> void:
	var ws: Node = get_node_or_null("/root/WorldSave")
	if ws == null: return
	var state: Dictionary = {
		"world_seed": chunk_mgr.generator.world_seed, "seed": chunk_mgr.generator.world_seed,
		"floor": chunk_mgr.active_floor, "player_x": player.global_position.x, "player_y": player.global_position.y,
		"hp": player.hp, "mana": player.mana, "respawn_x": player.respawn_cell.x, "respawn_y": player.respawn_cell.y,
		"dye_id": player.paper_doll.active_dye_id if player.paper_doll != null else "dye_guild_classic",
		"inventory": player.inventory.to_dict(), "deltas": chunk_mgr.export_deltas(),
		"chests": chest_storage.export_dict(), "crops": crop_mgr.export_dict(),
		"day_night": day_night.to_dict(), "housed_npcs": spawner.housed_npcs
	}
	ws.call("save_world_dict", state)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal("toast_requested", "World Saved! [F5]", Color(0.65, 1.0, 0.72))

func _build_scene_tree() -> void:
	chunk_mgr = ChunkManager2D.new(); add_child(chunk_mgr)
	entities_root = Node2D.new(); entities_root.y_sort_enabled = true; entities_root.z_index = 2; add_child(entities_root)
	player = PlayerController2D.new(); entities_root.add_child(player)
	day_night = DayNightCycle2D.new(); add_child(day_night)
	crop_mgr = CropManager2D.new(); add_child(crop_mgr)
	chest_storage = ChestStorage2D.new(); add_child(chest_storage)
	spawner = WorldSpawner2D.new(); add_child(spawner); spawner.setup(entities_root, chunk_mgr, player, day_night)
	hud = Hud2D.new(); hud.setup(player.inventory); add_child(hud)
	inv_ui = InventoryCraftUI.new(); inv_ui.setup(player, chunk_mgr); add_child(inv_ui)
	chest_shop_ui = ChestShopUI.new(); chest_shop_ui.setup(player.inventory); add_child(chest_shop_ui)
	guide_ui = GuideBookV4UI.new(); add_child(guide_ui)
	fishing_ui = FishingController2D.new(); add_child(fishing_ui)
	pause_ui = PauseMenuV4.new(); add_child(pause_ui)

func _load_or_init_world() -> void:
	var ws: Node = get_node_or_null("/root/WorldSave")
	var saved: Dictionary = ws.call("consume_pending_state") as Dictionary if ws != null else {}
	var seed_val: int = int(saved.get("world_seed", saved.get("seed", int(ws.get("active_seed")) if ws != null else 20260401)))
	chunk_mgr.setup(seed_val, saved.get("deltas", {}) as Dictionary)
	chest_storage.load_dict(saved.get("chests", {}) as Dictionary)
	crop_mgr.load_dict(saved.get("crops", {}) as Dictionary)
	if not saved.is_empty():
		day_night.apply_dict(saved.get("day_night", {}) as Dictionary)
		player.inventory.apply_dict(saved.get("inventory", {}) as Dictionary)
		var fl: int = int(saved.get("floor", 0))
		day_night.in_mine = (fl > 0)
		var pos: Vector2 = Vector2(float(saved.get("player_x", 0.0)), float(saved.get("player_y", 0.0)))
		chunk_mgr.switch_floor(fl, chunk_mgr.world_to_cell(pos))
		player.global_position = pos
		player.hp = int(saved.get("hp", player.get_max_hp())); player.mana = int(saved.get("mana", player.get_max_mana()))
		player.respawn_cell = Vector2i(int(saved.get("respawn_x", 0)), int(saved.get("respawn_y", 0)))
		if player.paper_doll != null: player.paper_doll.apply_dye_by_id(str(saved.get("dye_id", "dye_guild_classic")))
		spawner.spawn_initial_npcs(saved.get("housed_npcs", {}) as Dictionary); spawner.clear_floor_entities(fl == 0)
	else:
		player.inventory.give_starter_kit()
		chunk_mgr.switch_floor(0, Vector2i.ZERO)
		player.global_position = chunk_mgr.cell_to_world_center(Vector2i.ZERO)
		spawner.spawn_initial_npcs({})

func _connect_signals() -> void:
	player.action_requested.connect(_on_player_action); player.interact_requested.connect(_on_player_interact)
	player.player_died.connect(_on_player_died)
	day_night.new_day_started.connect(func(_d: int) -> void: crop_mgr.on_new_day(chunk_mgr))
	inv_ui.closed.connect(_sync_ui_block); chest_shop_ui.closed.connect(_sync_ui_block); guide_ui.closed.connect(_sync_ui_block)
	fishing_ui.fishing_finished.connect(_on_fishing_finished)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.connect("fishing_requested", _on_fishing_requested)
	pause_ui.resume_requested.connect(_toggle_pause); pause_ui.save_requested.connect(save_world)
	pause_ui.guide_requested.connect(func() -> void: _toggle_pause(); guide_ui.open_ui(); _sync_ui_block())
	pause_ui.housing_check_requested.connect(func() -> void: _toggle_pause(); _check_housing_here())
	pause_ui.dye_cycle_requested.connect(func() -> void:
		if player.paper_doll != null:
			player.paper_doll.cycle_dye_palette()
	)
	pause_ui.main_menu_requested.connect(func() -> void: save_world(); get_tree().paused = false; get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn"))

func _on_fishing_requested(cell: Vector2i, bm: StringName) -> void:
	if player != null and player.paper_doll != null and chunk_mgr != null:
		var look: Vector2 = chunk_mgr.cell_to_world_center(cell) - player.global_position
		if look.length_squared() > 1.0:
			player.paper_doll.update_motion(look.normalized() * 10.0, true, 0.016)
	fishing_ui.start_fishing(bm); _sync_ui_block()

func _on_fishing_finished(cid: String) -> void:
	if not cid.is_empty():
		player.pickup_item(cid, 1)
		var gd: Node = get_node_or_null("/root/GameData")
		var d: Dictionary = gd.call("get_item", cid) as Dictionary if gd != null else {}
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal("toast_requested", "Caught %s!" % str(d.get("name", cid)), Color(0.55, 0.96, 1.0))
	_sync_ui_block()

func _close_any_overlay() -> bool:
	if inv_ui.visible: inv_ui.close_ui(); return true
	if chest_shop_ui.visible: chest_shop_ui.close_ui(); return true
	if guide_ui.visible: guide_ui.close_ui(); return true
	return false

func _toggle_pause() -> void:
	var p: bool = not get_tree().paused
	get_tree().paused = p
	if p: pause_ui.open_menu()
	else: pause_ui.close_menu()
	_sync_ui_block()

func _sync_ui_block() -> void:
	player.ui_blocks_world = inv_ui.visible or chest_shop_ui.visible or guide_ui.visible or fishing_ui.is_active() or get_tree().paused
