class_name OverworldResourceNodes
extends Node3D
## OverworldResourceNodes — Spawns harvestable Biome Resource Nodes, RPG Maker Mystery Events & Lore Stones per chunk (v3.0 / v3.1).

const PIXEL_SIZE: float = 0.03125
const LORE_STONE_TEX: String = "res://assets/sprites/environment/env_mossy_obelisk.png"
const BIOME_NODES: Dictionary = {
	&"mossy_guildlands": {"tex": "res://assets/sprites/environment/node_heartwood_tree.png", "primary": "mat_heartwood", "rare": "mat_moss_stone"},
	&"sunken_aqueducts": {"tex": "res://assets/sprites/environment/node_silt_iron.png", "primary": "mat_silt_iron", "rare": "mat_aqua_pearl"},
	&"ember_basalt_ruins": {"tex": "res://assets/sprites/environment/node_ember_ore.png", "primary": "mat_ember_ore", "rare": "mat_obsidian_shard"},
	&"frostglass_conservatory": {"tex": "res://assets/sprites/environment/node_frost_crystal.png", "primary": "mat_frostglass", "rare": "mat_starlight_dust"},
}

var active_nodes: Array[Dictionary] = []
var active_event: Dictionary = {}
var active_lore_stone: Dictionary = {}


func sync_for_chunk(run_seed: String, chunk_data: Dictionary, gs: Node) -> void:
	for c: Node in get_children(): remove_child(c); c.queue_free()
	active_nodes.clear(); active_event = {}; active_lore_stone = {}
	var grid: TacticalGrid = chunk_data.get("grid", null) as TacticalGrid
	if grid == null: return
	var cc: Vector2i = chunk_data.get("chunk_coord", Vector2i.ZERO) as Vector2i
	var biome_id: StringName = chunk_data.get("biome_id", &"mossy_guildlands") as StringName
	var base_wx: int = cc.x * OverworldGenerator.CHUNK_SIZE
	var base_wz: int = cc.y * OverworldGenerator.CHUNK_SIZE
	var cfg: Dictionary = BIOME_NODES.get(biome_id, BIOME_NODES[&"mossy_guildlands"]) as Dictionary
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta != null: HideoutFarmSystem.advance_all_plots(meta, 1)

	var offsets: Array[Vector2i] = [Vector2i(14, 14), Vector2i(20, 14), Vector2i(14, 20)]
	for idx: int in range(offsets.size()):
		var cell: Vector2i = Vector2i(base_wx + offsets[idx].x, base_wz + offsets[idx].y)
		var spr: Sprite3D = _spawn_spr("Node_%d" % idx, str(cfg["tex"]), cell)
		active_nodes.append({"id": "%s::%d:%d::N%d" % [run_seed, cc.x, cc.y, idx], "world_cell": cell, "primary": str(cfg["primary"]), "rare": str(cfg["rare"]), "node": spr})

	# Spawn 1 RPG Maker Mystery Event per chunk
	var ev_data: Dictionary = DialogueGraphRunner.load_all_data()
	var events: Array = ev_data.get("mystery_events", []) as Array
	if not events.is_empty():
		var pick: Dictionary = events[abs(hash("%s::EV::%d:%d" % [run_seed, cc.x, cc.y])) % events.size()] as Dictionary
		var ev_cell: Vector2i = Vector2i(base_wx + 20, base_wz + 20)
		var spr_e: Sprite3D = _spawn_spr("MysteryEvent", str(pick.get("portrait", cfg["tex"])), ev_cell)
		active_event = {"event": pick, "world_cell": ev_cell, "node": spr_e, "resolved": false}

	# Spawn 1 Ancient Guild Lore Stone per chunk along the western causeway approach
	var lore_cell: Vector2i = Vector2i(base_wx + 12, base_wz + 15)
	var spr_l: Sprite3D = _spawn_spr("LoreStone", LORE_STONE_TEX, lore_cell)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(0.95, 0.80, 0.42); glow.light_energy = 1.35; glow.omni_range = 3.6; glow.position = Vector3(0.0, 1.2, 0.2)
	spr_l.add_child(glow)
	active_lore_stone = {"world_cell": lore_cell, "biome_id": String(biome_id), "node": spr_l, "read": false}


func get_nearby_hint(player_cell: Vector2i) -> String:
	for n: Dictionary in active_nodes:
		if GridCoords.manhattan_distance(player_cell, n["world_cell"] as Vector2i) <= 1:
			return "[Enter] Gather %s" % str(n["primary"]).replace("_", " ").capitalize()
	if not active_event.is_empty() and not bool(active_event.get("resolved", false)):
		if GridCoords.manhattan_distance(player_cell, active_event["world_cell"] as Vector2i) <= 1:
			return "[Enter] Investigate %s" % str((active_event["event"] as Dictionary).get("title", "Mystery Event"))
	if not active_lore_stone.is_empty():
		if GridCoords.manhattan_distance(player_cell, active_lore_stone["world_cell"] as Vector2i) <= 1:
			return "[Enter] Read Ancient Lore Stone"
	return ""


func try_interact(player_cell: Vector2i, gs: Node, banner: LootCelebrationBanner, dlg: RpgDialogueModal) -> Dictionary:
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta != null: GuildBagState.ensure_v3_defaults(meta)
	for n: Dictionary in active_nodes:
		if GridCoords.manhattan_distance(player_cell, n["world_cell"] as Vector2i) <= 1:
			var yield_amt: int = int(meta.get("v3_tool_tier", 1)) if meta != null else 1
			var p_id: String = str(n["primary"]); var r_id: String = str(n["rare"])
			if meta != null:
				GuildBagState.add_material(meta, p_id, yield_amt)
				GuildBagState.add_material(meta, r_id, 1)
			var sn: Node = n.get("node", null) as Node
			if sn != null and is_instance_valid(sn): sn.queue_free()
			active_nodes.erase(n)
			var msg: String = "Gathered %s x%d + %s x1!" % [p_id.replace("_", " ").capitalize(), yield_amt, r_id.replace("_", " ").capitalize()]
			if banner != null: banner.show_loot_drop(msg, "Materials added to Guild Satchel", &"UNCOMMON", ["[GATHERED]"])
			return {"handled": true, "message": msg}

	if not active_event.is_empty() and not bool(active_event.get("resolved", false)):
		if GridCoords.manhattan_distance(player_cell, active_event["world_cell"] as Vector2i) <= 1:
			active_event["resolved"] = true
			var ev: Dictionary = active_event["event"] as Dictionary
			if dlg != null: dlg.open_dialogue(ev, str(ev.get("portrait", "")), "")
			return {"handled": true, "message": "Triggered %s!" % str(ev.get("title", "Mystery Event"))}

	if not active_lore_stone.is_empty():
		if GridCoords.manhattan_distance(player_cell, active_lore_stone["world_cell"] as Vector2i) <= 1:
			active_lore_stone["read"] = true
			var res: Dictionary = GuildLoreCodex.discover_next_lore_stone(meta, str(active_lore_stone.get("biome_id", "mossy_guildlands")))
			var title: String = str(res.get("title", "Guild Chronicle"))
			var sub: String = "+10 Archive Shards  |  +15 Fame  |  Press [L] to read" if bool(res.get("newly_unlocked", false)) else "Press [L] to open Guild Lore Codex"
			if banner != null: banner.show_loot_drop(title, sub, &"EPIC", ["[LORE STONE]"])
			return {"handled": true, "message": "Lore Stone: %s — Press [L] to open Codex" % title, "lore": res}
	return {"handled": false}


func _spawn_spr(n_name: String, tex_path: String, cell: Vector2i) -> Sprite3D:
	var spr: Sprite3D = Sprite3D.new()
	spr.name = n_name; spr.texture = load(tex_path) as Texture2D
	spr.pixel_size = PIXEL_SIZE; spr.centered = false; spr.offset = Vector2(-32.0, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD; spr.shaded = true
	spr.position = GridCoords.cell_to_world(cell, 0.02)
	add_child(spr)
	return spr
