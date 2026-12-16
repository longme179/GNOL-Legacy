class_name BiomeAmbience2D
extends Node2D
## BiomeAmbience2D — Camera-following biome particle weather (fireflies, pollen, mist, snowdrifts, embers, cave dust, void spores) + torch flicker (v4.9.0).
## Glow motes live on an un-modulated CanvasLayer so fireflies & embers still shine through night / mine darkness.

# preset: [color_a, color_b, amount, lifetime, gravity, vel_min, vel_max, size, glow]
const PRESETS: Dictionary = {
	"mossy_day": [Color(0.92, 0.96, 0.62, 0.7), Color(0.70, 0.88, 0.44, 0.0), 26, 5.0, Vector2(6.0, 3.0), 3.0, 9.0, 1.0, false],
	"mossy_night": [Color(0.86, 1.0, 0.42, 1.0), Color(0.55, 0.95, 0.30, 0.0), 22, 4.5, Vector2(0.0, -2.0), 2.0, 7.0, 1.0, true],
	"aqueduct": [Color(0.72, 0.90, 1.0, 0.45), Color(0.60, 0.80, 0.95, 0.0), 24, 5.5, Vector2(-3.0, -5.0), 2.0, 6.0, 1.5, false],
	"aqueduct_night": [Color(0.50, 0.88, 1.0, 0.95), Color(0.30, 0.60, 1.0, 0.0), 16, 5.0, Vector2(0.0, -4.0), 2.0, 6.0, 1.0, true],
	"frost": [Color(0.96, 0.99, 1.0, 0.95), Color(0.82, 0.92, 1.0, 0.0), 70, 4.0, Vector2(-14.0, 30.0), 6.0, 16.0, 1.0, false],
	"ember": [Color(1.0, 0.76, 0.34, 1.0), Color(1.0, 0.28, 0.10, 0.0), 48, 3.2, Vector2(5.0, -34.0), 6.0, 20.0, 1.5, true],
	"mine_dust": [Color(0.80, 0.76, 0.70, 0.5), Color(0.70, 0.66, 0.62, 0.0), 26, 6.0, Vector2(1.0, 2.0), 1.0, 4.0, 1.0, false],
	"mine_frost": [Color(0.76, 0.98, 1.0, 1.0), Color(0.45, 0.80, 1.0, 0.0), 28, 3.2, Vector2(0.0, 3.0), 1.0, 4.0, 1.4, true],
	"mine_ember": [Color(1.0, 0.66, 0.28, 1.0), Color(0.9, 0.18, 0.08, 0.0), 34, 3.0, Vector2(3.0, -22.0), 4.0, 12.0, 1.4, true],
	"abyss": [Color(0.82, 0.58, 1.0, 1.0), Color(0.40, 0.25, 0.85, 0.0), 30, 5.0, Vector2(0.0, -10.0), 2.0, 8.0, 1.0, true],
}

var _camera: Camera2D = null
var _chunk_mgr: Node2D = null
var _lights_root: Node2D = null
var _base: CPUParticles2D = null
var _glow: CPUParticles2D = null
var _biome: String = "mossy_guildlands"
var _floor: int = 0
var _night: bool = false
var _preset: String = ""
var _t: float = 0.0


func setup(p_camera: Camera2D, p_chunk_mgr: Node2D) -> void:
	_camera = p_camera
	_chunk_mgr = p_chunk_mgr
	_lights_root = _chunk_mgr.get_node_or_null("LightsRoot") as Node2D if _chunk_mgr != null else null
	z_index = 11


func _ready() -> void:
	_base = _make_emitter()
	add_child(_base)
	_glow = _make_emitter()
	_glow.z_index = 7 # 11 + 7 = 18: unshaded & glowing through night/mine darkness, still occluded under FogLightGrid2D (z=22)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow.material = mat
	add_child(_glow)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"biome_changed", _on_biome)
		eb.connect(&"mine_floor_changed", _on_floor)
		eb.connect(&"world_time_changed", _on_time)
	_apply()


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb == null:
		return
	for pair: Array in [[&"biome_changed", _on_biome], [&"mine_floor_changed", _on_floor], [&"world_time_changed", _on_time]]:
		if eb.is_connected(pair[0] as StringName, pair[1] as Callable):
			eb.disconnect(pair[0] as StringName, pair[1] as Callable)


func _make_emitter() -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(240.0, 150.0)
	p.direction = Vector2.UP
	p.spread = 180.0
	p.preprocess = 3.0
	p.emitting = false
	return p


static func preset_for(biome_id: String, floor_idx: int, night: bool) -> String:
	if floor_idx > 20:
		return "abyss"
	if floor_idx >= 15:
		return "mine_ember"
	if floor_idx >= 10:
		return "mine_frost"
	if floor_idx > 0:
		return "mine_dust"
	if biome_id == "frostglass_hollow":
		return "frost"
	if biome_id == "ember_caldera":
		return "ember"
	if biome_id == "sunken_aqueduct":
		return "aqueduct_night" if night else "aqueduct"
	return "mossy_night" if night else "mossy_day"


func _apply() -> void:
	var key: String = preset_for(_biome, _floor, _night)
	if key == _preset or _base == null:
		return
	_preset = key
	var d: Array = PRESETS[key] as Array
	var glow: bool = bool(d[8])
	var ca: Color = d[0] as Color
	_base.emitting = false
	_glow.emitting = false
	var p: CPUParticles2D = _glow if glow else _base
	var ramp: Gradient = Gradient.new()
	ramp.colors = PackedColorArray([Color(ca.r, ca.g, ca.b, 0.0), ca, d[1] as Color])
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	p.color_ramp = ramp
	p.amount = int(d[2])
	p.lifetime = float(d[3])
	p.gravity = d[4] as Vector2
	p.initial_velocity_min = float(d[5])
	p.initial_velocity_max = float(d[6])
	p.scale_amount_min = float(d[7])
	p.scale_amount_max = float(d[7]) * 2.0
	p.tangential_accel_min = -6.0 if glow else -2.0
	p.tangential_accel_max = 6.0 if glow else 2.0
	p.restart()
	p.emitting = true


func _process(delta: float) -> void:
	_t += delta
	if _camera != null and is_instance_valid(_camera):
		var c: Vector2 = _camera.get_screen_center_position()
		_base.global_position = c
		_glow.global_position = c
	if (_lights_root == null or not is_instance_valid(_lights_root)) and _chunk_mgr != null and is_instance_valid(_chunk_mgr):
		_lights_root = _chunk_mgr.get_node_or_null("LightsRoot") as Node2D
	if _lights_root != null and is_instance_valid(_lights_root):
		for n: Node in _lights_root.get_children():
			var pl: PointLight2D = n as PointLight2D
			if pl == null:
				continue
			if not pl.has_meta("base_e"):
				pl.set_meta("base_e", pl.energy)
			var ph: float = float(pl.get_instance_id() % 97)
			pl.energy = float(pl.get_meta("base_e")) * (0.92 + 0.06 * sin(_t * 9.0 + ph) + 0.04 * sin(_t * 23.0 + ph * 2.0))


func _on_biome(bid: StringName, _bname: String) -> void:
	_biome = String(bid)
	_apply()


func _on_floor(fidx: int) -> void:
	_floor = fidx
	_apply()


func _on_time(_d: int, h: float, _ph: StringName, _ev: StringName) -> void:
	_night = h >= 19.5 or h < 5.5
	_apply()
