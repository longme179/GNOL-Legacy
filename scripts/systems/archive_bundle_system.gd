class_name ArchiveBundleSystem
extends RefCounted
## ArchiveBundleSystem — 5 Stardew-inspired Guild Archive Bundles with permanent rewards (v3.0).


static func get_bundles() -> Array[Dictionary]:
	var doc: Dictionary = HideoutFarmSystem.load_data()
	var out: Array[Dictionary] = []
	for b_v: Variant in doc.get("bundles", []) as Array:
		if b_v is Dictionary:
			out.append(b_v as Dictionary)
	return out


static func get_donated_for_bundle(meta: Dictionary, bundle_id: String) -> Array:
	GuildBagState.ensure_v3_defaults(meta)
	var map: Dictionary = meta["v3_donated_bundles"] as Dictionary
	if not (map.get(bundle_id, null) is Array):
		map[bundle_id] = []
	return map[bundle_id] as Array


static func is_bundle_complete(meta: Dictionary, bundle: Dictionary) -> bool:
	var bid: String = str(bundle.get("id", ""))
	var donated: Array = get_donated_for_bundle(meta, bid)
	for req: Variant in bundle.get("required_items", []) as Array:
		if not donated.has(str(req)):
			return false
	return true


static func count_completed_bundles(meta: Dictionary) -> int:
	GuildBagState.ensure_v3_defaults(meta)
	return (meta["v3_claimed_bundles"] as Array).size()


static func donate_item(meta: Dictionary, bundle: Dictionary, item_id: String) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	var bid: String = str(bundle.get("id", ""))
	var donated: Array = get_donated_for_bundle(meta, bid)
	if donated.has(item_id):
		return {"ok": false, "message": "Already donated to this bundle."}
	if not (bundle.get("required_items", []) as Array).has(item_id):
		return {"ok": false, "message": "Not required for this bundle."}

	# Support donating either materials or potions (e.g. pot_lantern_flare)
	var paid: bool = false
	if GuildBagState.get_material_count(meta, item_id) > 0:
		GuildBagState.add_material(meta, item_id, -1)
		paid = true
	elif GuildBagState.get_potion_count(meta, item_id) > 0:
		GuildBagState.add_potion(meta, item_id, -1)
		paid = true
	if not paid:
		return {"ok": false, "message": "You don't have %s in your satchel yet." % item_id.replace("_", " ").capitalize()}

	donated.append(item_id)
	var completed_now: bool = false
	var claimed: Array = meta["v3_claimed_bundles"] as Array
	if is_bundle_complete(meta, bundle) and not claimed.has(bid):
		claimed.append(bid)
		completed_now = true
		meta["archive_shards"] = int(meta.get("archive_shards", 0)) + int(bundle.get("reward_shards", 25))
		MetaProgressionState.add_fame(meta, int(bundle.get("reward_fame", 50)))
	return {
		"ok": true,
		"completed_bundle": completed_now,
		"message": ("BUNDLE COMPLETE: %s! (%s)" % [str(bundle.get("name", bid)), str(bundle.get("reward_label", ""))]) if completed_now else ("Donated %s!" % item_id.replace("_", " ").capitalize()),
	}
