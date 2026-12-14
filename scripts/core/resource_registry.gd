class_name ResourceRegistry
extends RefCounted
## ResourceRegistry — schema-checked JSON loader for Phase 0–4 static game catalogs.
##
## Loads and indexes:
## - res://data/items/sample_items.json       (items, affixes)
## - res://data/enemies/sample_enemies.json   (enemies)
## - res://data/cosmetics/sample_cosmetics.json (cosmetics, dye_palettes)
## - res://data/hideout/default_hideout.json  (default hideout layout + showcase)

const EXPECTED_SCHEMA_VERSION: int = 1
const ITEMS_PATH: String = "res://data/items/sample_items.json"
const ITEMS_CATALOG_PATH: String = "res://data/items/items_catalog.json"
const TACTICAL_AFFIXES_PATH: String = "res://data/items/tactical_affixes.json"
const ENEMIES_PATH: String = "res://data/enemies/sample_enemies.json"
const COSMETICS_PATH: String = "res://data/cosmetics/sample_cosmetics.json"
const HIDEOUT_PATH: String = "res://data/hideout/default_hideout.json"
const BIOMES_PATH: String = "res://data/world/biomes.json"
const POI_TEMPLATES_PATH: String = "res://data/world/poi_templates.json"
const RIFT_MODIFIERS_PATH: String = "res://data/world/rift_modifiers.json"
const RELIC_ARCHIVE_PATH: String = "res://data/progression/relic_archive.json"
const MASTERY_QUESTS_PATH: String = "res://data/progression/mastery_quests.json"
const PRESTIGE_TIERS_PATH: String = "res://data/progression/prestige_tiers.json"
const DROP_TABLES_PATH: String = "res://data/items/drop_tables.json"
const LORE_ENTRIES_PATH: String = "res://data/progression/lore_entries.json"

var items_by_id: Dictionary = {}
var affixes_by_id: Dictionary = {}
var enemies_by_id: Dictionary = {}
var cosmetics_by_id: Dictionary = {}
var dye_palettes_by_id: Dictionary = {}
var furniture_by_id: Dictionary = {}
var furniture_by_short_code: Dictionary = {}
var biomes_by_id: Dictionary = {}
var poi_templates_by_id: Dictionary = {}
var rift_modifiers: Dictionary = {}
var rift_hazard_combos_by_id: Dictionary = {}
var rift_squad_synergies_by_id: Dictionary = {}
var rift_budget_tiers_by_id: Dictionary = {}
var relics_by_id: Dictionary = {}
var relic_order: Array[String] = []
var mastery_quests_by_id: Dictionary = {}
var mastery_quest_order: Array[String] = []
var prestige_tiers_by_heat: Dictionary = {}
var prestige_tier_order: Array[int] = []
var drop_tables_by_biome: Dictionary = {}
var rift_drop_bands: Array[Dictionary] = []
var lore_entries_by_id: Dictionary = {}
var lore_order: Array[String] = []
var default_hideout: Dictionary = {}
var load_errors: PackedStringArray = PackedStringArray()


func load_all() -> bool:
	load_errors.clear()
	items_by_id.clear(); affixes_by_id.clear(); enemies_by_id.clear()
	cosmetics_by_id.clear(); dye_palettes_by_id.clear(); furniture_by_id.clear(); furniture_by_short_code.clear()
	biomes_by_id.clear(); poi_templates_by_id.clear(); rift_modifiers.clear()
	rift_hazard_combos_by_id.clear(); rift_squad_synergies_by_id.clear(); rift_budget_tiers_by_id.clear()
	relics_by_id.clear(); relic_order.clear(); mastery_quests_by_id.clear(); mastery_quest_order.clear()
	prestige_tiers_by_heat.clear(); prestige_tier_order.clear()
	drop_tables_by_biome.clear(); rift_drop_bands.clear(); lore_entries_by_id.clear(); lore_order.clear()
	default_hideout.clear()

	var ok_items: bool = _load_items_catalog(ITEMS_PATH)
	if FileAccess.file_exists(ITEMS_CATALOG_PATH):
		ok_items = _load_items_catalog(ITEMS_CATALOG_PATH) and ok_items
	if FileAccess.file_exists(TACTICAL_AFFIXES_PATH):
		ok_items = _load_items_catalog(TACTICAL_AFFIXES_PATH) and ok_items
	var ok_enemies: bool = _load_enemies_catalog(ENEMIES_PATH)
	var ok_cosmetics: bool = _load_cosmetics_catalog(COSMETICS_PATH)
	ok_cosmetics = ResourceRegistryCosmetics.load_catalogs(self) and ok_cosmetics
	var ok_hideout: bool = _load_hideout_snapshot(HIDEOUT_PATH)
	ok_hideout = ResourceRegistryCosmetics.load_furniture_catalog(self) and ok_hideout
	var ok_biomes: bool = _load_biomes_catalog(BIOMES_PATH) if FileAccess.file_exists(BIOMES_PATH) else true
	var ok_pois: bool = _load_poi_catalog(POI_TEMPLATES_PATH) if FileAccess.file_exists(POI_TEMPLATES_PATH) else true
	var ok_rifts: bool = _load_rift_modifiers_catalog(RIFT_MODIFIERS_PATH) if FileAccess.file_exists(RIFT_MODIFIERS_PATH) else true
	var ok_relics: bool = _load_prog(RELIC_ARCHIVE_PATH, "relics", relics_by_id, relic_order) if FileAccess.file_exists(RELIC_ARCHIVE_PATH) else true
	var ok_quests: bool = _load_prog(MASTERY_QUESTS_PATH, "quests", mastery_quests_by_id, mastery_quest_order) if FileAccess.file_exists(MASTERY_QUESTS_PATH) else true
	var ok_prestige: bool = ResonancePrestigeModifier.load_into_registry(self, PRESTIGE_TIERS_PATH) if FileAccess.file_exists(PRESTIGE_TIERS_PATH) else true
	var ok_drops: bool = LootDropTables.load_into_registry(self, DROP_TABLES_PATH) if FileAccess.file_exists(DROP_TABLES_PATH) else true
	var ok_lore: bool = _load_prog(LORE_ENTRIES_PATH, "entries", lore_entries_by_id, lore_order) if FileAccess.file_exists(LORE_ENTRIES_PATH) else true
	return ok_items and ok_enemies and ok_cosmetics and ok_hideout and ok_biomes and ok_pois and ok_rifts and ok_relics and ok_quests and ok_prestige and ok_drops and ok_lore


func get_item(item_id: String) -> Dictionary: return items_by_id.get(item_id, {}) as Dictionary
func get_affix(affix_id: String) -> Dictionary: return affixes_by_id.get(affix_id, {}) as Dictionary
func get_enemy(enemy_id: String) -> Dictionary: return enemies_by_id.get(enemy_id, {}) as Dictionary
func get_cosmetic(cosmetic_id: String) -> Dictionary: return cosmetics_by_id.get(cosmetic_id, {}) as Dictionary
func get_cosmetics_for_slot(slot: StringName) -> Array[Dictionary]: return ResourceRegistryCosmetics.get_cosmetics_for_slot(cosmetics_by_id, slot)
func get_all_cosmetics() -> Array[Dictionary]: return ResourceRegistryCosmetics.get_all_cosmetics(cosmetics_by_id)
func get_dye_palette(palette_id: String) -> Dictionary: return dye_palettes_by_id.get(palette_id, {}) as Dictionary
func get_all_dye_palettes() -> Array[Dictionary]: return ResourceRegistryCosmetics.get_all_dye_palettes(dye_palettes_by_id)
func get_dye_palettes_by_finish(finish: String) -> Array[Dictionary]: return ResourceRegistryCosmetics.get_dye_palettes_by_finish(dye_palettes_by_id, finish)
func get_furniture(furniture_id: String) -> Dictionary: return furniture_by_id.get(furniture_id, {}) as Dictionary
func get_all_furniture() -> Array[Dictionary]: return ResourceRegistryCosmetics.get_all_furniture(furniture_by_id)
func get_furniture_by_short_code(code: String) -> Dictionary: return furniture_by_short_code.get(code.strip_edges(), {}) as Dictionary
func get_furniture_by_layer(layer: String) -> Array[Dictionary]: return ResourceRegistryCosmetics.get_furniture_by_layer(furniture_by_id, layer)
func get_default_hideout() -> Dictionary: return default_hideout.duplicate(true)
func get_biome(biome_id: String) -> Dictionary: return biomes_by_id.get(biome_id, {}) as Dictionary
func get_poi_template(poi_id: String) -> Dictionary: return poi_templates_by_id.get(poi_id, {}) as Dictionary
func get_rift_modifiers() -> Dictionary: return rift_modifiers.duplicate(true)
func get_relic(relic_id: String) -> Dictionary: return relics_by_id.get(relic_id, {}) as Dictionary
func get_mastery_quest(quest_id: String) -> Dictionary: return mastery_quests_by_id.get(quest_id, {}) as Dictionary
func get_prestige_tier(heat_level: int) -> Dictionary: return prestige_tiers_by_heat.get(heat_level, {}) as Dictionary
func get_all_prestige_tiers() -> Array[Dictionary]: return ResonancePrestigeModifier.get_ordered_tiers(self)
func get_lore_entry(lore_id: String) -> Dictionary: return lore_entries_by_id.get(lore_id, {}) as Dictionary
func get_drop_pool(biome_id: String) -> Dictionary: return drop_tables_by_biome.get(biome_id, {}) as Dictionary


func get_all_biome_ids() -> Array[String]:
	var ids: Array[String] = []
	for k: Variant in biomes_by_id.keys():
		ids.append(str(k))
	ids.sort()
	return ids


func get_poi_ids_for_biome(biome_id: String) -> Array[String]:
	var ids: Array[String] = []
	for k: Variant in poi_templates_by_id.keys():
		var poi_id: String = str(k)
		var rec: Dictionary = poi_templates_by_id[poi_id] as Dictionary
		var allowed: Variant = rec.get("biome_ids", [])
		if allowed is Array and ((allowed as Array).has(biome_id) or (allowed as Array).has("any")):
			ids.append(poi_id)
	ids.sort()
	return ids


func _load_items_catalog(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	if doc.has("items"):
		_index_records(doc.get("items", []), items_by_id, path, "items")
	if doc.has("affixes"):
		_index_records(doc.get("affixes", []), affixes_by_id, path, "affixes")
	return true


func _load_enemies_catalog(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	_index_records(doc.get("enemies", []), enemies_by_id, path, "enemies")
	return true


func load_cosmetics_json(path: String) -> bool:
	return _load_cosmetics_catalog(path)


func _load_cosmetics_catalog(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	_index_records(doc.get("cosmetics", []), cosmetics_by_id, path, "cosmetics")
	_index_records(doc.get("dye_palettes", []), dye_palettes_by_id, path, "dye_palettes")
	return true


func _load_hideout_snapshot(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	default_hideout = doc
	return true


func _load_biomes_catalog(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	_index_records(doc.get("biomes", []), biomes_by_id, path, "biomes")
	return true


func _load_poi_catalog(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	_index_records(doc.get("poi_templates", []), poi_templates_by_id, path, "poi_templates")
	return true


func _load_rift_modifiers_catalog(path: String) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty():
		return false
	rift_modifiers = doc
	_index_records(doc.get("hazard_combos", []), rift_hazard_combos_by_id, path, "hazard_combos")
	_index_records(doc.get("squad_synergies", []), rift_squad_synergies_by_id, path, "squad_synergies")
	_index_records(doc.get("threat_budget_tiers", []), rift_budget_tiers_by_id, path, "threat_budget_tiers")
	return true

func _load_prog(path: String, section: String, target: Dictionary, order_out: Array[String]) -> bool:
	var doc: Dictionary = _read_versioned_json(path)
	if doc.is_empty(): return false
	_index_records(doc.get(section, []), target, path, section)
	for entry: Variant in doc.get(section, []) as Array:
		if entry is Dictionary and not str((entry as Dictionary).get("id", "")).is_empty():
			order_out.append(str((entry as Dictionary).get("id", "")))
	return true


func _read_versioned_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_record_error("Missing JSON catalog: %s" % path)
		return {}
	var raw_text: String = FileAccess.get_file_as_string(path)
	if raw_text.is_empty():
		_record_error("Empty JSON catalog: %s" % path)
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK:
		_record_error("Invalid JSON in %s (line %d): %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return {}
	if not (parser.data is Dictionary):
		_record_error("Root of %s must be a JSON object." % path)
		return {}
	var root: Dictionary = parser.data as Dictionary
	var version: int = int(root.get("schema_version", -1))
	if version != EXPECTED_SCHEMA_VERSION:
		_record_error("Unsupported schema_version=%d in %s (expected %d)." % [version, path, EXPECTED_SCHEMA_VERSION])
		return {}
	return root


func _index_records(raw_list: Variant, target_map: Dictionary, path: String, section: String) -> void:
	if not (raw_list is Array):
		_record_error("Expected '%s' array in %s." % [section, path])
		return
	for entry: Variant in raw_list as Array:
		if not (entry is Dictionary):
			continue
		var record: Dictionary = entry as Dictionary
		var id_key: String = str(record.get("id", "")).strip_edges()
		if id_key.is_empty():
			_record_error("Entry without 'id' in %s -> %s." % [path, section])
			continue
		target_map[id_key] = record


func _record_error(msg: String) -> void:
	load_errors.append(msg)
	push_warning("ResourceRegistry: " + msg)
