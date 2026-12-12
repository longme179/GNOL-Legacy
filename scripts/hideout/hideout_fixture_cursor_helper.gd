class_name HideoutFixtureCursorHelper
extends RefCounted
## HideoutFixtureCursorHelper — bridges HideoutBuildCursor actions to HideoutFixtureOps (P3-T4).


static func rotate_on_fixture(cursor: HideoutBuildCursor) -> bool:
	if not cursor.held_instance_id.is_empty() or not cursor.held_fixture_id.is_empty() or cursor.grid_manager == null:
		return false
	var fix: Dictionary = HideoutFixtureOps.find_fixture_at(cursor.grid_manager, cursor.cursor_cell)
	if fix.is_empty():
		return false
	var next_rot: int = (int((fix["entry"] as Dictionary).get("rot", 0)) + 90) % 360
	HideoutFixtureOps.move_or_rotate_fixture(cursor.grid_manager, str(fix["id"]), cursor.cursor_cell, next_rot)
	cursor.cursor_rot = next_rot
	cursor.status_key = &"HIDEOUT_STATUS_ROTATED"
	cursor.status_params = {"rot": cursor.cursor_rot}
	cursor.layout_changed.emit()
	cursor.cursor_updated.emit()
	return true


static func confirm_held_fixture(cursor: HideoutBuildCursor) -> bool:
	if cursor.held_fixture_id.is_empty():
		return false
	var mvf: Dictionary = HideoutFixtureOps.move_or_rotate_fixture(cursor.grid_manager, cursor.held_fixture_id, cursor.cursor_cell, cursor.cursor_rot)
	if bool(mvf.get("ok", false)):
		cursor.held_fixture_id = ""
		cursor.status_key = &"HIDEOUT_STATUS_MOVED"
		cursor.status_params = {"name": HideoutPropBuilder.t(cursor, &"FURNITURE_RELIC_PEDESTAL_NAME"), "x": cursor.cursor_cell.x, "z": cursor.cursor_cell.y, "rot": cursor.cursor_rot}
		cursor.layout_changed.emit()
		cursor.cursor_updated.emit()
		return true
	cursor.status_key = mvf.get("reason_key", &"HIDEOUT_ERR_SOLID_OVERLAP") as StringName
	cursor.status_params = {}
	cursor.cursor_updated.emit()
	return false


static func try_pickup_fixture(cursor: HideoutBuildCursor) -> bool:
	var fix: Dictionary = HideoutFixtureOps.find_fixture_at(cursor.grid_manager, cursor.cursor_cell)
	if fix.is_empty():
		return false
	cursor.held_fixture_id = str(fix["id"])
	cursor.cursor_rot = int((fix["entry"] as Dictionary).get("rot", 0))
	cursor.status_key = &"HIDEOUT_STATUS_PICKED_UP"
	cursor.status_params = {"name": HideoutPropBuilder.t(cursor, StringName(str((fix["entry"] as Dictionary).get("name_key", ""))))}
	cursor.cursor_updated.emit()
	return true


static func try_stow_fixture(cursor: HideoutBuildCursor) -> bool:
	var res: Dictionary = HideoutFixtureOps.stow_fixture_by_id(cursor.grid_manager, cursor.held_fixture_id) if not cursor.held_fixture_id.is_empty() else HideoutFixtureOps.stow_fixture_at(cursor.grid_manager, cursor.cursor_cell)
	if not bool(res.get("ok", false)):
		return false
	cursor.held_fixture_id = ""
	cursor.status_key = &"HIDEOUT_STATUS_FIXTURE_STOWED"
	cursor.status_params = {"name": HideoutPropBuilder.t(cursor, StringName(str((res["removed"] as Dictionary).get("name_key", ""))))}
	cursor.layout_changed.emit()
	cursor.cursor_updated.emit()
	return true


static func run_fixture_op(cursor: HideoutBuildCursor, op: String) -> void:
	if cursor.grid_manager == null:
		return
	var gs: Node = HideoutPropBuilder.al(cursor, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	var res: Dictionary = HideoutFixtureOps.cycle_fixture_at(cursor.grid_manager, cursor.cursor_cell, meta) if op == "cycle" else (HideoutFixtureOps.place_pedestal(cursor.grid_manager, cursor.cursor_cell, cursor.cursor_rot, meta) if op == "pedestal" else HideoutFixtureOps.place_mannequin(cursor.grid_manager, cursor.cursor_cell, cursor.cursor_rot, meta))
	if bool(res.get("ok", false)):
		cursor.status_key = res.get("reason_key", &"HIDEOUT_STATUS_FIXTURE_CYCLED") as StringName
		cursor.status_params = res.get("params", {}) as Dictionary if res.has("params") else {"name": HideoutPropBuilder.t(cursor, StringName(str(res.get("name_key", "FURNITURE_RELIC_PEDESTAL_NAME"))))}
		cursor.layout_changed.emit()
	else:
		cursor.status_key = res.get("reason_key", &"HIDEOUT_ERR_SOLID_OVERLAP") as StringName
		cursor.status_params = res.get("params", {}) as Dictionary
	cursor.cursor_updated.emit()
