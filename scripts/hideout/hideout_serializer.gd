class_name HideoutSerializer
extends RefCounted
## HideoutSerializer — < 3.6 KB compact tuple serializer & bidirectional hydrator for D1/local Hideouts (P3-T4).

const WIRE_VERSION: int = 1
const LAYOUT_MAX_BYTES: int = 3600
const D1_BLOB_MAX_BYTES: int = 4096
const D1_BODY_MAX_BYTES: int = 8192
const DEFAULT_HIDEOUT_NAME: String = "Quiet Corner Archive"
const DEFAULT_THEME_ID: String = "COZY_GUILD_OAK"


static func serialize_layout(source: Variant, registry: ResourceRegistry = null) -> Dictionary:
	var doc: Dictionary = _source_to_dict(source)
	var reg: ResourceRegistry = _resolve_registry(source, registry)
	var tables: Dictionary = HideoutSerializerCodec.build_tables(reg)
	var gs_vec: Vector2i = _extract_grid_size(doc)

	var furn_tuples: Array = []
	for raw_f: Variant in doc.get("furniture", []) as Array:
		if not (raw_f is Dictionary):
			continue
		var f: Dictionary = raw_f as Dictionary
		var fid: String = str(f.get("furniture_id", "")).strip_edges()
		var fdef: Dictionary = reg.get_furniture(fid)
		var code: String = str(fdef.get("short_code", fid)).strip_edges()
		var rot_idx: int = posmod(int(round(float(int(f.get("rot", 0))) / 90.0)), 4)
		furn_tuples.append([code, int(f.get("x", 0)), int(f.get("z", 0)), rot_idx])

	var ped_tuples: Array = []
	for raw_p: Variant in doc.get("relic_pedestals", []) as Array:
		if raw_p is Dictionary:
			ped_tuples.append(HideoutSerializerCodec.encode_pedestal(raw_p as Dictionary, reg, tables))

	var man_tuples: Array = []
	for raw_m: Variant in doc.get("mannequins", []) as Array:
		if raw_m is Dictionary:
			man_tuples.append(HideoutSerializerCodec.encode_mannequin(raw_m as Dictionary, tables))

	return {
		"v": WIRE_VERSION,
		"w": gs_vec.x,
		"h": gs_vec.y,
		"f": furn_tuples,
		"p": ped_tuples,
		"m": man_tuples,
	}


static func serialize_for_d1_put(source: Variant, showcase_override: Variant = null, registry: ResourceRegistry = null) -> Dictionary:
	var doc: Dictionary = _source_to_dict(source)
	var layout: Dictionary = serialize_layout(doc, registry)
	var showcase: Dictionary = {}
	if showcase_override is Dictionary and not (showcase_override as Dictionary).is_empty():
		showcase = (showcase_override as Dictionary).duplicate(true)
	elif doc.get("owner_showcase") is Dictionary:
		showcase = (doc.get("owner_showcase") as Dictionary).duplicate(true)
	var player_id: String = str(showcase.get("player_id", doc.get("player_id", "plr_local"))).strip_edges().left(64)
	if player_id.is_empty():
		player_id = "plr_local"
	var hname: String = str(doc.get("hideout_name", DEFAULT_HIDEOUT_NAME)).strip_edges().left(48)
	if hname.is_empty():
		hname = DEFAULT_HIDEOUT_NAME
	var theme_id: String = str(doc.get("theme_id", DEFAULT_THEME_ID)).strip_edges().left(64)
	if theme_id.is_empty():
		theme_id = DEFAULT_THEME_ID
	return {
		"player_id": player_id,
		"hideout_name": hname,
		"theme_id": theme_id,
		"grid_width": clampi(int(layout.get("w", 12)), 8, 24),
		"grid_height": clampi(int(layout.get("h", 12)), 8, 24),
		"layout": layout,
		"owner_showcase": showcase,
	}


static func hydrate_dict(payload: Dictionary, registry: ResourceRegistry = null) -> Dictionary:
	var reg: ResourceRegistry = _resolve_registry(null, registry)
	if payload.has("furniture") and not payload.has("layout"):
		return HideoutSerializerCodec.normalize_verbose_doc(payload, reg, _extract_grid_size(payload))
	var tables: Dictionary = HideoutSerializerCodec.build_tables(reg)
	var layout: Dictionary = payload.get("layout", payload) as Dictionary if payload.get("layout") is Dictionary else payload
	var gw: int = clampi(int(payload.get("grid_width", layout.get("w", 12))), 8, 24)
	var gh: int = clampi(int(payload.get("grid_height", layout.get("h", 12))), 8, 24)

	var furn_out: Array[Dictionary] = []
	var f_seq: int = 1
	for tup: Variant in layout.get("f", []) as Array:
		if not (tup is Array) or (tup as Array).size() < 4:
			continue
		var a: Array = tup as Array
		var code: String = str(a[0]).strip_edges()
		var fdef: Dictionary = reg.get_furniture_by_short_code(code)
		if fdef.is_empty():
			fdef = reg.get_furniture(code)
		var fid: String = str(fdef.get("id", code))
		furn_out.append({
			"instance_id": "furn_%03d" % f_seq, "furniture_id": fid,
			"name_key": str(fdef.get("name_key", "")), "desc_key": str(fdef.get("desc_key", "")),
			"layer": str(fdef.get("layer", "SOLID_FURNITURE")),
			"x": int(a[1]), "z": int(a[2]), "rot": posmod(int(a[3]), 4) * 90,
			"footprint": fdef.get("footprint", [1, 1]),
			"blocks_movement": bool(fdef.get("blocks_movement", true)),
		})
		f_seq += 1

	var peds_out: Array[Dictionary] = []
	var p_seq: int = 1
	for tup_p: Variant in layout.get("p", []) as Array:
		if tup_p is Array:
			peds_out.append(HideoutSerializerCodec.decode_pedestal(tup_p as Array, p_seq, reg, tables))
			p_seq += 1

	var mans_out: Array[Dictionary] = []
	var m_seq: int = 1
	for tup_m: Variant in layout.get("m", []) as Array:
		if tup_m is Array:
			mans_out.append(HideoutSerializerCodec.decode_mannequin(tup_m as Array, m_seq, tables))
			m_seq += 1

	var showcase: Dictionary = (payload.get("owner_showcase", {}) as Dictionary).duplicate(true) if payload.get("owner_showcase") is Dictionary else {}
	return {
		"schema_version": 1,
		"room_id": str(payload.get("room_id", "guild_corner_tier1")),
		"room_name_key": str(payload.get("room_name_key", "FURNITURE_ROOM_CORNER_T1_NAME")),
		"hideout_name": str(payload.get("hideout_name", DEFAULT_HIDEOUT_NAME)),
		"theme_id": str(payload.get("theme_id", DEFAULT_THEME_ID)),
		"share_code": str(payload.get("share_code", "GNOL-ARCH-0001")),
		"grid_size": [gw, gh],
		"floor_tile_key": str(payload.get("floor_tile_key", "TILE_STONE_FLOOR")),
		"updated_at_iso": str(payload.get("updated_at", payload.get("updated_at_iso", ""))),
		"furniture": furn_out, "relic_pedestals": peds_out, "mannequins": mans_out,
		"owner_showcase": showcase,
	}


static func hydrate_manager(mgr: HideoutGridManager, payload: Dictionary) -> void:
	if mgr == null:
		return
	mgr.apply_dict(hydrate_dict(payload, mgr.get_registry()))


static func verify_byte_budget(payload: Dictionary) -> Dictionary:
	var has_envelope: bool = payload.has("layout") and payload.get("layout") is Dictionary
	var layout_obj: Dictionary = payload.get("layout", payload) as Dictionary if has_envelope else payload
	var layout_bytes: int = JSON.stringify(layout_obj).to_utf8_buffer().size()
	var showcase_bytes: int = JSON.stringify(payload.get("owner_showcase", {})).to_utf8_buffer().size() if has_envelope else 0
	var total_bytes: int = JSON.stringify(payload).to_utf8_buffer().size()
	var ok: bool = layout_bytes < LAYOUT_MAX_BYTES and showcase_bytes <= D1_BLOB_MAX_BYTES and total_bytes <= D1_BLOB_MAX_BYTES
	return {
		"ok": ok, "layout_bytes": layout_bytes, "owner_showcase_bytes": showcase_bytes, "total_bytes": total_bytes,
		"layout_under_3600": layout_bytes < LAYOUT_MAX_BYTES, "layout_under_4096": layout_bytes <= D1_BLOB_MAX_BYTES,
		"showcase_under_4096": showcase_bytes <= D1_BLOB_MAX_BYTES, "total_under_4096": total_bytes <= D1_BLOB_MAX_BYTES,
		"total_under_8192": total_bytes <= D1_BODY_MAX_BYTES,
	}


static func _source_to_dict(source: Variant) -> Dictionary:
	if source is HideoutGridManager:
		return (source as HideoutGridManager).to_dict()
	if source is Dictionary:
		return source as Dictionary
	return {}


static func _resolve_registry(source: Variant, explicit: ResourceRegistry) -> ResourceRegistry:
	if explicit != null:
		return explicit
	if source is HideoutGridManager and (source as HideoutGridManager).get_registry() != null:
		return (source as HideoutGridManager).get_registry()
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	return reg


static func _extract_grid_size(doc: Dictionary) -> Vector2i:
	if doc.has("grid_size"):
		return HideoutGridIO.read_vec2i(doc.get("grid_size"), Vector2i(12, 12))
	return Vector2i(clampi(int(doc.get("grid_width", 12)), 8, 24), clampi(int(doc.get("grid_height", 12)), 8, 24))
