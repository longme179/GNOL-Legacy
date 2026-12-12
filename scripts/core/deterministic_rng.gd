class_name DeterministicRNG
extends RefCounted
## DeterministicRNG — isolated, cross-platform RNG streams + chained FNV-1a turn checksums.
##
## Guarantees bit-identical Daily Seed generation across HTML5 (WASM32), Linux x86_64, and Windows:
## - Never touches Godot's global randi()/randf().
## - Derives 4 isolated RandomNumberGenerator streams (world, poi, combat, loot) via SHA-256 + FNV-1a
##   domain separation so opening an inventory UI or triggering extra combat particles never shifts
##   world chunks or loot rolls.

const FNV32_OFFSET_BASIS: int = 0x811C9DC5
const FNV32_PRIME: int = 0x01000193
const MASK_32: int = 0xFFFFFFFF
const MASK_63: int = 0x7FFFFFFFFFFFFFFF

var master_seed_text: String = ""
var world_stream: RandomNumberGenerator = RandomNumberGenerator.new()
var poi_stream: RandomNumberGenerator = RandomNumberGenerator.new()
var combat_stream: RandomNumberGenerator = RandomNumberGenerator.new()
var loot_stream: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_string: String = "GNOL-PHASE0-SEED") -> void:
	configure_from_seed(seed_string)


func configure_from_seed(seed_string: String) -> void:
	master_seed_text = seed_string if not seed_string.is_empty() else "GNOL-PHASE0-SEED"
	_seed_stream(world_stream, master_seed_text + "::WORLD")
	_seed_stream(poi_stream, master_seed_text + "::POI")
	_seed_stream(combat_stream, master_seed_text + "::COMBAT")
	_seed_stream(loot_stream, master_seed_text + "::LOOT")


static func fnv1a_32(text: String) -> int:
	var bytes: PackedByteArray = text.to_utf8_buffer()
	var hash_val: int = FNV32_OFFSET_BASIS
	for b: int in bytes:
		hash_val = (hash_val ^ (b & 0xFF)) & MASK_32
		hash_val = (hash_val * FNV32_PRIME) & MASK_32
	return hash_val


static func sha256_seed64(text: String) -> int:
	var digest: PackedByteArray = text.sha256_buffer()
	var acc: int = 0
	for i: int in range(8):
		acc = (acc << 8) | (digest[i] & 0xFF)
	return acc & MASK_63


static func compute_turn_checksum(prev_hash: int, turn_index: int, action_tag: String) -> int:
	var step_record: String = "%08x:%d:%s" % [prev_hash & MASK_32, turn_index, action_tag]
	return fnv1a_32(step_record)


func next_world_int(min_val: int, max_val: int) -> int:
	return world_stream.randi_range(min_val, max_val)


func next_poi_int(min_val: int, max_val: int) -> int:
	return poi_stream.randi_range(min_val, max_val)


func next_combat_int(min_val: int, max_val: int) -> int:
	return combat_stream.randi_range(min_val, max_val)


func next_loot_int(min_val: int, max_val: int) -> int:
	return loot_stream.randi_range(min_val, max_val)


static func pick_weighted_index(stream: RandomNumberGenerator, weights: Array[int]) -> int:
	var total: int = 0
	for w: int in weights:
		total += maxi(0, w)
	if total <= 0:
		return 0
	var roll: int = stream.randi_range(1, total)
	var cursor: int = 0
	for idx: int in range(weights.size()):
		cursor += maxi(0, weights[idx])
		if roll <= cursor:
			return idx
	return maxi(0, weights.size() - 1)


func export_stream_states() -> Dictionary:
	return {
		"seed": master_seed_text,
		"world_state": str(world_stream.state),
		"poi_state": str(poi_stream.state),
		"combat_state": str(combat_stream.state),
		"loot_state": str(loot_stream.state),
	}


func import_stream_states(data: Dictionary) -> void:
	configure_from_seed(str(data.get("seed", master_seed_text)))
	if data.has("world_state"):
		world_stream.state = int(str(data["world_state"]))
	if data.has("poi_state"):
		poi_stream.state = int(str(data["poi_state"]))
	if data.has("combat_state"):
		combat_stream.state = int(str(data["combat_state"]))
	if data.has("loot_state"):
		loot_stream.state = int(str(data["loot_state"]))


func _seed_stream(stream: RandomNumberGenerator, domain_tag: String) -> void:
	var mixed_seed: int = sha256_seed64(domain_tag) ^ fnv1a_32(domain_tag)
	stream.seed = mixed_seed if mixed_seed != 0 else 1
