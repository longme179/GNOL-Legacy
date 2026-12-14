class_name CraftingSystem
extends RefCounted
## CraftingSystem — Atomic data-driven crafting for Anvil, Cauldron & Workbench (v3.0).

const CATALOG_PATH: String = "res://data/items/materials_and_recipes.json"


static func load_catalog(path: String = CATALOG_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"materials": [], "potions": [], "accessories": [], "boss_summoners": [], "recipes": []}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {"recipes": []}


static func get_recipes_for_station(station: String, catalog: Dictionary = {}) -> Array[Dictionary]:
	var doc: Dictionary = catalog if not catalog.is_empty() else load_catalog()
	var out: Array[Dictionary] = []
	for r_v: Variant in doc.get("recipes", []) as Array:
		if r_v is Dictionary:
			var rd: Dictionary = r_v as Dictionary
			if station == "ALL" or str(rd.get("station", "")) == station:
				out.append(rd)
	return out


static func can_craft(meta: Dictionary, recipe: Dictionary) -> bool:
	GuildBagState.ensure_v3_defaults(meta)
	var ing: Dictionary = recipe.get("ingredients", {}) as Dictionary
	for k: Variant in ing.keys():
		if GuildBagState.get_material_count(meta, str(k)) < int(ing[k]):
			return false
	var cat: String = str(recipe.get("category", ""))
	var out_id: String = str(recipe.get("output_id", ""))
	if cat == "ACCESSORY" and (meta["v3_unlocked_accessories"] as Array).has(out_id):
		return false
	if cat == "TOOL":
		var target_tier: int = 2 if out_id == "tool_tier_2" else 3
		if int(meta.get("v3_tool_tier", 1)) >= target_tier:
			return false
	return true


## Atomic craft: validates all requirements before consuming any material.
static func craft_recipe(meta: Dictionary, recipe: Dictionary) -> Dictionary:
	if not can_craft(meta, recipe):
		return {"ok": false, "reason": "Missing materials or already unlocked."}
	var ing: Dictionary = recipe.get("ingredients", {}) as Dictionary
	if not GuildBagState.consume_materials(meta, ing):
		return {"ok": false, "reason": "Failed to consume ingredients."}

	var cat: String = str(recipe.get("category", ""))
	var out_id: String = str(recipe.get("output_id", ""))
	var amt: int = maxi(1, int(recipe.get("output_amount", 1)))
	var label: String = str(recipe.get("name", out_id))

	match cat:
		"TOOL":
			meta["v3_tool_tier"] = 2 if out_id == "tool_tier_2" else 3
		"ACCESSORY":
			MetaProgressionState.append_unique(meta["v3_unlocked_accessories"] as Array, out_id)
			GuildBagState.toggle_equip_accessory(meta, out_id)
		"SUMMONER":
			GuildBagState.add_summoner(meta, out_id, amt)
		"POTION":
			GuildBagState.add_potion(meta, out_id, amt)
		"MATERIAL":
			GuildBagState.add_material(meta, out_id, amt)
		"SHARDS":
			meta["archive_shards"] = int(meta.get("archive_shards", 0)) + amt
		"FAME":
			MetaProgressionState.add_fame(meta, amt)

	return {"ok": true, "category": cat, "output_id": out_id, "amount": amt, "message": "Crafted %s!" % label}
