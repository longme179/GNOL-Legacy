class_name SandboxWorld
extends Node2D
## SandboxWorld — Master Pure 2D Core Keeper x Terraria scene controller (v4.8.1: Living Ruins, Archive Core, Bosses & Steel).
var chunk_mgr: ChunkManager2D = null; var entities_root: Node2D = null; var player: PlayerController2D = null
var day_night: DayNightCycle2D = null; var crop_mgr: CropManager2D = null; var chest_storage: ChestStorage2D = null
var spawner: WorldSpawner2D = null; var drills: AutomationDrillSystem = null; var boulders: OreBoulderSystem = null
var conveyors: ConveyorLogisticsSystem = null; var fog_grid: FogLightGrid2D = null; var tree_canopies: TreeCanopyManager2D = null
var tombstone_vis: TombstoneVisual2D = null; var tile_break: TileBreakSystem = TileBreakSystem.new(); var prog_hub: ProgressionHub = null
var archive_core: ArchiveCore2D = null; var structures: StructureManager2D = null; var food_buffs: FoodBuffSystem = null
var hud: Hud2D = null; var inv_ui: InventoryCraftUI = null; var chest_shop_ui: ChestShopUI = null
var guide_ui: GuideBookV4UI = null; var journal_ui: ProgressionJournalUI = null; var fishing_ui: FishingController2D = null
var pause_ui: PauseMenuV4 = null; var vfx: VfxDirector2D = null; var tile_cursor: TileCursor2D = null; var minimap: Minimap2D = null
var tombstone: Dictionary = {}; var _last_biome_name: String = ""; var _conv_dir: int = 0; var ambience: BiomeAmbience2D = null
func _ready() -> void:
	QuickAssistSystem.reset_cooldowns(); _build_scene_tree(); _load_or_init_world(); _connect_signals(); player.emit_stats()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"inventory_changed"); eb.emit_signal(&"toast_requested", "GNOL Legacy v4.8.4! Inspect Archive Core [E] · Ask Lyra · Hunt Ruined Vaults & Shrines · Cook 5m Meals", UIThemeV4.TEXT_TITLE)
func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected(&"fishing_requested", _on_fishing_requested): eb.disconnect(&"fishing_requested", _on_fishing_requested)
func _process(_delta: float) -> void:
	if player == null or chunk_mgr == null: return
	chunk_mgr.generator.eclipse_awakened = prog_hub.state.eclipse_awakened
	var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position); chunk_mgr.stream_around_cell(pcell)
	var bm: Dictionary = chunk_mgr.generator.get_biome_for_cell(pcell, chunk_mgr.active_floor)
	var bname: String = str(bm.get("name", "Mossy Guildlands"))
	if bname != _last_biome_name:
		_last_biome_name = bname
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal(&"biome_changed", StringName(str(bm.get("id", "mossy_guildlands"))), bname)
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo: return
	var kc: int = (event as InputEventKey).keycode
	if kc == KEY_ESCAPE:
		if not _close_any_overlay(): _toggle_pause()
	elif kc == KEY_I or kc == KEY_TAB: _open_exclusive(inv_ui, false)
	elif kc == KEY_J: _open_exclusive(journal_ui, false)
	elif kc == KEY_F1: _open_exclusive(guide_ui, true)
	elif kc == KEY_N and not player.ui_blocks_world and minimap != null: minimap.toggle_expanded()
	elif kc == KEY_Q and not player.ui_blocks_world: QuickAssistSystem.quick_heal(player)
	elif kc == KEY_T and not player.ui_blocks_world: QuickAssistSystem.quick_torch(player, chunk_mgr, vfx)
	elif kc == KEY_K and not player.ui_blocks_world: QuickAssistSystem.quick_stack_nearby(player.inventory, chest_storage, chunk_mgr.active_floor, chunk_mgr.world_to_cell(player.global_position))
	elif kc == KEY_R and not player.ui_blocks_world: DurabilityScrapSystem.repair_selected(player.inventory)
	elif kc == KEY_V and not player.ui_blocks_world: _conv_dir = ConveyorLogisticsSystem.cycle_dir_with_toast(_conv_dir)
	elif kc == KEY_H and not player.ui_blocks_world: _check_housing_here()
	elif kc == KEY_F5: save_world()
	elif kc == KEY_M:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("toggle_mute")
func _on_player_action(kind: StringName, target_cell: Vector2i, aim_dir: Vector2, item_def: Dictionary) -> void:
	var dmg: int = int(item_def.get("damage", 10)) + player.get_damage_bonus()
	if kind == &"tool":
		var tool_use: Dictionary = item_def; var tkind: String = str(item_def.get("tool_kind", ""))
		if tkind == "pick" and prog_hub != null:
			tool_use = item_def.duplicate()
			var inf_mm: float = StratumSaveManager.get_infusion_mult(player.inventory.get_selected_slot()) * (food_buffs.get_mining_mult() if food_buffs != null else 1.0)
			tool_use["power"] = int(roundf(float(int(item_def.get("power", 15))) * prog_hub.skills.get_mining_power_mult() * float(player.inventory.compute_stat_bonuses().get("mining_mult", 1.0)) * inf_mm))
		var rm_conv: String = conveyors.remove_at(chunk_mgr.active_floor, target_cell) if tkind == "pick" else ""
		if not rm_conv.is_empty(): spawner.spawn_drop(chunk_mgr.cell_to_world_center(target_cell), rm_conv, 1); return
		var tres: Dictionary = tile_break.use_tool_at(chunk_mgr, target_cell, tool_use, spawner.spawn_drop, crop_mgr)
		if tkind == "water" and bool(tres.get("ok", false)) and prog_hub != null and prog_hub.skills.has_perk("sprinkler_eng"):
			for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: tile_break.use_tool_at(chunk_mgr, target_cell + off, tool_use, spawner.spawn_drop, crop_mgr)
		if bool(tres.get("broken", false)):
			var mut: Dictionary = chunk_mgr.generator.get_stratum_mutator(chunk_mgr.active_floor)
			DurabilityScrapSystem.wear_selected_tool(player.inventory, 2 if str(mut.get("id", "")) == "corrosive_air" else 1)
			drills.unregister_drill(chunk_mgr.active_floor, target_cell)
		var cpos: Vector2 = chunk_mgr.cell_to_world_center(target_cell)
		if vfx != null: vfx.emit_tool_vfx(cpos, target_cell, tres, tile_cursor)
		if prog_hub != null: prog_hub.on_tile_broken(tres, chunk_mgr.active_floor, cpos, spawner.spawn_drop)
	elif kind == &"place":
		var pid: String = str(item_def.get("id", ""))
		if pid == "place_conveyor" or pid == "place_core_conduit":
			if (conveyors.place_conveyor(chunk_mgr.active_floor, target_cell, _conv_dir) if pid == "place_conveyor" else conveyors.place_core_conduit(chunk_mgr.active_floor, target_cell)): player.inventory.consume_selected(1)
			return
		if pid == "item_fracture_detonator":
			if chunk_mgr.active_floor > 0 and StratumSaveManager.refracture_stratum(chunk_mgr, chunk_mgr.active_floor, randi() % 99999):
				player.inventory.consume_selected(1); boulders.ensure_floor_boulders(chunk_mgr.active_floor, chunk_mgr.generator.world_seed + randi() % 99)
			return
		if target_cell == chunk_mgr.world_to_cell(player.global_position) and str(item_def.get("place_layer", "")) == "wall": return
		var placed: bool = tile_break.place_item_at(chunk_mgr, target_cell, item_def, crop_mgr)
		if not placed: placed = QuickAssistSystem.try_block_swap(player, chunk_mgr, target_cell, item_def, spawner.spawn_drop, not get_tree().get_nodes_in_group("bosses").is_empty())
		if placed:
			if int(item_def.get("place_tile", -1)) == 15 and str(item_def.get("place_layer", "")) == "object": drills.register_drill(chunk_mgr.active_floor, target_cell)
			player.inventory.consume_selected(1)
			if vfx != null: vfx.spawn_burst(chunk_mgr.cell_to_world_center(target_cell), Color(0.84, 0.78, 0.64), 6, 42.0)
			var ad: Node = get_node_or_null("/root/AudioDirector")
			if ad != null: ad.call("play_mine_hit")
	elif kind == &"weapon": spawner.handle_weapon_attack(aim_dir, dmg, item_def)
	elif kind == &"summon_boss":
		if spawner.spawn_boss(str(item_def.get("boss_id", "boss_briar_stag")), player.global_position): player.inventory.consume_selected(1)
func _on_player_interact(target_cell: Vector2i) -> void:
	var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position)
	if archive_core != null and archive_core.is_interact_target(target_cell, pcell): archive_core.inspect_core(); return
	if structures != null and structures.try_interact_shrine(target_cell, pcell): return
	if not tombstone.is_empty() and int(tombstone.get("floor", -1)) == chunk_mgr.active_floor:
		var tcell: Vector2i = Vector2i(int(tombstone.get("x", 0)), int(tombstone.get("y", 0)))
		if Vector2(target_cell).distance_to(Vector2(tcell)) <= 2.5 or Vector2(pcell).distance_to(Vector2(tcell)) <= 2.5:
			var rec_n: int = DurabilityScrapSystem.recover_tombstone(player.inventory, tombstone); tombstone_vis.sync_tombstone(tombstone, chunk_mgr)
			_toast("Recovered %d items from Tombstone!" % rec_n, UIThemeV4.TEXT_SAGE); return
	var t_world: Vector2 = chunk_mgr.cell_to_world_center(target_cell)
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if n is NpcActor2D and (n as Node2D).visible and (n as Node2D).global_position.distance_to(t_world) <= 28.0:
			prog_hub.state.add_npc_friendship((n as NpcActor2D).npc_id, 10); (n as NpcActor2D).interact(); _sync_ui_block(); return
	var res: Dictionary = tile_break.interact_tile(chunk_mgr, target_cell, chest_storage, crop_mgr, spawner.spawn_drop)
	var act: String = str(res.get("action", "none"))
	if act == "harvest" and prog_hub != null: prog_hub.skills.on_harvested(t_world, spawner.spawn_drop)
	elif act == "mine_down":
		var next_fl: int = chunk_mgr.active_floor + 1
		if next_fl > 20 and not prog_hub.state.eclipse_awakened:
			var eb_ec: Node = get_node_or_null("/root/EventBus")
			if eb_ec != null: eb_ec.emit_signal(&"toast_requested", "Abyssal Seal blocks F21! Defeat Ember Basalt Titan for Eclipse Awakening.", UIThemeV4.TEXT_CRIMSON)
		else: _change_floor(mini(30, next_fl))
	elif act == "mine_up": _change_floor(maxi(0, chunk_mgr.active_floor - 1))
	elif act == "bed" or act == "sleep":
		day_night.sleep_until_morning(); player.hp = player.get_max_hp(); player.mana = player.get_max_mana()
		player.respawn_cell = target_cell; player.emit_stats(); save_world()
	elif act == "altar" or act == "boss_altar":
		spawner.spawn_boss(str(chunk_mgr.generator.get_biome_for_cell(target_cell, chunk_mgr.active_floor).get("boss_id", "boss_briar_stag")), player.global_position)
	_sync_ui_block()
func _sync_floor_systems(fl: int, seed_val: int) -> void:
	boulders.ensure_floor_boulders(fl, seed_val); conveyors.rebuild_visuals(fl); structures.ensure_floor_structures(fl)
	tombstone_vis.sync_tombstone(tombstone, chunk_mgr); archive_core.refresh_sockets()
func _change_floor(new_floor: int) -> void:
	var dest_cell: Vector2i = Vector2i(4, -2) if new_floor == 0 else Vector2i(0, 2)
	chunk_mgr.switch_floor(new_floor, dest_cell); player.global_position = chunk_mgr.cell_to_world_center(dest_cell)
	day_night.in_mine = (new_floor > 0); spawner.clear_floor_entities(new_floor == 0); _sync_floor_systems(new_floor, chunk_mgr.generator.world_seed)
	if new_floor > 0: prog_hub.state.record_mine_floor(new_floor)
	save_world(false)
	var bm: Dictionary = chunk_mgr.generator.get_biome_for_cell(dest_cell, new_floor)
	_last_biome_name = str(bm.get("name", "Surface Overworld" if new_floor == 0 else "Underground Mine F%d" % new_floor))
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"biome_changed", StringName(str(bm.get("id", "mossy_guildlands"))), _last_biome_name); eb.emit_signal(&"toast_requested", "Entered %s" % _last_biome_name, UIThemeV4.TEXT_TITLE)
func _warp_to_waystone(dest_cell: Vector2i, ws_name: String) -> void:
	chunk_mgr.switch_floor(0, dest_cell); player.global_position = chunk_mgr.cell_to_world_center(dest_cell)
	day_night.in_mine = false; spawner.clear_floor_entities(true); _sync_floor_systems(0, chunk_mgr.generator.world_seed)
	_toast("Waystone Travel: %s" % ws_name, UIThemeV4.TEXT_CYAN)
func _on_player_died() -> void:
	tombstone = DurabilityScrapSystem.create_tombstone_from_backpack(player.inventory, chunk_mgr.active_floor, chunk_mgr.world_to_cell(player.global_position), tombstone)
	if chunk_mgr.active_floor != 0:
		chunk_mgr.switch_floor(0, player.respawn_cell); day_night.in_mine = false; spawner.clear_floor_entities(true); _sync_floor_systems(0, chunk_mgr.generator.world_seed)
	tombstone_vis.sync_tombstone(tombstone, chunk_mgr); player.global_position = chunk_mgr.cell_to_world_center(player.respawn_cell)
func _check_housing_here() -> void:
	if chunk_mgr.active_floor != 0: _toast("Guild NPC Housing must be built on the Surface!", UIThemeV4.TEXT_CRIMSON); return
	var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position); var res: Dictionary = HousingValidator2D.validate_room_at(chunk_mgr, pcell)
	if not bool(res.get("valid", false)): _toast("Housing: %s" % str(res.get("reason", "Invalid")), UIThemeV4.TEXT_CRIMSON); return
	var moved_in: String = spawner.try_assign_npc_to_room(pcell)
	_toast("%s moved into this room!" % moved_in if not moved_in.is_empty() else "Valid Guild Room (%d tiles)!" % int(res.get("area", 12)), UIThemeV4.TEXT_SAGE)
func save_world(show_toast: bool = true) -> void:
	var ws: Node = get_node_or_null("/root/WorldSave")
	if ws == null: return
	ws.call("save_world_dict", {
		"world_seed": chunk_mgr.generator.world_seed, "seed": chunk_mgr.generator.world_seed, "floor": chunk_mgr.active_floor, "hp": player.hp, "mana": player.mana,
		"player_x": player.global_position.x, "player_y": player.global_position.y, "respawn_x": player.respawn_cell.x, "respawn_y": player.respawn_cell.y,
		"dye_id": player.paper_doll.active_dye_id if player.paper_doll != null else "dye_guild_classic",
		"inventory": player.inventory.to_dict(), "deltas": chunk_mgr.export_deltas(), "chests": chest_storage.export_dict(), "crops": crop_mgr.export_dict(),
		"drills": drills.to_dict(), "boulders": boulders.to_dict(), "conveyors": conveyors.to_dict(), "fog": fog_grid.export_dict(), "stratum_offsets": StratumSaveManager.export_offsets(chunk_mgr.generator),
		"tombstone": tombstone.duplicate(true), "day_night": day_night.to_dict(), "housed_npcs": spawner.housed_npcs, "progression": prog_hub.state.to_dict(),
		"structures": structures.to_dict(), "food_buffs": food_buffs.to_dict()
	})
	if show_toast: _toast("World Saved! [F5]", UIThemeV4.TEXT_SAGE)
func _build_scene_tree() -> void:
	chunk_mgr = ChunkManager2D.new(); add_child(chunk_mgr); entities_root = Node2D.new(); entities_root.y_sort_enabled = true; entities_root.z_index = 2; add_child(entities_root)
	player = PlayerController2D.new(); entities_root.add_child(player); food_buffs = FoodBuffSystem.new(); food_buffs.setup(player); add_child(food_buffs); player.food_buffs = food_buffs
	tree_canopies = TreeCanopyManager2D.new(); tree_canopies.setup(chunk_mgr, player); entities_root.add_child(tree_canopies); chunk_mgr.tree_canopy_mgr = tree_canopies
	tombstone_vis = TombstoneVisual2D.new(); add_child(tombstone_vis); day_night = DayNightCycle2D.new(); add_child(day_night); crop_mgr = CropManager2D.new(); add_child(crop_mgr)
	chest_storage = ChestStorage2D.new(); add_child(chest_storage); spawner = WorldSpawner2D.new(); add_child(spawner); spawner.setup(entities_root, chunk_mgr, player, day_night)
	prog_hub = ProgressionHub.new(); add_child(prog_hub); player.progression = prog_hub.state; player.skills = prog_hub.skills; spawner.prog_hub = prog_hub
	archive_core = ArchiveCore2D.new(); add_child(archive_core); structures = StructureManager2D.new(); structures.setup(chunk_mgr, chest_storage, spawner, player); add_child(structures)
	boulders = OreBoulderSystem.new(); boulders.setup(chunk_mgr); add_child(boulders); conveyors = ConveyorLogisticsSystem.new(); conveyors.setup(chunk_mgr, chest_storage); add_child(conveyors)
	drills = AutomationDrillSystem.new(); add_child(drills); drills.setup(chunk_mgr, chest_storage, prog_hub.state, spawner.spawn_drop, boulders, conveyors)
	fog_grid = FogLightGrid2D.new(); fog_grid.setup(chunk_mgr, player); add_child(fog_grid)
	hud = Hud2D.new(); hud.setup(player.inventory, food_buffs); add_child(hud); player.hud_ref = hud; inv_ui = InventoryCraftUI.new(); inv_ui.setup(player, chunk_mgr, chest_storage); add_child(inv_ui)
	chest_shop_ui = ChestShopUI.new(); chest_shop_ui.setup(player.inventory, prog_hub, player.paper_doll, chest_storage, spawner); add_child(chest_shop_ui)
	guide_ui = GuideBookV4UI.new(); add_child(guide_ui); journal_ui = ProgressionJournalUI.new(); journal_ui.setup(prog_hub, player, spawner); add_child(journal_ui)
	fishing_ui = FishingController2D.new(); add_child(fishing_ui); pause_ui = PauseMenuV4.new(); add_child(pause_ui); vfx = VfxDirector2D.new(); add_child(vfx); vfx.setup(player, player.camera); spawner.vfx = vfx; player.vfx_ref = vfx; ambience = BiomeAmbience2D.new(); ambience.setup(player.camera, chunk_mgr); add_child(ambience)
	tile_cursor = TileCursor2D.new(); add_child(tile_cursor); tile_cursor.setup(player, chunk_mgr); minimap = Minimap2D.new(); add_child(minimap); minimap.setup(player, chunk_mgr, fog_grid, conveyors, Callable(self, "get_tombstone_dict"))
func _load_or_init_world() -> void:
	var ws: Node = get_node_or_null("/root/WorldSave")
	var saved: Dictionary = ws.call("consume_pending_state") as Dictionary if ws != null else {}
	var seed_val: int = int(saved.get("world_seed", saved.get("seed", int(ws.get("active_seed")) if ws != null else 20260401)))
	chunk_mgr.setup(seed_val, saved.get("deltas", {}) as Dictionary); StratumSaveManager.apply_offsets(chunk_mgr.generator, saved.get("stratum_offsets", {}) as Dictionary); chest_storage.load_dict(saved.get("chests", {}) as Dictionary)
	crop_mgr.load_dict(saved.get("crops", {}) as Dictionary); prog_hub.state.apply_dict(saved.get("progression", {}) as Dictionary)
	drills.apply_dict(saved.get("drills", {}) as Dictionary); boulders.apply_dict(saved.get("boulders", {}) as Dictionary)
	conveyors.apply_dict(saved.get("conveyors", {}) as Dictionary); fog_grid.load_dict(saved.get("fog", {}) as Dictionary)
	structures.apply_dict(saved.get("structures", {}) as Dictionary); food_buffs.apply_dict(saved.get("food_buffs", {}) as Dictionary)
	archive_core.setup(chunk_mgr, prog_hub.state); tombstone = (saved.get("tombstone", {}) as Dictionary).duplicate(true)
	if not saved.is_empty():
		day_night.apply_dict(saved.get("day_night", {}) as Dictionary); player.inventory.apply_dict(saved.get("inventory", {}) as Dictionary)
		var fl: int = int(saved.get("floor", 0)); day_night.in_mine = (fl > 0)
		var pos: Vector2 = Vector2(float(saved.get("player_x", 0.0)), float(saved.get("player_y", 0.0)))
		chunk_mgr.switch_floor(fl, chunk_mgr.world_to_cell(pos)); player.global_position = pos
		player.hp = int(saved.get("hp", player.get_max_hp())); player.mana = int(saved.get("mana", player.get_max_mana()))
		player.respawn_cell = Vector2i(int(saved.get("respawn_x", 0)), int(saved.get("respawn_y", 0)))
		if player.paper_doll != null: player.paper_doll.apply_dye_by_id(str(saved.get("dye_id", "dye_guild_classic")))
		spawner.spawn_initial_npcs(saved.get("housed_npcs", {}) as Dictionary); spawner.clear_floor_entities(fl == 0); _sync_floor_systems(fl, seed_val)
	else:
		player.inventory.give_starter_kit(); chunk_mgr.switch_floor(0, Vector2i.ZERO)
		player.global_position = chunk_mgr.cell_to_world_center(Vector2i.ZERO); spawner.spawn_initial_npcs({}); _sync_floor_systems(0, seed_val)
	prog_hub.sync_world_day(day_night.day, seed_val, day_night, crop_mgr, chunk_mgr, false)
func _connect_signals() -> void:
	player.action_requested.connect(_on_player_action); player.interact_requested.connect(_on_player_interact); player.player_died.connect(_on_player_died)
	day_night.new_day_started.connect(func(d: int) -> void: prog_hub.on_new_day(d, day_night, crop_mgr, chunk_mgr))
	inv_ui.closed.connect(_sync_ui_block); chest_shop_ui.closed.connect(_sync_ui_block); guide_ui.closed.connect(_sync_ui_block); journal_ui.closed.connect(_sync_ui_block)
	journal_ui.elevator_warp_requested.connect(_change_floor); journal_ui.waystone_warp_requested.connect(_warp_to_waystone); fishing_ui.fishing_finished.connect(_on_fishing_finished)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.connect(&"fishing_requested", _on_fishing_requested)
	pause_ui.resume_requested.connect(_toggle_pause); pause_ui.save_requested.connect(save_world)
	pause_ui.guide_requested.connect(func() -> void: _toggle_pause(); guide_ui.open_ui(); _sync_ui_block())
	pause_ui.journal_requested.connect(func() -> void: _toggle_pause(); journal_ui.open_ui(); _sync_ui_block())
	pause_ui.housing_check_requested.connect(func() -> void: _toggle_pause(); _check_housing_here())
	pause_ui.dye_cycle_requested.connect(_on_dye_cycle)
	pause_ui.main_menu_requested.connect(func() -> void: save_world(); get_tree().paused = false; get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn"))
func _on_fishing_requested(cell: Vector2i, bm: StringName) -> void:
	if player != null and player.paper_doll != null and chunk_mgr != null:
		var look: Vector2 = chunk_mgr.cell_to_world_center(cell) - player.global_position
		if look.length_squared() > 1.0: player.paper_doll.update_motion(look.normalized() * 10.0, true, 0.016)
	fishing_ui.start_fishing(bm, prog_hub.get_fishing_zone_bonus_px() if prog_hub != null else 0.0); _sync_ui_block()
func _on_fishing_finished(cid: String) -> void:
	if not cid.is_empty():
		player.pickup_item(cid, 1)
		if prog_hub != null: prog_hub.on_fish_caught(player.inventory)
		var gd: Node = get_node_or_null("/root/GameData")
		var d: Dictionary = gd.call("get_item", cid) as Dictionary if gd != null else {}
		_toast("Caught %s!" % str(d.get("name", cid)), UIThemeV4.TEXT_CYAN)
	_sync_ui_block()
func _open_exclusive(ui: CanvasLayer, allow_paused: bool) -> void:
	if fishing_ui.is_active() or (not allow_paused and get_tree().paused): return
	for m: CanvasLayer in [inv_ui, chest_shop_ui, guide_ui, journal_ui]:
		if m != null and m != ui and m.visible: m.call("close_ui")
	ui.call("toggle_open"); _sync_ui_block()
func _close_any_overlay() -> bool:
	if minimap != null and minimap.is_expanded(): minimap.close_expanded(); return true
	for m: CanvasLayer in [inv_ui, chest_shop_ui, guide_ui, journal_ui]:
		if m != null and m.visible: m.call("close_ui"); return true
	return false
func _toggle_pause() -> void:
	var p: bool = not get_tree().paused; get_tree().paused = p
	if p: pause_ui.open_menu()
	else: pause_ui.close_menu()
	_sync_ui_block()
func _on_dye_cycle() -> void:
	if player.paper_doll != null: player.paper_doll.cycle_dye_palette()
func _toast(msg: String, col: Color) -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"toast_requested", msg, col)
func get_tombstone_dict() -> Dictionary: return tombstone
func _sync_ui_block() -> void:
	player.ui_blocks_world = inv_ui.visible or chest_shop_ui.visible or guide_ui.visible or journal_ui.visible or fishing_ui.is_active() or get_tree().paused
