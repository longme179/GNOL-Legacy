class_name RiftRunCombat
extends RefCounted
## RiftRunCombat — visual lighting, node lookup & aim helpers for ArchiveRiftRun (P2-T4).


static func cache_nodes(root: Node3D) -> Dictionary:
	return {
		"tiles": root.get_node_or_null("ArenaTiles") as Node3D,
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
	}


static func apply_floor_lighting(nodes: Dictionary, floor_data: Dictionary) -> void:
	var pal: Dictionary = (floor_data.get("biome_def", {}) as Dictionary).get("ambient_palette", {}) as Dictionary
	if pal.is_empty():
		return
	var world_env: WorldEnvironment = nodes.get("world_env", null) as WorldEnvironment
	var dir_light: DirectionalLight3D = nodes.get("dir_light", null) as DirectionalLight3D
	var fill_light: OmniLight3D = nodes.get("fill_light", null) as OmniLight3D
	if world_env != null and world_env.environment != null:
		world_env.environment.background_color = Color.html(str(pal.get("background_color", "#14111A")))
		world_env.environment.ambient_light_color = Color.html(str(pal.get("ambient_color", "#E6D8C8")))
	if dir_light != null:
		dir_light.light_color = Color.html(str(pal.get("directional_color", "#FFEEC8")))
	if fill_light != null:
		fill_light.light_color = Color.html(str(pal.get("fill_color", "#FFD28F")))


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


static func sync_visuals(
	nodes: Dictionary,
	pipe: CombatTurnPipeline,
	enemy_scene: PackedScene,
	enemy_defs: Dictionary,
	enemy_nodes: Dictionary,
	tex_cache: Dictionary,
	mat_cache: Dictionary,
	animate_player: bool
) -> void:
	ArenaSessionBridge.sync_visuals(
		pipe,
		nodes.get("tiles", null) as Node3D,
		nodes.get("actors", null) as Node3D,
		nodes.get("player", null) as Node3D,
		enemy_scene,
		enemy_defs,
		enemy_nodes,
		tex_cache,
		mat_cache,
		nodes.get("telegraph", null) as TelegraphOverlay3D,
		nodes.get("cursor", null) as TacticalCursorController,
		nodes.get("readout", null) as TelegraphReadoutBar,
		nodes.get("tween", null) as CombatTweenDirector,
		animate_player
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
	var floor_data: Dictionary = rift_gen.generate_floor(run_seed, floor_idx)
	clear_enemy_nodes(enemy_nodes)
	var restored: Dictionary = ArenaSessionBridge.apply_snapshot_to_session(ctx, {}, enemy_defs)
	var pipe: CombatTurnPipeline = restored.get("pipe", null) as CombatTurnPipeline
	var floor_cleared: bool = false
	var status_msg: String = ""
	if pipe != null:
		pipe.enemy_defs = enemy_defs
		if tm != null and tm.has_method("sync_equipped_affixes"):
			tm.call("sync_equipped_affixes")
		elif gs != null and gs.has_method("get_equipped_items_array"):
			pipe.set_equipped_items(gs.call("get_equipped_items_array") as Array[ItemInstance])
		if ArenaWaveBuilder.count_living_enemies(pipe.actors) == 0:
			floor_cleared = true
			if not RiftFloorGenerator.is_waypoint_floor(floor_idx):
				status_msg = ArenaSessionBridge.t(ctx, &"RIFT_FLOOR_CLEARED_DESCEND", {"floor": floor_idx, "next_floor": floor_idx + 1})
	apply_floor_lighting(nodes, floor_data)
	sync_visuals(nodes, pipe, enemy_scene, enemy_defs, enemy_nodes, tex_cache, mat_cache, false)
	return {
		"run_seed": run_seed,
		"floor_index": floor_idx,
		"floor_data": floor_data,
		"pipe": pipe,
		"turn": int(restored.get("turn", 0)),
		"move_used": bool(restored.get("move_used", false)),
		"floor_cleared": floor_cleared,
		"status_message": status_msg,
	}
