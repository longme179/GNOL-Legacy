class_name AnimatedFx2D
extends Sprite2D
## AnimatedFx2D — Plays Pixelbolt-rendered animated VFX sprite sheets (8-frame horizontal strips) and auto-frees (v4.11.0).

const FX_PATHS: Dictionary = {
	"slash_hit": "res://assets/v4_fx/fx_slash_hit.png",
	"crit_burst": "res://assets/v4_fx/fx_crit_burst.png",
	"fire_burst": "res://assets/v4_fx/fx_fire_burst.png",
	"frost_nova": "res://assets/v4_fx/fx_frost_nova.png",
	"slime_splash": "res://assets/v4_fx/fx_slime_splash.png",
	"heal_aura": "res://assets/v4_fx/fx_heal_aura.png",
	"level_up": "res://assets/v4_fx/fx_level_up.png",
	"shield_parry": "res://assets/v4_fx/fx_shield_parry.png",
	"dust_puff": "res://assets/v4_fx/fx_dust_puff.png",
	"portal_vortex": "res://assets/v4_fx/fx_portal_vortex.png",
}

static var _tex_cache: Dictionary = {}

var _fps: float = 18.0
var _elapsed: float = 0.0
var _total_frames: int = 8


static func spawn(parent: Node, fx_name: String, world_pos: Vector2, p_scale: float = 0.55, p_rot: float = 0.0, p_fps: float = 18.0) -> AnimatedFx2D:
	if parent == null or not FX_PATHS.has(fx_name):
		return null
	var path: String = str(FX_PATHS[fx_name])
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = _tex_cache.get(fx_name, null) as Texture2D
	if tex == null:
		tex = load(path) as Texture2D
		_tex_cache[fx_name] = tex
	var fx: AnimatedFx2D = AnimatedFx2D.new()
	fx.texture = tex
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.hframes = 8
	fx.vframes = 1
	fx.frame = 0
	fx._fps = maxf(6.0, p_fps)
	fx._total_frames = 8
	fx.global_position = world_pos
	fx.scale = Vector2(p_scale, p_scale)
	fx.rotation = p_rot
	fx.z_index = 14
	parent.add_child(fx)
	return fx


func _process(delta: float) -> void:
	_elapsed += delta
	var idx: int = int(_elapsed * _fps)
	if idx >= _total_frames:
		queue_free()
		return
	frame = idx
