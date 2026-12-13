class_name GameSettings
extends RefCounted
## GameSettings — persisted player accessibility & VFX settings stored in meta_progression["settings"] (P4-T2).

const SCHEMA_VERSION: int = 1
const DEFAULT_SCREEN_SHAKE: bool = true
const DEFAULT_MUTED: bool = false


static func _coerce_bool(val: Variant, fallback: bool) -> bool:
	if val is bool:
		return val as bool
	if val is int or val is float:
		return float(val) != 0.0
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
	meta["settings"] = cfg
	return cfg


static func serialize_from_meta(meta: Dictionary) -> Dictionary:
	var cfg: Dictionary = ensure_in_meta(meta)
	return {
		"schema_version": SCHEMA_VERSION,
		"screen_shake_enabled": _coerce_bool(cfg.get("screen_shake_enabled", DEFAULT_SCREEN_SHAKE), DEFAULT_SCREEN_SHAKE),
		"muted": _coerce_bool(cfg.get("muted", DEFAULT_MUTED), DEFAULT_MUTED),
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
