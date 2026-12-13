class_name RunFlowHelper
extends RefCounted
## RunFlowHelper — deterministic entry-flow, Continue scene resolution & clean run transitions (P4-T5).

const SCENE_MAIN_MENU: String = "res://scenes/main/main_menu.tscn"
const SCENE_OVERWORLD: String = "res://scenes/main/overworld_expedition.tscn"
const SCENE_HIDEOUT: String = "res://scenes/main/personal_hideout.tscn"
const SCENE_RIFT: String = "res://scenes/main/archive_rift_run.tscn"
const SCENE_ARENA: String = "res://scenes/main/phase1_combat_arena.tscn"
const PLAYABLE_SCENES: Array[String] = [SCENE_OVERWORLD, SCENE_HIDEOUT, SCENE_RIFT, SCENE_ARENA]


static func capture_active_scene_path(ctx: Node) -> String:
	if ctx == null or not ctx.is_inside_tree() or ctx.get_tree() == null:
		return ""
	var cur: Node = ctx.get_tree().current_scene
	if cur == null:
		return ""
	var path: String = cur.scene_file_path
	if path.is_empty() or path == SCENE_MAIN_MENU:
		return ""
	return path if PLAYABLE_SCENES.has(path) else ""


static func resolve_continue_scene(snapshot: Dictionary, gs: Node = null) -> String:
	var explicit_path: String = str(snapshot.get("scene_path", ""))
	if PLAYABLE_SCENES.has(explicit_path) and ResourceLoader.exists(explicit_path):
		return explicit_path
	var raw_combat: Variant = snapshot.get("combat_snapshot", {})
	if raw_combat is Dictionary and not (raw_combat as Dictionary).is_empty():
		var origin: String = str((raw_combat as Dictionary).get("origin_scene", ""))
		return SCENE_ARENA if origin == "phase1_combat_arena" else SCENE_RIFT
	var rift_floor: int = int(snapshot.get("rift_floor", gs.get("rift_floor") if gs != null else 1))
	if rift_floor > 1:
		return SCENE_RIFT
	var pending: Variant = snapshot.get("rift_pending_loot", [])
	if pending is Array and not (pending as Array).is_empty():
		return SCENE_RIFT
	var inv: Variant = snapshot.get("inventory_items", [])
	if inv is Array and not (inv as Array).is_empty():
		return SCENE_RIFT
	var eq: Variant = snapshot.get("equipped_gear", {})
	if eq is Dictionary and not (eq as Dictionary).is_empty():
		return SCENE_RIFT
	return SCENE_OVERWORLD


static func make_deterministic_seed(prefix: String = "GNOL-RUN") -> String:
	return "%s-%d" % [prefix, int(Time.get_unix_time_from_system())]


static func prepare_new_expedition(ctx: Node, seed_text: String = "") -> void:
	_prepare_fresh_run(ctx, seed_text if not seed_text.is_empty() else make_deterministic_seed("GNOL-EXP"))
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		ctx.get_tree().call_deferred("change_scene_to_file", SCENE_OVERWORLD)


static func prepare_new_rift(ctx: Node, seed_text: String = "") -> void:
	_prepare_fresh_run(ctx, seed_text if not seed_text.is_empty() else make_deterministic_seed("GNOL-RIFT"))
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		ctx.get_tree().call_deferred("change_scene_to_file", SCENE_RIFT)


static func open_hideout(ctx: Node) -> void:
	ArenaSessionBridge.reset_scene_input_state(ctx)
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		ctx.get_tree().call_deferred("change_scene_to_file", SCENE_HIDEOUT)


static func return_to_main_menu(ctx: Node) -> void:
	ArenaSessionBridge.reset_scene_input_state(ctx)
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		ctx.get_tree().call_deferred("change_scene_to_file", SCENE_MAIN_MENU)


static func continue_saved_run(ctx: Node) -> String:
	var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	var snapshot: Dictionary = {}
	if sm != null:
		snapshot = sm.call("load_latest_snapshot") as Dictionary
		if not snapshot.is_empty():
			sm.call("apply_snapshot", snapshot)
			sm.set("restored_from_disk", true)
	var target: String = resolve_continue_scene(snapshot, gs)
	ArenaSessionBridge.reset_scene_input_state(ctx)
	if ctx != null and ctx.is_inside_tree() and ctx.get_tree() != null:
		ctx.get_tree().call_deferred("change_scene_to_file", target)
	return target


static func _prepare_fresh_run(ctx: Node, use_seed: String) -> void:
	ArenaSessionBridge.reset_scene_input_state(ctx)
	DailyRunSession.clear_active_run()
	var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
	if tm != null and tm.has_method("end_tactical_combat"):
		tm.call("end_tactical_combat")
	var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
	if sm != null and sm.has_method("clear_active_run_autosave"):
		sm.call("clear_active_run_autosave")
	var gs: Node = ArenaSessionBridge.al(ctx, "GameState")
	if gs != null and gs.has_method("reset_run"):
		gs.call("reset_run", use_seed)
