class_name PaperDollRig
extends Node3D
## PaperDollRig — 7-visual-layer (9-slot catalog) HD-2D Sprite3D Paper-Doll stack + 4x4 sheet & dye binder.
## Layer Z-ordering (docs/04_SPRITE_SHADER_CONTRACT.md): Cloak (-0.006; +0.007 North) -> Body (0.0)
## -> Armor (+0.002) -> Hair (+0.004) -> Hat (+0.006) -> Weapon (+0.008) -> AuraVFX (+0.010).

const PIXEL_OFFSET_BOTTOM_CENTER: Vector2 = Vector2(0.0, 32.0)
const DYE_SHADER_PATH: String = "res://assets/shaders/paper_doll_dye.gdshader"
const PLAYER_ACTOR_ID: StringName = &"player"
const CLOAK_Z_FRONT: float = -0.006
const CLOAK_Z_NORTH: float = 0.007

const LAYER_SPECS: Array[Dictionary] = [
	{"name": "Cloak", "slot": &"cloak_wings", "z": -0.006, "texture": "res://assets/sprites/sheets/spr_cloak_traveler.png", "dye": true},
	{"name": "Body", "slot": &"body", "z": 0.000, "texture": "res://assets/sprites/sheets/spr_body_base.png", "dye": false},
	{"name": "Armor", "slot": &"armor", "z": 0.002, "texture": "res://assets/sprites/sheets/spr_armor_guild.png", "dye": true},
	{"name": "Hair", "slot": &"hair", "z": 0.004, "texture": "res://assets/sprites/sheets/spr_hair_archivist.png", "dye": true},
	{"name": "Hat", "slot": &"hat", "z": 0.006, "texture": "res://assets/sprites/sheets/spr_hat_beret.png", "dye": true},
	{"name": "Weapon", "slot": &"weapon", "z": 0.008, "texture": "res://assets/sprites/sheets/spr_weapon_relic_staff.png", "dye": true},
	{"name": "AuraVFX", "slot": &"aura_vfx", "z": 0.010, "texture": "res://assets/sprites/sheets/spr_aura_fireflies.png", "dye": true},
]

const ANIM_COLUMNS: Dictionary = {&"idle": 0, &"walk": 1, &"action": 2, &"hit": 3}
const PALETTE_PRESETS: Dictionary = ResourceRegistryCosmetics.PALETTE_PRESETS

@export var dye_shader: Shader
@export var follow_global_events: bool = true

var _layer_sprites: Dictionary = {}
var _layer_sprites_by_slot: Dictionary = {}
var _layer_materials: Array[ShaderMaterial] = []
var _layer_materials_by_slot: Dictionary = {}
var _slot_supports_dye: Dictionary = {}
var _current_facing: Vector2i = GridCoords.DIR_SOUTH
var _facing_row: int = 0
var _current_anim: StringName = &"idle"
var _anim_col: int = 0
var _cached_registry: ResourceRegistry = null


func _ready() -> void:
	_ensure_initialized()
	if follow_global_events:
		var bus: Node = get_node_or_null("/root/EventBus")
		if bus != null:
			if not bus.is_connected(&"dye_palette_changed", _on_dye_palette_changed):
				bus.connect(&"dye_palette_changed", _on_dye_palette_changed)
			if not bus.is_connected(&"actor_moved", _on_actor_moved):
				bus.connect(&"actor_moved", _on_actor_moved)
			if not bus.is_connected(&"transmog_changed", _on_transmog_changed):
				bus.connect(&"transmog_changed", _on_transmog_changed)
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and follow_global_events:
		if gs.get("meta_progression") is Dictionary and (gs.get("meta_progression") as Dictionary).has("transmog_profile"):
			TransmogProfile.apply_to_rig(self, gs, _get_registry(null))
		else:
			apply_palette_by_id(gs.call("get_active_dye_id") as StringName)
		apply_facing(gs.get("player_facing") as Vector2i)
	else:
		apply_palette_by_id(&"DYE_GUILD_CLASSIC")
		apply_facing(GridCoords.DIR_SOUTH)


func apply_palette_by_id(palette_id: StringName, registry: ResourceRegistry = null) -> void:
	_ensure_initialized()
	var reg: ResourceRegistry = _get_registry(registry)
	if reg != null:
		var rec: Dictionary = reg.get_dye_palette(String(palette_id))
		if rec.is_empty():
			rec = reg.get_dye_palette(String(palette_id).to_lower())
		if not rec.is_empty():
			apply_palette_dict(rec)
			return
	apply_palette_dict(PALETTE_PRESETS.get(palette_id, PALETTE_PRESETS[&"DYE_GUILD_CLASSIC"]) as Dictionary)


func apply_palette_dict(palette: Dictionary, slot_override: StringName = &"") -> void:
	_ensure_initialized()
	if slot_override != &"":
		var mat: ShaderMaterial = _layer_materials_by_slot.get(slot_override, null) as ShaderMaterial
		var allow_one: bool = bool(_slot_supports_dye.get(slot_override, slot_override != &"body"))
		ResourceRegistryCosmetics.apply_palette_uniforms(mat, allow_one, palette)
		return
	for slot_key: Variant in _layer_materials_by_slot.keys():
		var slot_sn: StringName = slot_key as StringName
		var mat: ShaderMaterial = _layer_materials_by_slot[slot_sn] as ShaderMaterial
		var allow_dye: bool = bool(_slot_supports_dye.get(slot_sn, slot_sn != &"body"))
		ResourceRegistryCosmetics.apply_palette_uniforms(mat, allow_dye, palette)


func apply_cosmetic_slots(cosmetics: Dictionary, registry: ResourceRegistry = null) -> void:
	_ensure_initialized()
	var reg: ResourceRegistry = _get_registry(registry)
	for spec: Dictionary in LAYER_SPECS:
		var slot: StringName = spec["slot"] as StringName
		var cid: String = str(cosmetics.get(String(slot), cosmetics.get(slot, ""))).strip_edges()
		if cid.is_empty():
			if slot == &"body":
				cid = "cosmetic_body_base"
			else:
				apply_slot_texture(slot, "", false)
				continue
		var cdef: Dictionary = reg.get_cosmetic(cid)
		if cdef.is_empty():
			apply_slot_texture(slot, str(spec["texture"]), bool(spec["dye"]))
		else:
			apply_slot_texture(slot, str(cdef.get("sprite_path", "")), bool(cdef.get("supports_dye", slot != &"body")))


func apply_slot_texture(slot: StringName, tex_path: String, supports_dye: bool = true) -> void:
	_ensure_initialized()
	var sprite: Sprite3D = _layer_sprites_by_slot.get(slot, null) as Sprite3D
	if sprite == null:
		return
	if tex_path.is_empty() or not ResourceLoader.exists(tex_path):
		if slot != &"body":
			sprite.visible = false
		return
	var tex: Texture2D = load(tex_path) as Texture2D
	if tex == null:
		return
	sprite.visible = true
	sprite.texture = tex
	ResourceRegistryCosmetics.apply_sheet_dimensions(sprite, tex)
	var allow_dye: bool = supports_dye and slot != &"body"
	_slot_supports_dye[slot] = allow_dye
	var mat: ShaderMaterial = _layer_materials_by_slot.get(slot, null) as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("albedo_texture", tex)
		mat.set_shader_parameter("enable_dye", allow_dye)
	_sync_sprite_frame(sprite)


func apply_facing(facing: Vector2i) -> void:
	_ensure_initialized()
	_current_facing = facing
	_facing_row = 1 if facing == GridCoords.DIR_WEST else (2 if facing == GridCoords.DIR_EAST else (3 if facing == GridCoords.DIR_NORTH else 0))
	var cloak: Sprite3D = _layer_sprites_by_slot.get(&"cloak_wings", null) as Sprite3D
	if cloak != null:
		cloak.position.z = CLOAK_Z_NORTH if facing == GridCoords.DIR_NORTH else CLOAK_Z_FRONT
	_sync_all_frames()


func set_anim_state(anim_name: StringName) -> void:
	_ensure_initialized()
	_current_anim = anim_name if ANIM_COLUMNS.has(anim_name) else &"idle"
	_anim_col = clampi(int(ANIM_COLUMNS.get(_current_anim, 0)), 0, 3)
	_sync_all_frames()


func get_anim_state() -> StringName: return _current_anim
func get_layer_sprite(slot: StringName) -> Sprite3D: return _layer_sprites_by_slot.get(slot, null) as Sprite3D
func get_layer_material(slot: StringName) -> ShaderMaterial: return _layer_materials_by_slot.get(slot, null) as ShaderMaterial


func _ensure_initialized() -> void:
	if dye_shader == null:
		dye_shader = load(DYE_SHADER_PATH) as Shader
	if _layer_sprites_by_slot.is_empty():
		_build_or_bind_layers()


func _build_or_bind_layers() -> void:
	_layer_sprites.clear()
	_layer_sprites_by_slot.clear()
	_layer_materials.clear()
	_layer_materials_by_slot.clear()
	_slot_supports_dye.clear()
	for spec: Dictionary in LAYER_SPECS:
		var layer_name: String = str(spec["name"])
		var slot: StringName = spec["slot"] as StringName
		var sprite: Sprite3D = get_node_or_null(layer_name) as Sprite3D
		if sprite == null:
			sprite = Sprite3D.new()
			sprite.name = layer_name
			add_child(sprite)
		_configure_sprite_layer(sprite, slot, float(spec["z"]), str(spec["texture"]), bool(spec["dye"]))
		_layer_sprites[layer_name] = sprite
		_layer_sprites_by_slot[slot] = sprite


func _configure_sprite_layer(sprite: Sprite3D, slot: StringName, z_offset: float, fallback_tex_path: String, allow_dye: bool) -> void:
	var mat: ShaderMaterial = ResourceRegistryCosmetics.configure_layer_sprite(sprite, z_offset, fallback_tex_path, dye_shader, allow_dye)
	_layer_materials.append(mat)
	_layer_materials_by_slot[slot] = mat
	_slot_supports_dye[slot] = allow_dye


func _sync_all_frames() -> void:
	for slot_key: Variant in _layer_sprites_by_slot.keys():
		_sync_sprite_frame(_layer_sprites_by_slot[slot_key] as Sprite3D)


func _sync_sprite_frame(sprite: Sprite3D) -> void:
	if sprite == null:
		return
	if sprite.vframes == 4 and sprite.hframes == 4:
		sprite.flip_h = false
		sprite.frame_coords = Vector2i(_anim_col, _facing_row)
	else:
		sprite.frame_coords = Vector2i.ZERO
		sprite.flip_h = _current_facing.x < 0


func _get_registry(explicit: ResourceRegistry) -> ResourceRegistry:
	if explicit != null:
		return explicit
	if _cached_registry == null:
		_cached_registry = ResourceRegistry.new()
		_cached_registry.load_all()
	return _cached_registry


func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus == null: return
	for sig_cb: Array in [[&"dye_palette_changed", _on_dye_palette_changed], [&"actor_moved", _on_actor_moved], [&"transmog_changed", _on_transmog_changed]]:
		if bus.is_connected(sig_cb[0], sig_cb[1]): bus.disconnect(sig_cb[0], sig_cb[1])

func _on_dye_palette_changed(_palette_index: int, palette_id: StringName) -> void:
	if is_inside_tree(): apply_palette_by_id(palette_id, _get_registry(null))
func _on_transmog_changed(showcase: Dictionary) -> void:
	if is_inside_tree(): TransmogProfile.apply_showcase_to_rig(self, showcase, _get_registry(null))
func _on_actor_moved(actor_id: StringName, _from_cell: Vector2i, _to_cell: Vector2i, facing: Vector2i) -> void:
	if is_inside_tree() and actor_id == PLAYER_ACTOR_ID: apply_facing(facing)
