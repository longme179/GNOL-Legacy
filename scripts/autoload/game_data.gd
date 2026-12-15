extends Node
## GameData — Central registry loader for all GNOL Legacy v4.0 JSON catalogs + legacy cosmetics/dyes.

const ITEMS_PATH: String = "res://data/v4/items_v4.json"
const RECIPES_PATH: String = "res://data/v4/recipes_v4.json"
const ENTITIES_PATH: String = "res://data/v4/entities_v4.json"
const WORLD_PATH: String = "res://data/v4/world_v4.json"
const PROGRESSION_PATH: String = "res://data/v4/progression_v4.json"
const QUESTS_PATH: String = "res://data/v4/quests_v4.json"
const COSMETICS_PATH: String = "res://data/cosmetics/cosmetics_catalog.json"
const DYES_PATH: String = "res://data/cosmetics/dye_palettes.json"

var items_by_id: Dictionary = {}
var recipes: Array[Dictionary] = []
var enemies_by_id: Dictionary = {}
var bosses_by_id: Dictionary = {}
var npcs_by_id: Dictionary = {}
var crops_by_id: Dictionary = {}
var fish_by_biome: Dictionary = {}
var biomes_by_id: Dictionary = {}
var walls_by_id: Dictionary = {}
var objects_by_id: Dictionary = {}
var cosmetics_by_id: Dictionary = {}
var dye_palettes_by_id: Dictionary = {}
var dye_order: Array[String] = []
var progression_data: Dictionary = {}
var quests_data: Dictionary = {}
var _icon_cache: Dictionary = {}


func _ready() -> void:
	load_all()


func load_all() -> void:
	items_by_id.clear()
	recipes.clear()
	enemies_by_id.clear()
	bosses_by_id.clear()
	npcs_by_id.clear()
	crops_by_id.clear()
	fish_by_biome.clear()
	biomes_by_id.clear()
	walls_by_id.clear()
	objects_by_id.clear()
	cosmetics_by_id.clear()
	dye_palettes_by_id.clear()
	dye_order.clear()

	var idata: Dictionary = _read_json_dict(ITEMS_PATH)
	for it: Variant in idata.get("items", []) as Array:
		if it is Dictionary:
			items_by_id[str((it as Dictionary).get("id", ""))] = it

	var rdata: Dictionary = _read_json_dict(RECIPES_PATH)
	for r: Variant in rdata.get("recipes", []) as Array:
		if r is Dictionary:
			recipes.append(r as Dictionary)

	var edata: Dictionary = _read_json_dict(ENTITIES_PATH)
	for e: Variant in edata.get("enemies", []) as Array:
		if e is Dictionary:
			enemies_by_id[str((e as Dictionary).get("id", ""))] = e
	for b: Variant in edata.get("bosses", []) as Array:
		if b is Dictionary:
			bosses_by_id[str((b as Dictionary).get("id", ""))] = b
	for n: Variant in edata.get("npcs", []) as Array:
		if n is Dictionary:
			npcs_by_id[str((n as Dictionary).get("id", ""))] = n
	for c: Variant in edata.get("crops", []) as Array:
		if c is Dictionary:
			crops_by_id[str((c as Dictionary).get("id", ""))] = c
	var raw_fish: Variant = edata.get("fish_by_biome", {})
	if raw_fish is Dictionary:
		fish_by_biome = (raw_fish as Dictionary).duplicate(true)

	var wdata: Dictionary = _read_json_dict(WORLD_PATH)
	for bm: Variant in wdata.get("biomes", []) as Array:
		if bm is Dictionary:
			biomes_by_id[str((bm as Dictionary).get("id", ""))] = bm
	for wl: Variant in wdata.get("walls", []) as Array:
		if wl is Dictionary:
			walls_by_id[int((wl as Dictionary).get("tile_id", -1))] = wl
	for ob: Variant in wdata.get("objects", []) as Array:
		if ob is Dictionary:
			objects_by_id[int((ob as Dictionary).get("tile_id", -1))] = ob

	var cdata: Dictionary = _read_json_dict(COSMETICS_PATH)
	for cs: Variant in cdata.get("cosmetics", []) as Array:
		if cs is Dictionary:
			cosmetics_by_id[str((cs as Dictionary).get("id", ""))] = cs

	var ddata: Dictionary = _read_json_dict(DYES_PATH)
	for dp: Variant in ddata.get("dye_palettes", []) as Array:
		if dp is Dictionary:
			var did: String = str((dp as Dictionary).get("id", ""))
			dye_palettes_by_id[did] = dp
			dye_order.append(did)
	progression_data = _read_json_dict(PROGRESSION_PATH)
	quests_data = _read_json_dict(QUESTS_PATH)


func get_item(item_id: String) -> Dictionary:
	return items_by_id.get(item_id, {}) as Dictionary


func get_item_icon(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as Texture2D
	var def: Dictionary = get_item(item_id)
	var path: String = str(def.get("icon", "res://assets/sprites/icons/ico_ui_craft.png"))
	if path.is_empty() or not ResourceLoader.exists(path):
		path = "res://assets/sprites/icons/ico_ui_craft.png"
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_icon_cache[item_id] = tex
	return tex


func get_wall_def(tile_id: int) -> Dictionary:
	return walls_by_id.get(tile_id, {}) as Dictionary


func get_object_def(tile_id: int) -> Dictionary:
	return objects_by_id.get(tile_id, {}) as Dictionary


func get_dye(dye_id: String) -> Dictionary:
	if dye_palettes_by_id.has(dye_id):
		return dye_palettes_by_id[dye_id] as Dictionary
	return dye_palettes_by_id.get("dye_guild_classic", {}) as Dictionary


func get_progression_data() -> Dictionary:
	return progression_data


func get_quests_data() -> Dictionary:
	return quests_data


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}
