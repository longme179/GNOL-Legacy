class_name PetFollower3D
extends Node3D
## PetFollower3D — 4x4 spritesheet pet follower that trails player's last vacated cell (P3-T1).
##
## Trails behind the player in EXPLORATION and HIDEOUT_BUILD, and hides cleanly in
## TACTICAL_COMBAT so it never obscures tactical grid cells or enemy telegraphs.

const DEFAULT_PET_ID: String = "cosmetic_pet_wisp"
const DEFAULT_PET_TEX_PATH: String = "res://assets/sprites/pets/pet_lantern_wisp.png"
const DYE_SHADER_PATH: String = "res://assets/shaders/paper_doll_dye.gdshader"
const PLAYER_ACTOR_ID: StringName = &"player"
const MODE_TACTICAL_COMBAT: int = 1
const PIXEL_OFFSET_PET: Vector2 = Vector2(0.0, 16.0)
const HOP_DURATION: float = 0.10
const HOP_HEIGHT: float = 0.10

@export var pet_id: String = DEFAULT_PET_ID
@export var dye_shader: Shader

var owner_cell: Vector2i = Vector2i(5, 5)
var trail_cell: Vector2i = Vector2i(5, 4)
var facing: Vector2i = GridCoords.DIR_SOUTH

var _sprite: Sprite3D = null
var _material: ShaderMaterial = null
var _hop_tween: Tween = null
var _cached_registry: ResourceRegistry = null
var _pet_supports_dye: bool = true


func _ready() -> void:
	top_level = true
	_ensure_sprite()
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null:
		if not bus.is_connected(&"actor_moved", _on_actor_moved):
			bus.connect(&"actor_moved", _on_actor_moved)
		if not bus.is_connected(&"game_mode_changed", _on_game_mode_changed):
			bus.connect(&"game_mode_changed", _on_game_mode_changed)
		if not bus.is_connected(&"dye_palette_changed", _on_dye_palette_changed):
			bus.connect(&"dye_palette_changed", _on_dye_palette_changed)
		if not bus.is_connected(&"transmog_changed", _on_transmog_changed):
			bus.connect(&"transmog_changed", _on_transmog_changed)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		owner_cell = gs.get("player_cell") as Vector2i
		facing = gs.get("player_facing") as Vector2i
	trail_cell = owner_cell - facing
	position = GridCoords.cell_to_world(trail_cell, 0.0)
	apply_pet(pet_id)
	var active_dye: StringName = gs.call("get_active_dye_id") as StringName if gs != null else &"DYE_GUILD_CLASSIC"
	apply_palette_by_id(active_dye)
	_sync_visibility()


func apply_pet(new_pet_id: String, registry: ResourceRegistry = null) -> void:
	_ensure_sprite()
	pet_id = new_pet_id.strip_edges()
	if pet_id.is_empty():
		_sync_visibility()
		return
	var reg: ResourceRegistry = _get_registry(registry)
	var cdef: Dictionary = reg.get_cosmetic(pet_id)
	var tex_path: String = str(cdef.get("sprite_path", DEFAULT_PET_TEX_PATH))
	if tex_path.is_empty() or not ResourceLoader.exists(tex_path):
		tex_path = DEFAULT_PET_TEX_PATH
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex != null and _sprite != null:
		_sprite.texture = tex
		if tex.get_width() == 128 and tex.get_height() == 128:
			_sprite.hframes = 4
			_sprite.vframes = 4
		else:
			_sprite.hframes = 1
			_sprite.vframes = 1
		if _material != null:
			_material.set_shader_parameter("albedo_texture", tex)
			_pet_supports_dye = bool(cdef.get("supports_dye", true))
			_material.set_shader_parameter("enable_dye", _pet_supports_dye)
	_sync_frame(0)
	_sync_visibility()


func apply_palette_by_id(palette_id: StringName, registry: ResourceRegistry = null) -> void:
	var reg: ResourceRegistry = registry if registry != null else _cached_registry
	if reg != null:
		var rec: Dictionary = reg.get_dye_palette(String(palette_id))
		if rec.is_empty():
			rec = reg.get_dye_palette(String(palette_id).to_lower())
		if not rec.is_empty():
			apply_palette_dict(rec)
			return
	var preset: Dictionary = PaperDollRig.PALETTE_PRESETS.get(
		palette_id,
		PaperDollRig.PALETTE_PRESETS[&"DYE_GUILD_CLASSIC"]
	) as Dictionary
	apply_palette_dict(preset)


func apply_palette_dict(palette: Dictionary) -> void:
	_ensure_sprite()
	ResourceRegistryCosmetics.apply_palette_uniforms(_material, _pet_supports_dye, palette)


func sync_mode(mode_value: int) -> void:
	visible = (mode_value != MODE_TACTICAL_COMBAT) and not pet_id.is_empty()


func get_sprite() -> Sprite3D:
	_ensure_sprite()
	return _sprite


func _ensure_sprite() -> void:
	if dye_shader == null:
		dye_shader = load(DYE_SHADER_PATH) as Shader
	if _sprite == null:
		_sprite = get_node_or_null("PetSprite") as Sprite3D
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.name = "PetSprite"
		add_child(_sprite)
	_sprite.pixel_size = GridCoords.PIXEL_SIZE
	_sprite.centered = true
	_sprite.offset = PIXEL_OFFSET_PET
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.shaded = true
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = dye_shader
		_sprite.material_override = _material


func _sync_visibility() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var mode_val: int = int(gs.get("current_mode")) if gs != null else 0
	sync_mode(mode_val)


func _move_to_trail_cell(animate: bool) -> void:
	var dest: Vector3 = GridCoords.cell_to_world(trail_cell, 0.0)
	_sync_frame(1 if animate else 0)
	if _hop_tween != null and _hop_tween.is_running():
		_hop_tween.kill()
	if not animate or not is_inside_tree() or DisplayServer.get_name() == "headless":
		position = dest
		_sync_frame(0)
		return
	var mid: Vector3 = (position + dest) * 0.5 + Vector3(0.0, HOP_HEIGHT, 0.0)
	_hop_tween = create_tween()
	_hop_tween.tween_property(self, "position", mid, HOP_DURATION * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hop_tween.tween_property(self, "position", dest, HOP_DURATION * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hop_tween.finished.connect(func() -> void: _sync_frame(0))


func _sync_frame(anim_col: int) -> void:
	if _sprite == null:
		return
	if _sprite.vframes == 4 and _sprite.hframes == 4:
		_sprite.flip_h = false
		_sprite.frame_coords = Vector2i(clampi(anim_col, 0, 3), _facing_to_row(facing))
	else:
		_sprite.frame_coords = Vector2i.ZERO
		_sprite.flip_h = facing.x < 0


func _facing_to_row(dir: Vector2i) -> int:
	if dir == GridCoords.DIR_WEST:
		return 1
	if dir == GridCoords.DIR_EAST:
		return 2
	if dir == GridCoords.DIR_NORTH:
		return 3
	return 0


func _get_registry(explicit: ResourceRegistry) -> ResourceRegistry:
	if explicit != null:
		return explicit
	if _cached_registry == null:
		_cached_registry = ResourceRegistry.new()
		_cached_registry.load_all()
	return _cached_registry


func _on_actor_moved(actor_id: StringName, from_cell: Vector2i, to_cell: Vector2i, new_facing: Vector2i) -> void:
	if not is_inside_tree() or actor_id != PLAYER_ACTOR_ID:
		return
	_sync_visibility()
	owner_cell = to_cell
	facing = new_facing
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and int(gs.get("current_mode")) == MODE_TACTICAL_COMBAT:
		return
	if from_cell != to_cell:
		trail_cell = from_cell
		_move_to_trail_cell(true)
	else:
		if trail_cell == to_cell:
			trail_cell = to_cell - facing
		_move_to_trail_cell(false)


func _on_game_mode_changed(new_mode: int) -> void:
	if is_inside_tree(): sync_mode(new_mode)
func _on_dye_palette_changed(_palette_index: int, palette_id: StringName) -> void:
	if is_inside_tree(): apply_palette_by_id(palette_id, _get_registry(null))
func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null: return
	for sig_cb: Array in [[&"actor_moved", _on_actor_moved], [&"game_mode_changed", _on_game_mode_changed], [&"dye_palette_changed", _on_dye_palette_changed], [&"transmog_changed", _on_transmog_changed]]:
		if bus.is_connected(sig_cb[0], sig_cb[1]): bus.disconnect(sig_cb[0], sig_cb[1])

func _on_transmog_changed(showcase: Dictionary) -> void:
	if not is_inside_tree(): return
	var eq: Variant = showcase.get("equipped_cosmetics", {})
	if eq is Dictionary:
		apply_pet(str((eq as Dictionary).get("pet", "")), _get_registry(null))
	var sd: Variant = showcase.get("slot_dyes", {})
	var gdye: String = str(showcase.get("active_dye_palette_id", "dye_guild_classic"))
	var pdye: String = str((sd as Dictionary).get("pet", gdye)) if sd is Dictionary else gdye
	apply_palette_by_id(StringName(pdye), _cached_registry)
