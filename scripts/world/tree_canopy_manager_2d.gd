class_name TreeCanopyManager2D
extends Node2D
## TreeCanopyManager2D — Renders tall 3x5 painterly Oak & Frost Pine canopies above 1x1 choppable stumps,
## smoothly fading the trunk & leaves to alpha 0.22 when the player walks behind them while keeping the 1x1 stump 100% opaque (v4.7.0).

var _chunk_mgr: ChunkManager2D = null
var _player: PlayerController2D = null
var _tex_oak: Texture2D = null
var _tex_frost: Texture2D = null
var _tex_ember: Texture2D = null
var _tex_ember_stump: Texture2D = null
var _canopies: Dictionary = {} # Vector2i -> Sprite2D
var _ember_stumps: Dictionary = {} # Vector2i -> Sprite2D


func setup(p_chunks: ChunkManager2D, p_player: PlayerController2D) -> void:
	_chunk_mgr = p_chunks
	_player = p_player
	y_sort_enabled = true
	z_index = 0
	_tex_oak = load("res://assets/v4_sprites/v4_tree_oak_tall.png") as Texture2D
	_tex_frost = load("res://assets/v4_sprites/v4_tree_frost_tall.png") as Texture2D
	_tex_ember = load("res://assets/v4_sprites/v4_tree_ember_tall.png") as Texture2D
	_tex_ember_stump = load("res://assets/v4_sprites/v4_stump_ember.png") as Texture2D


func clear_all() -> void:
	for k: Variant in _canopies.keys():
		var sp: Node = _canopies[k] as Node
		if is_instance_valid(sp):
			sp.queue_free()
	_canopies.clear()
	for k2: Variant in _ember_stumps.keys():
		var st: Node = _ember_stumps[k2] as Node
		if is_instance_valid(st): st.queue_free()
	_ember_stumps.clear()


func sync_tree_cell(cell: Vector2i, obj_tile_id: int) -> void:
	if obj_tile_id == 0 or obj_tile_id == 1:
		var sp: Sprite2D = _canopies.get(cell, null) as Sprite2D
		if sp == null or not is_instance_valid(sp):
			sp = Sprite2D.new()
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.centered = false
			sp.position = Vector2(float(cell.x * 16) + 8.0, float(cell.y * 16) + 12.0)
			sp.offset = Vector2(-24.0, -76.0)
			add_child(sp)
			_canopies[cell] = sp
		var is_ember: bool = obj_tile_id == 1 and _chunk_mgr != null and _chunk_mgr.generator != null and str(_chunk_mgr.generator.get_biome_for_cell(cell, _chunk_mgr.active_floor).get("id", "")) == "ember_caldera"
		sp.texture = _tex_ember if is_ember else (_tex_frost if obj_tile_id == 1 else _tex_oak)
		if is_ember and not _ember_stumps.has(cell):
			var st: Sprite2D = Sprite2D.new(); st.texture = _tex_ember_stump; st.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			st.scale = Vector2(0.5, 0.5); st.position = Vector2(float(cell.x * 16) + 8.0, float(cell.y * 16) + 8.0); st.z_index = -1
			add_child(st); _ember_stumps[cell] = st
	else:
		if _canopies.has(cell):
			var old: Node = _canopies[cell] as Node
			if is_instance_valid(old): old.queue_free()
			_canopies.erase(cell)
		if _ember_stumps.has(cell):
			var old_s: Node = _ember_stumps[cell] as Node
			if is_instance_valid(old_s): old_s.queue_free()
			_ember_stumps.erase(cell)


func _process(delta: float) -> void:
	if _player == null or _chunk_mgr == null or _canopies.is_empty():
		return
	var ppos: Vector2 = _player.global_position
	var fade_speed: float = minf(1.0, delta * 9.0)
	for cell_v: Variant in _canopies.keys():
		var sp: Sprite2D = _canopies[cell_v] as Sprite2D
		if not is_instance_valid(sp):
			continue
		var cell: Vector2i = cell_v as Vector2i
		var stump_pos: Vector2 = _chunk_mgr.cell_to_world_center(cell)
		# Player is behind the tall trunk/canopy if above stump Y (within 74px north) and horizontally overlapping
		var behind: bool = (ppos.y < stump_pos.y + 2.0 and ppos.y > stump_pos.y - 74.0 and absf(ppos.x - stump_pos.x) <= 23.0)
		var target_a: float = 0.22 if behind else 1.0
		sp.modulate.a = lerpf(sp.modulate.a, target_a, fade_speed)
