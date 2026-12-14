class_name OverworldExpedition
extends Node3D
## OverworldExpedition — keyboard-only 3D overworld expedition scene controller (P2-T3 / v3.1).

const HOP_DURATION: float = 0.08
const HOP_HEIGHT: float = 0.08
const PLAYER_ACTOR_ID: StringName = &"player"

var _streamer: ChunkStreamer3D = null
var _player_actor: Node3D = null
var _paper_doll: Node3D = null
var _camera_rig: Node3D = null
var _world_env: WorldEnvironment = null
var _dir_light: DirectionalLight3D = null
var _fill_light: OmniLight3D = null
var _dust_motes: CozyDustMotes = null
var _lbl_biome: Label = null
var _lbl_chunk: Label = null
var _lbl_poi: Label = null
var _lbl_status: Label = null
var _player_world_cell: Vector2i = OverworldGenerator.START_LOCAL_CELL
var _player_facing: Vector2i = GridCoords.DIR_SOUTH
var _move_tween: Tween = null
var _registry: ResourceRegistry = null
var _poi_interactor: OverworldPoiInteractor = null
var _loot_banner: LootCelebrationBanner = null
var _res_nodes: OverworldResourceNodes = null
var _fishing: FishingMinigameModal = null
var _dialogue: RpgDialogueModal = null
var _lore_modal: LoreCodexModal = null


func _ready() -> void:
	_streamer = get_node_or_null("ChunkStreamer3D") as ChunkStreamer3D
	_player_actor = get_node_or_null("PlayerActor") as Node3D
	_paper_doll = get_node_or_null("PlayerActor/PaperDollRig") as Node3D
	_camera_rig = get_node_or_null("HD2DCameraRig") as Node3D
	_world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	_dir_light = get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	_fill_light = get_node_or_null("HearthFillLight") as OmniLight3D
	_dust_motes = BiomeLightingDirector.ensure_dust_motes(self, Vector3(16.0, 1.5, 16.0))
	_build_expedition_banner()
	_poi_interactor = OverworldPoiInteractor.new(); _poi_interactor.name = "OverworldPoiInteractor"; add_child(_poi_interactor)
	_loot_banner = LootCelebrationBanner.ensure_in_scene(self)
	_res_nodes = OverworldResourceNodes.new(); _res_nodes.name = "OverworldResourceNodes"; add_child(_res_nodes)
	_fishing = FishingMinigameModal.new(); add_child(_fishing); _dialogue = RpgDialogueModal.new(); add_child(_dialogue)
	_lore_modal = LoreCodexModal.new(); _lore_modal.name = "LoreCodexModal"; add_child(_lore_modal)

	if not InputMap.has_action(&"move_north"):
		ArenaSessionBridge.register_fallback_input_map(&"STANDARD_WASD")
	if _streamer != null:
		_streamer.chunk_loaded.connect(_on_chunk_loaded)

	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var sm: Node = ArenaSessionBridge.al(self, "SaveManager")
	var resume: bool = gs != null and sm != null and bool(sm.get("restored_from_disk")) and int(gs.get("current_mode")) == 0 and int(gs.get("current_turn")) > 0
	var seed_text: String = str(gs.get("run_seed")) if gs != null else OverworldGenerator.DEFAULT_RUN_SEED
	reset_expedition(seed_text, resume)


func reset_expedition(seed_text: String = "", preserve_state: bool = false) -> void:
	var use_seed: String = seed_text if not seed_text.is_empty() else OverworldGenerator.DEFAULT_RUN_SEED
	_registry = ResourceRegistry.new(); _registry.load_all()
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var sm: Node = ArenaSessionBridge.al(self, "SaveManager")
	if sm != null: sm.set("restored_from_disk", false)
	ArenaSessionBridge.reset_scene_input_state(self)
	if preserve_state and gs != null:
		_player_world_cell = gs.get("player_cell") as Vector2i
		_player_facing = gs.get("player_facing") as Vector2i
		if _paper_doll != null and _paper_doll.has_method("apply_facing"): _paper_doll.call("apply_facing", _player_facing)
	else:
		_player_world_cell = OverworldGenerator.START_LOCAL_CELL
		_player_facing = GridCoords.DIR_SOUTH
		var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
		if tm != null and tm.has_method("end_tactical_combat"): tm.call("end_tactical_combat")
		DailyRunSession.clear_active_run()
		if gs != null:
			gs.call("reset_run", use_seed)
			gs.set("player_cell", _player_world_cell)
			gs.set("player_facing", _player_facing)

	if _streamer != null:
		_streamer.configure(use_seed, _registry)
		var chunk_data: Dictionary = _streamer.stream_around_world_cell(_player_world_cell)
		BiomeLightingDirector.apply_biome_palette(_world_env, _dir_light, _fill_light, chunk_data.get("biome_def", {}) as Dictionary, _dust_motes)
		if _poi_interactor != null: _poi_interactor.sync_for_chunk(use_seed, chunk_data, gs)
		if _res_nodes != null: _res_nodes.sync_for_chunk(use_seed, chunk_data, gs)

	if _player_actor != null: _player_actor.position = GridCoords.cell_to_world(_player_world_cell, 0.0)
	if _fill_light != null: _fill_light.position = GridCoords.cell_to_world(_player_world_cell, 2.4)
	if _dust_motes != null: _dust_motes.position = GridCoords.cell_to_world(_player_world_cell, 1.5)
	if _camera_rig != null and _camera_rig.has_method("snap_to_target"): _camera_rig.call("snap_to_target")
	_refresh_banner("")


func get_player_world_cell() -> Vector2i: return _player_world_cell
func get_active_chunk_coord() -> Vector2i: return _streamer.active_chunk_coord if _streamer != null else Vector2i.ZERO
func get_active_biome_id() -> StringName:
	if _streamer == null: return &"mossy_guildlands"
	return _streamer.get_active_chunk_data().get("biome_id", &"mossy_guildlands") as StringName


func step_direction(step: Vector2i) -> bool:
	if step == Vector2i.ZERO or _streamer == null: return false
	_player_facing = step
	if _paper_doll != null and _paper_doll.has_method("apply_facing"): _paper_doll.call("apply_facing", step)

	var target_cell: Vector2i = _player_world_cell + step
	if not _streamer.is_world_cell_walkable(target_cell):
		var blocked_tile: TileState = _streamer.get_tile_at_world_cell(target_cell)
		var tile_key: StringName = StringName("TILE_" + String(blocked_tile.base_terrain).to_upper()) if blocked_tile != null else &"TILE_STONE_FLOOR"
		_refresh_banner(ArenaSessionBridge.t(self, &"WORLD_BLOCKED_HINT", {"tile": ArenaSessionBridge.t(self, tile_key)}))
		return false

	var prev_cell: Vector2i = _player_world_cell
	_player_world_cell = target_cell
	var chunk_data: Dictionary = _streamer.stream_around_world_cell(_player_world_cell)
	_animate_player_step(prev_cell, target_cell)
	_commit_world_turn(&"move", target_cell, step)
	BiomeLightingDirector.apply_biome_palette(_world_env, _dir_light, _fill_light, chunk_data.get("biome_def", {}) as Dictionary, _dust_motes)
	_refresh_banner("")
	return true


func _unhandled_input(event: InputEvent) -> void:
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null and (bool(gs.call("is_paused")) or bool(gs.call("has_open_modals"))): return
	var g_res: Dictionary = ArenaSessionBridge.handle_global_actions(self, event, &"")
	if bool(g_res.get("handled", false)): ArenaSessionBridge.mark_handled(self); return
	if ArenaSessionBridge.matches_action(event, &"action_wait"):
		_commit_world_turn(&"wait", _player_world_cell, _player_facing); _refresh_banner(""); ArenaSessionBridge.mark_handled(self); return
	if ArenaSessionBridge.matches_action(event, &"action_confirm") and _poi_interactor != null:
		var res: Dictionary = _poi_interactor.interact_nearby(self, _player_world_cell, gs, _registry, _loot_banner)
		if bool(res.get("handled", false)):
			_refresh_banner(str(res.get("message", ""))); ArenaSessionBridge.mark_handled(self); return
		var nres: Dictionary = _res_nodes.try_interact(_player_world_cell, gs, _loot_banner, _dialogue) if _res_nodes != null else {}
		if bool(nres.get("handled", false)):
			_refresh_banner(str(nres.get("message", ""))); ArenaSessionBridge.mark_handled(self); return
	var step: Vector2i = ArenaSessionBridge.read_cardinal_step(self, event)
	if step != Vector2i.ZERO: ArenaSessionBridge.mark_handled(self); step_direction(step); return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_F and _fishing != null:
			_fishing.open_fishing(String(get_active_biome_id())); ArenaSessionBridge.mark_handled(self); return
		if kc == KEY_L and _lore_modal != null:
			_lore_modal.open_modal(); ArenaSessionBridge.mark_handled(self); return
		if kc == KEY_H:
			ArenaSessionBridge.mark_handled(self)
			if is_inside_tree() and DisplayServer.get_name() != "headless": get_tree().change_scene_to_file("res://scenes/main/personal_hideout.tscn")
			return


func _commit_world_turn(action_type: StringName, to_cell: Vector2i, facing: Vector2i) -> void:
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	if tm != null: tm.call("commit_player_turn", action_type, {"actor_id": PLAYER_ACTOR_ID, "to_cell": to_cell, "facing": facing})


func _animate_player_step(from_cell: Vector2i, to_cell: Vector2i) -> void:
	if _player_actor == null: return
	var to_world: Vector3 = GridCoords.cell_to_world(to_cell, 0.0)
	if _move_tween != null and _move_tween.is_valid(): _move_tween.kill()
	if not is_inside_tree(): _player_actor.position = to_world; return
	var from_world: Vector3 = GridCoords.cell_to_world(from_cell, 0.0)
	var mid_world: Vector3 = from_world.lerp(to_world, 0.5) + Vector3(0.0, HOP_HEIGHT, 0.0)
	_move_tween = create_tween()
	_move_tween.tween_property(_player_actor, "position", mid_world, HOP_DURATION * 0.5)
	_move_tween.tween_property(_player_actor, "position", to_world, HOP_DURATION * 0.5)
	if _fill_light != null: _fill_light.position = Vector3(to_world.x, 2.4, to_world.z)
	if _dust_motes != null: _dust_motes.position = Vector3(to_world.x, 1.5, to_world.z)


func _on_chunk_loaded(_chunk_coord: Vector2i, _biome_id: StringName) -> void:
	if _streamer != null:
		var chunk_data: Dictionary = _streamer.get_active_chunk_data()
		BiomeLightingDirector.apply_biome_palette(_world_env, _dir_light, _fill_light, chunk_data.get("biome_def", {}) as Dictionary, _dust_motes)
		if _poi_interactor != null: _poi_interactor.sync_for_chunk(_streamer.run_seed, chunk_data, ArenaSessionBridge.al(self, "GameState"))
		if _res_nodes != null: _res_nodes.sync_for_chunk(_streamer.run_seed, chunk_data, ArenaSessionBridge.al(self, "GameState"))


func _build_expedition_banner() -> void:
	var layer: CanvasLayer = CanvasLayer.new(); layer.name = "ExpeditionBanner"; layer.layer = 12; add_child(layer)
	var panel: PanelContainer = PanelContainer.new(); panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 300.0; panel.offset_right = -300.0; panel.offset_top = 12.0
	panel.custom_minimum_size = Vector2(480.0, 0.0)
	var style: StyleBoxFlat = StyleBoxFlat.new(); style.bg_color = Color(0.09, 0.08, 0.13, 0.86)
	style.border_color = Color(0.76, 0.62, 0.38, 0.80); style.set_border_width_all(1); style.set_corner_radius_all(6); style.set_content_margin_all(10.0)
	panel.add_theme_stylebox_override("panel", style); layer.add_child(panel)
	var vbox: VBoxContainer = VBoxContainer.new(); vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 3); panel.add_child(vbox)
	_lbl_biome = _make_banner_label(vbox, 14, Color(0.98, 0.89, 0.66))
	_lbl_chunk = _make_banner_label(vbox, 13, Color(0.86, 0.92, 0.94))
	_lbl_poi = _make_banner_label(vbox, 13, Color(0.76, 0.90, 0.78))
	_lbl_status = _make_banner_label(vbox, 12, Color(0.95, 0.76, 0.62))


func _make_banner_label(parent: Container, font_size: int, col: Color) -> Label:
	var lbl: Label = Label.new(); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE; lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size); lbl.add_theme_color_override("font_color", col); parent.add_child(lbl); return lbl


func _refresh_banner(status_msg: String) -> void:
	if _lbl_biome == null or _streamer == null: return
	var chunk_data: Dictionary = _streamer.get_active_chunk_data()
	var biome_def: Dictionary = chunk_data.get("biome_def", {}) as Dictionary
	var biome_name: String = ArenaSessionBridge.t(self, StringName(str(biome_def.get("i18n_name_key", "BIOME_MOSSY_GUILDLANDS_NAME"))))
	_lbl_biome.text = ArenaSessionBridge.t(self, &"WORLD_BIOME_LABEL", {"biome": biome_name, "tier": int(biome_def.get("threat_tier", 1))})
	var cc: Vector2i = get_active_chunk_coord()
	_lbl_chunk.text = ArenaSessionBridge.t(self, &"WORLD_CHUNK_POS", {"cx": cc.x, "cz": cc.y, "wx": _player_world_cell.x, "wz": _player_world_cell.y})
	var poi_label: String = ArenaSessionBridge.t(self, &"WORLD_POI_NONE")
	var local_cell: Vector2i = ChunkStreamer3D.world_to_local(_player_world_cell)
	var pois: Array = chunk_data.get("pois", []) as Array
	if not pois.is_empty():
		var chosen_poi: Dictionary = pois[0] as Dictionary
		for poi_var: Variant in pois:
			if ((poi_var as Dictionary).get("bounds", Rect2i()) as Rect2i).has_point(local_cell):
				chosen_poi = poi_var as Dictionary; break
		poi_label = ArenaSessionBridge.t(self, StringName(str(chosen_poi.get("i18n_name_key", "WORLD_POI_NONE"))))
	_lbl_poi.text = ArenaSessionBridge.t(self, &"WORLD_POI_LABEL", {"poi": poi_label})
	var near_hint: String = _poi_interactor.get_nearby_prompt(_player_world_cell) if _poi_interactor != null else ""
	if near_hint.is_empty() and _res_nodes != null: near_hint = _res_nodes.get_nearby_hint(_player_world_cell)
	if not status_msg.is_empty(): _lbl_status.text = status_msg
	elif not near_hint.is_empty(): _lbl_status.text = near_hint + "  |  [L] Lore  |  [H] Hideout"
	else: _lbl_status.text = "[WASD] Move  |  [Enter] Interact  |  [F] Fish  |  [L] Lore  |  [H] Hideout"
