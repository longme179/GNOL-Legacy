class_name MicroPoiManager2D
extends Node2D
## MicroPoiManager2D — 6 deterministic Secret Micro-POIs across all 4 surface rings & underground mines (v4.9.0).

const POI_DEFS: Array[Dictionary] = [
	{"id": "poi_wayfarer_camp", "name": "Overgrown Wayfarer Camp", "sprite": "res://assets/v4_sprites/v4_poi_wayfarer_camp.png", "floor": 0, "cell": Vector2i(-24, 18), "ground": 9, "prop": 8, "gold": 60, "loot": [["meal_delvers_stew", 2], ["mat_scrap_parts", 4]]},
	{"id": "poi_sunken_pedestal", "name": "Sunken Relic Pedestal", "sprite": "res://assets/v4_sprites/v4_poi_sunken_pedestal.png", "floor": 0, "cell": Vector2i(-78, -32), "ground": 8, "prop": 9, "gold": 95, "loot": [["item_infusion_core", 1], ["ore_iron", 8]]},
	{"id": "poi_frost_geode", "name": "Frostglass Crystal Geode", "sprite": "res://assets/v4_sprites/v4_poi_frost_geode.png", "floor": 0, "cell": Vector2i(132, -48), "ground": 11, "prop": 9, "gold": 120, "loot": [["ore_frostglass", 8], ["bar_gold", 3], ["meal_starlit_broth", 2]]},
	{"id": "poi_ember_cache", "name": "Caldera Smuggler's Cache", "sprite": "res://assets/v4_sprites/v4_poi_ember_cache.png", "floor": 0, "cell": Vector2i(198, 52), "ground": 12, "prop": 8, "gold": 160, "loot": [["ore_emberite", 8], ["item_infusion_core", 2], ["meal_vanguard_feast", 2]]},
	{"id": "poi_mine_cart", "name": "Abandoned Miner's Cart", "sprite": "res://assets/v4_sprites/v4_poi_mine_cart.png", "floor": 4, "cell": Vector2i(-14, 12), "ground": 9, "prop": 8, "gold": 85, "loot": [["ore_copper", 12], ["place_conveyor", 6], ["mat_scrap_parts", 6]]},
	{"id": "poi_frozen_stash", "name": "Sealed Glacial Stash", "sprite": "res://assets/v4_sprites/v4_poi_frozen_stash.png", "floor": 13, "cell": Vector2i(13, -12), "ground": 11, "prop": 9, "gold": 180, "loot": [["item_starlight_crystal", 1], ["item_infusion_core", 2]]},
]

var chunk_mgr: ChunkManager2D = null
var spawner: WorldSpawner2D = null
var player: PlayerController2D = null
var stamped_pois: Dictionary = {}
var claimed_pois: Dictionary = {}
var _nodes: Dictionary = {}
var _pulse: float = 0.0


func setup(p_chunks: ChunkManager2D, p_spawner: WorldSpawner2D, p_player: PlayerController2D) -> void:
	chunk_mgr = p_chunks
	spawner = p_spawner
	player = p_player
	z_index = 2


func _process(delta: float) -> void:
	if _nodes.is_empty():
		return
	_pulse += delta * 3.0
	for k: Variant in _nodes.keys():
		if claimed_pois.has(str(k)):
			continue
		var holder: Node2D = _nodes[k] as Node2D
		if is_instance_valid(holder):
			var sp: Node = holder.get_node_or_null("CacheSprite")
			if sp is Sprite2D:
				(sp as Sprite2D).position.y = -2.0 + sin(_pulse + float(hash(str(k)) % 17)) * 1.6


func ensure_floor_pois(floor_idx: int) -> void:
	if chunk_mgr == null:
		return
	for pdef: Dictionary in POI_DEFS:
		if int(pdef["floor"]) == floor_idx and not stamped_pois.has(str(pdef["id"])):
			_stamp_poi(pdef)
	_rebuild_visuals(floor_idx)


func _stamp_poi(pdef: Dictionary) -> void:
	var pid: String = str(pdef["id"])
	var c: Vector2i = pdef["cell"] as Vector2i
	var g_id: int = int(pdef["ground"])
	var prop_id: int = int(pdef["prop"])
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = c + Vector2i(dx, dy)
			chunk_mgr.set_tile_at(&"ground", cell, g_id)
			chunk_mgr.set_tile_at(&"wall", cell, -1)
			chunk_mgr.set_tile_at(&"object", cell, -1)
	chunk_mgr.set_tile_at(&"object", c + Vector2i(-1, -1), prop_id)
	stamped_pois[pid] = true


func _rebuild_visuals(floor_idx: int) -> void:
	for k: Variant in _nodes.keys():
		var nd: Node = _nodes[k] as Node
		if is_instance_valid(nd):
			nd.queue_free()
	_nodes.clear()
	for pdef: Dictionary in POI_DEFS:
		if int(pdef["floor"]) != floor_idx:
			continue
		var pid: String = str(pdef["id"])
		var cell: Vector2i = pdef["cell"] as Vector2i
		var claimed: bool = claimed_pois.has(pid)
		var holder: Node2D = Node2D.new()
		holder.global_position = chunk_mgr.cell_to_world_center(cell)
		holder.add_child(ActorShadow.make(14.0, 5.0))
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "CacheSprite"
		sp.texture = load(str(pdef.get("sprite", "res://assets/v4_sprites/v4_poi_wayfarer_camp.png"))) as Texture2D
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(0.62, 0.62)
		sp.modulate = Color(0.52, 0.50, 0.48, 0.55) if claimed else Color.WHITE
		holder.add_child(sp)
		if not claimed:
			var lbl: Label = Label.new()
			lbl.name = "Tag"
			lbl.text = "Secret Cache [E]"
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.position = Vector2(-42.0, -25.0)
			lbl.custom_minimum_size = Vector2(84.0, 12.0)
			lbl.add_theme_font_size_override("font_size", 7)
			lbl.add_theme_color_override("font_color", UIThemeV4.TEXT_GOLD)
			lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
			lbl.add_theme_constant_override("outline_size", 2)
			holder.add_child(lbl)
		add_child(holder)
		_nodes[pid] = holder


func try_interact_poi(target_cell: Vector2i, player_cell: Vector2i) -> bool:
	if chunk_mgr == null:
		return false
	for pdef: Dictionary in POI_DEFS:
		if int(pdef["floor"]) != chunk_mgr.active_floor:
			continue
		var pid: String = str(pdef["id"])
		var pcell: Vector2i = pdef["cell"] as Vector2i
		if Vector2(target_cell).distance_to(Vector2(pcell)) > 2.0 and Vector2(player_cell).distance_to(Vector2(pcell)) > 2.2:
			continue
		var eb: Node = get_node_or_null("/root/EventBus")
		if claimed_pois.has(pid):
			if eb != null:
				eb.emit_signal(&"toast_requested", "%s already looted." % str(pdef["name"]), UIThemeV4.TEXT_MUTED)
			return true
		_claim_poi(pdef)
		return true
	return false


func _claim_poi(pdef: Dictionary) -> void:
	var pid: String = str(pdef["id"])
	var center: Vector2 = chunk_mgr.cell_to_world_center(pdef["cell"] as Vector2i)
	claimed_pois[pid] = true
	if _nodes.has(pid) and is_instance_valid(_nodes[pid]):
		var holder: Node2D = _nodes[pid] as Node2D
		var sp: Node = holder.get_node_or_null("CacheSprite")
		if sp is Sprite2D:
			(sp as Sprite2D).modulate = Color(0.52, 0.50, 0.48, 0.55)
			(sp as Sprite2D).position.y = 0.0
		var tag: Node = holder.get_node_or_null("Tag")
		if tag != null:
			tag.queue_free()
	var gold_amt: int = int(pdef.get("gold", 50))
	if player != null and player.inventory != null:
		player.inventory.gold += gold_amt
		for pair_v: Variant in pdef.get("loot", []) as Array:
			var pair: Array = pair_v as Array
			var iid: String = str(pair[0])
			var qty: int = int(pair[1])
			var added: int = player.inventory.add_item(iid, qty)
			if added < qty and spawner != null:
				spawner.spawn_drop(center, iid, qty - added)
		player.emit_stats()
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null:
		ad.call("play", "poi_discover")
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"toast_requested", "Discovered %s! (+%dg & Hidden Stash)" % [str(pdef["name"]), gold_amt], UIThemeV4.TEXT_GOLD)
		eb.emit_signal(&"vfx_burst_requested", center, Color(1.0, 0.88, 0.42), 18, 76.0)


func to_dict() -> Dictionary:
	return {"stamped_pois": stamped_pois.duplicate(true), "claimed_pois": claimed_pois.duplicate(true)}


func apply_dict(d: Dictionary) -> void:
	stamped_pois = (d.get("stamped_pois", {}) as Dictionary).duplicate(true)
	claimed_pois = (d.get("claimed_pois", {}) as Dictionary).duplicate(true)
