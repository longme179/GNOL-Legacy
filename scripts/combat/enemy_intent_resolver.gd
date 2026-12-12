class_name EnemyIntentResolver
extends RefCounted
## EnemyIntentResolver — canonical IntentPattern taxonomy & dynamic target cell resolution (P1-T4).

const INTENT_FAMILIES: Array[StringName] = [
	&"MELEE_CLEAVE",
	&"LINEAR_CHARGE",
	&"LOBBED_MORTAR",
	&"GRAPPLING_FORCE",
	&"ELEMENTAL_SEED",
	&"REACTIVE_STANCE",
	&"SUMMON_ANCHOR",
]

const LOCK_MODES: Array[StringName] = [
	&"ACTOR_RELATIVE",
	&"ACTOR_FACING_RAY",
	&"WORLD_CELL_LOCKED",
	&"ACTOR_RING",
	&"ACTOR_FACING_EDGE",
]

const FAMILY_COLORS: Dictionary = {
	&"MELEE_CLEAVE": Color("#FF5A5F"),
	&"LINEAR_CHARGE": Color("#FF9F1C"),
	&"LOBBED_MORTAR": Color("#FFD166"),
	&"GRAPPLING_FORCE": Color("#B565F7"),
	&"ELEMENTAL_SEED": Color("#2EC4B6"),
	&"REACTIVE_STANCE": Color("#4EA8DE"),
	&"SUMMON_ANCHOR": Color("#80ED99"),
}


static func normalize_cardinal(dir: Vector2i) -> Vector2i:
	if dir == Vector2i.ZERO:
		return GridCoords.DIR_SOUTH
	if absi(dir.x) >= absi(dir.y):
		return Vector2i(signi(dir.x), 0)
	return Vector2i(0, signi(dir.y))


static func parse_cell(raw: Variant, fallback: Vector2i = Vector2i.ZERO) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 2:
			return Vector2i(int(arr[0]), int(arr[1]))
	return fallback


static func get_family_color(family: StringName) -> Color:
	if FAMILY_COLORS.has(family):
		return FAMILY_COLORS[family] as Color
	return Color("#FF5A5F")


static func build_locked_intent(
	grid: TacticalGrid,
	actor: CombatActorState,
	pattern: Dictionary,
	facing_dir: Vector2i,
	locked_cells: Array[Vector2i],
	order_index: int = 1
) -> Dictionary:
	var norm_dir: Vector2i = normalize_cardinal(facing_dir)
	var disp: Dictionary = pattern.get("displacement", {}) as Dictionary
	var col_rules: Dictionary = pattern.get("collision_interaction", {}) as Dictionary
	var family: StringName = StringName(str(pattern.get("intent_family", "MELEE_CLEAVE")))
	var lock_mode: StringName = StringName(str(pattern.get("lock_mode", "ACTOR_RELATIVE")))
	var dmg: int = int(pattern.get("damage", pattern.get("base_damage", 1)))
	var push_dist: int = int(pattern.get("push_distance", disp.get("target_push_distance", 0)))
	var raw_charge: int = int(pattern.get("charge_range", disp.get("self_advance_max", 0)))
	var charge_rng: int = raw_charge if raw_charge > 0 else int(pattern.get("range_max", 4))

	var intent: Dictionary = {
		"actor_id": actor.actor_id,
		"pattern_id": StringName(str(pattern.get("id", ""))),
		"name_key": StringName(str(pattern.get("name_key", ""))),
		"desc_key": StringName(str(pattern.get("desc_key", ""))),
		"intent_family": family,
		"lock_mode": lock_mode,
		"telegraph_shape": StringName(str(pattern.get("telegraph_shape", "SINGLE_CARDINAL"))),
		"telegraph_color_hex": str(pattern.get("telegraph_color_hex", "#FF5A5F")),
		"caster_cell_at_lock": actor.cell,
		"facing_at_lock": norm_dir,
		"target_cells": locked_cells.duplicate(),
		"damage": dmg,
		"element": StringName(str(pattern.get("element", "PHYSICAL"))),
		"push_distance": push_dist,
		"charge_range": maxi(1, charge_rng),
		"range_max": int(pattern.get("range_max", 4)),
		"aoe_radius": int(pattern.get("aoe_radius", 0)),
		"displacement_mode": StringName(str(disp.get("mode", "NONE"))),
		"seed_terrain": StringName(str(pattern.get("seed_terrain", ""))),
		"summon_hp": maxi(1, int(pattern.get("summon_hp", 2))),
		"armor_grant": maxi(0, int(pattern.get("armor_grant", 0))),
		"topples_cracked_pillar": bool(col_rules.get("topples_cracked_pillar", false)),
		"spawn_block_damage": maxi(1, int(col_rules.get("spawn_block_damage", 1))),
		"cooldown_turns": maxi(0, int(pattern.get("cooldown_turns", 0))),
		"order_index": order_index,
	}
	if locked_cells.is_empty() and grid != null:
		intent["target_cells"] = resolve_current_target_cells(grid, actor, intent)
	return intent


static func resolve_current_target_cells(
	grid: TacticalGrid,
	actor: CombatActorState,
	intent: Dictionary
) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if grid == null or actor == null:
		return result

	var lock_mode: StringName = StringName(str(intent.get("lock_mode", "ACTOR_RELATIVE")))
	var shape: StringName = StringName(str(intent.get("telegraph_shape", "SINGLE_CARDINAL")))
	var dir: Vector2i = normalize_cardinal(actor.facing)

	match lock_mode:
		&"WORLD_CELL_LOCKED":
			var raw_cells: Variant = intent.get("target_cells", [])
			if raw_cells is Array:
				for item: Variant in raw_cells as Array:
					var c: Vector2i = parse_cell(item, Vector2i(-1, -1))
					if grid.in_bounds(c):
						result.append(c)
		&"ACTOR_RELATIVE":
			var front: Vector2i = actor.cell + dir
			if shape == &"MELEE_CLEAVE_3":
				var left_perp: Vector2i = GridCoords.rotate_counter_clockwise(dir)
				var right_perp: Vector2i = GridCoords.rotate_clockwise(dir)
				for c: Vector2i in [front, front + left_perp, front + right_perp]:
					if grid.in_bounds(c):
						result.append(c)
			elif grid.in_bounds(front):
				result.append(front)
		&"ACTOR_FACING_RAY":
			var max_len: int = maxi(1, int(intent.get("charge_range", intent.get("range_max", 4))))
			var family: StringName = StringName(str(intent.get("intent_family", "")))
			for step: int in range(1, max_len + 1):
				var c: Vector2i = actor.cell + dir * step
				if not grid.in_bounds(c):
					break
				var tile: TileState = grid.get_tile(c)
				if tile != null and TileState.BLOCKING_TERRAINS.has(tile.base_terrain):
					if family == &"LINEAR_CHARGE":
						result.append(c)
					break
				result.append(c)
				if grid.get_occupant(c) != &"":
					break
		&"ACTOR_RING":
			for nb_dir: Vector2i in GridCoords.CARDINAL_DIRS:
				var nb: Vector2i = actor.cell + nb_dir
				if grid.in_bounds(nb):
					result.append(nb)
		&"ACTOR_FACING_EDGE":
			var shield_cell: Vector2i = actor.cell + dir
			if grid.in_bounds(shield_cell):
				result.append(shield_cell)
		_:
			var fallback: Vector2i = actor.cell + dir
			if grid.in_bounds(fallback):
				result.append(fallback)
	return result
