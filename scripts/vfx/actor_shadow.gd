class_name ActorShadow
extends RefCounted
## ActorShadow — Shared stepped-alpha pixel contact shadow that grounds players, NPCs, enemies, bosses & loot (v4.9.0).

const SHADOW_PATH: String = "res://assets/v4_sprites/v4_soft_shadow.png"


static func make(width_px: float, y_off: float = 1.0) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = "Shadow"
	s.texture = load(SHADOW_PATH) as Texture2D
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(width_px / 16.0, width_px / 16.0)
	s.position = Vector2(0.0, y_off)
	s.z_index = -1
	return s
