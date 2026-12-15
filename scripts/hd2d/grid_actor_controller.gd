class_name GridActorController
extends Node3D
## GridActorController — Phase 0 12x12 arena builder & keyboard-only player turn controller.
##
## Responsibilities:
## - Builds the deterministic 12x12 HD-2D sandbox floor & 3D Ruin Pillar meshes into ArenaRoot.
## - Processes 4-directional keyboard movement, Space/Period wait, F2 dye cycle, F3 preset toggle,
##   and F5 quick save, delegating state & signals strictly to TurnManager / GameState / InputManager.
## - Reacts to EventBus.actor_moved with a crisp tactical hop tween.

enum TileKind { STONE_FLOOR, MOSS_GRASS, SHALLOW_WATER, RUIN_PILLAR }

const ARENA_DIM: int = 12
const HOP_DURATION: float = 0.09
const HOP_HEIGHT: float = 0.08
const BUMP_DISTANCE: float = 0.14

const PILLAR_CELLS: Array[Vector2i] = [
	Vector2i(2, 2),
	Vector2i(9, 2),
	Vector2i(2, 9),
	Vector2i(9, 9),
	Vector2i(3, 6),
	Vector2i(8, 5),
]

const WATER_CELLS: Array[Vector2i] = [
	Vector2i(5, 8),
	Vector2i(6, 8),
	Vector2i(7, 8),
	Vector2i(6, 7),
]

@export var arena_root_path: NodePath = NodePath("../ArenaRoot")
@export var grid_size: Vector2i = Vector2i(ARENA_DIM, ARENA_DIM)
@export var tex_stone_floor: Texture2D
@export var tex_moss_grass: Texture2D
@export var tex_shallow_water: Texture2D
@export var tex_ruin_pillar: Texture2D

var _move_tween: Tween = null
var _cursor_mesh: MeshInstance3D = null

static func classify_arena_cell(cell: Vector2i) -> TileKind:
	if PILLAR_CELLS.has(cell):
		return TileKind.RUIN_PILLAR
	if WATER_CELLS.has(cell):
		return TileKind.SHALLOW_WATER
	var is_border: bool = cell.x == 0 or cell.y == 0 or cell.x == ARENA_DIM - 1 or cell.y == ARENA_DIM - 1
	var moss_hash: int = (cell.x * 7 + cell.y * 13) % 5
	if is_border or moss_hash == 0:
		return TileKind.MOSS_GRASS
	return TileKind.STONE_FLOOR

static func get_tile_i18n_key_for_cell(cell: Vector2i) -> StringName:
	match classify_arena_cell(cell):
		TileKind.RUIN_PILLAR:
			return &"TILE_RUIN_PILLAR"
		TileKind.SHALLOW_WATER:
			return &"TILE_SHALLOW_WATER"
		TileKind.MOSS_GRASS:
			return &"TILE_MOSS_GRASS"
		_:
			return &"TILE_STONE_FLOOR"

func _ready() -> void:
	_load_fallback_textures()
	_build_arena_visuals()
	var start_cell: Vector2i = GridCoords.clamp_to_bounds(GameState.player_cell, grid_size)
	if classify_arena_cell(start_cell) == TileKind.RUIN_PILLAR:
		start_cell = GameState.DEFAULT_PLAYER_CELL
	global_position = GridCoords.cell_to_world(start_cell, 0.0)
	_update_cursor_position(start_cell)
	EventBus.actor_moved.connect(_on_actor_moved)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_paused() or GameState.has_open_modals():
		return
	if event.is_action_pressed(&"action_pause", false):
		TurnManager.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_cycle_dye", false):
		GameState.cycle_dye_palette()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_toggle_preset", false):
		InputManager.toggle_preset()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_quick_save", false):
		SaveManager.autosave_turn_snapshot()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"action_wait", false):
		TurnManager.commit_player_turn(&"wait", {"facing": GameState.player_facing})
		get_viewport().set_input_as_handled()
		return

	var step: Vector2i = InputManager.get_cardinal_step_from_event(event)
	if step == Vector2i.ZERO:
		return
	get_viewport().set_input_as_handled()
	var target_cell: Vector2i = GridCoords.step_in_direction(GameState.player_cell, step, 1)
	if is_cell_walkable(target_cell):
		TurnManager.commit_player_turn(
			&"move",
			{
				"actor_id": GameState.PLAYER_ACTOR_ID,
				"to_cell": target_cell,
				"facing": step,
			}
		)
	else:
		_play_blocked_bump(step)

func is_cell_walkable(cell: Vector2i) -> bool:
	if not GridCoords.is_within_bounds(cell, grid_size):
		return false
	return classify_arena_cell(cell) != TileKind.RUIN_PILLAR

func _load_fallback_textures() -> void:
	if tex_stone_floor == null:
		tex_stone_floor = load("res://assets/sprites/placeholders/tile_stone_floor.png") as Texture2D
	if tex_moss_grass == null:
		tex_moss_grass = load("res://assets/sprites/placeholders/tile_moss_grass.png") as Texture2D
	if tex_shallow_water == null:
		tex_shallow_water = load("res://assets/sprites/placeholders/tile_shallow_water.png") as Texture2D
	if tex_ruin_pillar == null:
		tex_ruin_pillar = load("res://assets/sprites/placeholders/tile_ruin_pillar.png") as Texture2D

func _build_arena_visuals() -> void:
	var arena_root: Node3D = get_node_or_null(arena_root_path) as Node3D
	if arena_root == null or arena_root.get_child_count() > 0:
		return
	var mats: Dictionary = {
		TileKind.STONE_FLOOR: _make_pixel_material(tex_stone_floor, 0.90, 0.0),
		TileKind.MOSS_GRASS: _make_pixel_material(tex_moss_grass, 0.95, 0.0),
		TileKind.SHALLOW_WATER: _make_pixel_material(tex_shallow_water, 0.25, 0.12),
		TileKind.RUIN_PILLAR: _make_pixel_material(tex_ruin_pillar, 0.85, 0.0),
	}
	var tile_mesh: PlaneMesh = PlaneMesh.new()
	tile_mesh.size = Vector2(GridCoords.TILE_SIZE, GridCoords.TILE_SIZE)

	var pillar_mesh: BoxMesh = BoxMesh.new()
	pillar_mesh.size = Vector3(0.82, 1.15, 0.82)

	for z: int in range(grid_size.y):
		for x: int in range(grid_size.x):
			var cell: Vector2i = Vector2i(x, z)
			var kind: TileKind = classify_arena_cell(cell)
			var floor_kind: TileKind = TileKind.STONE_FLOOR if kind == TileKind.RUIN_PILLAR else kind
			var floor_inst: MeshInstance3D = MeshInstance3D.new()
			floor_inst.name = "Tile_%d_%d" % [x, z]
			floor_inst.mesh = tile_mesh
			floor_inst.material_override = mats[floor_kind] as StandardMaterial3D
			floor_inst.position = GridCoords.cell_to_world(cell, 0.0)
			arena_root.add_child(floor_inst)

			if kind == TileKind.RUIN_PILLAR:
				var pillar_inst: MeshInstance3D = MeshInstance3D.new()
				pillar_inst.name = "Pillar_%d_%d" % [x, z]
				pillar_inst.mesh = pillar_mesh
				pillar_inst.material_override = mats[TileKind.RUIN_PILLAR] as StandardMaterial3D
				pillar_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				pillar_inst.position = GridCoords.cell_to_world(cell, 0.575)
				arena_root.add_child(pillar_inst)

	_cursor_mesh = _create_tactical_cursor()
	arena_root.add_child(_cursor_mesh)

func _make_pixel_material(tex: Texture2D, roughness_val: float, metallic_val: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	return mat

func _create_tactical_cursor() -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(0.92, 0.92)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.48, 0.24)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = "TacticalCellHighlight"
	inst.mesh = plane
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst

func _update_cursor_position(cell: Vector2i) -> void:
	if _cursor_mesh != null:
		_cursor_mesh.position = GridCoords.cell_to_world(cell, 0.008)

func _on_actor_moved(actor_id: StringName, _from_cell: Vector2i, to_cell: Vector2i, _facing: Vector2i) -> void:
	if actor_id != GameState.PLAYER_ACTOR_ID:
		return
	_update_cursor_position(to_cell)
	var dest: Vector3 = GridCoords.cell_to_world(to_cell, 0.0)
	var mid: Vector3 = (global_position + dest) * 0.5 + Vector3(0.0, HOP_HEIGHT, 0.0)
	if _move_tween != null and _move_tween.is_running():
		_move_tween.kill()
	_move_tween = create_tween()
	_move_tween.tween_property(self, "global_position", mid, HOP_DURATION * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(self, "global_position", dest, HOP_DURATION * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _play_blocked_bump(step: Vector2i) -> void:
	if not is_inside_tree(): return
	var origin: Vector3 = GridCoords.cell_to_world(GameState.player_cell, 0.0)
	var nudge: Vector3 = origin + Vector3(float(step.x), 0.0, float(step.y)) * BUMP_DISTANCE
	var rig: PaperDollRig = get_node_or_null("PaperDollRig") as PaperDollRig
	if rig != null:
		rig.apply_facing(step)
	if _move_tween != null and _move_tween.is_running():
		_move_tween.kill()
	_move_tween = create_tween()
	_move_tween.tween_property(self, "global_position", nudge, 0.045)
	_move_tween.tween_property(self, "global_position", origin, 0.055)

func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.is_connected(&"actor_moved", _on_actor_moved): bus.disconnect(&"actor_moved", _on_actor_moved)
