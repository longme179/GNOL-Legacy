class_name ArenaSessionBridge
extends RefCounted
## ArenaSessionBridge — safe autoload bridge, visual sync & standalone SceneTree test fallback (P1-T6).


static func al(ctx: Node, node_name: String) -> Node:
	return ctx.get_node_or_null("/root/" + node_name) if ctx != null and ctx.is_inside_tree() else null


static func t(ctx: Node, key: StringName, params: Dictionary = {}) -> String:
	var helper: Node = al(ctx, "TranslationHelper")
	if helper != null and helper.has_method("t"):
		return str(helper.call("t", key, params))
	var raw: String = TranslationServer.translate(key)
	return raw if params.is_empty() else raw.format(params)


static func get_turn(ctx: Node, local_turn: int) -> int:
	var gs: Node = al(ctx, "GameState")
	return int(gs.get("current_turn")) if gs != null else local_turn


static func is_move_used(ctx: Node, local_move_used: bool) -> bool:
	var tm: Node = al(ctx, "TurnManager")
	return bool(tm.get("move_used_this_turn")) if tm != null else local_move_used


static func export_snapshot(ctx: Node, pipe: CombatTurnPipeline, local_turn: int, local_move_used: bool = false) -> Dictionary:
	var sm: Node = al(ctx, "SaveManager")
	if sm != null:
		return sm.call("build_snapshot") as Dictionary
	if pipe == null:
		return {}
	return {"schema_version": 1, "save_format": 1, "current_turn": local_turn, "move_used_this_turn": local_move_used, "mode": "TACTICAL_COMBAT", "combat_snapshot": pipe.to_dict()}


static func matches_action(event: InputEvent, action_name: StringName) -> bool:
	return InputMap.has_action(action_name) and event.is_action_pressed(action_name, false)


static func read_cardinal_step(ctx: Node, event: InputEvent) -> Vector2i:
	var im: Node = al(ctx, "InputManager")
	if im != null and im.has_method("get_cardinal_step_from_event"):
		return im.call("get_cardinal_step_from_event", event) as Vector2i
	for act: StringName in [&"move_north", &"move_south", &"move_west", &"move_east"]:
		if matches_action(event, act):
			match act:
				&"move_north": return GridCoords.DIR_NORTH
				&"move_south": return GridCoords.DIR_SOUTH
				&"move_west": return GridCoords.DIR_WEST
				&"move_east": return GridCoords.DIR_EAST
	return Vector2i.ZERO


static func reset_scene_input_state(ctx: Node) -> void:
	var tm: Node = al(ctx, "TurnManager")
	if tm != null and tm.has_method("set_paused"): tm.call("set_paused", false)
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		ctx.get_tree().paused = false
		for node: Node in ctx.get_tree().get_nodes_in_group(&"gnol_modals"):
			if node.has_method("close_waypoint_modal") and node.has_method("is_waypoint_open") and bool(node.call("is_waypoint_open")):
				node.call("close_waypoint_modal")
			elif node.has_method("close_modal") and bool(node.get("visible")):
				node.call("close_modal")
	var gs: Node = al(ctx, "GameState")
	if gs != null and gs.has_method("clear_modal_stack"): gs.call("clear_modal_stack")


static func get_combat_origin(gs: Node, tm: Node) -> StringName:
	if tm != null:
		var pipe: CombatTurnPipeline = tm.get("active_pipeline") as CombatTurnPipeline
		if pipe != null and pipe.origin_scene != &"":
			return pipe.origin_scene
	if gs != null:
		var snap: Variant = gs.get("combat_snapshot")
		if snap is Dictionary:
			return StringName(str((snap as Dictionary).get("origin_scene", "")))
	return &""


static func reset_combat_session(gs: Node, tm: Node, sm: Node) -> void:
	if tm != null and tm.has_method("end_tactical_combat"): tm.call("end_tactical_combat")
	if sm != null: sm.set("restored_from_disk", false)
	if gs != null and gs.has_method("reset_run"): gs.call("reset_run")


static func prepare_fresh_combat_scene(ctx: Node) -> void:
	reset_scene_input_state(ctx)
	var tm: Node = al(ctx, "TurnManager")
	var gs: Node = al(ctx, "GameState")
	var sm: Node = al(ctx, "SaveManager")
	var had_daily: bool = not DailyRunSession.export_snapshot_state().is_empty()
	DailyRunSession.clear_active_run()
	var was_ended: bool = tm != null and bool(tm.get("run_ended"))
	var has_rift: bool = gs != null and (int(gs.get("rift_floor")) > 1 or not (gs.get("rift_pending_loot") as Array).is_empty())
	var origin: StringName = get_combat_origin(gs, tm)
	var foreign_origin: bool = origin != &"" and origin != &"phase1_combat_arena"
	if was_ended or had_daily or has_rift or foreign_origin:
		reset_combat_session(gs, tm, sm)
	if ctx is Node3D:
		var ctx3d: Node3D = ctx as Node3D
		BiomeLightingDirector.ensure_dust_motes(ctx3d, Vector3(5.5, 1.4, 5.5))
		BiomeLightingDirector.apply_preset(ctx3d, &"arena_tactical")
		CombatVfxPool.ensure_in_scene(ctx3d, ctx3d.get_node_or_null("ArenaTiles") as Node3D)


static func mark_handled(ctx: Node) -> void:
	if ctx != null and ctx.is_inside_tree() and ctx.get_viewport() != null:
		ctx.get_viewport().set_input_as_handled()


static func handle_global_actions(ctx: Node, event: InputEvent, aim_skill: StringName) -> Dictionary:
	var tm: Node = al(ctx, "TurnManager")
	var gs: Node = al(ctx, "GameState")
	var im: Node = al(ctx, "InputManager")
	var sm: Node = al(ctx, "SaveManager")
	if matches_action(event, &"action_pause"):
		if aim_skill != &"":
			return {"handled": true, "clear_aim": true}
		if tm != null:
			tm.call("toggle_pause")
	elif matches_action(event, &"action_cycle_dye") and gs != null:
		gs.call("cycle_dye_palette")
	elif matches_action(event, &"action_toggle_preset"):
		if im != null:
			im.call("toggle_preset")
		else:
			var next_preset: StringName = &"VIM_HJKL" if (InputMap.has_action(&"move_west") and not InputMap.action_has_event(&"move_west", _key_ev(KEY_A))) else &"STANDARD_WASD"
			register_fallback_input_map(next_preset)
	elif matches_action(event, &"action_quick_save") and sm != null:
		sm.call("autosave_turn_snapshot")
	else:
		return {"handled": false, "clear_aim": false}
	return {"handled": true, "clear_aim": false}


static func _key_ev(kc: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	return ev


static func register_fallback_input_map(preset_id: StringName = &"STANDARD_WASD") -> void:
	var vim: bool = preset_id == &"VIM_HJKL"
	var bindings: Dictionary = {
		&"move_north": [KEY_K, KEY_UP] if vim else [KEY_W, KEY_UP],
		&"move_south": [KEY_J, KEY_DOWN] if vim else [KEY_S, KEY_DOWN],
		&"move_west": [KEY_H, KEY_LEFT] if vim else [KEY_A, KEY_LEFT],
		&"move_east": [KEY_L, KEY_RIGHT] if vim else [KEY_D, KEY_RIGHT],
		&"action_confirm": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE],
		&"action_wait": [KEY_SPACE, KEY_PERIOD],
		&"action_pause": [KEY_ESCAPE],
		&"action_toggle_mute": [KEY_M],
		&"action_cycle_dye": [KEY_F2],
		&"action_toggle_preset": [KEY_F3],
		&"action_quick_save": [KEY_F5],
		&"action_photo_mode": [KEY_F12],
		&"target_next": [KEY_TAB],
		&"action_prestige": [KEY_P],
	}
	for i: int in range(6):
		var keys: Array[int] = [KEY_1 + i]
		if not vim and i < 3:
			keys.append([KEY_J, KEY_K, KEY_L][i])
		bindings[StringName("skill_%d" % (i + 1))] = keys
	for act: StringName in bindings.keys():
		if InputMap.has_action(act):
			InputMap.action_erase_events(act)
		else:
			InputMap.add_action(act, 0.5)
		for kc: int in bindings[act]:
			InputMap.action_add_event(act, _key_ev(kc as Key))


static func sync_visuals(
	pipe: CombatTurnPipeline,
	tiles_root: Node3D,
	actors_root: Node3D,
	player_actor: Node3D,
	enemy_scene: PackedScene,
	enemy_defs: Dictionary,
	enemy_nodes: Dictionary,
	tex_cache: Dictionary,
	mat_cache: Dictionary,
	telegraph_overlay: TelegraphOverlay3D,
	tactical_cursor: TacticalCursorController,
	readout_bar: TelegraphReadoutBar,
	tween_director: CombatTweenDirector,
	animate_player: bool
) -> void:
	if pipe == null:
		return
	ArenaWaveBuilder.sync_grid_visuals(tiles_root, pipe.grid, tex_cache, mat_cache)
	if tiles_root != null and tiles_root.get_parent() is Node3D:
		CombatVfxPool.ensure_in_scene(tiles_root.get_parent() as Node3D, tiles_root)
	if enemy_scene != null:
		ArenaWaveBuilder.sync_enemy_nodes(actors_root, enemy_scene, pipe.actors, pipe.locked_intents, enemy_nodes)
	var player: CombatActorState = pipe.get_player()
	if player_actor != null and player != null:
		var target_pos: Vector3 = GridCoords.cell_to_world(player.cell)
		if not animate_player or tween_director == null:
			player_actor.position = target_pos
		elif player_actor.position.distance_to(target_pos) > 0.05:
			tween_director.play_slide(player_actor, player_actor.position, target_pos)
	if telegraph_overlay != null:
		telegraph_overlay.render_telegraphs(pipe.grid, pipe.actors, pipe.locked_intents)
	if tactical_cursor != null:
		tactical_cursor.bind_context(pipe.grid, pipe.actors, pipe.locked_intents, enemy_defs, telegraph_overlay, readout_bar)


static func apply_snapshot_to_session(ctx: Node, snapshot_dict: Dictionary, enemy_defs: Dictionary) -> Dictionary:
	var tm: Node = al(ctx, "TurnManager")
	var gs: Node = al(ctx, "GameState")
	var sm: Node = al(ctx, "SaveManager")
	if not snapshot_dict.is_empty():
		if sm != null:
			sm.call("apply_snapshot", snapshot_dict)
		else:
			var csnap: Variant = snapshot_dict.get("combat_snapshot", snapshot_dict)
			if csnap is Dictionary:
				var p: CombatTurnPipeline = CombatTurnPipeline.from_dict(csnap as Dictionary, enemy_defs)
				return {"pipe": p, "turn": maxi(0, int(snapshot_dict.get("current_turn", p.last_turn_index))), "move_used": bool(snapshot_dict.get("move_used_this_turn", false))}
	if tm != null:
		if tm.get("active_pipeline") == null and gs != null and not (gs.get("combat_snapshot") as Dictionary).is_empty():
			tm.call("restore_from_game_state", enemy_defs)
		return {"pipe": tm.get("active_pipeline"), "turn": get_turn(ctx, 0), "move_used": bool(tm.get("move_used_this_turn"))}
	return {"pipe": null, "turn": 0, "move_used": false}


static func commit_local_turn(pipe: CombatTurnPipeline, local_turn: int, local_move_used: bool, action_type: StringName, payload: Dictionary) -> Dictionary:
	if pipe == null:
		return {"turn": local_turn, "move_used": local_move_used, "resolved": false}
	if action_type == &"move" and not bool(payload.get("commit_full_turn", false)):
		var moved: bool = not local_move_used and pipe.apply_player_free_move(payload)
		return {"turn": local_turn, "move_used": local_move_used or moved, "resolved": false}
	var action_dict: Dictionary = payload.duplicate(true)
	action_dict["type"] = String(action_type)
	var report: Dictionary = pipe.execute_turn(local_turn + 1, action_dict)
	return {"turn": local_turn + 1, "move_used": false, "resolved": true, "report": report}
