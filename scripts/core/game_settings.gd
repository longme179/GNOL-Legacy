class_name GameSettings
extends RefCounted
## GameSettings — persisted player accessibility & VFX settings stored in meta_progression["settings"] (P4-T2).

const SCHEMA_VERSION: int = 1
const DEFAULT_SCREEN_SHAKE: bool = true
const DEFAULT_MUTED: bool = false
const DEFAULT_BGM_VOLUME: float = 1.0
const DEFAULT_SFX_VOLUME: float = 1.0
const VOLUME_STEP: float = 0.25


static func _coerce_bool(val: Variant, fallback: bool) -> bool:
	if val is bool:
		return val as bool
	if val is int or val is float:
		return float(val) != 0.0
	return fallback


static func _coerce_volume(val: Variant, fallback: float) -> float:
	if val is float or val is int:
		return snappedf(clampf(float(val), 0.0, 1.0), 0.01)
	return fallback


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


static func ensure_in_meta(meta: Dictionary) -> Dictionary:
	var raw: Variant = meta.get("settings", null)
	var cfg: Dictionary = raw as Dictionary if raw is Dictionary else {}
	cfg["schema_version"] = SCHEMA_VERSION
	cfg["screen_shake_enabled"] = _coerce_bool(cfg.get("screen_shake_enabled", DEFAULT_SCREEN_SHAKE), DEFAULT_SCREEN_SHAKE)
	cfg["muted"] = _coerce_bool(cfg.get("muted", DEFAULT_MUTED), DEFAULT_MUTED)
	cfg["bgm_volume"] = _coerce_volume(cfg.get("bgm_volume", DEFAULT_BGM_VOLUME), DEFAULT_BGM_VOLUME)
	cfg["sfx_volume"] = _coerce_volume(cfg.get("sfx_volume", DEFAULT_SFX_VOLUME), DEFAULT_SFX_VOLUME)
	meta["settings"] = cfg
	return cfg


static func serialize_from_meta(meta: Dictionary) -> Dictionary:
	var cfg: Dictionary = ensure_in_meta(meta)
	return {
		"schema_version": SCHEMA_VERSION,
		"screen_shake_enabled": _coerce_bool(cfg.get("screen_shake_enabled", DEFAULT_SCREEN_SHAKE), DEFAULT_SCREEN_SHAKE),
		"muted": _coerce_bool(cfg.get("muted", DEFAULT_MUTED), DEFAULT_MUTED),
		"bgm_volume": _coerce_volume(cfg.get("bgm_volume", DEFAULT_BGM_VOLUME), DEFAULT_BGM_VOLUME),
		"sfx_volume": _coerce_volume(cfg.get("sfx_volume", DEFAULT_SFX_VOLUME), DEFAULT_SFX_VOLUME),
	}


static func deserialize_into_meta(meta: Dictionary, raw: Variant) -> Dictionary:
	if raw is Dictionary:
		meta["settings"] = (raw as Dictionary).duplicate(true)
	else:
		meta.erase("settings")
	return ensure_in_meta(meta)


static func is_screen_shake_enabled(meta_or_gs: Variant = null) -> bool:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	if not (resolved is Dictionary):
		return DEFAULT_SCREEN_SHAKE
	var meta: Dictionary = resolved as Dictionary
	if meta.is_empty():
		return DEFAULT_SCREEN_SHAKE
	var cfg: Dictionary = ensure_in_meta(meta)
	return _coerce_bool(cfg.get("screen_shake_enabled", DEFAULT_SCREEN_SHAKE), DEFAULT_SCREEN_SHAKE)


static func set_screen_shake_enabled(gs: Variant, enabled: bool, sm: Node = null, bus: Node = null) -> bool:
	var resolved: Variant = _resolve_meta(gs)
	if not (resolved is Dictionary):
		return enabled
	var meta: Dictionary = resolved as Dictionary
	var cfg: Dictionary = ensure_in_meta(meta)
	cfg["screen_shake_enabled"] = enabled
	if sm != null and sm.has_method("save_meta_progression"):
		sm.call("save_meta_progression")
	if bus != null:
		bus.emit_signal(&"settings_changed", cfg.duplicate(true))
	return enabled


static func toggle_screen_shake(gs: Variant, sm: Node = null, bus: Node = null) -> bool:
	var next_val: bool = not is_screen_shake_enabled(gs)
	return set_screen_shake_enabled(gs, next_val, sm, bus)


static func is_muted(meta_or_gs: Variant = null) -> bool:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	if not (resolved is Dictionary):
		return DEFAULT_MUTED
	var meta: Dictionary = resolved as Dictionary
	if meta.is_empty():
		return DEFAULT_MUTED
	var cfg: Dictionary = ensure_in_meta(meta)
	return _coerce_bool(cfg.get("muted", DEFAULT_MUTED), DEFAULT_MUTED)


static func set_muted(gs: Variant, muted: bool, sm: Node = null, bus: Node = null) -> bool:
	var resolved: Variant = _resolve_meta(gs)
	if not (resolved is Dictionary):
		return muted
	var meta: Dictionary = resolved as Dictionary
	var cfg: Dictionary = ensure_in_meta(meta)
	cfg["muted"] = muted
	if sm != null and sm.has_method("save_meta_progression"):
		sm.call("save_meta_progression")
	if bus != null:
		bus.emit_signal(&"settings_changed", cfg.duplicate(true))
		bus.emit_signal(&"mute_toggled", muted)
	return muted


static func toggle_muted(gs: Variant, sm: Node = null, bus: Node = null) -> bool:
	var next_val: bool = not is_muted(gs)
	return set_muted(gs, next_val, sm, bus)


static func get_bgm_volume(meta_or_gs: Variant = null) -> float:
	return _get_volume_key(meta_or_gs, "bgm_volume", DEFAULT_BGM_VOLUME)


static func get_sfx_volume(meta_or_gs: Variant = null) -> float:
	return _get_volume_key(meta_or_gs, "sfx_volume", DEFAULT_SFX_VOLUME)


static func set_bgm_volume(gs: Variant, vol: float, sm: Node = null, bus: Node = null) -> float:
	return _set_volume_key(gs, "bgm_volume", vol, sm, bus)


static func set_sfx_volume(gs: Variant, vol: float, sm: Node = null, bus: Node = null) -> float:
	return _set_volume_key(gs, "sfx_volume", vol, sm, bus)


static func step_bgm_volume(gs: Variant, delta_steps: int, wrap: bool = false, sm: Node = null, bus: Node = null) -> float:
	return _step_volume_key(gs, "bgm_volume", DEFAULT_BGM_VOLUME, delta_steps, wrap, sm, bus)


static func step_sfx_volume(gs: Variant, delta_steps: int, wrap: bool = false, sm: Node = null, bus: Node = null) -> float:
	return _step_volume_key(gs, "sfx_volume", DEFAULT_SFX_VOLUME, delta_steps, wrap, sm, bus)


static func _get_volume_key(meta_or_gs: Variant, key: String, fallback: float) -> float:
	var resolved: Variant = _resolve_meta(meta_or_gs)
	if not (resolved is Dictionary) or (resolved as Dictionary).is_empty():
		return fallback
	var cfg: Dictionary = ensure_in_meta(resolved as Dictionary)
	return _coerce_volume(cfg.get(key, fallback), fallback)


static func _set_volume_key(gs: Variant, key: String, vol: float, sm: Node, bus: Node) -> float:
	var clamped: float = snappedf(clampf(vol, 0.0, 1.0), 0.01)
	var resolved: Variant = _resolve_meta(gs)
	if not (resolved is Dictionary):
		return clamped
	var cfg: Dictionary = ensure_in_meta(resolved as Dictionary)
	cfg[key] = clamped
	if sm != null and sm.has_method("save_meta_progression"):
		sm.call("save_meta_progression")
	if bus != null:
		bus.emit_signal(&"settings_changed", cfg.duplicate(true))
	return clamped


static func _step_volume_key(gs: Variant, key: String, fallback: float, delta_steps: int, wrap: bool, sm: Node, bus: Node) -> float:
	var cur: float = _get_volume_key(gs, key, fallback)
	var idx: int = roundi(cur / VOLUME_STEP) + delta_steps
	idx = posmod(idx, 5) if wrap else clampi(idx, 0, 4)
	return _set_volume_key(gs, key, float(idx) * VOLUME_STEP, sm, bus)
