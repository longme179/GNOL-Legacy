class_name GuildLoreCodex
extends RefCounted
## GuildLoreCodex — loads & tracks discoverable Guild Lore Chronicles across Overworld, Rift & Hideout (v3.1).

const LORE_PATH: String = "res://data/world/guild_lore_codex.json"

static var _cache: Array = []


static func load_chronicles() -> Array:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(LORE_PATH):
		return []
	var f: FileAccess = FileAccess.open(LORE_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_cache = (parsed as Dictionary).get("chronicles", []) as Array
	return _cache


static func ensure_defaults(meta: Dictionary) -> Array:
	if not (meta.get("v3_1_unlocked_lore", null) is Array):
		meta["v3_1_unlocked_lore"] = []
	var unlocked: Array = meta["v3_1_unlocked_lore"] as Array
	for c_v: Variant in load_chronicles():
		var cd: Dictionary = c_v as Dictionary
		if bool(cd.get("unlocked_by_default", false)):
			var cid: String = str(cd.get("id", ""))
			if not cid.is_empty() and not unlocked.has(cid):
				unlocked.append(cid)
	return unlocked


static func is_unlocked(meta: Dictionary, lore_id: String) -> bool:
	var unlocked: Array = ensure_defaults(meta)
	return unlocked.has(lore_id)


static func get_unlocked_count(meta: Dictionary) -> int:
	return ensure_defaults(meta).size()


static func unlock_by_id(meta: Dictionary, lore_id: String) -> Dictionary:
	var unlocked: Array = ensure_defaults(meta)
	var target: Dictionary = {}
	for c_v: Variant in load_chronicles():
		var cd: Dictionary = c_v as Dictionary
		if str(cd.get("id", "")) == lore_id:
			target = cd
			break
	if target.is_empty():
		return {"ok": false, "newly_unlocked": false}
	var newly: bool = false
	if not unlocked.has(lore_id):
		unlocked.append(lore_id)
		newly = true
		if unlocked.size() >= 6 and not unlocked.has("lore_last_oath"):
			unlocked.append("lore_last_oath")
	return {
		"ok": true,
		"newly_unlocked": newly,
		"id": lore_id,
		"title": str(target.get("title", "Chronicle")),
		"chapter": str(target.get("chapter", "")),
		"body": str(target.get("body", "")),
	}


static func unlock_biome_chronicle(meta: Dictionary, biome_id: String) -> Dictionary:
	var unlocked: Array = ensure_defaults(meta)
	for c_v: Variant in load_chronicles():
		var cd: Dictionary = c_v as Dictionary
		if str(cd.get("biome_id", "")) == biome_id and not unlocked.has(str(cd.get("id", ""))):
			return unlock_by_id(meta, str(cd.get("id", "")))
	return {"ok": false, "newly_unlocked": false}


static func discover_next_lore_stone(meta: Dictionary, biome_id: String) -> Dictionary:
	var res: Dictionary = unlock_biome_chronicle(meta, biome_id)
	if bool(res.get("newly_unlocked", false)):
		meta["archive_shards"] = int(meta.get("archive_shards", 0)) + 10
		MetaProgressionState.add_fame(meta, 15)
		return res
	var unlocked: Array = ensure_defaults(meta)
	for c_v: Variant in load_chronicles():
		var cd: Dictionary = c_v as Dictionary
		var cid: String = str(cd.get("id", ""))
		if cid != "lore_last_oath" and not unlocked.has(cid):
			var r2: Dictionary = unlock_by_id(meta, cid)
			meta["archive_shards"] = int(meta.get("archive_shards", 0)) + 10
			MetaProgressionState.add_fame(meta, 15)
			return r2
	return {"ok": true, "newly_unlocked": false, "title": "All Guild Chronicles Discovered", "body": "Every stone in this region has already been transcribed into your Guild Codex."}
