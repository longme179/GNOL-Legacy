class_name ResonancePrestigeModifier
extends RefCounted
## ResonancePrestigeModifier — Archive Resonance Prestige Heat 0..10 meta state & rewards (P4-T4).

const SCHEMA_VERSION: int = 1
const MIN_HEAT: int = 0
const MAX_HEAT: int = 10
const PRESTIGE_TIERS_PATH: String = "res://data/progression/prestige_tiers.json"


static func _resolve_meta(meta_or_gs: Variant) -> Variant:
	if meta_or_gs is Dictionary:
		return meta_or_gs
	if meta_or_gs is Object:
		var obj: Object = meta_or_gs as Object
		if "meta_progression" in obj:
			var raw: Variant = obj.get("meta_progression")
			if raw is Dictionary:
				return raw
	return null


static func _safe_int(v: Variant, fallback: int) -> int:
	if v is int or (v is float and is_finite(float(v))):
		return int(v)
	if v is String:
		var s: String = (v as String).strip_edges()
		if s.is_valid_int(): return int(s)
		if s.is_valid_float(): return int(float(s))
	return fallback

static func safe_heat(v: Variant, fallback: int = 0) -> int:
	return clampi(_safe_int(v, fallback), MIN_HEAT, MAX_HEAT)


static func ensure_in_meta(meta: Dictionary) -> Dictionary:
	var raw: Variant = meta.get("prestige", null)
	var p: Dictionary = raw as Dictionary if raw is Dictionary else {}
	p["schema_version"] = SCHEMA_VERSION
	var cleared_max: int = clampi(_safe_int(p.get("cleared_max_heat", 0), 0), MIN_HEAT, MAX_HEAT)
	var unlocked_max: int = clampi(_safe_int(p.get("highest_unlocked_heat", 1), 1), 1, MAX_HEAT)
	if cleared_max > 0:
		unlocked_max = maxi(unlocked_max, mini(MAX_HEAT, cleared_max + 1))
	p["cleared_max_heat"] = cleared_max
	p["highest_unlocked_heat"] = unlocked_max
	p["active_heat"] = clampi(_safe_int(p.get("active_heat", 0), 0), MIN_HEAT, unlocked_max)
	var claimed_clean: Array[int] = []
	var raw_claimed: Variant = p.get("claimed_heats", [])
	if raw_claimed is Array:
		for v: Variant in raw_claimed as Array:
			var hv: int = _safe_int(v, 0)
			if hv >= 1 and hv <= MAX_HEAT and not claimed_clean.has(hv):
				claimed_clean.append(hv)
	claimed_clean.sort()
	p["claimed_heats"] = claimed_clean
	meta["prestige"] = p
	return p


static func serialize_from_meta(meta: Dictionary) -> Dictionary:
	var p: Dictionary = ensure_in_meta(meta)
	var claimed_out: Array[int] = []
	for hv: Variant in p["claimed_heats"] as Array:
		claimed_out.append(int(hv))
	return {
		"schema_version": SCHEMA_VERSION,
		"active_heat": int(p["active_heat"]),
		"highest_unlocked_heat": int(p["highest_unlocked_heat"]),
		"cleared_max_heat": int(p["cleared_max_heat"]),
		"claimed_heats": claimed_out,
	}


static func deserialize_into_meta(meta: Dictionary, raw: Variant) -> Dictionary:
	if raw is Dictionary:
		meta["prestige"] = (raw as Dictionary).duplicate(true)
	else:
		meta.erase("prestige")
	return ensure_in_meta(meta)


static func load_into_registry(registry: ResourceRegistry, path: String = PRESTIGE_TIERS_PATH) -> bool:
	if registry == null:
		return false
	registry.prestige_tiers_by_heat.clear()
	registry.prestige_tier_order.clear()
	var doc: Dictionary = registry._read_versioned_json(path)
	if doc.is_empty():
		return false
	var raw_tiers: Variant = doc.get("tiers", [])
	if not (raw_tiers is Array):
		registry._record_error("Expected 'tiers' array in %s." % path)
		return false
	for entry: Variant in raw_tiers as Array:
		if not (entry is Dictionary):
			continue
		var td: Dictionary = CombatActorState._normalize_dict_numbers((entry as Dictionary).duplicate(true))
		var heat: int = int(td.get("heat_level", -1))
		if heat < MIN_HEAT or heat > MAX_HEAT:
			registry._record_error("Invalid heat_level=%d in %s." % [heat, path])
			continue
		registry.prestige_tiers_by_heat[heat] = td
		if not registry.prestige_tier_order.has(heat):
			registry.prestige_tier_order.append(heat)
	registry.prestige_tier_order.sort()
	return registry.prestige_tiers_by_heat.size() == (MAX_HEAT - MIN_HEAT + 1)


static func get_ordered_tiers(registry: ResourceRegistry = null) -> Array[Dictionary]:
	var reg: ResourceRegistry = _ensure_registry(registry)
	var out: Array[Dictionary] = []
	for heat: int in reg.prestige_tier_order:
		if reg.prestige_tiers_by_heat.has(heat):
			out.append((reg.prestige_tiers_by_heat[heat] as Dictionary).duplicate(true))
	return out


static func get_tier_for_heat(heat: int, registry: ResourceRegistry = null) -> Dictionary:
	var reg: ResourceRegistry = _ensure_registry(registry)
	var safe_heat: int = clampi(heat, MIN_HEAT, MAX_HEAT)
	if reg.prestige_tiers_by_heat.has(safe_heat):
		return (reg.prestige_tiers_by_heat[safe_heat] as Dictionary).duplicate(true)
	return {"id": "prestige_heat_%d" % safe_heat, "heat_level": safe_heat, "mythic_weight_bonus": safe_heat * 4, "rewards": []}


static func get_active_heat(meta_or_gs: Variant = null) -> int:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	if not (resolved is Dictionary) or (resolved as Dictionary).is_empty():
		return 0
	var p: Dictionary = ensure_in_meta(resolved as Dictionary)
	return int(p.get("active_heat", 0))


static func get_highest_unlocked_heat(meta_or_gs: Variant = null) -> int:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	if not (resolved is Dictionary) or (resolved as Dictionary).is_empty():
		return 1
	var p: Dictionary = ensure_in_meta(resolved as Dictionary)
	return int(p.get("highest_unlocked_heat", 1))


static func get_cleared_max_heat(meta_or_gs: Variant = null) -> int:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	if not (resolved is Dictionary) or (resolved as Dictionary).is_empty():
		return 0
	var p: Dictionary = ensure_in_meta(resolved as Dictionary)
	return int(p.get("cleared_max_heat", 0))


static func get_claimed_heats(meta_or_gs: Variant = null) -> Array[int]:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	var out: Array[int] = []
	if not (resolved is Dictionary) or (resolved as Dictionary).is_empty():
		return out
	var p: Dictionary = ensure_in_meta(resolved as Dictionary)
	for v: Variant in p.get("claimed_heats", []) as Array:
		out.append(int(v))
	return out


static func is_heat_unlocked(meta_or_gs: Variant, heat: int) -> bool:
	return heat >= MIN_HEAT and heat <= get_highest_unlocked_heat(meta_or_gs)


static func set_active_heat(gs: Variant, heat: int, sm: Node = null, bus: Node = null, reg: ResourceRegistry = null) -> int:
	var resolved: Variant = _resolve_meta(gs)
	if not (resolved is Dictionary):
		return clampi(heat, MIN_HEAT, MAX_HEAT)
	var meta: Dictionary = resolved as Dictionary
	var p: Dictionary = ensure_in_meta(meta)
	var max_allowed: int = int(p.get("highest_unlocked_heat", 1))
	var clamped: int = clampi(heat, MIN_HEAT, max_allowed)
	p["active_heat"] = clamped
	if sm != null and sm.has_method("save_meta_progression"):
		sm.call("save_meta_progression")
	if bus != null:
		bus.emit_signal(&"prestige_heat_changed", clamped, get_tier_for_heat(clamped, reg))
	return clamped


static func get_mythic_weight_bonus(heat: int, reg: ResourceRegistry = null) -> int:
	var safe_heat: int = clampi(heat, MIN_HEAT, MAX_HEAT)
	if safe_heat <= 0:
		return 0
	if reg != null and reg.prestige_tiers_by_heat.has(safe_heat):
		return maxi(0, int((reg.prestige_tiers_by_heat[safe_heat] as Dictionary).get("mythic_weight_bonus", safe_heat * 4)))
	return safe_heat * 4


static func on_rift_floor_cleared(
	gs: Variant,
	sm: Node,
	bus: Node,
	th: Node,
	heat: int,
	floor_index: int,
	reg: ResourceRegistry = null
) -> Array[Dictionary]:
	var granted: Array[Dictionary] = []
	if heat <= 0 or floor_index < 1:
		return granted
	var resolved: Variant = _resolve_meta(gs)
	if not (resolved is Dictionary):
		return granted
	var meta: Dictionary = resolved as Dictionary
	var p: Dictionary = ensure_in_meta(meta)
	var eff_heat: int = clampi(heat, 1, MAX_HEAT)
	p["cleared_max_heat"] = maxi(int(p.get("cleared_max_heat", 0)), eff_heat)
	p["highest_unlocked_heat"] = maxi(int(p.get("highest_unlocked_heat", 1)), mini(MAX_HEAT, eff_heat + 1))

	var eff_reg: ResourceRegistry = _ensure_registry(reg)
	var claimed_heats: Array[int] = get_claimed_heats(meta)
	for h: int in range(1, eff_heat + 1):
		if claimed_heats.has(h):
			continue
		claimed_heats.append(h)
		var tier: Dictionary = get_tier_for_heat(h, eff_reg)
		for rew_v: Variant in tier.get("rewards", []) as Array:
			if not (rew_v is Dictionary):
				continue
			var rew: Dictionary = rew_v as Dictionary
			var rtype: String = str(rew.get("reward_type", ""))
			var rid: String = str(rew.get("reward_id", ""))
			var fame: int = maxi(0, int(rew.get("fame", 0)))
			var res: Dictionary = MetaProgressionState.grant_reward(meta, rtype, rid, fame)
			res["heat_level"] = h
			granted.append(res)
			if (bool(res.get("unlocked_new", false)) or fame > 0) and bus != null:
				var rlabel: String = MetaProgressionState.format_reward_label(eff_reg, th, rtype, rid, fame)
				var title_txt: String = MetaProgressionState.translate_key(th, &"PRESTIGE_TOAST_TITLE")
				var body_txt: String = MetaProgressionState.translate_key(th, &"PRESTIGE_TOAST_BODY", {"heat": h, "reward": rlabel})
				bus.emit_signal(&"unlock_toast_requested", title_txt, body_txt, &"prestige")
	claimed_heats.sort()
	(meta["prestige"] as Dictionary)["claimed_heats"] = claimed_heats
	if sm != null and sm.has_method("save_meta_progression"):
		sm.call("save_meta_progression")
	return granted


static func _ensure_registry(registry: ResourceRegistry) -> ResourceRegistry:
	if registry != null and not registry.prestige_tiers_by_heat.is_empty():
		return registry
	var reg: ResourceRegistry = registry if registry != null else ResourceRegistry.new()
	if reg.prestige_tiers_by_heat.is_empty():
		load_into_registry(reg, PRESTIGE_TIERS_PATH)
	return reg
