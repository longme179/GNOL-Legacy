class_name PoiStitcher
extends RefCounted
## PoiStitcher — stitches hand-crafted POI tactical templates onto 32x32 chunks & verifies sockets (P2-T3).

const QUADRANT_ORIGINS: Array[Vector2i] = [
	Vector2i(3, 3),
	Vector2i(18, 3),
	Vector2i(3, 18),
	Vector2i(18, 18),
]
const QUADRANT_SPAN: int = 12


static func stitch_chunk_pois(
	grid: TacticalGrid,
	biome_id: StringName,
	chunk_coord: Vector2i,
	poi_templates_by_id: Dictionary,
	poi_rng: RandomNumberGenerator,
	start_cell: Vector2i,
	edge_gates: Array[Vector2i]
) -> Dictionary:
	var candidates: Array[Dictionary] = _collect_candidates(biome_id, poi_templates_by_id)
	var placed_pois: Array[Dictionary] = []
	var required_cells: Array[Vector2i] = []
	for gate: Vector2i in edge_gates:
		required_cells.append(gate)

	if not candidates.is_empty():
		var poi_count: int = poi_rng.randi_range(1, 2)
		var available_quads: Array[int] = [0, 1, 2, 3]
		for _i: int in range(poi_count):
			if available_quads.is_empty():
				break
			var q_pick: int = poi_rng.randi_range(0, available_quads.size() - 1)
			var quad_idx: int = available_quads[q_pick]
			available_quads.remove_at(q_pick)

			var tpl: Dictionary = candidates[poi_rng.randi_range(0, candidates.size() - 1)]
			var w: int = clampi(int(tpl.get("width", 8)), 4, QUADRANT_SPAN)
			var h: int = clampi(int(tpl.get("height", 8)), 4, QUADRANT_SPAN)
			var slack_x: int = maxi(0, QUADRANT_SPAN - w)
			var slack_z: int = maxi(0, QUADRANT_SPAN - h)
			var base_origin: Vector2i = QUADRANT_ORIGINS[quad_idx]
			var origin: Vector2i = Vector2i(
				base_origin.x + poi_rng.randi_range(0, slack_x),
				base_origin.y + poi_rng.randi_range(0, slack_z)
			)
			var placed: Dictionary = _stamp_poi_template(grid, tpl, origin)
			placed_pois.append(placed)
			required_cells.append(placed["entry_cell"] as Vector2i)
			for exit_cell: Vector2i in (placed["exit_cells"] as Array[Vector2i]):
				required_cells.append(exit_cell)

	var conn: Dictionary = ChunkConnectivity.validate_and_repair(grid, start_cell, required_cells)
	return {
		"chunk_coord": chunk_coord,
		"pois": placed_pois,
		"required_cells": required_cells,
		"connectivity": conn,
	}


static func _collect_candidates(biome_id: StringName, poi_templates_by_id: Dictionary) -> Array[Dictionary]:
	var biome_str: String = String(biome_id)
	var matching_ids: Array[String] = []
	var all_ids: Array[String] = []
	for key_var: Variant in poi_templates_by_id.keys():
		var poi_id: String = str(key_var)
		all_ids.append(poi_id)
		var rec: Dictionary = poi_templates_by_id[poi_id] as Dictionary
		var allowed: Variant = rec.get("biome_ids", [])
		if allowed is Array and ((allowed as Array).has(biome_str) or (allowed as Array).has("any")):
			matching_ids.append(poi_id)

	var chosen_ids: Array[String] = matching_ids if not matching_ids.is_empty() else all_ids
	chosen_ids.sort()
	var out: Array[Dictionary] = []
	for pid: String in chosen_ids:
		out.append(poi_templates_by_id[pid] as Dictionary)
	return out


static func _stamp_poi_template(grid: TacticalGrid, tpl: Dictionary, origin: Vector2i) -> Dictionary:
	var raw_layout: Array = tpl.get("layout", []) as Array
	var h: int = raw_layout.size()
	var w: int = int(tpl.get("width", 0))
	for row_idx: int in range(h):
		var row_str: String = str(raw_layout[row_idx])
		w = maxi(w, row_str.length())
		for col_idx: int in range(row_str.length()):
			var cell: Vector2i = Vector2i(origin.x + col_idx, origin.y + row_idx)
			if not grid.in_bounds(cell):
				continue
			_apply_layout_glyph(grid, cell, row_str.substr(col_idx, 1))

	var entry_dict: Dictionary = tpl.get("entry_socket", {}) as Dictionary
	var entry_cell: Vector2i = _resolve_socket_cell(grid, origin, entry_dict)
	_open_socket_approach(grid, entry_cell, str(entry_dict.get("dir", "W")))

	var exit_cells: Array[Vector2i] = []
	var raw_exits: Variant = tpl.get("exit_sockets", [])
	if raw_exits is Array:
		for ex_var: Variant in raw_exits as Array:
			if ex_var is Dictionary:
				var ex_dict: Dictionary = ex_var as Dictionary
				var ex_cell: Vector2i = _resolve_socket_cell(grid, origin, ex_dict)
				_open_socket_approach(grid, ex_cell, str(ex_dict.get("dir", "E")))
				exit_cells.append(ex_cell)

	var combos: Array[String] = []
	var raw_combos: Variant = tpl.get("hazard_combos", [])
	if raw_combos is Array:
		for c_var: Variant in raw_combos as Array:
			combos.append(str(c_var))

	return {
		"id": str(tpl.get("id", "")),
		"i18n_name_key": str(tpl.get("i18n_name_key", "")),
		"i18n_desc_key": str(tpl.get("i18n_desc_key", "")),
		"bounds": Rect2i(origin, Vector2i(w, h)),
		"entry_cell": entry_cell,
		"exit_cells": exit_cells,
		"hazard_combos": combos,
		"reward_tier_bonus": int(tpl.get("reward_tier_bonus", 0)),
	}


static func _apply_layout_glyph(grid: TacticalGrid, cell: Vector2i, glyph: String) -> void:
	grid.set_surface(cell, &"", -1)
	grid.set_gas_overlay(cell, &"", 0)
	match glyph:
		",":
			grid.set_base_terrain(cell, &"moss_grass")
		"~":
			grid.set_base_terrain(cell, &"shallow_water")
		"#":
			grid.set_base_terrain(cell, &"ruin_pillar", 2)
		"W":
			grid.set_base_terrain(cell, &"solid_wall")
		"O":
			grid.set_base_terrain(cell, &"stone_floor")
			grid.set_surface(cell, &"oil_slick", -1)
		"F":
			grid.set_base_terrain(cell, &"stone_floor")
			grid.set_surface(cell, &"burning_ember", 3)
		"I":
			grid.set_base_terrain(cell, &"stone_floor")
			grid.set_surface(cell, &"sheet_ice", -1)
		"^":
			grid.set_base_terrain(cell, &"chasm_pit")
		"B":
			grid.set_base_terrain(cell, &"stone_bridge")
		"R":
			grid.set_base_terrain(cell, &"resonance_rune")
		_:
			grid.set_base_terrain(cell, &"stone_floor")


static func _resolve_socket_cell(grid: TacticalGrid, origin: Vector2i, socket_dict: Dictionary) -> Vector2i:
	var local_arr: Variant = socket_dict.get("cell", [0, 0])
	var local_pos: Vector2i = Vector2i.ZERO
	if local_arr is Array and (local_arr as Array).size() >= 2:
		var arr: Array = local_arr as Array
		local_pos = Vector2i(int(arr[0]), int(arr[1]))
	var cell: Vector2i = GridCoords.clamp_to_bounds(origin + local_pos, Vector2i(grid.width, grid.height))
	grid.set_base_terrain(cell, &"stone_floor")
	grid.set_surface(cell, &"", -1)
	return cell


static func _open_socket_approach(grid: TacticalGrid, socket_cell: Vector2i, dir_code: String) -> void:
	var step: Vector2i = Vector2i.ZERO
	match dir_code:
		"N":
			step = GridCoords.DIR_NORTH
		"S":
			step = GridCoords.DIR_SOUTH
		"W":
			step = GridCoords.DIR_WEST
		"E":
			step = GridCoords.DIR_EAST
	var outer: Vector2i = socket_cell + step
	var tile: TileState = grid.get_tile(outer)
	if tile != null and not tile.is_walkable(false):
		tile.base_terrain = &"stone_floor"
		tile.structural_hp = 0
