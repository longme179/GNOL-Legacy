extends SceneTree
## Headless deterministic test suite for P1-T1: TileState, TacticalGrid & tactical_tiles.json.

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_test_eight_interactive_tiles_and_json()
	_test_json_roundtrip()
	_test_tick_order_and_fire_damage()
	_test_smoke_overlay_and_expiry()
	_test_resonance_rune_charging()

	if _failures.is_empty():
		print("[PASS] test_tactical_grid.gd: all assertions passed.")
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _test_eight_interactive_tiles_and_json() -> void:
	var grid: TacticalGrid = TacticalGrid.new(6, 4)
	grid.set_base_terrain(Vector2i(0, 0), &"shallow_water")
	grid.set_base_terrain(Vector2i(1, 0), &"moss_grass")
	grid.set_surface(Vector2i(2, 0), &"burning_ember", 2)
	grid.set_surface(Vector2i(3, 0), &"oil_slick", -1)
	grid.set_surface(Vector2i(4, 0), &"sheet_ice", -1)
	grid.set_base_terrain(Vector2i(5, 0), &"ruin_pillar")
	grid.set_base_terrain(Vector2i(0, 1), &"chasm_pit")
	grid.set_base_terrain(Vector2i(1, 1), &"resonance_rune")

	_assert(grid.get_tile(Vector2i(0, 0)).is_walkable(false), "shallow_water walkable")
	_assert(grid.get_tile(Vector2i(1, 0)).is_walkable(false), "moss_grass walkable")
	_assert(grid.get_tile(Vector2i(2, 0)).surface_state == &"burning_ember", "burning_ember set")
	_assert(grid.get_tile(Vector2i(3, 0)).surface_state == &"oil_slick", "oil_slick set")
	_assert(grid.get_tile(Vector2i(4, 0)).surface_state == &"sheet_ice", "sheet_ice set")

	var pillar: TileState = grid.get_tile(Vector2i(5, 0))
	_assert(pillar.blocks_movement() and pillar.blocks_los(), "ruin_pillar blocks move & los")
	_assert(pillar.structural_hp == 2, "ruin_pillar default structural_hp == 2")

	var chasm: TileState = grid.get_tile(Vector2i(0, 1))
	_assert(chasm.is_hazard_pit(), "chasm_pit is hazard pit")
	_assert(not chasm.is_walkable(false) and chasm.is_walkable(true), "chasm_pit flying only")

	var rune: TileState = grid.get_tile(Vector2i(1, 1))
	_assert(rune.base_terrain == &"resonance_rune" and rune.is_walkable(false), "resonance_rune walkable")

	var raw_json: String = FileAccess.get_file_as_string("res://data/tiles/tactical_tiles.json")
	var parsed: Variant = JSON.parse_string(raw_json)
	_assert(parsed is Dictionary, "tactical_tiles.json parses as Dictionary")
	if parsed is Dictionary:
		var doc: Dictionary = parsed as Dictionary
		_assert(int(doc.get("schema_version", 0)) == 1, "tactical_tiles.json schema_version == 1")
		var tiles_arr: Array = doc.get("tiles", []) as Array
		var ids: Dictionary = {}
		for entry: Variant in tiles_arr:
			if entry is Dictionary:
				var d: Dictionary = entry as Dictionary
				ids[str(d.get("id", ""))] = d
		for req_id: String in ["shallow_water", "moss_grass", "burning_ember", "oil_slick", "sheet_ice", "ruin_pillar", "chasm_pit", "resonance_rune"]:
			_assert(ids.has(req_id), "tactical_tiles.json contains " + req_id)


func _test_json_roundtrip() -> void:
	var grid: TacticalGrid = TacticalGrid.new(4, 3)
	grid.set_base_terrain(Vector2i(1, 0), &"moss_grass")
	grid.set_surface(Vector2i(1, 0), &"burning_ember", 2)
	grid.set_gas_overlay(Vector2i(1, 0), &"smoke_cloud", 2)
	grid.set_occupant(Vector2i(1, 0), &"player")
	grid.set_base_terrain(Vector2i(2, 1), &"ruin_pillar", 2)
	grid.set_base_terrain(Vector2i(3, 2), &"resonance_rune")
	grid.get_tile(Vector2i(3, 2)).rune_charge = 1
	grid.get_tile(Vector2i(3, 2)).rune_cooldown = 2
	grid.get_tile(Vector2i(3, 2)).rune_tide_used = true

	var json_str: String = JSON.stringify(grid.to_dict())
	var decoded_var: Variant = JSON.parse_string(json_str)
	_assert(decoded_var is Dictionary, "roundtrip JSON parses back to Dictionary")
	var restored: TacticalGrid = TacticalGrid.from_dict(decoded_var as Dictionary)

	_assert(restored.width == 4 and restored.height == 3, "roundtrip dimensions preserved")
	var t1: TileState = restored.get_tile(Vector2i(1, 0))
	_assert(t1.base_terrain == &"moss_grass", "roundtrip base_terrain")
	_assert(t1.surface_state == &"burning_ember", "roundtrip surface_state")
	_assert(t1.ttl == 2 and t1.smoke_ttl == 2, "roundtrip ttl & smoke_ttl")
	_assert(t1.occupant_id == &"player", "roundtrip occupant_id")
	var t2: TileState = restored.get_tile(Vector2i(2, 1))
	_assert(t2.structural_hp == 2, "roundtrip structural_hp")
	var t3: TileState = restored.get_tile(Vector2i(3, 2))
	_assert(t3.rune_charge == 1 and t3.rune_cooldown == 2 and t3.rune_tide_used, "roundtrip rune state")


func _test_tick_order_and_fire_damage() -> void:
	var grid: TacticalGrid = TacticalGrid.new(4, 3)
	# Intentionally set cells out of order to verify strict (z ASC, x ASC) processing.
	grid.set_base_terrain(Vector2i(2, 2), &"moss_grass")
	grid.set_surface(Vector2i(2, 2), &"burning_ember", 1)
	grid.set_occupant(Vector2i(2, 2), &"grunt_b")

	grid.set_surface(Vector2i(3, 0), &"burning_ember", 2)
	grid.set_occupant(Vector2i(3, 0), &"wisp_flying")

	grid.set_surface(Vector2i(1, 0), &"burning_ember", 2)
	grid.set_occupant(Vector2i(1, 0), &"grunt_a")

	var registry: Dictionary = {
		&"grunt_a": {"hp": 4, "tags": ["INSECT"]},
		&"wisp_flying": {"hp": 3, "tags": ["ELEMENTAL", "Flying"]},
		&"grunt_b": {"hp": 4, "tags": ["NORMAL"]},
	}
	var events: Array[Dictionary] = grid.tick_environment_step1(registry)
	var dmg_cells: Array[Vector2i] = []
	for ev: Dictionary in events:
		if str(ev.get("type", "")) == "env_fire_damage":
			var c: Array = ev["cell"] as Array
			dmg_cells.append(Vector2i(int(c[0]), int(c[1])))

	_assert(dmg_cells.size() == 2, "exactly 2 ground units took ember fire damage")
	if dmg_cells.size() == 2:
		_assert(dmg_cells[0] == Vector2i(1, 0) and dmg_cells[1] == Vector2i(2, 2), "events ordered (z ASC, x ASC)")
	_assert(int(registry[&"grunt_a"]["hp"]) == 3, "grunt_a hp 4 -> 3")
	_assert(int(registry[&"wisp_flying"]["hp"]) == 3, "Flying unit immune to Burning Ember")
	_assert(int(registry[&"grunt_b"]["hp"]) == 3, "grunt_b hp 4 -> 3")
	_assert(grid.get_tile(Vector2i(2, 2)).surface_state == &"", "burning_ember expired at ttl 0")
	_assert(grid.get_tile(Vector2i(2, 2)).base_terrain == &"stone_floor", "expired moss_grass ember becomes Ash stone_floor")


func _test_smoke_overlay_and_expiry() -> void:
	var grid: TacticalGrid = TacticalGrid.new(3, 3)
	grid.set_base_terrain(Vector2i(1, 1), &"moss_grass")
	grid.set_surface(Vector2i(1, 1), &"burning_ember", 2)
	grid.set_gas_overlay(Vector2i(1, 1), &"smoke_cloud", 2)
	grid.set_surface(Vector2i(0, 2), &"smoke_cloud", 1)

	_assert(grid.get_tile(Vector2i(1, 1)).blocks_los(), "smoke overlay blocks LoS")
	_assert(grid.get_tile(Vector2i(0, 2)).blocks_los(), "smoke_cloud surface blocks LoS")

	grid.tick_environment_step1({})
	_assert(grid.get_tile(Vector2i(1, 1)).smoke_ttl == 1, "overlay smoke_ttl 2 -> 1")
	_assert(grid.get_tile(Vector2i(1, 1)).blocks_los(), "overlay smoke still blocks LoS at ttl 1")
	_assert(grid.get_tile(Vector2i(0, 2)).surface_state == &"", "direct smoke_cloud expired after 1 tick")
	_assert(not grid.get_tile(Vector2i(0, 2)).blocks_los(), "cleared smoke_cloud no longer blocks LoS")

	grid.tick_environment_step1({})
	_assert(grid.get_tile(Vector2i(1, 1)).smoke_ttl == 0, "overlay smoke_ttl expires to 0")
	_assert(not grid.get_tile(Vector2i(1, 1)).blocks_los(), "cleared overlay smoke no longer blocks LoS")


func _test_resonance_rune_charging() -> void:
	var grid: TacticalGrid = TacticalGrid.new(3, 1)
	grid.set_base_terrain(Vector2i(0, 0), &"resonance_rune")
	grid.set_occupant(Vector2i(0, 0), &"player")
	grid.set_base_terrain(Vector2i(1, 0), &"resonance_rune")
	grid.set_surface(Vector2i(1, 0), &"muted_rune", -1)
	grid.set_occupant(Vector2i(1, 0), &"enemy_1")
	grid.set_base_terrain(Vector2i(2, 0), &"resonance_rune")
	grid.get_tile(Vector2i(2, 0)).rune_cooldown = 1
	grid.set_occupant(Vector2i(2, 0), &"enemy_2")

	var ev1: Array[Dictionary] = grid.tick_environment_step1({})
	_assert(grid.get_tile(Vector2i(0, 0)).rune_charge == 1, "rune charges +1 when occupied")
	_assert(grid.get_tile(Vector2i(1, 0)).rune_charge == 0, "muted_rune does not charge")
	_assert(grid.get_tile(Vector2i(2, 0)).rune_charge == 0 and grid.get_tile(Vector2i(2, 0)).rune_cooldown == 0, "cooldown decrements without charging")
	_assert(ev1.size() == 1 and str(ev1[0].get("type", "")) == "rune_charge", "rune_charge event emitted")

	grid.tick_environment_step1({})
	_assert(grid.get_tile(Vector2i(0, 0)).rune_charge == 2, "rune charges up to cap 2")
	_assert(grid.get_tile(Vector2i(2, 0)).rune_charge == 1, "rune charges after cooldown hits 0")
	grid.tick_environment_step1({})
	_assert(grid.get_tile(Vector2i(0, 0)).rune_charge == 2, "rune charge stays capped at 2")
