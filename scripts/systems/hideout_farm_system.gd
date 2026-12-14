class_name HideoutFarmSystem
extends RefCounted
## HideoutFarmSystem — Expedition-synced herb & crystal planter boxes for PersonalHideout (v3.0).

const DATA_PATH: String = "res://data/world/farming_fishing_bundles.json"


static func load_data(path: String = DATA_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"crops": [], "fish": [], "bundles": []}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {"crops": [], "fish": [], "bundles": []}


static func get_crop_def(crop_id: String, data: Dictionary = {}) -> Dictionary:
	var doc: Dictionary = data if not data.is_empty() else load_data()
	for c_v: Variant in doc.get("crops", []) as Array:
		if c_v is Dictionary and str((c_v as Dictionary).get("id", "")) == crop_id:
			return c_v as Dictionary
	return {}


static func plant_first_available_seed(meta: Dictionary) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	var doc: Dictionary = load_data()
	var plots: Array = meta["v3_farm_plots"] as Array
	var empty_idx: int = -1
	for i: int in range(plots.size()):
		if str((plots[i] as Dictionary).get("crop_id", "")).is_empty():
			empty_idx = i
			break
	if empty_idx < 0:
		return {"ok": false, "message": "All 6 planter plots are full!"}
	for c_v: Variant in doc.get("crops", []) as Array:
		if not (c_v is Dictionary):
			continue
		var cdef: Dictionary = c_v as Dictionary
		var seed_id: String = str(cdef.get("seed_id", ""))
		if GuildBagState.get_material_count(meta, seed_id) > 0:
			GuildBagState.add_material(meta, seed_id, -1)
			plots[empty_idx] = {"crop_id": str(cdef["id"]), "stage": 0, "max_stages": int(cdef.get("stages", 2))}
			return {"ok": true, "plot": empty_idx, "crop_id": str(cdef["id"]), "message": "Planted %s in Plot #%d!" % [str(cdef["name"]), empty_idx + 1]}
	return {"ok": false, "message": "No seeds in satchel! Talk to Lyra [T] for free starter seeds."}


## Called on every Rift floor clear or new Overworld chunk explored.
static func advance_all_plots(meta: Dictionary, steps: int = 1) -> int:
	GuildBagState.ensure_v3_defaults(meta)
	var ready_count: int = 0
	for p_v: Variant in meta["v3_farm_plots"] as Array:
		if not (p_v is Dictionary):
			continue
		var plot: Dictionary = p_v as Dictionary
		if str(plot.get("crop_id", "")).is_empty():
			continue
		var mx: int = maxi(1, int(plot.get("max_stages", 2)))
		plot["stage"] = mini(mx, int(plot.get("stage", 0)) + maxi(1, steps))
		if int(plot["stage"]) >= mx:
			ready_count += 1
	return ready_count


static func harvest_all_ready(meta: Dictionary) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	var doc: Dictionary = load_data()
	var harvested: Array[String] = []
	for p_v: Variant in meta["v3_farm_plots"] as Array:
		if not (p_v is Dictionary):
			continue
		var plot: Dictionary = p_v as Dictionary
		var cid: String = str(plot.get("crop_id", ""))
		if cid.is_empty():
			continue
		if int(plot.get("stage", 0)) >= int(plot.get("max_stages", 2)):
			var cdef: Dictionary = get_crop_def(cid, doc)
			var qty: int = maxi(1, int(cdef.get("yield", 2)))
			GuildBagState.add_material(meta, cid, qty)
			# Return 1 bonus seed 100% of the time so farming never stalls!
			var sid: String = str(cdef.get("seed_id", ""))
			if not sid.is_empty():
				GuildBagState.add_material(meta, sid, 1)
			harvested.append("%s x%d" % [str(cdef.get("name", cid)), qty])
			plot["crop_id"] = ""
			plot["stage"] = 0
	return {"ok": not harvested.is_empty(), "harvested": harvested, "message": ("Harvested: " + ", ".join(harvested)) if not harvested.is_empty() else "No mature crops yet — clear Rift floors or explore chunks to grow!"}
