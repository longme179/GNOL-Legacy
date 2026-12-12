class_name CombatSnapshotCodec
extends RefCounted
## CombatSnapshotCodec — deterministic board digest & JSON-safe actor/intent serialization (P1-T5).


static func compute_board_digest(grid: TacticalGrid, actors: Dictionary) -> String:
	var actor_ids: Array[String] = []
	for k: Variant in actors.keys():
		actor_ids.append(str(k))
	actor_ids.sort()

	var actor_parts: PackedStringArray = PackedStringArray()
	for id_str: String in actor_ids:
		var a: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(id_str))
		if a == null:
			continue
		var st_keys: Array[String] = []
		for sk: Variant in a.statuses.keys():
			st_keys.append(str(sk))
		st_keys.sort()
		var st_parts: PackedStringArray = PackedStringArray()
		for sk_str: String in st_keys:
			var sv: Variant = CombatActorState._normalize_json_value(a.statuses[sk_str])
			st_parts.append("%s=%s" % [sk_str, str(sv)])
		actor_parts.append("%s:%s:%d,%d:%d/%d:%d:%d:%d,%d:[%s]" % [
			String(a.actor_id), String(a.team), a.cell.x, a.cell.y,
			a.hp, a.max_hp, a.armor, 1 if a.alive else 0, a.facing.x, a.facing.y,
			",".join(st_parts)
		])

	var grid_parts: PackedStringArray = PackedStringArray()
	if grid != null:
		for tile: TileState in grid.cells:
			grid_parts.append("%d,%d:%s:%s:%d:%d:%s:%s:%d:%d:%d" % [
				tile.coords.x, tile.coords.y, String(tile.base_terrain), String(tile.surface_state),
				tile.ttl, tile.structural_hp, String(tile.occupant_id),
				String(tile.gas_state), tile.smoke_ttl, tile.rune_charge, tile.rune_cooldown
			])
	var grid_hash: int = DeterministicRNG.fnv1a_32("|".join(grid_parts))
	var gw: int = grid.width if grid != null else 0
	var gh: int = grid.height if grid != null else 0
	return "A[%s]|G[%dx%d:%08x]" % [";".join(actor_parts), gw, gh, grid_hash]


static func serialize_actors(actors: Dictionary) -> Array[Dictionary]:
	var keys: Array[String] = []
	for k: Variant in actors.keys():
		keys.append(str(k))
	keys.sort()
	var out: Array[Dictionary] = []
	for k_str: String in keys:
		var actor: CombatActorState = DisplacementHazards.lookup_actor(actors, StringName(k_str))
		if actor == null:
			continue
		var d: Dictionary = actor.to_dict()
		var st: Dictionary = d.get("statuses", {}) as Dictionary
		for sk: Variant in st.keys():
			if st[sk] is Vector2i:
				var v: Vector2i = st[sk] as Vector2i
				st[sk] = [v.x, v.y]
		out.append(d)
	return out


static func deserialize_actors(raw_actors: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw_actors is Array):
		return out
	for item: Variant in raw_actors as Array:
		if not (item is Dictionary):
			continue
		var actor: CombatActorState = CombatActorState.from_dict(item as Dictionary)
		if actor.statuses.has("reactive_stance") and actor.statuses["reactive_stance"] is Array:
			actor.statuses["reactive_stance"] = EnemyIntentResolver.parse_cell(actor.statuses["reactive_stance"], actor.facing)
		out[actor.actor_id] = actor
	return out


static func serialize_intents(intents: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Dictionary in intents:
		var d: Dictionary = {}
		for k: Variant in item.keys():
			var val: Variant = item[k]
			if val is Vector2i:
				var v: Vector2i = val as Vector2i
				d[str(k)] = [v.x, v.y]
			elif val is StringName:
				d[str(k)] = String(val as StringName)
			elif val is Array:
				var arr_out: Array = []
				for el: Variant in val as Array:
					if el is Vector2i:
						var ev: Vector2i = el as Vector2i
						arr_out.append([ev.x, ev.y])
					else:
						arr_out.append(el)
				d[str(k)] = arr_out
			else:
				d[str(k)] = val
		out.append(d)
	return out


static func deserialize_intents(raw_intents: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (raw_intents is Array):
		return out
	var sn_keys: PackedStringArray = PackedStringArray([
		"actor_id", "pattern_id", "name_key", "desc_key", "intent_family",
		"lock_mode", "telegraph_shape", "element", "displacement_mode", "seed_terrain"
	])
	for raw_item: Variant in raw_intents as Array:
		if not (raw_item is Dictionary):
			continue
		var d: Dictionary = CombatActorState._normalize_dict_numbers(raw_item as Dictionary)
		for snk: String in sn_keys:
			if d.has(snk):
				d[snk] = StringName(str(d[snk]))
		if d.has("caster_cell_at_lock"):
			d["caster_cell_at_lock"] = EnemyIntentResolver.parse_cell(d["caster_cell_at_lock"])
		if d.has("facing_at_lock"):
			d["facing_at_lock"] = EnemyIntentResolver.parse_cell(d["facing_at_lock"], GridCoords.DIR_SOUTH)
		if d.has("target_cells") and d["target_cells"] is Array:
			var parsed_cells: Array[Vector2i] = []
			for rc: Variant in d["target_cells"] as Array:
				parsed_cells.append(EnemyIntentResolver.parse_cell(rc))
			d["target_cells"] = parsed_cells
		out.append(d)
	return out
