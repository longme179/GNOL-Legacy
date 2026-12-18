class_name ArchiveCore2D
extends Node2D
## ArchiveCore2D — Central Archive Core Monument at Surface (0, -6) with 5 Boss Sockets & ambient glow (v4.8.0).

const CORE_CELL: Vector2i = Vector2i(0, -6)
const BOSS_SOCKETS: Array[Dictionary] = [
	{"id": "boss_briar_stag", "name": "Briar Stag Sovereign", "hint": "Mossy Guildlands (Ring 1, Surface)", "pos": Vector2(-14.0, -6.0), "color": Color(0.29, 0.88, 0.48)},
	{"id": "boss_tide_automaton", "name": "Sunken Tide Automaton", "hint": "Sunken Aqueduct (Ring 2 / Mine F6-10)", "pos": Vector2(-8.0, -14.0), "color": Color(0.31, 0.65, 1.0)},
	{"id": "boss_frost_archon", "name": "Frostglass Archon", "hint": "Frostglass Hollow (Ring 3 / Mine F11-15)", "pos": Vector2(0.0, -17.0), "color": Color(0.47, 0.94, 1.0)},
	{"id": "boss_ember_titan", "name": "Ember Basalt Titan", "hint": "Ember Caldera (Ring 4 / Mine F16-20)", "pos": Vector2(8.0, -14.0), "color": Color(1.0, 0.45, 0.20)},
	{"id": "boss_astral_wyrm", "name": "Astral Archive Wyrm", "hint": "Eclipse Awakening (Abyssal Mines F21-30)", "pos": Vector2(14.0, -6.0), "color": Color(0.91, 0.66, 1.0)},
]

var _prog_state: ProgressionState = null
var _chunk_mgr: ChunkManager2D = null
var _sprite: Sprite2D = null
var _light: PointLight2D = null
var _socket_dots: Array[Polygon2D] = []
var _label: Label = null
var _pulse_t: float = 0.0
var _lit_count: int = 0


func setup(p_chunks: ChunkManager2D, p_state: ProgressionState) -> void:
	_chunk_mgr = p_chunks
	_prog_state = p_state
	z_index = 2
	if _chunk_mgr != null:
		global_position = _chunk_mgr.cell_to_world_center(CORE_CELL)
	_build_visuals()
	refresh_sockets()


func _ready() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"boss_defeated", _on_boss_defeated)
		eb.connect(&"mine_floor_changed", _on_floor_changed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		if eb.is_connected(&"boss_defeated", _on_boss_defeated):
			eb.disconnect(&"boss_defeated", _on_boss_defeated)
		if eb.is_connected(&"mine_floor_changed", _on_floor_changed):
			eb.disconnect(&"mine_floor_changed", _on_floor_changed)


func _process(delta: float) -> void:
	if not visible or _light == null:
		return
	_pulse_t += delta * 2.2
	var base_e: float = 0.28 + float(_lit_count) * 0.08
	_light.energy = base_e + sin(_pulse_t) * 0.05


func _build_visuals() -> void:
	if _sprite != null:
		return
	_sprite = Sprite2D.new()
	var tex: Texture2D = load("res://assets/v4_sprites/v4_archive_core.png") as Texture2D
	if tex != null:
		_sprite.texture = tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(0.0, -8.0)
	add_child(_sprite)
	_socket_dots.clear()
	for sdef: Dictionary in BOSS_SOCKETS:
		var rim: Polygon2D = Polygon2D.new()
		rim.polygon = PackedVector2Array([Vector2(-3.8, 0.0), Vector2(0.0, -3.8), Vector2(3.8, 0.0), Vector2(0.0, 3.8)])
		rim.position = sdef["pos"] as Vector2
		rim.color = Color(0.08, 0.07, 0.10, 0.92)
		add_child(rim)
		var dot: Polygon2D = Polygon2D.new()
		dot.polygon = PackedVector2Array([Vector2(-2.6, 0.0), Vector2(0.0, -2.6), Vector2(2.6, 0.0), Vector2(0.0, 2.6)])
		dot.position = sdef["pos"] as Vector2
		dot.color = Color(0.24, 0.22, 0.28, 0.85)
		add_child(dot)
		_socket_dots.append(dot)
	_light = PointLight2D.new()
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.94, 0.78, 1.0), Color(0.70, 0.85, 1.0, 0.45), Color(0.0, 0.0, 0.0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 128
	gtex.height = 128
	_light.texture = gtex
	_light.texture_scale = 2.0
	_light.energy = 0.28
	add_child(_light)
	_label = Label.new()
	_label.text = "Archive Core (0/5)"
	_label.position = Vector2(-46.0, -36.0)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", UIThemeV4.TEXT_TITLE)
	_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.03, 0.95))
	_label.add_theme_constant_override("outline_size", 2)
	add_child(_label)


func refresh_sockets() -> void:
	_lit_count = 0
	for i: int in range(BOSS_SOCKETS.size()):
		var bid: String = str(BOSS_SOCKETS[i]["id"])
		var lit: bool = _prog_state != null and _prog_state.has_defeated_boss(bid)
		if lit:
			_lit_count += 1
		if i < _socket_dots.size():
			_socket_dots[i].color = BOSS_SOCKETS[i]["color"] as Color if lit else Color(0.24, 0.22, 0.28, 0.85)
	if _label != null:
		_label.text = "Archive Core (%d/5)" % _lit_count
	if _chunk_mgr != null:
		visible = (_chunk_mgr.active_floor == 0)


func is_interact_target(target_cell: Vector2i, player_cell: Vector2i) -> bool:
	if not visible:
		return false
	return Vector2(target_cell).distance_to(Vector2(CORE_CELL)) <= 2.2 or Vector2(player_cell).distance_to(Vector2(CORE_CELL)) <= 2.4


func inspect_core() -> String:
	refresh_sockets()
	var msg: String = ""
	var next_target: Dictionary = {}
	for sdef: Dictionary in BOSS_SOCKETS:
		if _prog_state == null or not _prog_state.has_defeated_boss(str(sdef["id"])):
			next_target = sdef
			break
	if next_target.is_empty():
		msg = "Archive Core Resonating (5/5)! All Gatekeepers vanquished — Abyssal Mastery achieved!"
	else:
		msg = "Archive Core (%d/5 lit) · Next Gatekeeper: %s — %s" % [_lit_count, str(next_target["name"]), str(next_target["hint"])]
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "core_activate")
	AnimatedFx2D.spawn(self, "portal_vortex", Vector2(0.0, -8.0), 0.65)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"toast_requested", msg, UIThemeV4.TEXT_TITLE)
		eb.emit_signal(&"vfx_burst_requested", global_position, Color(0.95, 0.86, 0.56), 12, 54.0)
	return msg


func _on_boss_defeated(_boss_id: String, _boss_name: String) -> void:
	refresh_sockets()


func _on_floor_changed(floor_idx: int) -> void:
	visible = (floor_idx == 0)
