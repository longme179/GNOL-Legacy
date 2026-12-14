class_name HideoutBuildCursor
extends Node3D
## HideoutBuildCursor — 3D teal/amber footprint preview & keyboard build controller (P3-T3).

signal layout_changed()
signal cursor_updated()
signal build_exit_requested()

const MODE_HIDEOUT_BUILD: int = 2
const TEAL_VALID: Color = Color(0.18, 0.88, 0.80, 0.46)
const AMBER_INVALID: Color = Color(0.96, 0.60, 0.16, 0.52)

var grid_manager: HideoutGridManager = null
var cursor_cell: Vector2i = Vector2i(5, 5)
var cursor_rot: int = 0
var active_layer_idx: int = 0
var active_item_idx: int = 0
var held_instance_id: String = ""
var held_fixture_id: String = ""
var is_valid: bool = false
var status_key: StringName = &"HIDEOUT_STATUS_VALID"
var status_params: Dictionary = {}

var _highlight_mesh: MeshInstance3D = null
var _preview_sprite: Sprite3D = null
var _mat_valid: StandardMaterial3D = null
var _mat_invalid: StandardMaterial3D = null


func _ready() -> void:
	_ensure_visuals()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs == null or int(gs.get("current_mode")) != MODE_HIDEOUT_BUILD or bool(gs.call("is_paused")) or bool(gs.call("has_open_modals")):
		return
	if event.is_action_pressed(&"action_pause", false) or event.is_action_pressed(&"action_hideout_build", false):
		build_exit_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if handle_build_input(event):
		get_viewport().set_input_as_handled()


func setup(mgr: HideoutGridManager) -> void:
	grid_manager = mgr
	_ensure_visuals()


func activate(start_cell: Vector2i) -> void:
	_ensure_visuals()
	cursor_cell = GridCoords.clamp_to_bounds(start_cell, grid_manager.grid_size) if grid_manager != null else start_cell
	held_instance_id = ""; held_fixture_id = ""
	visible = true
	_revalidate(true)
	cursor_updated.emit()


func deactivate() -> void:
	held_instance_id = ""; held_fixture_id = ""
	visible = false
	cursor_updated.emit()


func get_active_layer() -> String:
	return HideoutGridManager.LAYERS[clampi(active_layer_idx, 0, HideoutGridManager.LAYERS.size() - 1)]


func get_layer_items() -> Array[Dictionary]:
	if grid_manager == null or grid_manager.get_registry() == null:
		return []
	return grid_manager.get_registry().get_furniture_by_layer(get_active_layer())


func get_selected_item() -> Dictionary:
	if not held_instance_id.is_empty() and grid_manager != null:
		for inst: Dictionary in grid_manager.placed_furniture:
			if str(inst.get("instance_id", "")) == held_instance_id:
				var fdef: Dictionary = grid_manager.get_registry().get_furniture(str(inst.get("furniture_id", "")))
				if not fdef.is_empty(): return fdef
	var items: Array[Dictionary] = get_layer_items()
	return {} if items.is_empty() else items[clampi(active_item_idx, 0, items.size() - 1)]


func switch_layer(delta: int) -> void:
	active_layer_idx = posmod(active_layer_idx + delta, HideoutGridManager.LAYERS.size())
	active_item_idx = 0; held_instance_id = ""; held_fixture_id = ""
	_revalidate(true); cursor_updated.emit()


func cycle_item(delta: int) -> void:
	var items: Array[Dictionary] = get_layer_items()
	if items.is_empty(): return
	active_item_idx = posmod(active_item_idx + delta, items.size())
	held_instance_id = ""; held_fixture_id = ""
	_revalidate(true); cursor_updated.emit()


func move_cursor(step: Vector2i) -> void:
	if grid_manager == null or step == Vector2i.ZERO: return
	cursor_cell = GridCoords.clamp_to_bounds(cursor_cell + step, grid_manager.grid_size)
	_revalidate(true); cursor_updated.emit()


func rotate_cursor() -> void:
	if HideoutFixtureCursorHelper.rotate_on_fixture(self):
		return
	cursor_rot = (cursor_rot + 90) % 360
	_revalidate(false)
	if is_valid: _set_status(&"HIDEOUT_STATUS_ROTATED", {"rot": cursor_rot})
	cursor_updated.emit()


func confirm_action() -> bool:
	if grid_manager == null: return false
	if not held_fixture_id.is_empty():
		var ok_mv: bool = HideoutFixtureCursorHelper.confirm_held_fixture(self)
		_revalidate(false); return ok_mv
	var sel: Dictionary = get_selected_item()
	if sel.is_empty(): return false
	var sel_name: String = HideoutPropBuilder.t(self, StringName(str(sel.get("name_key", ""))))
	if not held_instance_id.is_empty():
		var mv: Dictionary = grid_manager.move_or_rotate_instance(held_instance_id, cursor_cell, cursor_rot)
		if bool(mv.get("ok", false)):
			held_instance_id = ""
			_set_status(&"HIDEOUT_STATUS_MOVED", {"name": sel_name, "x": cursor_cell.x, "z": cursor_cell.y, "rot": cursor_rot})
			_revalidate(false); layout_changed.emit(); cursor_updated.emit(); return true
		_set_status(mv.get("reason_key", &"HIDEOUT_ERR_SOLID_OVERLAP") as StringName)
		cursor_updated.emit(); return false
	var res: Dictionary = grid_manager.place_furniture(str(sel.get("id", "")), cursor_cell, cursor_rot)
	if bool(res.get("ok", false)):
		_set_status(&"HIDEOUT_STATUS_PLACED", {"name": sel_name, "x": cursor_cell.x, "z": cursor_cell.y})
		_revalidate(false); layout_changed.emit(); cursor_updated.emit(); return true
	var reason: StringName = res.get("reason_key", &"HIDEOUT_ERR_SOLID_OVERLAP") as StringName
	if reason in [&"HIDEOUT_ERR_RUG_OVERLAP", &"HIDEOUT_ERR_SOLID_OVERLAP", &"HIDEOUT_ERR_WALL_OVERLAP", &"HIDEOUT_ERR_LIGHT_OVERLAP"]:
		var ex: Dictionary = grid_manager.find_item_at(cursor_cell, get_active_layer())
		if not ex.is_empty() and str(ex.get("layer", "")) == get_active_layer():
			held_instance_id = str(ex.get("instance_id", ""))
			cursor_cell = Vector2i(int(ex.get("x", 0)), int(ex.get("z", 0)))
			cursor_rot = int(ex.get("rot", 0))
			_set_status(&"HIDEOUT_STATUS_PICKED_UP", {"name": HideoutPropBuilder.t(self, StringName(str(ex.get("name_key", ""))))})
			_revalidate(false); cursor_updated.emit(); return true
		if HideoutFixtureCursorHelper.try_pickup_fixture(self):
			_revalidate(false); return true
	_set_status(reason); cursor_updated.emit(); return false


func stow_action() -> bool:
	if grid_manager == null: return false
	if not held_fixture_id.is_empty() and HideoutFixtureCursorHelper.try_stow_fixture(self):
		_revalidate(false); return true
	if not held_instance_id.is_empty():
		var sel: Dictionary = get_selected_item()
		if grid_manager.stow_instance(held_instance_id):
			held_instance_id = ""
			_set_status(&"HIDEOUT_STATUS_STOWED", {"name": HideoutPropBuilder.t(self, StringName(str(sel.get("name_key", ""))))})
			_revalidate(false); layout_changed.emit(); cursor_updated.emit(); return true
	var res: Dictionary = grid_manager.stow_item_at(cursor_cell, get_active_layer())
	if bool(res.get("ok", false)):
		var removed: Dictionary = res.get("removed", {}) as Dictionary
		_set_status(&"HIDEOUT_STATUS_STOWED", {"name": HideoutPropBuilder.t(self, StringName(str(removed.get("name_key", ""))))})
		_revalidate(false); layout_changed.emit(); cursor_updated.emit(); return true
	if HideoutFixtureCursorHelper.try_stow_fixture(self):
		_revalidate(false); return true
	_set_status(&"HIDEOUT_ERR_NOTHING_TO_STOW"); cursor_updated.emit(); return false


func handle_build_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_tab_prev", false): switch_layer(-1); return true
	if event.is_action_pressed(&"ui_tab_next", false): switch_layer(1); return true
	if event.is_action_pressed(&"action_catalog_prev", false): cycle_item(-1); return true
	if event.is_action_pressed(&"action_catalog_next", false): cycle_item(1); return true
	if event.is_action_pressed(&"action_rotate_furniture", false): rotate_cursor(); return true
	if event.is_action_pressed(&"action_stow_furniture", false): stow_action(); return true
	if event.is_action_pressed(&"action_confirm", false): confirm_action(); return true
	if event.is_action_pressed(&"action_filter_inventory", false): _fixture_op("cycle"); return true
	if event.is_action_pressed(&"skill_1", false): _fixture_op("pedestal"); return true
	if event.is_action_pressed(&"skill_2", false): _fixture_op("mannequin"); return true
	var im: Node = HideoutPropBuilder.al(self, "InputManager")
	var step: Vector2i = im.call("get_cardinal_step_from_event", event) as Vector2i if im != null else Vector2i.ZERO
	if step != Vector2i.ZERO: move_cursor(step); return true
	return false


func _fixture_op(op: String) -> void:
	HideoutFixtureCursorHelper.run_fixture_op(self, op); _revalidate(false)
func get_cursor_color() -> Color: return TEAL_VALID if is_valid else AMBER_INVALID
func _set_status(key: StringName, params: Dictionary = {}) -> void: status_key = key; status_params = params


func _revalidate(reset_status: bool) -> void:
	if grid_manager == null: return
	var sel: Dictionary = get_selected_item()
	if sel.is_empty(): is_valid = false; return
	var check: Dictionary = grid_manager.can_place_furniture(str(sel.get("id", "")), cursor_cell, cursor_rot, held_instance_id)
	is_valid = bool(check.get("ok", false))
	if reset_status or not is_valid:
		_set_status(check.get("reason_key", &"HIDEOUT_STATUS_VALID") as StringName)
	_update_visual_transform(sel)


func _update_visual_transform(sel: Dictionary) -> void:
	_ensure_visuals()
	var base_fp: Vector2i = HideoutGridIO.read_vec2i(sel.get("footprint", [1, 1]), Vector2i(1, 1))
	var eff: Vector2i = HideoutGridManager.get_effective_footprint(base_fp, cursor_rot)
	position = Vector3((float(cursor_cell.x) + float(eff.x - 1) * 0.5) * GridCoords.TILE_SIZE, 0.0, (float(cursor_cell.y) + float(eff.y - 1) * 0.5) * GridCoords.TILE_SIZE)
	_highlight_mesh.scale = Vector3(float(eff.x), 1.0, float(eff.y))
	_highlight_mesh.material_override = _mat_valid if is_valid else _mat_invalid
	var sprite_path: String = str(sel.get("sprite_path", ""))
	if not sprite_path.is_empty() and ResourceLoader.exists(sprite_path):
		var is_rug: bool = get_active_layer() == "FLOOR_RUG"
		_preview_sprite.axis = Vector3.AXIS_Y if is_rug else Vector3.AXIS_Z
		_preview_sprite.offset = Vector2.ZERO if is_rug else Vector2(0.0, 32.0)
		_preview_sprite.position = Vector3(0.0, 0.04 if is_rug else 0.08, 0.0)
		_preview_sprite.texture = load(sprite_path) as Texture2D; _preview_sprite.visible = true
	else: _preview_sprite.visible = false


func _make_highlight_mat(col: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col; mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _ensure_visuals() -> void:
	if _mat_valid == null: _mat_valid = _make_highlight_mat(TEAL_VALID)
	if _mat_invalid == null: _mat_invalid = _make_highlight_mat(AMBER_INVALID)
	if _highlight_mesh == null:
		_highlight_mesh = MeshInstance3D.new(); _highlight_mesh.name = "CursorFootprintMesh"
		var box: BoxMesh = BoxMesh.new(); box.size = Vector3(0.94, 0.08, 0.94)
		_highlight_mesh.mesh = box; _highlight_mesh.position = Vector3(0.0, 0.05, 0.0)
		_highlight_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_highlight_mesh)
	if _preview_sprite == null:
		_preview_sprite = Sprite3D.new(); _preview_sprite.name = "CursorPreviewSprite"
		_preview_sprite.pixel_size = GridCoords.PIXEL_SIZE; _preview_sprite.centered = true
		_preview_sprite.offset = Vector2(0.0, 32.0); _preview_sprite.position = Vector3(0.0, 0.08, 0.0)
		_preview_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_preview_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		_preview_sprite.modulate = Color(1.0, 1.0, 1.0, 0.78); _preview_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_preview_sprite)
