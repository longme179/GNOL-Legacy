class_name TurnChecksumLogger
extends RefCounted
## TurnChecksumLogger — chained FNV-1a + SHA-256 turn log checksum tracker (P1-T5).

const CHECKSUM_PREFIX: String = "GNOL-CHECKSUM-V1:"
const DEFAULT_SEED: String = "GNOL-PHASE0-SEED"

var run_seed: String = DEFAULT_SEED
var fnv_checksum: int = DeterministicRNG.FNV32_OFFSET_BASIS
var sha256_hex: String = ""
var turn_log: Array[Dictionary] = []


func _init(p_run_seed: String = DEFAULT_SEED) -> void:
	reset(p_run_seed)


func reset(p_run_seed: String) -> void:
	run_seed = p_run_seed if not p_run_seed.is_empty() else DEFAULT_SEED
	var init_tag: String = CHECKSUM_PREFIX + run_seed
	fnv_checksum = DeterministicRNG.fnv1a_32(init_tag)
	sha256_hex = _sha256_hex(init_tag)
	turn_log.clear()


func record_turn(turn_index: int, action_tag: String, board_digest: String) -> Dictionary:
	var clean_tag: String = action_tag if not action_tag.is_empty() else "wait"
	var fnv_payload: String = "%s:%s" % [clean_tag, board_digest]
	fnv_checksum = DeterministicRNG.compute_turn_checksum(fnv_checksum, turn_index, fnv_payload)
	var sha_payload: String = "%s:%d:%s:%s" % [sha256_hex, turn_index, clean_tag, board_digest]
	sha256_hex = _sha256_hex(sha_payload)

	var entry: Dictionary = {
		"turn_index": turn_index,
		"action_tag": clean_tag,
		"board_digest": board_digest,
		"fnv_checksum": fnv_checksum,
		"sha256_hex": sha256_hex,
	}
	turn_log.append(entry)
	return entry


func get_checksum_hex() -> String:
	return sha256_hex


func chain_from(prev_logger: TurnChecksumLogger) -> void:
	if prev_logger == null:
		return
	run_seed = prev_logger.run_seed
	fnv_checksum = prev_logger.fnv_checksum
	if prev_logger.sha256_hex.length() == 64:
		sha256_hex = prev_logger.sha256_hex
	turn_log = prev_logger.turn_log.duplicate(true)


func export_checkpoint_state() -> Dictionary:
	return {
		"run_seed": run_seed,
		"fnv_checksum": fnv_checksum,
		"sha256_hex": sha256_hex,
		"turn_count": turn_log.size(),
	}


func import_checkpoint_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	var p_seed: String = str(state.get("run_seed", ""))
	if not p_seed.is_empty():
		run_seed = p_seed
	if state.has("fnv_checksum"):
		fnv_checksum = int(state["fnv_checksum"])
	var p_hex: String = str(state.get("sha256_hex", ""))
	if p_hex.length() == 64:
		sha256_hex = p_hex


func to_dict() -> Dictionary:
	return {
		"run_seed": run_seed,
		"fnv_checksum": fnv_checksum,
		"sha256_hex": sha256_hex,
		"turn_log": turn_log.duplicate(true),
	}


static func from_dict(data: Dictionary) -> TurnChecksumLogger:
	var seed_str: String = str(data.get("run_seed", DEFAULT_SEED))
	var logger: TurnChecksumLogger = TurnChecksumLogger.new(seed_str)
	if data.has("fnv_checksum"):
		logger.fnv_checksum = int(data["fnv_checksum"])
	var raw_hex: String = str(data.get("sha256_hex", ""))
	if raw_hex.length() == 64:
		logger.sha256_hex = raw_hex
	var raw_log: Variant = data.get("turn_log", [])
	if raw_log is Array:
		logger.turn_log.clear()
		for item: Variant in raw_log as Array:
			if item is Dictionary:
				logger.turn_log.append((item as Dictionary).duplicate(true))
	return logger


static func _sha256_hex(text: String) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()
