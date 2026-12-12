class_name TransmogProfile
extends RefCounted
## TransmogProfile — 5-preset, 9-slot Paper-Doll cosmetic & dye profile stored in meta_progression (P3-T2).
## Strictly decoupled from GameState.equipped_gear (combat weapons/armor never overwrite transmog).

const SCHEMA_VERSION: int = 1
const PRESET_COUNT: int = 5
const DEFAULT_DYE_ID: String = "dye_guild_classic"
const SHOWCASE_MAX_BYTES: int = 511
const SLOTS: Array[StringName] = ResourceRegistryCosmetics.VALID_SLOTS
const DYEABLE_SLOTS: Array[StringName] = [&"armor", &"hair", &"hat", &"cloak_wings", &"weapon", &"aura_vfx", &"pet"]
const DEFAULT_COSMETICS: Dictionary = {
	"body": "cosmetic_body_base", "hair": "cosmetic_hair_archivist", "hat": "",
	"armor": "cosmetic_armor_guild", "cloak_wings": "cosmetic_cloak_traveler",
	"weapon": "cosmetic_weapon_gust_wand", "aura_vfx": "cosmetic_aura_fireflies",
	"pet": "cosmetic_pet_wisp", "title_frame": "cosmetic_frame_guild_oak",
}


static func _resolve_meta(meta_or_gs: Variant) -> Dictionary:
	if meta_or_gs is Dictionary: return meta_or_gs as Dictionary
	if meta_or_gs is Node:
		var raw: Variant = (meta_or_gs as Node).get("meta_progression")
		if raw is Dictionary: return raw as Dictionary
	return {}

static func _make_default_preset(idx: int) -> Dictionary:
	return {"preset_index": idx, "label": "Preset %d" % (idx + 1), "cosmetics": DEFAULT_COSMETICS.duplicate(true), "global_dye_id": DEFAULT_DYE_ID, "slot_dyes": {}}

static func _normalize_preset(raw: Variant, idx: int) -> Dictionary:
	var out: Dictionary = _make_default_preset(idx)
	if not (raw is Dictionary): return out
	var src: Dictionary = raw as Dictionary
	var lbl: String = str(src.get("label", out["label"])).strip_edges()
	out["label"] = lbl.left(24) if not lbl.is_empty() else str(out["label"])
	var cos_out: Dictionary = out["cosmetics"] as Dictionary
	var raw_cos: Variant = src.get("cosmetics", {})
	if raw_cos is Dictionary:
		var cos_src: Dictionary = raw_cos as Dictionary
		for s: StringName in SLOTS:
			var sk: String = String(s)
			var cid: String = str(cos_src.get(sk, cos_out[sk])).strip_edges()
			cos_out[sk] = "cosmetic_body_base" if (s == &"body" and cid.is_empty()) else cid
	var gdye: String = str(src.get("global_dye_id", DEFAULT_DYE_ID)).strip_edges()
	out["global_dye_id"] = gdye if not gdye.is_empty() else DEFAULT_DYE_ID
	var sd_out: Dictionary = {}
	var raw_sd: Variant = src.get("slot_dyes", {})
	if raw_sd is Dictionary:
		var sd_src: Dictionary = raw_sd as Dictionary
		for s: StringName in DYEABLE_SLOTS:
			var sk: String = String(s)
			var did: String = str(sd_src.get(sk, "")).strip_edges()
			if not did.is_empty(): sd_out[sk] = did
	out["slot_dyes"] = sd_out
	return out

static func ensure_in_meta(meta: Dictionary) -> Dictionary:
	var raw_tp: Variant = meta.get("transmog_profile", null)
	var tp: Dictionary = raw_tp as Dictionary if raw_tp is Dictionary else {}
	tp["schema_version"] = SCHEMA_VERSION
	tp["active_preset_index"] = clampi(int(tp.get("active_preset_index", 0)), 0, PRESET_COUNT - 1)
	var raw_presets: Variant = tp.get("presets", [])
	var arr: Array = raw_presets as Array if raw_presets is Array else []
	var norm_presets: Array[Dictionary] = []
	for i: int in range(PRESET_COUNT):
		norm_presets.append(_normalize_preset(arr[i] if i < arr.size() else null, i))
	tp["presets"] = norm_presets
	meta["transmog_profile"] = tp
	return tp

static func serialize_from_meta(meta: Dictionary) -> Dictionary:
	var tp: Dictionary = ensure_in_meta(meta)
	var presets_out: Array[Dictionary] = []
	for p: Variant in tp["presets"] as Array:
		presets_out.append((p as Dictionary).duplicate(true))
	return {"schema_version": SCHEMA_VERSION, "active_preset_index": int(tp["active_preset_index"]), "presets": presets_out}

static func deserialize_into_meta(meta: Dictionary, raw: Variant) -> Dictionary:
	if raw is Dictionary: meta["transmog_profile"] = (raw as Dictionary).duplicate(true)
	else: meta.erase("transmog_profile")
	return ensure_in_meta(meta)

static func get_active_preset_index(meta_or_gs: Variant) -> int:
	var meta: Dictionary = _resolve_meta(meta_or_gs)
	return 0 if meta.is_empty() else int(ensure_in_meta(meta)["active_preset_index"])

static func get_preset(meta_or_gs: Variant, preset_index: int = -1) -> Dictionary:
	var meta: Dictionary = _resolve_meta(meta_or_gs)
	if meta.is_empty(): return _make_default_preset(0)
	var tp: Dictionary = ensure_in_meta(meta)
	var idx: int = int(tp["active_preset_index"]) if preset_index < 0 else clampi(preset_index, 0, PRESET_COUNT - 1)
	return ((tp["presets"] as Array)[idx] as Dictionary).duplicate(true)

static func set_active_preset(gs: Node, preset_index: int, registry: ResourceRegistry = null) -> Dictionary:
	var tp: Dictionary = ensure_in_meta(_resolve_meta(gs))
	tp["active_preset_index"] = clampi(preset_index, 0, PRESET_COUNT - 1)
	var showcase: Dictionary = build_showcase_payload(gs, registry)
	_emit_changed(gs, showcase)
	return showcase


static func is_cosmetic_unlocked(meta_or_gs: Variant, cosmetic_id: String, registry: ResourceRegistry = null) -> bool:
	var cid: String = cosmetic_id.strip_edges()
	if cid.is_empty(): return true
	var meta: Dictionary = _resolve_meta(meta_or_gs)
	var unlocked: Variant = meta.get("unlocked_cosmetic_ids", [])
	if unlocked is Array and (unlocked as Array).has(cid): return true
	if registry != null:
		var rec: Dictionary = registry.get_cosmetic(cid)
		if not rec.is_empty() and str(rec.get("unlock_source", "")) == "DEFAULT_STARTER": return true
	return DEFAULT_COSMETICS.values().has(cid)


static func is_dye_unlocked(meta_or_gs: Variant, dye_id: String, registry: ResourceRegistry = null) -> bool:
	var did: String = dye_id.strip_edges()
	if did.is_empty(): return false
	if did == DEFAULT_DYE_ID: return true
	var meta: Dictionary = _resolve_meta(meta_or_gs)
	var unlocked: Variant = meta.get("unlocked_dye_ids", [])
	if unlocked is Array and (unlocked as Array).has(did): return true
	if registry != null:
		var rec: Dictionary = registry.get_dye_palette(did)
		if not rec.is_empty() and str(rec.get("unlock_source", "")) == "DEFAULT_STARTER": return true
	return false


static func set_slot_cosmetic(gs: Node, slot: StringName, cosmetic_id: String, registry: ResourceRegistry = null) -> bool:
	if not SLOTS.has(slot): return false
	var cid: String = cosmetic_id.strip_edges()
	if slot == &"body" and cid.is_empty(): cid = "cosmetic_body_base"
	if not is_cosmetic_unlocked(gs, cid, registry): return false
	var tp: Dictionary = ensure_in_meta(_resolve_meta(gs))
	var preset: Dictionary = (tp["presets"] as Array)[int(tp["active_preset_index"])] as Dictionary
	(preset["cosmetics"] as Dictionary)[String(slot)] = cid
	_emit_changed(gs, build_showcase_payload(gs, registry))
	return true


static func set_global_dye(gs: Node, dye_id: String, registry: ResourceRegistry = null, clear_slot_overrides: bool = true) -> bool:
	var did: String = dye_id.strip_edges()
	if not is_dye_unlocked(gs, did, registry): return false
	var tp: Dictionary = ensure_in_meta(_resolve_meta(gs))
	var preset: Dictionary = (tp["presets"] as Array)[int(tp["active_preset_index"])] as Dictionary
	preset["global_dye_id"] = did
	if clear_slot_overrides: preset["slot_dyes"] = {}
	_emit_changed(gs, build_showcase_payload(gs, registry))
	return true


static func set_slot_dye(gs: Node, slot: StringName, dye_id: String, registry: ResourceRegistry = null) -> bool:
	if not DYEABLE_SLOTS.has(slot): return false
	var did: String = dye_id.strip_edges()
	if not is_dye_unlocked(gs, did, registry): return false
	var tp: Dictionary = ensure_in_meta(_resolve_meta(gs))
	var preset: Dictionary = (tp["presets"] as Array)[int(tp["active_preset_index"])] as Dictionary
	(preset["slot_dyes"] as Dictionary)[String(slot)] = did
	_emit_changed(gs, build_showcase_payload(gs, registry))
	return true


static func clear_slot_dye(gs: Node, slot: StringName, registry: ResourceRegistry = null) -> bool:
	var tp: Dictionary = ensure_in_meta(_resolve_meta(gs))
	var preset: Dictionary = (tp["presets"] as Array)[int(tp["active_preset_index"])] as Dictionary
	var sd: Dictionary = preset["slot_dyes"] as Dictionary
	if not sd.has(String(slot)): return false
	sd.erase(String(slot))
	_emit_changed(gs, build_showcase_payload(gs, registry))
	return true


static func apply_to_rig(rig: PaperDollRig, gs: Node, registry: ResourceRegistry = null, pet_follower: PetFollower3D = null) -> void:
	apply_preset_to_rig(rig, get_preset(gs), registry, pet_follower)


static func apply_preset_to_rig(rig: PaperDollRig, preset: Dictionary, registry: ResourceRegistry = null, pet_follower: PetFollower3D = null) -> void:
	if rig == null: return
	var reg: ResourceRegistry = _get_registry(registry)
	var cosmetics: Dictionary = preset.get("cosmetics", {}) as Dictionary
	var global_dye_id: String = str(preset.get("global_dye_id", DEFAULT_DYE_ID))
	var slot_dyes: Dictionary = preset.get("slot_dyes", {}) as Dictionary
	rig.apply_cosmetic_slots(cosmetics, reg)
	rig.apply_palette_by_id(StringName(global_dye_id), reg)
	for slot_key: Variant in slot_dyes.keys():
		var pal: Dictionary = _lookup_palette(reg, str(slot_dyes[slot_key]))
		if not pal.is_empty(): rig.apply_palette_dict(pal, StringName(str(slot_key)))
	var pet: PetFollower3D = pet_follower if pet_follower != null else (rig.get_parent().get_node_or_null("PetFollower3D") as PetFollower3D if rig.get_parent() != null else null)
	if pet != null:
		pet.apply_pet(str(cosmetics.get("pet", "")), reg)
		pet.apply_palette_by_id(StringName(str(slot_dyes.get("pet", global_dye_id))), reg)


static func apply_showcase_to_rig(rig: PaperDollRig, showcase: Dictionary, registry: ResourceRegistry = null, pet_follower: PetFollower3D = null) -> void:
	var preset: Dictionary = {
		"cosmetics": showcase.get("equipped_cosmetics", showcase.get("cosmetics", {})) as Dictionary,
		"global_dye_id": str(showcase.get("active_dye_palette_id", DEFAULT_DYE_ID)),
		"slot_dyes": showcase.get("slot_dyes", {}) as Dictionary,
	}
	apply_preset_to_rig(rig, preset, registry, pet_follower)


static func build_showcase_payload(gs: Node, registry: ResourceRegistry = null) -> Dictionary:
	var reg: ResourceRegistry = _get_registry(registry)
	var meta: Dictionary = _resolve_meta(gs)
	var preset: Dictionary = get_preset(meta)
	var cos_raw: Dictionary = preset.get("cosmetics", {}) as Dictionary
	var eq_cos: Dictionary = {}
	for s: StringName in SLOTS:
		var cid: String = str(cos_raw.get(String(s), "")).strip_edges()
		if not cid.is_empty(): eq_cos[String(s)] = cid
	var global_dye: String = str(preset.get("global_dye_id", DEFAULT_DYE_ID))
	var dname: String = str(meta.get("display_name", "Archivist")).left(24)
	var payload: Dictionary = {"player_id": str(meta.get("player_id", "plr_local")).left(28), "display_name": dname, "active_dye_palette_id": global_dye, "equipped_cosmetics": eq_cos}
	var title_key: String = str(meta.get("active_title_key", "")).strip_edges()
	if not title_key.is_empty(): payload["title_key"] = title_key
	var slot_dyes: Dictionary = preset.get("slot_dyes", {}) as Dictionary
	if not slot_dyes.is_empty(): payload["slot_dyes"] = slot_dyes.duplicate(true)
	var pal: Dictionary = _lookup_palette(reg, global_dye)
	if not pal.is_empty():
		payload["dye"] = [str(pal.get("primary_hex", "#3B5B8C")), str(pal.get("secondary_hex", "#D9B36C")), str(pal.get("accent_hex", "#C84B31")), float(pal.get("metallic", 0.1)), float(pal.get("roughness", 0.82)), float(pal.get("glow_strength", 0.0))]
	if JSON.stringify(payload).to_utf8_buffer().size() > SHOWCASE_MAX_BYTES: payload.erase("dye")
	if JSON.stringify(payload).to_utf8_buffer().size() > SHOWCASE_MAX_BYTES: payload["display_name"] = dname.left(12); payload.erase("title_key")
	return payload


static func _lookup_palette(reg: ResourceRegistry, dye_id: String) -> Dictionary:
	if reg != null:
		var rec: Dictionary = reg.get_dye_palette(dye_id)
		if rec.is_empty(): rec = reg.get_dye_palette(dye_id.to_lower())
		if not rec.is_empty(): return rec
	return ResourceRegistryCosmetics.PALETTE_PRESETS.get(StringName(dye_id.to_upper()), {}) as Dictionary


static func _get_registry(explicit: ResourceRegistry) -> ResourceRegistry:
	if explicit != null: return explicit
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	return reg


static func _emit_changed(gs: Node, showcase: Dictionary) -> void:
	if gs != null and gs.is_inside_tree():
		var bus: Node = gs.get_node_or_null("/root/EventBus")
		if bus != null: bus.emit_signal(&"transmog_changed", showcase)
