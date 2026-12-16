class_name TombstoneVisual2D
extends Node2D
## TombstoneVisual2D — Visible carved rune Tombstone marker + cyan soul glow + [E] prompt (fixes invisible tombstone bug in v4.7.0).

var _sprite: Sprite2D = null
var _light: PointLight2D = null
var _label: Label = null
var _pulse: float = 0.0


func _ready() -> void:
	z_index = 4
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/v4_sprites/v4_tombstone.png") as Texture2D
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.75, 0.75)
	_sprite.position = Vector2(0.0, -4.0)
	add_child(_sprite)

	_light = PointLight2D.new()
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.width = 64; gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(0.45, 0.92, 1.0, 1.0), Color(0.25, 0.65, 0.95, 0.35), Color(0, 0, 0, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gt.gradient = g
	_light.texture = gt
	_light.texture_scale = 1.25
	_light.energy = 0.42
	add_child(_light)

	_label = Label.new()
	_label.text = "Tombstone [E]"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-46.0, 10.0)
	_label.custom_minimum_size = Vector2(92.0, 14.0)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color(0.66, 0.96, 1.0, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09, 0.95))
	_label.add_theme_constant_override("outline_size", 2)
	add_child(_label)
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse += delta * 2.8
	if _light != null:
		_light.energy = 0.38 + sin(_pulse) * 0.12
	if _label != null:
		_label.position.y = 10.0 + sin(_pulse) * 1.2


func sync_tombstone(tombstone: Dictionary, chunk_mgr: ChunkManager2D) -> void:
	if tombstone.is_empty() or chunk_mgr == null:
		visible = false
		return
	var t_floor: int = int(tombstone.get("floor", -1))
	if t_floor != chunk_mgr.active_floor:
		visible = false
		return
	var cell: Vector2i = Vector2i(int(tombstone.get("x", 0)), int(tombstone.get("y", 0)))
	global_position = chunk_mgr.cell_to_world_center(cell)
	var cnt: int = (tombstone.get("items", []) as Array).size()
	if _label != null:
		_label.text = "Tombstone (%d) [E]" % cnt
	visible = true
