class_name ArchiveRiftRun
extends Node3D
## ArchiveRiftRun — Endless Archive Rift keyboard-only 3D tactical run controller (P2-T4 / v3.1).
var _registry: ResourceRegistry = null
var _rift_gen: RiftFloorGenerator = null
var _loot_gen: LootGenerator = null
var _enemy_scene: PackedScene = null
var _enemy_nodes: Dictionary = {}
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _nodes: Dictionary = {}
var _run_seed: String = RiftFloorGenerator.DEFAULT_RUN_SEED
var _current_floor: int = 1
var _floor_data: Dictionary = {}
var _local_pipe: CombatTurnPipeline = null
var _local_turn: int = 0
var _local_move_used: bool = false
var _aim_skill: StringName = &""
var _aim_cell: Vector2i = Vector2i.ZERO
var _floor_cleared: bool = false
var _run_extracted: bool = false
var _status_message: String = ""
var _next_floor_branch: StringName = &"STANDARD"
var _loot_banner: LootCelebrationBanner = null
func _ready() -> void:
	_registry = ResourceRegistry.new()
	_registry.load_all()
	_rift_gen = RiftFloorGenerator.new(_registry)
	_loot_gen = LootGenerator.new(true)
	_enemy_scene = load("res://scenes/actors/enemy_actor.tscn") as PackedScene
	_nodes = RiftRunCombat.cache_nodes(self)
	_loot_banner = LootCelebrationBanner.ensure_in_scene(self)
	_connect_signals()
	if not InputMap.has_action(&"move_north"): ArenaSessionBridge.register_fallback_input_map(&"STANDARD_WASD")
	ArenaSessionBridge.reset_scene_input_state(self)
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var boot_mode: StringName = RiftRunCombat.detect_boot_mode(self)
	if boot_mode == &"RESTORE_COMBAT": restore_from_snapshot()
	elif boot_mode == &"RESUME_FLOOR":
		_run_seed = str(gs.get("run_seed")) if gs != null else RiftFloorGenerator.DEFAULT_RUN_SEED
		_run_extracted = false
		load_floor(maxi(1, int(gs.get("rift_floor")) if gs != null else 1))
	else:
		start_rift_run(str(gs.get("run_seed")) if gs != null else RiftFloorGenerator.DEFAULT_RUN_SEED, maxi(1, int(gs.get("rift_floor")) if gs != null else 1))
func restore_from_snapshot() -> void:
	var res: Dictionary = RiftRunCombat.restore_snapshot_into_rift(self, _rift_gen, _registry.enemies_by_id, _nodes, _enemy_scene, _enemy_nodes, _tex_cache, _mat_cache)
	_run_seed = str(res.get("run_seed", RiftFloorGenerator.DEFAULT_RUN_SEED))
	_current_floor = maxi(1, int(res.get("floor_index", 1)))
	_floor_data = res.get("floor_data", {}) as Dictionary
	_local_pipe = res.get("pipe", null) as CombatTurnPipeline
	_local_turn = int(res.get("turn", 0))
	_local_move_used = bool(res.get("move_used", false))
	_floor_cleared = bool(res.get("floor_cleared", false))
	_status_message = str(res.get("status_message", ""))
	if get_pipeline() == null: load_floor(_current_floor)
	else:
		if _floor_cleared and RiftFloorGenerator.is_waypoint_floor(_current_floor) and not _run_extracted: open_waypoint_choice()
		_refresh_ui()
func start_rift_run(seed_text: String = "", floor_index: int = 1) -> void:
	_run_seed = seed_text if not seed_text.is_empty() else RiftFloorGenerator.DEFAULT_RUN_SEED
	_run_extracted = false
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	if tm != null and tm.has_method("set_run_active"): tm.call("set_run_active", true)
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null:
		gs.call("reset_run", _run_seed)
		gs.set("rift_floor", maxi(1, floor_index))
	load_floor(maxi(1, floor_index))
func load_floor(floor_index: int) -> void:
	_current_floor = maxi(1, floor_index)
	_floor_cleared = false
	_aim_skill = &""
	_local_turn = 0
	_local_move_used = false
	var gs_f: Node = ArenaSessionBridge.al(self, "GameState")
	_floor_data = _rift_gen.generate_floor(_run_seed, _current_floor, ResonancePrestigeModifier.get_active_heat(gs_f))
	if gs_f != null and gs_f.get("meta_progression") is Dictionary:
		var forced_boss: String = AccessoryRules.consume_pending_boss_summon(gs_f.get("meta_progression") as Dictionary)
		if not forced_boss.is_empty(): BossEncounterRules.inject_biome_boss(_floor_data.get("enemies", []), _floor_data.get("biome_id", &"mossy_guildlands"), _current_floor, _registry.enemies_by_id, forced_boss)
	_local_pipe = _rift_gen.build_combat_pipeline(_floor_data)
	RiftRunCombat.clear_enemy_nodes(_enemy_nodes)
	RiftRunCombat.setup_loaded_floor(self, _local_pipe, _floor_data, _current_floor, _nodes)
	_status_message = ""
	_sync_all_visuals(false)
func complete_current_floor(award_loot: bool = true) -> void:
	if _floor_cleared: return
	_floor_cleared = true
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if award_loot:
		var drop: ItemInstance = _rift_gen.generate_floor_reward(_floor_data, _loot_gen)
		if gs != null:
			gs.call("add_rift_pending_loot", drop); gs.call("add_inventory_item", drop)
			var meta: Dictionary = gs.get("meta_progression") as Dictionary
			if meta != null:
				MetaProgressionState.ensure_defaults(meta)
				if _next_floor_branch == &"ELITE_BOUNTY": meta["archive_shards"] = int(meta.get("archive_shards", 0)) + 12
				elif _next_floor_branch == &"TREASURE_VAULT": meta["guild_gold"] = int(meta.get("guild_gold", 0)) + 35
				var b_lore: Dictionary = GuildLoreCodex.unlock_biome_chronicle(meta, String(_floor_data.get("biome_id", "mossy_guildlands")))
				if bool(b_lore.get("newly_unlocked", false)) and _loot_banner != null:
					_loot_banner.show_loot_drop("Chronicle Unlocked: " + str(b_lore.get("title", "")), "Press [L] in Guild Hall or Overworld to read", &"EPIC", ["[LORE CODEX]"])
		if _loot_banner != null and drop != null:
			var b_tags: Array[String] = ["[FLOOR %d CLEAR]" % _current_floor, "[%s]" % String(drop.rarity)]
			if _next_floor_branch != &"STANDARD": b_tags.append("[%s]" % String(_next_floor_branch))
			_loot_banner.show_loot_drop(TranslationServer.translate(String(drop.name_key)), "Tier %d Gear Secured" % drop.tier, drop.rarity, b_tags)
	var daily_done: Dictionary = RiftRunCombat.on_floor_cleared(self, get_pipeline(), _floor_data, _current_floor)
	if daily_done.is_empty():
		if RiftFloorGenerator.is_waypoint_floor(_current_floor): open_waypoint_choice()
		else: _status_message = ArenaSessionBridge.t(self, &"RIFT_FLOOR_CLEARED_DESCEND", {"floor": _current_floor, "next_floor": _current_floor + 1}) + "  |  Branch: [1] Standard  [2] Treasure Vault (+35g)  [3] Elite Bounty (+12 Shards)"
	_refresh_ui()
func open_waypoint_choice() -> void:
	var rift_hud: RiftRunHud = _nodes.get("rift_hud", null) as RiftRunHud
	if rift_hud == null: return
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	var pending_count: int = (gs.get("rift_pending_loot") as Array).size() if gs != null else 0
	rift_hud.open_waypoint_modal(_current_floor, pending_count, RiftFloorGenerator.compute_loot_tier_for_floor(_current_floor + 1))
func choose_waypoint_option(option_index: int) -> Dictionary:
	if _run_extracted: return {}
	var rift_hud: RiftRunHud = _nodes.get("rift_hud", null) as RiftRunHud
	if rift_hud != null and rift_hud.is_waypoint_open(): rift_hud.close_waypoint_modal()
	return _on_waypoint_choice_confirmed(option_index)
func get_current_floor() -> int: return _current_floor
func get_floor_data() -> Dictionary: return _floor_data
func get_pipeline() -> CombatTurnPipeline:
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	return (tm.get("active_pipeline") as CombatTurnPipeline) if tm != null else _local_pipe
func is_waypoint_prompt_open() -> bool:
	var rh: RiftRunHud = _nodes.get("rift_hud", null) as RiftRunHud
	return rh != null and rh.is_waypoint_open()
func get_selected_waypoint_option() -> int:
	var rh: RiftRunHud = _nodes.get("rift_hud", null) as RiftRunHud
	return rh.get_selected_option() if rh != null else 0
func is_run_extracted() -> bool: return _run_extracted
func is_floor_cleared() -> bool: return _floor_cleared
func _unhandled_input(event: InputEvent) -> void:
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null and bool(gs.call("is_paused")): return
	var rift_hud: RiftRunHud = _nodes.get("rift_hud", null) as RiftRunHud
	if rift_hud != null and rift_hud.is_waypoint_open():
		RiftRunCombat.handle_waypoint_input(self, rift_hud, event); return
	if gs != null and bool(gs.call("has_open_modals")): return
	var tween_dir: CombatTweenDirector = _nodes.get("tween", null) as CombatTweenDirector
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and tween_dir != null and tween_dir.is_animating():
		tween_dir.skip_all()
	var g_res: Dictionary = ArenaSessionBridge.handle_global_actions(self, event, _aim_skill)
	if bool(g_res.get("handled", false)):
		if bool(g_res.get("clear_aim", false)): _aim_skill = &""; _status_message = ""; _refresh_ui()
		ArenaSessionBridge.mark_handled(self); return
	if _floor_cleared and not _run_extracted and not RiftFloorGenerator.is_waypoint_floor(_current_floor) and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_1 or kc == KEY_2 or kc == KEY_3:
			_next_floor_branch = &"STANDARD" if kc == KEY_1 else (&"TREASURE_VAULT" if kc == KEY_2 else &"ELITE_BOUNTY")
			ArenaSessionBridge.mark_handled(self); _descend_to_next_floor(); return
	if _floor_cleared and not _run_extracted and (ArenaSessionBridge.matches_action(event, &"action_confirm") or ArenaSessionBridge.matches_action(event, &"action_wait")):
		ArenaSessionBridge.mark_handled(self)
		if RiftFloorGenerator.is_waypoint_floor(_current_floor): open_waypoint_choice()
		else: _descend_to_next_floor()
		return
	var pipe: CombatTurnPipeline = get_pipeline()
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	if _floor_cleared or _run_extracted or player == null or not player.alive: return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_Q:
		var pres: Dictionary = AccessoryRules.use_first_tactical_potion(gs.get("meta_progression") as Dictionary if gs != null else {}, pipe)
		_status_message = str(pres.get("message", "")); _refresh_ui(); ArenaSessionBridge.mark_handled(self); return
	for sid: StringName in PlayerSkillKit.SKILL_ORDER:
		if ArenaSessionBridge.matches_action(event, sid): _handle_skill_key(sid); ArenaSessionBridge.mark_handled(self); return
	if _aim_skill != &"" and ArenaSessionBridge.matches_action(event, &"action_confirm"):
		_execute_skill_at(_aim_skill, _aim_cell); ArenaSessionBridge.mark_handled(self)
	elif _aim_skill == &"" and ArenaSessionBridge.matches_action(event, &"action_wait"):
		_commit_turn(&"wait", {"facing": player.facing}); ArenaSessionBridge.mark_handled(self)
	else:
		var step: Vector2i = ArenaSessionBridge.read_cardinal_step(self, event)
		if step != Vector2i.ZERO:
			ArenaSessionBridge.mark_handled(self); _handle_cardinal_input(step)
func _on_waypoint_choice_confirmed(option_index: int) -> Dictionary:
	if option_index == 0:
		var res: Dictionary = RiftRunCombat.extract_at_waypoint(self, _current_floor)
		_refresh_ui(); return res
	return _descend_to_next_floor()
func _descend_to_next_floor() -> Dictionary:
	var res: Dictionary = WaypointExtractor.descend_deeper(ArenaSessionBridge.al(self, "GameState"), ArenaSessionBridge.al(self, "SaveManager"), _current_floor)
	load_floor(int(res.get("floor_index", _current_floor + 1))); return res
func _execute_skill_at(skill_id: StringName, target_cell: Vector2i) -> void:
	var pipe: CombatTurnPipeline = get_pipeline()
	if pipe == null or not PlayerSkillKit.can_cast(pipe.grid, pipe.actors, pipe.get_player(), skill_id, target_cell): return
	_aim_skill = &""; _commit_turn(&"skill", PlayerSkillKit.build_pipeline_action(skill_id, target_cell, Vector2i.ZERO))
func _handle_skill_key(skill_id: StringName) -> void:
	if _aim_skill == skill_id: _execute_skill_at(_aim_skill, _aim_cell); return
	var pipe: CombatTurnPipeline = get_pipeline()
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	if pipe == null or player == null: return
	_aim_skill = skill_id
	var tc: TacticalCursorController = _nodes.get("cursor", null) as TacticalCursorController
	_aim_cell = ArenaCombatHud.pick_initial_aim_cell(pipe, player, skill_id, tc.get_focused_actor_id() if tc != null else &"")
	_refresh_ui()
func _handle_cardinal_input(step: Vector2i) -> void:
	var pipe: CombatTurnPipeline = get_pipeline()
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	if pipe == null or player == null: return
	if _aim_skill != &"":
		_aim_cell = RiftRunCombat.step_aim_cell(pipe, _aim_skill, _aim_cell, step); _refresh_ui(); return
	var dest: Vector2i = player.cell + step
	var tile: TileState = pipe.grid.get_tile(dest) if pipe.grid.in_bounds(dest) else null
	var occ: StringName = pipe.grid.get_occupant(dest) if pipe.grid.in_bounds(dest) else &""
	if tile == null or not tile.is_walkable(player.is_flying()) or (occ != &"" and occ != player.actor_id):
		player.facing = step; _status_message = "Path blocked — aim a Skill [1-6] or press [Space] to Wait."; _refresh_ui(); return
	_status_message = ""
	_commit_turn(&"move", {"to_cell": dest, "facing": step})
	_refresh_ui()
func _commit_turn(action_type: StringName, payload: Dictionary) -> void:
	var tm: Node = ArenaSessionBridge.al(self, "TurnManager")
	if tm != null: tm.call("commit_player_turn", action_type, payload); return
	var res: Dictionary = ArenaSessionBridge.commit_local_turn(get_pipeline(), _local_turn, _local_move_used, action_type, payload)
	_local_turn = int(res["turn"]); _local_move_used = bool(res["move_used"])
	if bool(res.get("resolved", false)): _on_combat_turn_resolved(res.get("report", {}) as Dictionary)
	else: _refresh_ui()
func _exit_tree() -> void:
	var bus: Node = ArenaSessionBridge.al(self, "EventBus")
	if bus != null:
		if bus.is_connected("combat_turn_resolved", _on_combat_turn_resolved): bus.disconnect("combat_turn_resolved", _on_combat_turn_resolved)
		if bus.is_connected("actor_moved", _on_actor_moved): bus.disconnect("actor_moved", _on_actor_moved)
func _on_combat_turn_resolved(report: Dictionary) -> void:
	if not is_inside_tree(): return
	var pipe: CombatTurnPipeline = get_pipeline()
	var outcome: String = RiftRunCombat.on_turn_resolved(self, pipe, report)
	if outcome != "DEFEATED" and not _floor_cleared and pipe != null and ArenaWaveBuilder.count_living_enemies(pipe.actors) == 0: complete_current_floor(true)
	_sync_all_visuals(true)
func _on_actor_moved(actor_id: StringName, from_cell: Vector2i, to_cell: Vector2i, _facing: Vector2i) -> void:
	if not is_inside_tree(): return
	var player_node: Node3D = _nodes.get("player", null) as Node3D
	var tween_dir: CombatTweenDirector = _nodes.get("tween", null) as CombatTweenDirector
	if actor_id == &"player" and player_node != null and tween_dir != null:
		tween_dir.play_hop(player_node, GridCoords.cell_to_world(from_cell), GridCoords.cell_to_world(to_cell))
	_refresh_ui()
func _sync_all_visuals(animate_player: bool) -> void:
	RiftRunCombat.sync_visuals(_nodes, get_pipeline(), _enemy_scene, _registry.enemies_by_id, _enemy_nodes, _tex_cache, _mat_cache, animate_player); _refresh_ui()
func _refresh_ui() -> void:
	RiftRunCombat.refresh_ui(self, _nodes, get_pipeline(), _aim_skill, _aim_cell, _status_message, ArenaSessionBridge.is_move_used(self, _local_move_used), _floor_data)
func _connect_signals() -> void:
	var rift_hud: RiftRunHud = _nodes.get("rift_hud", null) as RiftRunHud
	if rift_hud != null: rift_hud.waypoint_choice_confirmed.connect(_on_waypoint_choice_confirmed)
	var bus: Node = ArenaSessionBridge.al(self, "EventBus")
	if bus != null: bus.connect("combat_turn_resolved", _on_combat_turn_resolved); bus.connect("actor_moved", _on_actor_moved)
