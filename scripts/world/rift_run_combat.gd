class_name RiftRunCombat
extends RefCounted
## RiftRunCombat — visual lighting, node lookup, aim & Daily Run hooks for ArchiveRiftRun (P2-T4/P3-T5).

static var _prev_hp_by_pipe: Dictionary = {}


static func setup_loaded_floor(ctx: Node3D, pipe: CombatTurnPipeline, floor_data: Dictionary, floor_index: int, nodes: Dictionary) -> void:
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	if gs != null:
		gs.set("rift_floor", floor_index)
		gs.set("rift_max_floor_reached", maxi(floor_index, int(gs.get("rift_max_floor_reached"))))
	DailyRunSession.attach_to_floor_pipeline(gs, pipe, floor_index)
	if pipe != null: pipe.origin_scene = &"archive_rift_run"
	var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
	if tm != null:
		tm.call("start_tactical_combat", pipe, &"archive_rift_run")
	elif gs != null and gs.has_method("get_equipped_items_array"):
		pipe.set_equipped_items(gs.call("get_equipped_items_array") as Array[ItemInstance])
	record_player_hp(pipe)
	apply_floor_lighting(nodes, floor_data)
	var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
	if sm != null and ctx != null and ctx.is_inside_tree() and sm.has_method("autosave_turn_snapshot"):
		sm.call("autosave_turn_snapshot")


static func extract_at_waypoint(ctx: Node, floor_index: int) -> Dictionary:
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var res: Dictionary = WaypointExtractor.extract_and_bank(gs, ArenaSessionBridge.al(ctx, "SaveManager"), floor_index)
	var extracted: bool = bool(res.get("ok", false))
	ctx.set("_run_extracted", extracted)
	if extracted and DailyRunSession.is_active_for_run(gs):
		res["daily_summary"] = DailyRunSession.finish_and_submit(ctx, "RETIRED")
	ctx.set("_status_message", ArenaSessionBridge.t(ctx, &"WAYPOINT_EXTRACTED_STATUS", {"floor": floor_index, "banked": int(res.get("banked_count", 0)), "total": int(res.get("total_banked", 0))}))
	return res


static func record_player_hp(pipe: CombatTurnPipeline) -> void:
	if pipe == null:
		return
	var player: CombatActorState = pipe.get_player()
	_prev_hp_by_pipe[pipe.get_instance_id()] = player.hp if (player != null and player.alive) else 0


static func on_turn_resolved(ctx: Node, pipe: CombatTurnPipeline, report: Dictionary) -> String:
	if pipe == null:
		return ""
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var pid_key: int = pipe.get_instance_id()
	var prev_hp: int = int(_prev_hp_by_pipe.get(pid_key, -1))
	DailyRunSession.record_turn(gs, pipe, report, prev_hp)
	record_player_hp(pipe)
	var player: CombatActorState = pipe.get_player()
	if player == null or not player.alive:
		if DailyRunSession.is_active_for_run(gs):
			var summary: Dictionary = DailyRunSession.finish_and_submit(ctx, "DEFEATED")
			ctx.set("_run_extracted", true)
			ctx.set("_status_message", ArenaSessionBridge.t(ctx, &"DAILY_RUN_DEFEAT_BANNER", {"score": int(summary.get("score", 0)), "floors": int(summary.get("floors_cleared", 0)), "turns": int(summary.get("total_turns", 0))}))
		else:
			_end_non_daily_defeat(ctx)
		return "DEFEATED"
	return ""


static func _end_non_daily_defeat(ctx: Node) -> void:
	ctx.set("_run_extracted", true)
	var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
	if tm != null:
		if tm.has_method("mark_run_ended"): tm.call("mark_run_ended")
		if tm.has_method("suppress_next_autosave") and bool(tm.call("is_resolving_turn")): tm.call("suppress_next_autosave")
	var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
	if sm != null and sm.has_method("clear_active_run_autosave"): sm.call("clear_active_run_autosave")


static func on_floor_cleared(ctx: Node, pipe: CombatTurnPipeline, floor_data: Dictionary, floor_index: int) -> Dictionary:
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var bus: Node = ArenaSessionBridge.al(ctx, "EventBus")
	if bus != null:
		bus.emit_signal("biome_floor_cleared", StringName(str(floor_data.get("biome_id", "mossy_guildlands"))), floor_index)
	ResonancePrestigeModifier.on_rift_floor_cleared(gs, ArenaSessionBridge.al(ctx, "SaveManager"), bus, ArenaSessionBridge.al(ctx, "TranslationHelper"), int(floor_data.get("prestige_heat", 0)), floor_index)
	if gs != null and gs.get("meta_progression") is Dictionary:
		HideoutFarmSystem.advance_all_plots(gs.get("meta_progression") as Dictionary, 1)
		AccessoryRules.apply_floor_clear_accessory_bonuses(gs.get("meta_progression") as Dictionary, pipe.get_player() if pipe != null else null)
	var special_drops: Array[Dictionary] = BossEncounterRules.resolve_floor_special_drops(gs, pipe, floor_data, floor_index)
	if not special_drops.is_empty():
		var banner: LootCelebrationBanner = LootCelebrationBanner.ensure_in_scene(ctx)
		if banner != null:
			banner.show_special_drops(special_drops, floor_index)
	if not DailyRunSession.is_active_for_run(gs):
		return {}
	DailyRunSession.record_floor_cleared(gs, pipe, floor_index)
	if DailyRunSession.is_daily_target_reached(gs, floor_index):
		var summary: Dictionary = DailyRunSession.finish_and_submit(ctx, "VICTORY")
		ctx.set("_run_extracted", true)
		ctx.set("_status_message", ArenaSessionBridge.t(ctx, &"DAILY_RUN_VICTORY_BANNER", {"score": int(summary.get("score", 0)), "floors": int(summary.get("floors_cleared", 0)), "target": int(summary.get("target_floors", 5)), "turns": int(summary.get("total_turns", 0)), "kills": int(summary.get("environmental_kills", 0))}))
		return summary
	return {}


static func cache_nodes(root: Node3D) -> Dictionary:
	var tiles_node: Node3D = root.get_node_or_null("ArenaTiles") as Node3D
	return {
		"tiles": tiles_node,
		"actors": root.get_node_or_null("ArenaActors") as Node3D,
		"player": root.get_node_or_null("PlayerActor") as Node3D,
		"telegraph": root.get_node_or_null("TelegraphOverlay3D") as TelegraphOverlay3D,
		"cursor": root.get_node_or_null("TacticalCursorController") as TacticalCursorController,
		"tween": root.get_node_or_null("CombatTweenDirector") as CombatTweenDirector,
		"combat_hud": root.get_node_or_null("ArenaCombatHUD") as ArenaCombatHud,
		"readout": root.get_node_or_null("ArenaCombatHUD/TelegraphReadoutBar") as TelegraphReadoutBar,
		"hud": root.get_node_or_null("HUDOverlay"),
		"rift_hud": root.get_node_or_null("RiftRunHud") as RiftRunHud,
		"world_env": root.get_node_or_null("WorldEnvironment") as WorldEnvironment,
		"dir_light": root.get_node_or_null("DirectionalLight3D") as DirectionalLight3D,
		"fill_light": root.get_node_or_null("HearthFillLight") as OmniLight3D,
		"dust_motes": BiomeLightingDirector.ensure_dust_motes(root, Vector3(5.5, 1.4, 5.5)),
		"vfx_pool": CombatVfxPool.ensure_in_scene(root, tiles_node),
	}


static func apply_floor_lighting(nodes: Dictionary, floor_data: Dictionary) -> void:
	BiomeLightingDirector.apply_biome_palette(
		nodes.get("world_env", null) as WorldEnvironment,
		nodes.get("dir_light", null) as DirectionalLight3D,
		nodes.get("fill_light", null) as OmniLight3D,
		floor_data.get("biome_def", {}) as Dictionary,
		nodes.get("dust_motes", null) as Node
	)


static func clear_enemy_nodes(enemy_nodes: Dictionary) -> void:
	for k: Variant in enemy_nodes.keys():
		var n: Node = enemy_nodes[k] as Node
		if n != null and is_instance_valid(n):
			n.queue_free()
	enemy_nodes.clear()


static func step_aim_cell(pipe: CombatTurnPipeline, aim_skill: StringName, aim_cell: Vector2i, step: Vector2i) -> Vector2i:
	var player: CombatActorState = pipe.get_player() if pipe != null else null
	if pipe == null or player == null:
		return aim_cell
	var cand: Vector2i = aim_cell + step
	var max_r: int = int(PlayerSkillKit.get_skill_def(aim_skill).get("range", 1))
	if pipe.grid.in_bounds(cand) and GridCoords.manhattan_distance(player.cell, cand) <= max_r:
		return cand
	return aim_cell


static func handle_waypoint_input(ctx: Node, rift_hud: RiftRunHud, event: InputEvent) -> void:
	if ArenaSessionBridge.matches_action(event, &"action_confirm") or ArenaSessionBridge.matches_action(event, &"action_wait"):
		rift_hud.confirm_selection()
		ArenaSessionBridge.mark_handled(ctx)
		return
	var step: Vector2i = ArenaSessionBridge.read_cardinal_step(ctx, event)
	if step.y != 0 or step.x != 0:
		rift_hud.step_selection(1 if (step.y > 0 or step.x > 0) else -1)
		ArenaSessionBridge.mark_handled(ctx)


static func sync_visuals(nodes: Dictionary, pipe: CombatTurnPipeline, enemy_scene: PackedScene, enemy_defs: Dictionary, enemy_nodes: Dictionary, tex_cache: Dictionary, mat_cache: Dictionary, animate_player: bool) -> void:
	ArenaSessionBridge.sync_visuals(
		pipe, nodes.get("tiles", null) as Node3D, nodes.get("actors", null) as Node3D, nodes.get("player", null) as Node3D,
		enemy_scene, enemy_defs, enemy_nodes, tex_cache, mat_cache,
		nodes.get("telegraph", null) as TelegraphOverlay3D, nodes.get("cursor", null) as TacticalCursorController,
		nodes.get("readout", null) as TelegraphReadoutBar, nodes.get("tween", null) as CombatTweenDirector, animate_player
	)


static func refresh_ui(
	ctx: Node,
	nodes: Dictionary,
	pipe: CombatTurnPipeline,
	aim_skill: StringName,
	aim_cell: Vector2i,
	status_message: String,
	move_used: bool,
	floor_data: Dictionary
) -> void:
	var combat_hud: ArenaCombatHud = nodes.get("combat_hud", null) as ArenaCombatHud
	if combat_hud != null:
		combat_hud.update_aim_cursor(ctx, pipe, aim_skill, aim_cell)
		combat_hud.refresh(pipe, aim_skill, aim_cell, status_message, move_used)
	var hud: Node = nodes.get("hud", null) as Node
	if hud != null and hud.has_method("refresh_all"):
		hud.call("refresh_all")
	var rift_hud: RiftRunHud = nodes.get("rift_hud", null) as RiftRunHud
	if rift_hud != null:
		var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
		var pending: int = (gs.get("rift_pending_loot") as Array).size() if gs != null else 0
		rift_hud.refresh_banner(floor_data, pending, WaypointExtractor.get_banked_count(gs), status_message)


static func detect_boot_mode(ctx: Node3D) -> StringName:
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
	var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
	var origin: StringName = ArenaSessionBridge.get_combat_origin(gs, tm)
	if origin != &"" and origin != &"archive_rift_run":
		ArenaSessionBridge.reset_combat_session(gs, tm, sm)
		return &"NEW_RUN"
	if tm != null and bool(tm.get("run_ended")):
		return &"NEW_RUN"
	var has_snap: bool = gs != null and not (gs.get("combat_snapshot") as Dictionary).is_empty()
	if has_snap and ((tm != null and tm.get("active_pipeline") != null) or int(gs.get("current_mode")) == 1):
		return &"RESTORE_COMBAT"
	if (sm != null and bool(sm.get("restored_from_disk"))) or (gs != null and (not (gs.get("equipped_gear") as Dictionary).is_empty() or not (gs.get("inventory_items") as Array).is_empty())):
		return &"RESUME_FLOOR"
	return &"NEW_RUN"


static func restore_snapshot_into_rift(
	ctx: Node3D,
	rift_gen: RiftFloorGenerator,
	enemy_defs: Dictionary,
	nodes: Dictionary,
	enemy_scene: PackedScene,
	enemy_nodes: Dictionary,
	tex_cache: Dictionary,
	mat_cache: Dictionary
) -> Dictionary:
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
	var run_seed: String = str(gs.get("run_seed")) if gs != null else RiftFloorGenerator.DEFAULT_RUN_SEED
	var floor_idx: int = maxi(1, int(gs.get("rift_floor")) if gs != null else 1)
	var floor_data: Dictionary = rift_gen.generate_floor(run_seed, floor_idx, ResonancePrestigeModifier.get_active_heat(gs))
	clear_enemy_nodes(enemy_nodes)
	var restored: Dictionary = ArenaSessionBridge.apply_snapshot_to_session(ctx, {}, enemy_defs)
	var pipe: CombatTurnPipeline = restored.get("pipe", null) as CombatTurnPipeline
	var floor_cleared: bool = false
	var status_msg: String = ""
	if pipe != null:
		pipe.enemy_defs = enemy_defs
		floor_data["prestige_heat"] = pipe.prestige_heat
		if tm != null and tm.has_method("sync_equipped_affixes"):
			tm.call("sync_equipped_affixes")
		elif gs != null and gs.has_method("get_equipped_items_array"):
			pipe.set_equipped_items(gs.call("get_equipped_items_array") as Array[ItemInstance])
		if ArenaWaveBuilder.count_living_enemies(pipe.actors) == 0:
			floor_cleared = true
			if not RiftFloorGenerator.is_waypoint_floor(floor_idx):
				status_msg = ArenaSessionBridge.t(ctx, &"RIFT_FLOOR_CLEARED_DESCEND", {"floor": floor_idx, "next_floor": floor_idx + 1})
	record_player_hp(pipe)
	apply_floor_lighting(nodes, floor_data)
	sync_visuals(nodes, pipe, enemy_scene, enemy_defs, enemy_nodes, tex_cache, mat_cache, false)
	return {"run_seed": run_seed, "floor_index": floor_idx, "floor_data": floor_data, "pipe": pipe, "turn": int(restored.get("turn", 0)), "move_used": bool(restored.get("move_used", false)), "floor_cleared": floor_cleared, "status_message": status_msg}
