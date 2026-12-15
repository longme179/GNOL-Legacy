class_name PaperDoll2D
extends Node2D
## PaperDoll2D — 7-layer Pure 2D Sprite2D Paper-Doll stack using all 52 cosmetics & 31 dye palettes (v4.0).

const DYE_SHADER_PATH: String = "res://assets/shaders/paper_doll_dye_2d.gdshader"

const LAYERS: Array[Dictionary] = [
	{"name": "Cloak", "slot": "cloak_wings", "z": -1, "tex": "res://assets/sprites/sheets/spr_cloak_first_keeper.png", "dye": true},
	{"name": "Body", "slot": "body", "z": 0, "tex": "res://assets/sprites/sheets/spr_body_base.png", "dye": false},
	{"name": "Armor", "slot": "armor", "z": 1, "tex": "res://assets/sprites/sheets/spr_armor_guild.png", "dye": true},
	{"name": "Hair", "slot": "hair", "z": 2, "tex": "res://assets/sprites/sheets/spr_hair_archivist.png", "dye": true},
	{"name": "Hat", "slot": "hat", "z": 3, "tex": "res://assets/sprites/sheets/spr_hat_starlit_hood.png", "dye": true},
	{"name": "Weapon", "slot": "weapon", "z": 4, "tex": "res://assets/sprites/sheets/spr_weapon_astral_staff.png", "dye": true},
	{"name": "Aura", "slot": "aura_vfx", "z": 5, "tex": "res://assets/sprites/sheets/spr_aura_fireflies.png", "dye": true},
]

var active_dye_id: String = "dye_guild_classic"
var equipped_cosmetics: Dictionary = {
	"cloak_wings": "cosmetic_cloak_first_keeper",
	"body": "cosmetic_body_base",
	"armor": "cosmetic_armor_guild",
	"hair": "cosmetic_hair_archivist",
	"hat": "cosmetic_hat_starlit_hood",
	"weapon": "cosmetic_weapon_astral_staff",
	"aura_vfx": "cosmetic_aura_fireflies",
}

var _shader: Shader = null
var _sprites: Dictionary = {}
var _materials: Dictionary = {}
var _facing_row: int = 0
var _anim_col: int = 0
var _walk_timer: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	_shader = load(DYE_SHADER_PATH) as Shader
	_build_layers()
	apply_dye_by_id(active_dye_id)


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		var fval: float = 1.0 if _flash_timer > 0.0 else 0.0
		for mat_v: Variant in _materials.values():
			(mat_v as ShaderMaterial).set_shader_parameter("hit_flash", fval)


func update_motion(vel: Vector2, is_attacking: bool, delta: float) -> void:
	if vel.length_squared() > 4.0:
		if absf(vel.x) > absf(vel.y):
			_facing_row = 1 if vel.x < 0.0 else 2
		else:
			_facing_row = 3 if vel.y < 0.0 else 0
		_walk_timer += delta * 8.0
		_anim_col = 1 if (int(_walk_timer) % 2 == 0) else 0
	else:
		_anim_col = 0
	if is_attacking:
		_anim_col = 2
		scale = scale.lerp(Vector2(1.14, 0.88), minf(1.0, delta * 20.0))
	elif vel.length_squared() > 16.0:
		var bob: float = sin(_walk_timer * 2.5)
		scale = scale.lerp(Vector2(1.0 + bob * 0.06, 1.0 - bob * 0.06), minf(1.0, delta * 16.0))
		position.y = -absf(bob) * 1.8
	else:
		scale = scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
		position.y = lerpf(position.y, 0.0, minf(1.0, delta * 12.0))
	var cloak: Sprite2D = _sprites.get("cloak_wings", null) as Sprite2D
	if cloak != null:
		cloak.z_index = 4 if _facing_row == 3 else -1
	for spr_v: Variant in _sprites.values():
		var spr: Sprite2D = spr_v as Sprite2D
		if spr.hframes == 4 and spr.vframes == 4:
			spr.frame_coords = Vector2i(_anim_col, _facing_row)


func trigger_hit_flash() -> void:
	_flash_timer = 0.14


func cycle_dye_palette() -> String:
	var gd: Node = get_node_or_null("/root/GameData")
	if gd == null:
		return active_dye_id
	var order: Array = gd.get("dye_order") as Array
	if order.is_empty():
		return active_dye_id
	var idx: int = order.find(active_dye_id)
	active_dye_id = str(order[(idx + 1) % order.size()])
	apply_dye_by_id(active_dye_id)
	return active_dye_id


func apply_dye_by_id(dye_id: String) -> void:
	active_dye_id = dye_id
	var gd: Node = get_node_or_null("/root/GameData") if is_inside_tree() else null
	var dp: Dictionary = gd.call("get_dye", dye_id) as Dictionary if gd != null else {}
	var c1: Color = Color.html(str(dp.get("primary_hex", "#3B5B8C")))
	var c2: Color = Color.html(str(dp.get("secondary_hex", "#D9B36C")))
	var c3: Color = Color.html(str(dp.get("accent_hex", "#C84B31")))
	var glow: float = float(dp.get("glow_strength", 0.0))
	for slot: Variant in _materials.keys():
		var mat: ShaderMaterial = _materials[slot] as ShaderMaterial
		mat.set_shader_parameter("primary_color", c1)
		mat.set_shader_parameter("secondary_color", c2)
		mat.set_shader_parameter("accent_color", c3)
		mat.set_shader_parameter("glow_strength", glow)


func equip_cosmetic(slot: String, cosmetic_id: String) -> void:
	var gd: Node = get_node_or_null("/root/GameData") if is_inside_tree() else null
	var cdef: Dictionary = (gd.get("cosmetics_by_id") as Dictionary).get(cosmetic_id, {}) as Dictionary if gd != null else {}
	var target_slot: String = str(cdef.get("slot", slot))
	equipped_cosmetics[target_slot] = cosmetic_id
	var spr: Sprite2D = _sprites.get(target_slot, null) as Sprite2D
	if spr == null or cdef.is_empty():
		return
	var p: String = str(cdef.get("sprite_path", ""))
	if ResourceLoader.exists(p):
		spr.texture = load(p) as Texture2D


func _build_layers() -> void:
	for spec: Dictionary in LAYERS:
		var slot: String = str(spec["slot"])
		var spr: Sprite2D = Sprite2D.new()
		spr.name = str(spec["name"])
		spr.z_index = int(spec["z"])
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(0.5, 0.5) # 64px art scaled cleanly to 32px tall over 16px Stardew tiles
		spr.offset = Vector2(0.0, -24.0)
		var path: String = str(spec["tex"])
		if ResourceLoader.exists(path):
			spr.texture = load(path) as Texture2D
			spr.hframes = 4; spr.vframes = 4
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("dye_strength", 1.0 if bool(spec["dye"]) else 0.0)
		spr.material = mat
		add_child(spr)
		_sprites[slot] = spr
		_materials[slot] = mat
