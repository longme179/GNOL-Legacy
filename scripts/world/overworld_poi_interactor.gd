class_name OverworldPoiInteractor
extends Node3D
## OverworldPoiInteractor — Spawns & resolves interactive Relic Chests, Shrines, Guardians & Rift Portals per chunk (v2.0 / v3.1).

const PIXEL_SIZE: float = 0.03125
const RIFT_SCENE_PATH: String = "res://scenes/main/archive_rift_run.tscn"

const POI_SPRITES: Dictionary = {
	&"RELIC_CHEST": "res://assets/sprites/props/prop_archive_supply_chest.png",
	&"RELIC_SHRINE": "res://assets/sprites/environment/env_mossy_obelisk.png",
	&"RIFT_PORTAL": "res://assets/sprites/environment/env_ruin_portal.png",
}

const BIOME_GUARDIANS: Dictionary = {
	&"mossy_guildlands": {"id": "enemy_ruin_beetle", "tex": "res://assets/sprites/enemies/spr_enemy_ruin_beetle.png"},
	&"sunken_aqueducts": {"id": "enemy_conduit_wisp", "tex": "res://assets/sprites/enemies/spr_enemy_conduit_wisp.png"},
	&"ember_basalt_ruins": {"id": "enemy_mortar_sentinel", "tex": "res://assets/sprites/enemies/spr_enemy_mortar_sentinel.png"},
	&"frostglass_conservatory": {"id": "enemy_archive_golem", "tex": "res://assets/sprites/enemies/spr_enemy_archive_golem.png"},
}

var active_pois: Array[Dictionary] = []
var _loot_gen: LootGenerator = null


func _ready() -> void:
	_loot_gen = LootGenerator.new(true)


func sync_for_chunk(run_seed: String, chunk_data: Dictionary, gs: Node) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	active_pois.clear()

	var grid: TacticalGrid = chunk_data.get("grid", null) as TacticalGrid
	if grid == null:
		return
	var chunk_coord: Vector2i = chunk_data.get("chunk_coord", Vector2i.ZERO) as Vector2i
	var biome_id: StringName = chunk_data.get("biome_id", &"mossy_guildlands") as StringName
	var base_wx: int = chunk_coord.x * OverworldGenerator.CHUNK_SIZE
	var base_wz: int = chunk_coord.y * OverworldGenerator.CHUNK_SIZE

	var cleared: Array = _get_cleared_poi_ids(gs)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%s::INTERACTIVE_POIS::%d:%d" % [run_seed, chunk_coord.x, chunk_coord.y])

	var guardian_cfg: Dictionary = BIOME_GUARDIANS.get(biome_id, BIOME_GUARDIANS[&"mossy_guildlands"]) as Dictionary
	var specs: Array[Dictionary] = [
		{"kind": &"RELIC_CHEST", "offset": Vector2i(18, 15), "tex": POI_SPRITES[&"RELIC_CHEST"], "light": Color(1.0, 0.84, 0.38)},
		{"kind": &"RELIC_SHRINE", "offset": Vector2i(13, 18), "tex": POI_SPRITES[&"RELIC_SHRINE"], "light": Color(0.50, 0.90, 0.72)},
		{"kind": &"RIFT_PORTAL", "offset": Vector2i(16, 12), "tex": POI_SPRITES[&"RIFT_PORTAL"], "light": Color(0.64, 0.56, 1.0)},
		{"kind": &"GUARDIAN", "offset": Vector2i(19, 17), "tex": str(guardian_cfg["tex"]), "enemy_id": str(guardian_cfg["id"]), "light": Color(1.0, 0.52, 0.36)},
	]

	for idx: int in range(specs.size()):
		var spec: Dictionary = specs[idx]
		var poi_id: String = "%s::%d:%d::%s" % [run_seed, chunk_coord.x, chunk_coord.y, String(spec["kind"])]
		if spec["kind"] != &"RIFT_PORTAL" and cleared.has(poi_id):
			continue
		var local_cell: Vector2i = _find_nearest_walkable(grid, spec["offset"] as Vector2i, rng)
		var world_cell: Vector2i = Vector2i(base_wx + local_cell.x, base_wz + local_cell.y)
		var node: Sprite3D = _spawn_poi_sprite(poi_id, str(spec["tex"]), world_cell, spec["light"] as Color)
		active_pois.append({
			"poi_id": poi_id,
			"kind": spec["kind"],
			"biome_id": biome_id,
			"world_cell": world_cell,
			"enemy_id": str(spec.get("enemy_id", "")),
			"node": node,
		})


func find_nearby_poi(player_cell: Vector2i) -> Dictionary:
	for poi: Dictionary in active_pois:
		var cell: Vector2i = poi["world_cell"] as Vector2i
		if GridCoords.manhattan_distance(player_cell, cell) <= 1:
			return poi
	return {}


func get_nearby_prompt(player_cell: Vector2i) -> String:
	var poi: Dictionary = find_nearby_poi(player_cell)
	if poi.is_empty():
		return ""
	match poi["kind"] as StringName:
		&"RELIC_CHEST": return "[Enter] Open Relic Chest"
		&"RELIC_SHRINE": return "[Enter] Activate Relic Shrine"
		&"RIFT_PORTAL": return "[Enter] Enter Archive Rift Portal"
		&"GUARDIAN": return "[Enter] Challenge Wandering Guardian (%s)" % str(poi.get("enemy_id", "")).replace("_", " ").capitalize()
	return ""


func interact_nearby(ctx: Node, player_cell: Vector2i, gs: Node, _registry: ResourceRegistry, banner: LootCelebrationBanner) -> Dictionary:
	var poi: Dictionary = find_nearby_poi(player_cell)
	if poi.is_empty():
		return {"handled": false}
	if _loot_gen == null:
		_loot_gen = LootGenerator.new(true)

	var kind: StringName = poi["kind"] as StringName
	var poi_id: String = str(poi["poi_id"])
	var biome_id: StringName = poi["biome_id"] as StringName
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	if meta != null:
		MetaProgressionState.ensure_defaults(meta)

	if kind == &"RIFT_PORTAL":
		var tm: Node = ArenaSessionBridge.al(ctx, "TurnManager")
		var sm: Node = ArenaSessionBridge.al(ctx, "SaveManager")
		ArenaSessionBridge.reset_combat_session(gs, tm, sm)
		if gs != null:
			gs.set("current_turn", 0)
			gs.set("rift_floor", 1)
			gs.set("move_used_this_turn", false)
			var modals: Variant = gs.get("open_modals")
			if modals is Array: (modals as Array).clear()
		if banner != null:
			banner.show_loot_drop("Archive Rift Portal", "Descending into Tactical Rift Floor 1...", &"EPIC", ["[PORTAL]"])
		if ctx != null and ctx.is_inside_tree() and DisplayServer.get_name() != "headless":
			ctx.get_tree().change_scene_to_file(RIFT_SCENE_PATH)
		return {"handled": true, "kind": kind, "message": "Entered Archive Rift Portal!"}

	if kind == &"RELIC_CHEST":
		var rng: DeterministicRNG = DeterministicRNG.new(poi_id)
		var drop: ItemInstance = _loot_gen.generate_item(rng, 2, &"", &"", &"", 0, biome_id)
		if gs != null and drop != null:
			gs.call("add_inventory_item", drop)
			gs.call("add_rift_pending_loot", drop)
		if meta != null:
			meta["guild_gold"] = int(meta.get("guild_gold", 0)) + 20
			meta["archive_shards"] = int(meta.get("archive_shards", 0)) + 2
		_mark_poi_cleared(gs, poi)
		var item_name: String = TranslationServer.translate(String(drop.name_key)) if (drop != null and not String(drop.name_key).is_empty()) else "Guild Relic"
		var rarity: StringName = drop.rarity if drop != null else &"RARE"
		if banner != null:
			banner.show_loot_drop(item_name, "+20 Guild Gold  |  +2 Archive Shards", rarity, ["[RELIC CHEST]", "[%s]" % String(rarity)])
		return {"handled": true, "kind": kind, "item": drop, "message": "Looted %s!" % item_name}

	if kind == &"RELIC_SHRINE":
		if meta != null:
			meta["archive_shards"] = int(meta.get("archive_shards", 0)) + 15
			MetaProgressionState.add_fame(meta, 25)
		_mark_poi_cleared(gs, poi)
		if banner != null:
			banner.show_loot_drop("Relic Shrine Blessing", "+15 Archive Shards  |  +25 Hideout Fame", &"EPIC", ["[SHRINE]"])
		return {"handled": true, "kind": kind, "message": "Activated Relic Shrine (+15 Shards, +25 Fame)!"}

	if kind == &"GUARDIAN":
		var enemy_id: String = str(poi.get("enemy_id", "moss_boar"))
		var rng_g: DeterministicRNG = DeterministicRNG.new(poi_id + "::DROP")
		var special: Array[Dictionary] = []
		if meta != null:
			MetaProgressionState.append_unique(meta["bestiary_seen_ids"] as Array, enemy_id)
			meta["guild_gold"] = int(meta.get("guild_gold", 0)) + 30
			special = LootDropTables.roll_enemy_and_conditional_drops(enemy_id, ["overworld_ambush"], meta, rng_g.loot_stream)
			for d: Dictionary in special:
				BossEncounterRules._apply_special_drop(meta, d)
		_mark_poi_cleared(gs, poi)
		var label: String = enemy_id.replace("_", " ").capitalize()
		if banner != null:
			if not special.is_empty():
				banner.show_special_drops(special, 1)
			else:
				banner.show_loot_drop("%s Defeated!" % label, "+30 Guild Gold  |  Bestiary Entry Recorded", &"UNCOMMON", ["[GUARDIAN BOUNTY]"])
		return {"handled": true, "kind": kind, "enemy_id": enemy_id, "drops": special, "message": "Defeated %s (+30 Gold)!" % label}

	return {"handled": false}


func _mark_poi_cleared(gs: Node, poi: Dictionary) -> void:
	var cleared: Array = _get_cleared_poi_ids(gs)
	var pid: String = str(poi.get("poi_id", ""))
	if not pid.is_empty() and not cleared.has(pid):
		cleared.append(pid)
	var node: Node = poi.get("node", null) as Node
	if node != null and is_instance_valid(node):
		node.queue_free()
	active_pois.erase(poi)


func _get_cleared_poi_ids(gs: Node) -> Array:
	if gs == null:
		return []
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	if meta == null:
		return []
	if not (meta.get("cleared_overworld_pois", null) is Array):
		meta["cleared_overworld_pois"] = []
	return meta["cleared_overworld_pois"] as Array


func _find_nearest_walkable(grid: TacticalGrid, preferred: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	for radius: int in range(0, 8):
		for dz: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var c: Vector2i = Vector2i(clampi(preferred.x + dx, 2, grid.width - 3), clampi(preferred.y + dz, 2, grid.height - 3))
				if c == OverworldGenerator.START_LOCAL_CELL:
					continue
				var tile: TileState = grid.get_tile(c)
				if tile != null and tile.is_walkable(false) and tile.base_terrain != &"shallow_water":
					return c
	return Vector2i(rng.randi_range(4, grid.width - 5), rng.randi_range(4, grid.height - 5))


func _spawn_poi_sprite(poi_id: String, tex_path: String, world_cell: Vector2i, glow_col: Color) -> Sprite3D:
	var spr: Sprite3D = Sprite3D.new()
	spr.name = "POI_" + str(abs(hash(poi_id)))
	spr.texture = load(tex_path) as Texture2D
	spr.pixel_size = PIXEL_SIZE
	spr.centered = false
	spr.offset = Vector2(-32.0, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.shaded = true
	spr.position = GridCoords.cell_to_world(world_cell, 0.04)
	add_child(spr)

	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = glow_col
	lamp.light_energy = 1.25
	lamp.omni_range = 3.2
	lamp.position = Vector3(0.0, 1.1, 0.2)
	spr.add_child(lamp)
	return spr
