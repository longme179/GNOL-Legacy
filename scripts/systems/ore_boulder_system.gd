class_name OreBoulderSystem
extends Node2D
## OreBoulderSystem — Stage B: 2x2 Bulk Ore Boulders (1,800 ore yield, 8 perimeter drills, Bedrock Tap infinite trickle) (v4.7.0).

const DEFAULT_RESERVE: int = 1800
const BEDROCK_TAP_RATE_SEC: float = 12.0
const BOULDER_SPRITES: Dictionary = {
	"ore_copper": "res://assets/v4_sprites/v4_boulder_copper.png",
	"ore_iron": "res://assets/v4_sprites/v4_boulder_iron.png",
	"ore_frostglass": "res://assets/v4_sprites/v4_boulder_frostglass.png",
	"ore_emberite": "res://assets/v4_sprites/v4_boulder_emberite.png",
}

var _chunk_mgr: ChunkManager2D = null
var _boulders: Dictionary = {} # "f<floor>:x,y" -> {"floor": int, "x": int, "y": int, "ore_id": String, "remaining": int, "depleted": bool}
var _sprites: Dictionary = {} # key -> Sprite2D
var _tex_by_ore: Dictionary = {}


func setup(p_chunks: ChunkManager2D) -> void:
	_chunk_mgr = p_chunks
	z_index = 2
	for oid: Variant in BOULDER_SPRITES.keys():
		var p: String = str(BOULDER_SPRITES[oid])
		if ResourceLoader.exists(p):
			_tex_by_ore[str(oid)] = load(p) as Texture2D


func ensure_floor_boulders(floor_idx: int, world_seed: int) -> void:
	# Deterministic placement of 3 rich 2x2 Ore Boulders per Ring/Stratum
	var ore_id: String = _ore_for_floor(floor_idx)
	var anchors: Array[Vector2i] = [
		Vector2i(14 + (absi(world_seed + floor_idx * 17) % 6), -12),
		Vector2i(-16, 12 + (absi(world_seed + floor_idx * 31) % 6)),
		Vector2i(18, 16),
	]
	for cell: Vector2i in anchors:
		var k: String = _key(floor_idx, cell)
		if not _boulders.has(k):
			_boulders[k] = {
				"floor": floor_idx, "x": cell.x, "y": cell.y,
				"ore_id": ore_id, "remaining": DEFAULT_RESERVE, "depleted": false
			}
	rebuild_visuals(floor_idx)


func register_boulder(floor_idx: int, cell: Vector2i, ore_id: String, reserve: int = DEFAULT_RESERVE) -> void:
	var k: String = _key(floor_idx, cell)
	_boulders[k] = {"floor": floor_idx, "x": cell.x, "y": cell.y, "ore_id": ore_id, "remaining": reserve, "depleted": false}
	if _chunk_mgr != null and _chunk_mgr.active_floor == floor_idx:
		rebuild_visuals(floor_idx)


func find_boulder_adjacent_to(floor_idx: int, drill_cell: Vector2i) -> String:
	# A 2x2 boulder occupies (bx..bx+1, by..by+1); up to 8 perimeter cells can mount drills!
	for k_v: Variant in _boulders.keys():
		var b: Dictionary = _boulders[k_v] as Dictionary
		if int(b.get("floor", -1)) != floor_idx:
			continue
		var bx: int = int(b.get("x", 0))
		var by: int = int(b.get("y", 0))
		var dx: int = clampi(drill_cell.x, bx, bx + 1) - drill_cell.x
		var dy: int = clampi(drill_cell.y, by, by + 1) - drill_cell.y
		if absi(dx) + absi(dy) == 1:
			return str(k_v)
	return ""


func extract_from_boulder(boulder_key: String, qty: int = 1) -> Dictionary:
	if not _boulders.has(boulder_key):
		return {}
	var b: Dictionary = _boulders[boulder_key] as Dictionary
	var ore_id: String = str(b.get("ore_id", "ore_copper"))
	var rem: int = int(b.get("remaining", 0))
	if rem > 0:
		var mined: int = mini(rem, qty)
		b["remaining"] = rem - mined
		if int(b["remaining"]) <= 0:
			b["depleted"] = true
			var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
			if eb != null:
				eb.emit_signal(&"toast_requested", "Ore Boulder converted to Bedrock Tap (infinite trickle)!", Color(0.68, 0.92, 1.0))
		return {"ore_id": ore_id, "qty": mined, "bedrock_tap": false}
	# Depleted boulders become permanent Bedrock Taps (infinite steady trickle!)
	return {"ore_id": ore_id, "qty": 1, "bedrock_tap": true}


func rebuild_visuals(active_floor: int) -> void:
	for sp_v: Variant in _sprites.values():
		var sp: Node = sp_v as Node
		if is_instance_valid(sp):
			sp.queue_free()
	_sprites.clear()
	if _chunk_mgr == null:
		return
	for k_v: Variant in _boulders.keys():
		var b: Dictionary = _boulders[k_v] as Dictionary
		if int(b.get("floor", -1)) != active_floor:
			continue
		var sp: Sprite2D = Sprite2D.new()
		var oid: String = str(b.get("ore_id", "ore_copper"))
		sp.texture = _tex_by_ore.get(oid, _tex_by_ore.get("ore_copper", null)) as Texture2D
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.centered = false
		sp.position = Vector2(float(int(b.get("x", 0)) * 16), float(int(b.get("y", 0)) * 16))
		if bool(b.get("depleted", false)):
			sp.modulate = Color(0.65, 0.78, 0.90, 0.92)
		add_child(sp)
		_sprites[str(k_v)] = sp


func get_boulder_count(floor_idx: int) -> int:
	var n: int = 0
	for b_v: Variant in _boulders.values():
		if int((b_v as Dictionary).get("floor", -1)) == floor_idx:
			n += 1
	return n


func to_dict() -> Dictionary:
	return _boulders.duplicate(true)


func apply_dict(d: Dictionary) -> void:
	_boulders = d.duplicate(true)


func _key(floor_idx: int, cell: Vector2i) -> String:
	return "f%d:%d,%d" % [floor_idx, cell.x, cell.y]


func _ore_for_floor(floor_idx: int) -> String:
	if floor_idx == 0: return "ore_copper"
	if floor_idx <= 4: return "ore_copper"
	if floor_idx <= 9: return "ore_iron"
	if floor_idx <= 14: return "ore_frostglass"
	return "ore_emberite"
