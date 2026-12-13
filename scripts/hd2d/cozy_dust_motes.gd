class_name CozyDustMotes
extends CPUParticles3D
## CozyDustMotes — single-draw-call gl_compatibility ambient particle motes (P4-T2).


func set_tint(tint: Color) -> void:
	color = Color(tint.r, tint.g, tint.b, 1.0)
