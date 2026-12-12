class_name CombatActorState
extends RefCounted
## CombatActorState — pure deterministic state model for a tactical combat actor (P1-T2).

var actor_id: StringName = &""
var team: StringName = &"enemy"
var cell: Vector2i = Vector2i.ZERO
var last_land_cell: Vector2i = Vector2i.ZERO
var facing: Vector2i = GridCoords.DIR_SOUTH
var hp: int = 1
var max_hp: int = 1
var armor: int = 0
var weight_class: StringName = &"normal"
var tags: PackedStringArray = PackedStringArray()
var statuses: Dictionary = {}
var initiative_rank: int = 0
var spawn_index: int = 0
var alive: bool = true
var loot_dropped_cell: Vector2i = Vector2i(-1, -1)


func _init(
	p_id: StringName = &"",
	p_team: StringName = &"enemy",
	p_cell: Vector2i = Vector2i.ZERO,
	p_max_hp: int = 4,
	p_weight_class: StringName = &"normal",
	p_tags: PackedStringArray = PackedStringArray()
) -> void:
	actor_id = p_id
	team = p_team
	cell = p_cell
	last_land_cell = p_cell
	max_hp = maxi(1, p_max_hp)
	hp = max_hp
	weight_class = p_weight_class
	tags = p_tags.duplicate()
	alive = hp > 0


func has_tag(tag_name: String) -> bool:
	var needle: String = tag_name.to_lower()
	if needle == "flying" and String(weight_class).to_lower() == "flying":
		return true
	if needle == "heavy" and String(weight_class).to_lower() == "heavy":
		return true
	if needle == "boss" and String(weight_class).to_lower() == "boss":
		return true
	if needle == "player" and team == &"player":
		return true
	for item: String in tags:
		if item.to_lower() == needle:
			return true
	return false


func has_status(status_name: String) -> bool:
	var key: String = status_name.to_lower()
	if not statuses.has(key):
		return false
	var val: Variant = statuses[key]
	if val is bool:
		return val as bool
	if val is int or val is float:
		return float(val) > 0.0
	return val != null


func set_status(status_name: String, value: Variant) -> void:
	var key: String = status_name.to_lower()
	if value == null:
		statuses.erase(key)
		return
	if value is bool and not (value as bool):
		statuses.erase(key)
		return
	statuses[key] = value


func apply_damage(amount: int, bypass_armor: bool = false) -> int:
	if amount <= 0 or not alive:
		return 0
	var effective: int = amount if bypass_armor else maxi(0, amount - armor)
	var prev_hp: int = hp
	hp = maxi(0, hp - effective)
	if hp == 0:
		alive = false
	return prev_hp - hp


func is_flying() -> bool:
	return has_tag("Flying")


func is_immovable() -> bool:
	return has_tag("Anchored") or has_tag("Immovable")


func to_dict() -> Dictionary:
	var tag_list: Array[String] = []
	for item: String in tags:
		tag_list.append(item)
	return {
		"actor_id": String(actor_id),
		"team": String(team),
		"cell": [cell.x, cell.y],
		"last_land_cell": [last_land_cell.x, last_land_cell.y],
		"facing": [facing.x, facing.y],
		"hp": hp,
		"max_hp": max_hp,
		"armor": armor,
		"weight_class": String(weight_class),
		"tags": tag_list,
		"statuses": statuses.duplicate(true),
		"initiative_rank": initiative_rank,
		"spawn_index": spawn_index,
		"alive": alive,
		"loot_dropped_cell": [loot_dropped_cell.x, loot_dropped_cell.y],
	}


static func from_dict(data: Dictionary) -> CombatActorState:
	var parsed_tags: PackedStringArray = PackedStringArray()
	var raw_tags: Variant = data.get("tags", [])
	if raw_tags is Array:
		for item: Variant in raw_tags as Array:
			parsed_tags.append(str(item))
	elif raw_tags is PackedStringArray:
		parsed_tags = (raw_tags as PackedStringArray).duplicate()
	var actor: CombatActorState = CombatActorState.new(
		StringName(str(data.get("actor_id", ""))),
		StringName(str(data.get("team", "enemy"))),
		_parse_vec2i(data.get("cell", [0, 0]), Vector2i.ZERO),
		int(data.get("max_hp", 4)),
		StringName(str(data.get("weight_class", "normal"))),
		parsed_tags
	)
	actor.last_land_cell = _parse_vec2i(data.get("last_land_cell", [actor.cell.x, actor.cell.y]), actor.cell)
	actor.facing = _parse_vec2i(data.get("facing", [0, 1]), GridCoords.DIR_SOUTH)
	actor.hp = clampi(int(data.get("hp", actor.max_hp)), 0, actor.max_hp)
	actor.armor = maxi(0, int(data.get("armor", 0)))
	var raw_statuses: Variant = data.get("statuses", {})
	if raw_statuses is Dictionary:
		actor.statuses = _normalize_dict_numbers(raw_statuses as Dictionary)
	actor.initiative_rank = int(data.get("initiative_rank", 0))
	actor.spawn_index = int(data.get("spawn_index", 0))
	actor.alive = bool(data.get("alive", actor.hp > 0))
	actor.loot_dropped_cell = _parse_vec2i(data.get("loot_dropped_cell", [-1, -1]), Vector2i(-1, -1))
	return actor


static func _parse_vec2i(raw: Variant, fallback: Vector2i) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 2:
			return Vector2i(int(arr[0]), int(arr[1]))
	return fallback


static func _normalize_json_value(val: Variant) -> Variant:
	if val is float:
		var fv: float = val as float
		if is_equal_approx(fv, round(fv)):
			return int(round(fv))
		return fv
	if val is Array:
		var out_arr: Array = []
		for item: Variant in val as Array:
			out_arr.append(_normalize_json_value(item))
		return out_arr
	if val is Dictionary:
		return _normalize_dict_numbers(val as Dictionary)
	return val


static func _normalize_dict_numbers(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in raw.keys():
		out[k] = _normalize_json_value(raw[k])
	return out
