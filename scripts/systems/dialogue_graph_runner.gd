class_name DialogueGraphRunner
extends RefCounted
## DialogueGraphRunner — Engine-neutral JSON dialogue & mystery event graph engine (v3.0).

const DATA_PATH: String = "res://data/world/npc_quests_and_events.json"

var graph: Dictionary = {}
var current_node_id: String = ""
var speaker_override: String = ""
var portrait_path: String = ""
var npc_id: String = ""


static func load_all_data(path: String = DATA_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"npcs": [], "mystery_events": []}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {"npcs": [], "mystery_events": []}


func start_graph(p_graph: Dictionary, p_portrait: String = "", p_npc_id: String = "") -> Dictionary:
	graph = p_graph
	portrait_path = p_portrait
	npc_id = p_npc_id
	current_node_id = str(graph.get("start", "start"))
	return get_current_node()


func get_current_node() -> Dictionary:
	var nodes: Dictionary = graph.get("nodes", {}) as Dictionary
	return nodes.get(current_node_id, {"end": true}) as Dictionary


func get_available_choices(meta: Dictionary) -> Array[Dictionary]:
	var node: Dictionary = get_current_node()
	var out: Array[Dictionary] = []
	for c_v: Variant in node.get("choices", []) as Array:
		if not (c_v is Dictionary):
			continue
		var c: Dictionary = c_v as Dictionary
		if eval_condition(meta, str(c.get("if", ""))):
			out.append(c)
	return out


func pick_choice(meta: Dictionary, choice: Dictionary) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	# Apply costs & grants on the transition (revisit-safe!)
	var cost: Dictionary = choice.get("cost", {}) as Dictionary
	for k: Variant in cost.keys():
		var key: String = str(k)
		var val: int = int(cost[k])
		if key == "guild_gold":
			meta["guild_gold"] = maxi(0, int(meta.get("guild_gold", 0)) - val)
		else:
			GuildBagState.add_material(meta, key, -val)

	var grant: Dictionary = choice.get("grant", {}) as Dictionary
	for gk: Variant in grant.keys():
		var key: String = str(gk)
		var val: int = int(grant[gk])
		if key == "archive_shards":
			meta["archive_shards"] = int(meta.get("archive_shards", 0)) + val
		elif key == "guild_gold":
			meta["guild_gold"] = int(meta.get("guild_gold", 0)) + val
		elif key == "hideout_fame":
			MetaProgressionState.add_fame(meta, val)
		elif key == "affinity" and not npc_id.is_empty():
			var aff: Dictionary = meta["v3_npc_affinity"] as Dictionary
			aff[npc_id] = int(aff.get(npc_id, 0)) + val
		elif key.begins_with("mat:"):
			GuildBagState.add_material(meta, key.substr(4), val)
		elif key.begins_with("potion:"):
			GuildBagState.add_potion(meta, key.substr(7), val)

	current_node_id = str(choice.get("to", "end"))
	return get_current_node()


func advance_linear() -> Dictionary:
	var node: Dictionary = get_current_node()
	current_node_id = str(node.get("next", "end"))
	return get_current_node()


static func eval_condition(meta: Dictionary, cond: String) -> bool:
	if cond.is_empty():
		return true
	GuildBagState.ensure_v3_defaults(meta)
	if cond.begins_with("has:"):
		var parts: PackedStringArray = cond.split(":")
		return parts.size() >= 3 and GuildBagState.get_material_count(meta, parts[1]) >= int(parts[2])
	if cond.begins_with("gold>="):
		return int(meta.get("guild_gold", 0)) >= int(cond.substr(6))
	return true


static func validate_graph(p_graph: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	var nodes: Dictionary = p_graph.get("nodes", {}) as Dictionary
	var start_id: String = str(p_graph.get("start", ""))
	if not nodes.has(start_id):
		errs.append("Missing start node: " + start_id)
	for nid: Variant in nodes.keys():
		var nd: Dictionary = nodes[nid] as Dictionary
		if bool(nd.get("end", false)):
			continue
		if nd.has("choices"):
			for c_v: Variant in nd["choices"] as Array:
				var target: String = str((c_v as Dictionary).get("to", ""))
				if not nodes.has(target):
					errs.append("Node %s choice points to missing target %s" % [str(nid), target])
		elif nd.has("next"):
			if not nodes.has(str(nd["next"])):
				errs.append("Node %s next points to missing target %s" % [str(nid), str(nd["next"])])
		else:
			errs.append("Node %s has no choices, next, or end" % str(nid))
	return errs
