class_name WorldGenerator2D
extends RefCounted
## WorldGenerator2D — Inverted Concentric Contraction (Rings 0-4), Recursive Strata, Re-Fracture & Natural-Tile-Only Eruption (v4.7.0).

const TILE_SIZE: int = 16
const CHUNK_SIZE: int = 32

var world_seed: int = 20260401
var eclipse_awakened: bool = false
var stratum_seed_offsets: Dictionary = {} # floor_idx -> int offset from Re-Fracture
var _noise_elev: FastNoiseLite = null
var _noise_wall: FastNoiseLite = null
var _noise_ore: FastNoiseLite = null


func _init(p_seed: int = 20260401) -> void:
	world_seed = p_seed
	_noise_elev = FastNoiseLite.new(); _noise_elev.seed = world_seed; _noise_elev.frequency = 0.045
	_noise_wall = FastNoiseLite.new(); _noise_wall.seed = world_seed + 1337; _noise_wall.frequency = 0.075
	_noise_ore = FastNoiseLite.new(); _noise_ore.seed = world_seed + 7919; _noise_ore.frequency = 0.16


func get_ring_index(cell: Vector2i) -> int:
	# Stage C: Inverted Concentric Contraction (Ring 0 Core -> Ring 4 Outer Void)
	var dist: float = Vector2(cell).length()
	if dist < 16.0: return 0
	if dist < 68.0: return 1
	if dist < 130.0: return 2
	if dist < 195.0: return 3
	return 4


func get_stratum_mutator(mine_floor: int) -> Dictionary:
	if mine_floor <= 20: return {}
	var idx: int = ((mine_floor - 21) / 3) % 3
	if idx == 0: return {"id": "dim_light", "name": "Abyssal Shroud", "desc": "Reduced torch reach — bring Flare Lanterns."}
	if idx == 1: return {"id": "corrosive_air", "name": "Corrosive Drift", "desc": "Tools wear 25% faster — carry Scrap Parts."}
	return {"id": "magnetic_kb", "name": "Magnetic Pulse", "desc": "Enhanced knockback — clamp foes against chasms."}


func get_biome_for_cell(cell: Vector2i, mine_floor: int = 0) -> Dictionary:
	if mine_floor >= 1:
		if mine_floor <= 4:
			return {"id": "mossy_guildlands", "name": "Copper Mines (F%d)" % mine_floor, "ground_tile": 14, "alt_ground": 8, "wall_tile": 1, "ore_tile": 4, "tree_tile": -1}
		if mine_floor <= 9:
			return {"id": "sunken_aqueduct", "name": "Iron Depths (F%d)" % mine_floor, "ground_tile": 14, "alt_ground": 8, "wall_tile": 3, "ore_tile": 5, "tree_tile": -1}
		if mine_floor <= 14:
			return {"id": "frostglass_hollow", "name": "Frostglass Caverns (F%d)" % mine_floor, "ground_tile": 11, "alt_ground": 14, "wall_tile": 7, "ore_tile": 6, "tree_tile": -1}
		if mine_floor <= 20:
			return {"id": "ember_caldera", "name": "Emberite Abyss (F%d)" % mine_floor, "ground_tile": 12, "alt_ground": 14, "wall_tile": 9, "ore_tile": 8, "tree_tile": -1}
		var mut: Dictionary = get_stratum_mutator(mine_floor)
		return {"id": "ember_caldera", "name": "Stratum -1 F%d [%s]" % [mine_floor, str(mut.get("name", "Abyss"))], "ground_tile": 12, "alt_ground": 11, "wall_tile": 9, "ore_tile": 8, "tree_tile": -1}

	var dist: float = Vector2(cell).length()
	var gd: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null
	if gd != null:
		var biomes: Dictionary = gd.get("biomes_by_id") as Dictionary
		for bm_v: Variant in biomes.values():
			var bm: Dictionary = bm_v as Dictionary
			if dist >= float(bm.get("ring_min", 0)) and dist < float(bm.get("ring_max", 999)):
				return bm
	return {"id": "mossy_guildlands", "name": "Mossy Guildlands", "ground_tile": 0, "alt_ground": 1, "wall_tile": 1, "ore_tile": 4, "tree_tile": 0}


func generate_cell(cell: Vector2i, mine_floor: int = 0) -> Dictionary:
	if mine_floor >= 1:
		return _generate_mine_cell(cell, mine_floor)
	return _generate_surface_cell(cell)


func _generate_surface_cell(cell: Vector2i) -> Dictionary:
	var bm: Dictionary = get_biome_for_cell(cell, 0)
	var dist: float = Vector2(cell).length()
	var n_elev: float = _noise_elev.get_noise_2d(float(cell.x), float(cell.y))
	var n_wall: float = _noise_wall.get_noise_2d(float(cell.x), float(cell.y))
	var n_ore: float = _noise_ore.get_noise_2d(float(cell.x), float(cell.y))

	if dist <= 11.0:
		var g_tile: int = 0 if n_elev >= -0.08 else 1
		if cell == Vector2i(4, -3): return {"ground": 15, "wall": 14, "object": -1}
		if cell == Vector2i(-3, -2): return {"ground": 9, "wall": -1, "object": 2}
		if cell == Vector2i(3, 2): return {"ground": 9, "wall": -1, "object": 6}
		if cell == Vector2i(0, -3): return {"ground": 9, "wall": -1, "object": 9}
		if cell.x >= 5 and cell.x <= 9 and cell.y >= 3 and cell.y <= 7: return {"ground": 5, "wall": -1, "object": -1}
		if cell.x >= -8 and cell.x <= -5 and cell.y >= 3 and cell.y <= 5: return {"ground": 3, "wall": -1, "object": -1}
		return {"ground": g_tile, "wall": -1, "object": -1}

	if cell == Vector2i(0, -48) or cell == Vector2i(96, 0) or cell == Vector2i(0, 165) or cell == Vector2i(-220, 0):
		return {"ground": 8, "wall": -1, "object": 10}

	if n_elev < -0.34:
		var is_deep_interior: bool = n_elev < -0.50 and _noise_elev.get_noise_2d(float(cell.x), float(cell.y - 1)) < -0.34 and _noise_elev.get_noise_2d(float(cell.x + 1), float(cell.y)) < -0.34 and _noise_elev.get_noise_2d(float(cell.x), float(cell.y + 1)) < -0.34 and _noise_elev.get_noise_2d(float(cell.x - 1), float(cell.y)) < -0.34
		var liquid: int = 13 if str(bm.get("id", "")) == "ember_caldera" else (6 if is_deep_interior else 5)
		return {"ground": liquid, "wall": -1, "object": -1}

	var ground_id: int = int(bm.get("ground_tile", 0)) if n_elev >= -0.05 else int(bm.get("alt_ground", 1))
	var wall_id: int = -1
	var obj_id: int = -1

	if n_wall > 0.24:
		# Bridge #4: Natural-Tile-Only Phase-2 Diagonal Eruption (never overwrites player deltas!)
		if eclipse_awakened and absi(cell.x - cell.y) <= 10 and n_ore > 0.20:
			wall_id = 8 if (cell.x + cell.y) > 0 else 7
		elif n_ore > 0.36:
			wall_id = int(bm.get("ore_tile", 4))
		else:
			wall_id = int(bm.get("wall_tile", 1))
	else:
		var h: int = absi(hash("%d:%d:%d" % [world_seed, cell.x, cell.y])) % 100
		if h < 4: obj_id = int(bm.get("tree_tile", 0))
		elif h == 6: obj_id = 11

	return {"ground": ground_id, "wall": wall_id, "object": obj_id}


func _generate_mine_cell(cell: Vector2i, mine_floor: int) -> Dictionary:
	var bm: Dictionary = get_biome_for_cell(cell, mine_floor)
	var dist: float = Vector2(cell).length()
	var rf_off: int = int(stratum_seed_offsets.get(mine_floor, 0))
	if cell == Vector2i(0, 0): return {"ground": 15, "wall": 15, "object": -1}
	if cell == Vector2i(0, -2): return {"ground": 14, "wall": -1, "object": 8}
	if dist <= 5.0: return {"ground": int(bm.get("ground_tile", 14)), "wall": -1, "object": -1}

	var down_x: int = ((world_seed + rf_off + mine_floor * 37) % 19) - 9
	var down_y: int = ((world_seed + rf_off + mine_floor * 53) % 19) - 9
	if absi(down_x) < 6: down_x = 8 if down_x >= 0 else -8
	if cell == Vector2i(down_x, down_y): return {"ground": 15, "wall": 14, "object": -1}

	if absi(cell.x) >= 24 or absi(cell.y) >= 24:
		return {"ground": 14, "wall": 9, "object": -1}

	var n_wall: float = _noise_wall.get_noise_2d(float(cell.x + mine_floor * 97 + rf_off), float(cell.y - mine_floor * 61))
	var n_ore: float = _noise_ore.get_noise_2d(float(cell.x - mine_floor * 41 + rf_off), float(cell.y + mine_floor * 83))
	var wall_id: int = -1
	if n_wall > 0.04:
		wall_id = int(bm.get("ore_tile", 4)) if n_ore > 0.22 else int(bm.get("wall_tile", 1))
	return {"ground": int(bm.get("ground_tile", 14)), "wall": wall_id, "object": -1}
