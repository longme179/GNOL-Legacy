class_name ArchiveCodexLoreView
extends RefCounted
## ArchiveCodexLoreView — Lore & Drop-Table tab rendering helpers for ArchiveCodexModal (P4-T6).


static func build_tab_data(modal: Node, registry: ResourceRegistry, tab_id: StringName) -> Dictionary:
	var entries: Array[Dictionary] = []
	var rows: Array[String] = []
	if registry == null:
		return {"entries": entries, "rows": rows}
	if tab_id == &"LORE":
		for lid: String in registry.lore_order:
			var ldef: Dictionary = registry.get_lore_entry(lid)
			if ldef.is_empty():
				continue
			entries.append(ldef.duplicate(true))
			rows.append(ArchiveCodexView.t(modal, &"ARCHIVE_LORE_ROW", {
				"chapter": int(ldef.get("chapter", 1)),
				"name": ArchiveCodexView.t(modal, StringName(str(ldef.get("i18n_name_key", lid)))),
				"biome": _biome_label(modal, registry, str(ldef.get("biome_id", ""))),
			}))
		return {"entries": entries, "rows": rows}
	for bid: String in registry.get_all_biome_ids():
		var pool: Dictionary = registry.get_drop_pool(bid)
		if pool.is_empty():
			continue
		var entry: Dictionary = pool.duplicate(true)
		entry["_kind"] = "POOL"
		entries.append(entry)
		var trange: Array = pool.get("tier_range", [1, 10]) as Array
		rows.append(ArchiveCodexView.t(modal, &"ARCHIVE_DROP_ROW", {
			"name": ArchiveCodexView.t(modal, StringName(str(pool.get("i18n_name_key", bid)))),
			"min_t": int(trange[0]) if trange.size() >= 1 else 1,
			"max_t": int(trange[1]) if trange.size() >= 2 else 10,
		}))
	for band: Dictionary in registry.rift_drop_bands:
		var b_entry: Dictionary = band.duplicate(true)
		b_entry["_kind"] = "BAND"
		entries.append(b_entry)
		rows.append(ArchiveCodexView.t(modal, &"ARCHIVE_DROP_BAND_ROW", {
			"fmin": int(band.get("floor_min", 1)),
			"fmax": int(band.get("floor_max", 999)),
			"name": ArchiveCodexView.t(modal, StringName(str(band.get("i18n_name_key", band.get("id", ""))))),
			"tmin": int(band.get("tier_min", 1)),
			"tmax": int(band.get("tier_max", 10)),
		}))
	return {"entries": entries, "rows": rows}


static func render_detail(modal: Node, ui: Dictionary, registry: ResourceRegistry, tab_id: StringName, entry: Dictionary) -> void:
	if entry.is_empty() or registry == null:
		(ui["lbl_detail_title"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_EMPTY_LIST")
		(ui["lbl_detail_body"] as Label).text = ""
		(ui["lbl_detail_state"] as Label).text = ""
		return
	if tab_id == &"LORE":
		var lid: String = str(entry.get("id", ""))
		(ui["lbl_detail_title"] as Label).text = ArchiveCodexView.t(modal, StringName(str(entry.get("i18n_name_key", lid))))
		var item_id: String = str(entry.get("linked_item_id", ""))
		var item_def: Dictionary = registry.get_item(item_id) if not item_id.is_empty() else {}
		var item_lbl: String = ArchiveCodexView.t(modal, StringName(str(item_def.get("name_key", item_id)))) if not item_id.is_empty() else ArchiveCodexView.t(modal, &"ARCHIVE_REWARD_NONE")
		var enemy_id: String = str(entry.get("linked_enemy_id", ""))
		var enemy_def: Dictionary = registry.get_enemy(enemy_id) if not enemy_id.is_empty() else {}
		var enemy_lbl: String = ArchiveCodexView.t(modal, StringName(str(enemy_def.get("name_key", enemy_id)))) if not enemy_id.is_empty() else ArchiveCodexView.t(modal, &"ARCHIVE_REWARD_NONE")
		(ui["lbl_detail_body"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_LORE_DETAIL", {
			"desc": ArchiveCodexView.t(modal, StringName(str(entry.get("i18n_desc_key", "")))),
			"lore": ArchiveCodexView.t(modal, StringName(str(entry.get("i18n_lore_key", "")))),
			"biome": _biome_label(modal, registry, str(entry.get("biome_id", ""))),
			"item": item_lbl,
			"enemy": enemy_lbl,
		})
		(ui["lbl_detail_state"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_LORE_STATUS", {"chapter": int(entry.get("chapter", 1))})
		return

	var kind: String = str(entry.get("_kind", "POOL"))
	(ui["lbl_detail_title"] as Label).text = ArchiveCodexView.t(modal, StringName(str(entry.get("i18n_name_key", entry.get("id", "")))))
	if kind == "BAND":
		var b_names: PackedStringArray = PackedStringArray()
		for b_v: Variant in entry.get("featured_biomes", []) as Array:
			b_names.append(_biome_label(modal, registry, str(b_v)))
		(ui["lbl_detail_body"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_DROP_BAND_DETAIL", {
			"desc": ArchiveCodexView.t(modal, StringName(str(entry.get("i18n_desc_key", "")))),
			"fmin": int(entry.get("floor_min", 1)),
			"fmax": int(entry.get("floor_max", 999)),
			"tmin": int(entry.get("tier_min", 1)),
			"tmax": int(entry.get("tier_max", 10)),
			"rarity": str(entry.get("guaranteed_rarity_floor", "COMMON")),
			"biomes": ", ".join(b_names),
		})
		(ui["lbl_detail_state"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_DROP_STATUS_BAND")
		return

	var trange: Array = entry.get("tier_range", [1, 10]) as Array
	var tag_strs: PackedStringArray = PackedStringArray()
	for tv: Variant in entry.get("preferred_affix_tags", []) as Array:
		tag_strs.append(str(tv))
	var relic_strs: PackedStringArray = PackedStringArray()
	for rv: Variant in entry.get("featured_relic_ids", []) as Array:
		var rdef: Dictionary = registry.get_relic(str(rv))
		relic_strs.append(ArchiveCodexView.t(modal, StringName(str(rdef.get("i18n_name_key", str(rv))))))
	var item_lines: PackedStringArray = PackedStringArray()
	for wv: Variant in entry.get("weighted_items", []) as Array:
		if wv is Dictionary:
			var wd: Dictionary = wv as Dictionary
			var iid: String = str(wd.get("item_id", ""))
			var idef: Dictionary = registry.get_item(iid)
			var iname: String = ArchiveCodexView.t(modal, StringName(str(idef.get("name_key", iid))))
			item_lines.append("  - %s (%s, w=%d)" % [iname, str(idef.get("equip_slot", "")), int(wd.get("weight", 10))])
	(ui["lbl_detail_body"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_DROP_POOL_DETAIL", {
		"desc": ArchiveCodexView.t(modal, StringName(str(entry.get("i18n_desc_key", "")))),
		"min_t": int(trange[0]) if trange.size() >= 1 else 1,
		"max_t": int(trange[1]) if trange.size() >= 2 else 10,
		"tags": ", ".join(tag_strs),
		"relics": ", ".join(relic_strs),
		"items": "\n".join(item_lines),
	})
	(ui["lbl_detail_state"] as Label).text = ArchiveCodexView.t(modal, &"ARCHIVE_DROP_STATUS_POOL")


static func _biome_label(modal: Node, reg: ResourceRegistry, biome_id: String) -> String:
	if reg == null or biome_id.is_empty():
		return biome_id
	var bdef: Dictionary = reg.get_biome(biome_id)
	return ArchiveCodexView.t(modal, StringName(str(bdef.get("i18n_name_key", biome_id))))
