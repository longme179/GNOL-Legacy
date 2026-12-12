class_name CollisionEvent
extends RefCounted
## CollisionEvent — typed deterministic event record emitted by DisplacementSolver (P1-T2).

enum Kind {
	MOVED,
	WALL_SLAM,
	PILLAR_SLAM,
	PILLAR_TOPPLED,
	UNIT_COLLISION,
	CHASM_FALL,
	DEEP_WATER_FALL,
	ICE_SLIDE_TRIGGER,
	VAULTED,
	SWAPPED,
	BLOCKED,
}

var kind: Kind = Kind.MOVED
var actor_id: StringName = &""
var other_id: StringName = &""
var from_cell: Vector2i = Vector2i.ZERO
var to_cell: Vector2i = Vector2i.ZERO
var impact_dir: Vector2i = Vector2i.ZERO
var force_remaining: int = 0
var damage_to_actor: int = 0
var damage_to_other: int = 0
var staggered: bool = false
var ring_out: bool = false
var killed_actor: bool = false
var killed_other: bool = false
var loot_cell: Vector2i = Vector2i(-1, -1)


static func create(
	p_kind: Kind,
	p_actor_id: StringName,
	p_from_cell: Vector2i = Vector2i.ZERO,
	p_to_cell: Vector2i = Vector2i.ZERO,
	p_impact_dir: Vector2i = Vector2i.ZERO
) -> CollisionEvent:
	var ev: CollisionEvent = CollisionEvent.new()
	ev.kind = p_kind
	ev.actor_id = p_actor_id
	ev.from_cell = p_from_cell
	ev.to_cell = p_to_cell
	ev.impact_dir = p_impact_dir
	return ev


func to_dict() -> Dictionary:
	return {
		"kind": String(Kind.keys()[kind]),
		"actor_id": String(actor_id),
		"other_id": String(other_id),
		"from_cell": [from_cell.x, from_cell.y],
		"to_cell": [to_cell.x, to_cell.y],
		"impact_dir": [impact_dir.x, impact_dir.y],
		"force_remaining": force_remaining,
		"damage_to_actor": damage_to_actor,
		"damage_to_other": damage_to_other,
		"staggered": staggered,
		"ring_out": ring_out,
		"killed_actor": killed_actor,
		"killed_other": killed_other,
		"loot_cell": [loot_cell.x, loot_cell.y],
	}
