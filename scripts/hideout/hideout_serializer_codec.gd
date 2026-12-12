class_name HideoutSerializerCodec
extends RefCounted
## HideoutSerializerCodec — deterministic catalog index codec for Pedestals & Mannequins (P3-T4).


static func build_tables(reg: ResourceRegistry) -> Dictionary:
	var item_ids: Array[String] = _sorted_keys(reg.items_by_id)
	var affix_ids: Array[String] = _sorted_keys(reg.affixes_by_id)
	var cosmetic_ids: Array[String] = _sorted_keys(reg.cosmetics_by_id)
	var dye_ids: Array[String] = _sorted_keys(reg.dye_palettes_by_id)
	return {
		"item_ids": item_ids, "item_to_idx": _invert_keys(item_ids),
		"affix_ids": affix_ids, "affix_to_idx": _invert_keys(affix_ids),
		"cosmetic_ids": cosmetic_ids, "cosmetic_to_idx": _invert_keys(cosmetic_ids),
		"dye_ids": dye_ids, "dye_to_idx": _invert_keys(dye_ids),
	}


static func encode_pedestal(p: Dictionary, reg: ResourceRegistry, tables: Dictionary) -> Array:
	var item_id: String = str(p.get("displayed_item_id", "")).strip_edges()
	if item_id.is_empty():
		var rid: String = str(p.get("relic_id", "")).strip_edges()
		if not rid.is_empty():
			item_id = str(reg.get_relic(rid).get("item_id", rid))
	var item_tok: Variant = _encode_token(item_id, tables["item_to_idx"] as Dictionary)
	var rot_idx: int = posmod(int(round(float(int(p.get("rot", 0))) / 90.0)), 4)
	var tier: int = maxi(1, int(p.get("displayed_tier", 1)))
	var af_out: Array = []
	for af: Variant in p.get("affix_ids", []) as Array:
		var aid: String = str(af).strip_edges()
		if not aid.is_empty():
			af_out.append(_encode_token(aid, tables["affix_to_idx"] as Dictionary))
	var rar_str: String = str(p.get("displayed_rarity", "COMMON")).to_upper()
	var rar_idx: int = ItemInstance.VALID_RARITIES.find(StringName(rar_str))
	var rar_tok: Variant = rar_idx if rar_idx >= 0 else rar_str
	return [int(p.get("x", 0)), int(p.get("z", 0)), rot_idx, item_tok, tier, af_out, rar_tok]


static func decode_pedestal(a: Array, seq: int, reg: ResourceRegistry, tables: Dictionary) -> Dictionary:
	var item_id: String = _decode_token(a[3] if a.size() > 3 else -1, tables["item_ids"] as Array[String])
	var tier: int = maxi(1, int(a[4])) if a.size() > 4 else 1
	var af_ids: Array[String] = []
	if a.size() > 5 and a[5] is Array:
		for raw_af: Variant in a[5] as Array:
			var aid: String = _decode_token(raw_af, tables["affix_ids"] as Array[String])
			if not aid.is_empty():
				af_ids.append(aid)
	var rar_tok: Variant = a[6] if a.size() > 6 else 0
	var rar_str: String = String(ItemInstance.VALID_RARITIES[clampi(int(rar_tok), 0, ItemInstance.VALID_RARITIES.size() - 1)]) if (rar_tok is int or rar_tok is float) else str(rar_tok)
	var relic_id: String = ""
	for rid: String in reg.relic_order:
		if str(reg.get_relic(rid).get("item_id", "")) == item_id:
			relic_id = rid
			break
	return {
		"pedestal_id": "pedestal_%03d" % seq,
		"name_key": "FURNITURE_RELIC_PEDESTAL_NAME",
		"desc_key": "FURNITURE_RELIC_PEDESTAL_DESC",
		"x": int(a[0]) if a.size() > 0 else 0,
		"z": int(a[1]) if a.size() > 1 else 0,
		"rot": posmod(int(a[2]) if a.size() > 2 else 0, 4) * 90,
		"relic_id": relic_id,
		"displayed_item_id": item_id,
		"displayed_tier": tier,
		"displayed_rarity": rar_str,
		"affix_ids": af_ids,
	}


static func encode_mannequin(m: Dictionary, tables: Dictionary) -> Array:
	var rot_idx: int = posmod(int(round(float(int(m.get("rot", 0))) / 90.0)), 4)
	var dye_id: String = str(m.get("dye_palette_id", m.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID))).strip_edges()
	var dye_tok: Variant = _encode_token(dye_id, tables["dye_to_idx"] as Dictionary)
	var cos_map: Dictionary = m.get("equipped_cosmetics", m.get("cosmetics", {})) as Dictionary
	var slots_arr: Array = []
	for s: StringName in ResourceRegistryCosmetics.VALID_SLOTS:
		slots_arr.append(_encode_token(str(cos_map.get(String(s), "")).strip_edges(), tables["cosmetic_to_idx"] as Dictionary))
	var out: Array = [int(m.get("x", 0)), int(m.get("z", 0)), rot_idx, dye_tok, slots_arr]
	var preset_idx: int = int(m.get("preset_index", -1))
	var raw_sd: Variant = m.get("slot_dyes", {})
	var sd_compact: Dictionary = {}
	if raw_sd is Dictionary:
		for sk: Variant in (raw_sd as Dictionary).keys():
			var s_idx: int = ResourceRegistryCosmetics.VALID_SLOTS.find(StringName(str(sk)))
			if s_idx >= 0:
				sd_compact[str(s_idx)] = _encode_token(str((raw_sd as Dictionary)[sk]), tables["dye_to_idx"] as Dictionary)
	if preset_idx >= 0 or not sd_compact.is_empty():
		out.append(preset_idx)
	if not sd_compact.is_empty():
		out.append(sd_compact)
	return out


static func decode_mannequin(a: Array, seq: int, tables: Dictionary) -> Dictionary:
	var dye_id: String = _decode_token(a[3] if a.size() > 3 else -1, tables["dye_ids"] as Array[String])
	if dye_id.is_empty():
		dye_id = TransmogProfile.DEFAULT_DYE_ID
	var cos_out: Dictionary = {}
	if a.size() > 4 and a[4] is Array:
		var arr: Array = a[4] as Array
		for i: int in range(mini(ResourceRegistryCosmetics.VALID_SLOTS.size(), arr.size())):
			var cid: String = _decode_token(arr[i], tables["cosmetic_ids"] as Array[String])
			if not cid.is_empty():
				cos_out[String(ResourceRegistryCosmetics.VALID_SLOTS[i])] = cid
	var sd_out: Dictionary = {}
	if a.size() > 6 and a[6] is Dictionary:
		for sk: Variant in (a[6] as Dictionary).keys():
			var s_idx: int = int(sk)
			if s_idx >= 0 and s_idx < ResourceRegistryCosmetics.VALID_SLOTS.size():
				var sd_id: String = _decode_token((a[6] as Dictionary)[sk], tables["dye_ids"] as Array[String])
				if not sd_id.is_empty():
					sd_out[String(ResourceRegistryCosmetics.VALID_SLOTS[s_idx])] = sd_id
	var out: Dictionary = {
		"mannequin_id": "mannequin_%03d" % seq,
		"name_key": "FURNITURE_TROPHY_MANNEQUIN_NAME",
		"desc_key": "FURNITURE_TROPHY_MANNEQUIN_DESC",
		"x": int(a[0]) if a.size() > 0 else 0,
		"z": int(a[1]) if a.size() > 1 else 0,
		"rot": posmod(int(a[2]) if a.size() > 2 else 0, 4) * 90,
		"dye_palette_id": dye_id,
		"equipped_cosmetics": cos_out,
	}
	if a.size() > 5 and int(a[5]) >= 0:
		out["preset_index"] = int(a[5])
	if not sd_out.is_empty():
		out["slot_dyes"] = sd_out
	return out


static func normalize_verbose_doc(doc: Dictionary, reg: ResourceRegistry, gs_vec: Vector2i) -> Dictionary:
	var out: Dictionary = doc.duplicate(true)
	if not out.has("schema_version"):
		out["schema_version"] = 1
	out["grid_size"] = [gs_vec.x, gs_vec.y]
	if out.get("furniture") is Array:
		var hydrated_f: Array[Dictionary] = []
		for raw_f: Variant in out["furniture"] as Array:
			if raw_f is Dictionary:
				var f: Dictionary = (raw_f as Dictionary).duplicate(true)
				var fdef: Dictionary = reg.get_furniture(str(f.get("furniture_id", "")))
				if not fdef.is_empty():
					f["layer"] = str(f.get("layer", fdef.get("layer", "SOLID_FURNITURE")))
					if not f.has("footprint"):
						f["footprint"] = fdef.get("footprint", [1, 1])
					f["blocks_movement"] = bool(f.get("blocks_movement", fdef.get("blocks_movement", true)))
				hydrated_f.append(f)
		out["furniture"] = hydrated_f
	return out


static func _sorted_keys(d: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for k: Variant in d.keys():
		keys.append(str(k))
	keys.sort()
	return keys


static func _invert_keys(keys: Array[String]) -> Dictionary:
	var inv: Dictionary = {}
	for i: int in range(keys.size()):
		inv[keys[i]] = i
	return inv


static func _encode_token(val: String, idx_map: Dictionary) -> Variant:
	if val.is_empty():
		return -1
	return int(idx_map[val]) if idx_map.has(val) else val


static func _decode_token(tok: Variant, keys: Array[String]) -> String:
	if tok is int or tok is float:
		var idx: int = int(tok)
		return keys[idx] if (idx >= 0 and idx < keys.size()) else ""
	return str(tok).strip_edges()
