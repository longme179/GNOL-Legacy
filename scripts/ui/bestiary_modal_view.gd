class_name BestiaryModalView
extends RefCounted
## BestiaryModalView — formatting helpers for BestiaryModal (keeps modal <= 250 lines).


static func tr_name(ed: Dictionary) -> String:
	var key: String = str(ed.get("i18n_name_key", ed.get("name_key", "")))
	if not key.is_empty():
		var t: String = TranslationServer.translate(key)
		if t != key:
			return t
	return str(ed.get("id", "Unknown")).replace("_", " ").capitalize()


static func tr_desc(ed: Dictionary) -> String:
	var key: String = str(ed.get("i18n_desc_key", ed.get("desc_key", "")))
	if not key.is_empty():
		var t: String = TranslationServer.translate(key)
		if t != key:
			return t
	return ""


static func resolve_sprite_path(ed: Dictionary) -> String:
	var spath: String = str(ed.get("sprite_path", ""))
	if not spath.is_empty() and ResourceLoader.exists(spath):
		return spath
	var sid: String = str(ed.get("sprite_id", ""))
	if sid.is_empty():
		return ""
	for folder: String in ["res://assets/sprites/bosses/", "res://assets/sprites/enemies/"]:
		var cand: String = "%s%s.png" % [folder, sid]
		if ResourceLoader.exists(cand):
			return cand
	return ""


static func format_stats(sel: Dictionary, seen: Array, clears: Dictionary) -> String:
	var sel_id: String = str(sel["id"])
	var kill_cnt: int = int(clears.get(sel_id, 0))
	var status_txt: String = "Defeated: %d" % kill_cnt if BossEncounterRules.is_boss_dict(sel) else ("Encountered" if seen.has(sel_id) else "Undiscovered")
	return "%s  (%s)\nHP: %d   Armor: %d   Weight: %s\nStatus: %s\n%s" % [
		tr_name(sel),
		str(sel.get("archetype", "ENEMY")),
		int(sel.get("max_hp", 4)),
		int(sel.get("armor", 0)),
		str(sel.get("weight_class", "MEDIUM")),
		status_txt,
		tr_desc(sel),
	]


static func format_drops(sel_id: String, special_drops: Dictionary, pity_map: Dictionary) -> String:
	var lines: Array[String] = ["DROP TABLE & PITY TRACKER:"]
	var enemy_map: Dictionary = special_drops.get("enemy_specific_drops", {}) as Dictionary
	var e_drops: Array = enemy_map.get(sel_id, []) as Array
	if e_drops.is_empty():
		lines.append("  • Standard Biome Gear Pool (scales with Rift Floor Tier)")
	else:
		for d_v: Variant in e_drops:
			if not (d_v is Dictionary):
				continue
			var d: Dictionary = d_v as Dictionary
			var did: String = str(d.get("drop_id", ""))
			var pct: int = int(round(float(d.get("drop_chance", 0.0)) * 100.0))
			var pity_max: int = int(d.get("pity_threshold", 0))
			var pity_cur: int = int(pity_map.get(did, 0))
			var item_lbl: String = UiTextFormatter.humanize_id(str(d.get("item_id", d.get("reward_type", "Reward"))))
			var extra: Array[String] = []
			if bool(d.get("guaranteed_first_clear", false)):
				extra.append("1st Clear 100%")
			if pity_max > 0:
				extra.append("Pity %d/%d" % [pity_cur, pity_max])
			var reqs: Array = d.get("required_conditions", []) as Array
			if not reqs.is_empty():
				var h_reqs: Array[String] = []
				for r_v: Variant in reqs: h_reqs.append(UiTextFormatter.humanize_id(str(r_v)))
				extra.append("Requires: %s" % ", ".join(h_reqs))
			var suffix: String = "  [%s]" % " | ".join(extra) if not extra.is_empty() else ""
			lines.append("  • %s — %d%%%s" % [item_lbl, pct, suffix])
	lines.append("")
	lines.append("GLOBAL CONDITIONAL DROPS:")
	for cd_v: Variant in special_drops.get("conditional_drops", []) as Array:
		if not (cd_v is Dictionary):
			continue
		var cd: Dictionary = cd_v as Dictionary
		var pct_c: int = int(round(float(cd.get("drop_chance", 0.0)) * 100.0))
		var conds: Array = cd.get("required_conditions", []) as Array
		var h_conds: Array[String] = []
		for c_v: Variant in conds: h_conds.append(UiTextFormatter.humanize_id(str(c_v)))
		var item_c: String = UiTextFormatter.humanize_id(str(cd.get("item_id", cd.get("reward_type", "Archive Shards"))))
		lines.append("  • %s (%d%%) — %s" % [item_c, pct_c, ", ".join(h_conds)])
	return "\n".join(lines)
