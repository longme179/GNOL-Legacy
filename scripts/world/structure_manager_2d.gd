class_name StructureManager2D
extends Node2D
## StructureManager2D — Deterministic Ruined Guild Vaults & Ancient Challenge Shrines (v4.8.0).

const VAULT_DEFS: Array[Dictionary] = [
	{"id": "vault_r1", "floor": 0, "cell": Vector2i(26, -18), "wall": 3, "loot": [["acc_hermes_boots", 1], ["ore_copper", 12], ["mat_scrap_parts", 5], ["item_heart_crystal", 1]]},
	{"id": "vault_r2", "floor": 0, "cell": Vector2i(84, 24), "wall": 3, "loot": [["wpn_chakram_blade", 1], ["ore_iron", 10], ["item_infusion_core", 1], ["mat_scrap_parts", 6]]},
	{"id": "vault_r3", "floor": 0, "cell": Vector2i(-152, 30), "wall": 7, "loot": [["off_grappling_hook", 1], ["ore_gold", 10], ["item_starlight_crystal", 1], ["item_infusion_core", 1]]},
	{"id": "vault_r4", "floor": 0, "cell": Vector2i(-210, -28), "wall": 9, "loot": [["mat_obsidian", 10], ["item_infusion_core", 2], ["meal_vanguard_feast", 2], ["item_heart_crystal", 1]]},
	{"id": "vault_f2", "floor": 2, "cell": Vector2i(12, -10), "wall": 3, "loot": [["acc_magnet_band", 1], ["ore_copper", 14], ["mat_scrap_parts", 5], ["meal_delvers_stew", 2]]},
	{"id": "vault_f6", "floor": 6, "cell": Vector2i(-12, 10), "wall": 3, "loot": [["ore_iron", 14], ["item_heart_crystal", 1], ["item_infusion_core", 1], ["meal_zephyr_skewer", 2]]},
	{"id": "vault_f11", "floor": 11, "cell": Vector2i(11, 11), "wall": 7, "loot": [["ore_gold", 14], ["item_starlight_crystal", 1], ["item_infusion_core", 2], ["meal_starlit_broth", 2]]},
	{"id": "vault_f16", "floor": 16, "cell": Vector2i(-11, -11), "wall": 9, "loot": [["mat_obsidian", 14], ["item_infusion_core", 3], ["meal_vanguard_feast", 2], ["mat_scrap_parts", 10]]},
]

const SHRINE_DEFS: Array[Dictionary] = [
	{"id": "shrine_r1", "floor": 0, "cell": Vector2i(32, 26), "biome": "mossy_guildlands", "gold": 90, "sprite": "res://assets/v4_sprites/v4_shrine_r1.png"},
	{"id": "shrine_f3", "floor": 3, "cell": Vector2i(-10, -8), "biome": "mossy_guildlands", "gold": 120, "sprite": "res://assets/v4_sprites/v4_shrine_f3.png"},
	{"id": "shrine_f7", "floor": 7, "cell": Vector2i(10, -9), "biome": "sunken_aqueduct", "gold": 160, "sprite": "res://assets/v4_sprites/v4_shrine_f7.png"},
	{"id": "shrine_f12", "floor": 12, "cell": Vector2i(-9, 10), "biome": "frostglass_hollow", "gold": 220, "sprite": "res://assets/v4_sprites/v4_shrine_f12.png"},
	{"id": "shrine_f17", "floor": 17, "cell": Vector2i(9, 10), "biome": "ember_caldera", "gold": 300, "sprite": "res://assets/v4_sprites/v4_shrine_f17.png"},
]

var chunk_mgr: ChunkManager2D = null
var chest_storage: ChestStorage2D = null
var spawner: WorldSpawner2D = null
var player: PlayerController2D = null
var stamped_vaults: Dictionary = {}
var cleared_shrines: Dictionary = {}
var micro_pois: MicroPoiManager2D = null
var _shrine_nodes: Dictionary = {}
var _active_shrine_id: String = ""
var _active_shrine_cell: Vector2i = Vector2i.ZERO
var _active_shrine_biome: String = "mossy_guildlands"
var _active_shrine_gold: int = 100
var _wave_index: int = 0
var _wave_kills_needed: int = 0
var _wave_kills_done: int = 0
var _wave_delay: float = 0.0


func setup(p_chunks: ChunkManager2D, p_chests: ChestStorage2D, p_spawner: WorldSpawner2D, p_player: PlayerController2D) -> void:
	chunk_mgr = p_chunks
	chest_storage = p_chests
	spawner = p_spawner
	player = p_player
	z_index = 2
	micro_pois = MicroPoiManager2D.new()
	micro_pois.setup(p_chunks, p_spawner, p_player)
	add_child(micro_pois)


func _ready() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"enemy_killed", _on_enemy_killed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected(&"enemy_killed", _on_enemy_killed):
		eb.disconnect(&"enemy_killed", _on_enemy_killed)


func _process(delta: float) -> void:
	if _active_shrine_id.is_empty() or _wave_delay <= 0.0:
		return
	_wave_delay -= delta
	if _wave_delay <= 0.0:
		_spawn_next_wave()


func ensure_floor_structures(floor_idx: int) -> void:
	if chunk_mgr == null:
		return
	for vdef: Dictionary in VAULT_DEFS:
		if int(vdef["floor"]) == floor_idx and not stamped_vaults.has(str(vdef["id"])):
			_stamp_vault(vdef)
	_rebuild_shrine_visuals(floor_idx)
	if micro_pois != null:
		micro_pois.ensure_floor_pois(floor_idx)


func _stamp_vault(vdef: Dictionary) -> void:
	var vid: String = str(vdef["id"])
	var c: Vector2i = vdef["cell"] as Vector2i
	var w_id: int = int(vdef["wall"])
	var fl: int = int(vdef["floor"])
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var cell: Vector2i = c + Vector2i(dx, dy)
			chunk_mgr.set_tile_at(&"ground", cell, 9)
			chunk_mgr.set_tile_at(&"object", cell, -1)
			var is_border: bool = (absi(dx) == 2 or absi(dy) == 2)
			var is_door: bool = (dy == 2 and dx == 0)
			chunk_mgr.set_tile_at(&"wall", cell, w_id if (is_border and not is_door) else -1)
	chunk_mgr.set_tile_at(&"object", c + Vector2i(-1, -1), 8)
	chunk_mgr.set_tile_at(&"object", c + Vector2i(1, -1), 8)
	chunk_mgr.set_tile_at(&"object", c, 6)
	# Clear a 3x2 exterior south approach porch so procedural cliffs/trees never seal the doorway
	for ady: int in range(3, 5):
		for adx: int in range(-1, 2):
			var acell: Vector2i = c + Vector2i(adx, ady)
			chunk_mgr.set_tile_at(&"wall", acell, -1)
			chunk_mgr.set_tile_at(&"object", acell, -1)
			if ady == 3 and adx == 0:
				chunk_mgr.set_tile_at(&"ground", acell, 9)
	if chest_storage != null:
		for pair_v: Variant in vdef["loot"] as Array:
			var pair: Array = pair_v as Array
			chest_storage.insert_into_chest(fl, c, str(pair[0]), int(pair[1]))
	stamped_vaults[vid] = true


func _rebuild_shrine_visuals(floor_idx: int) -> void:
	for k: Variant in _shrine_nodes.keys():
		var nd: Node = _shrine_nodes[k] as Node
		if is_instance_valid(nd):
			nd.queue_free()
	_shrine_nodes.clear()
	_active_shrine_id = ""
	for sdef: Dictionary in SHRINE_DEFS:
		if int(sdef["floor"]) != floor_idx:
			continue
		var sid: String = str(sdef["id"])
		var cell: Vector2i = sdef["cell"] as Vector2i
		if not cleared_shrines.has(sid):
			chunk_mgr.set_tile_at(&"wall", cell, -1)
			chunk_mgr.set_tile_at(&"object", cell, -1)
		var sp: Sprite2D = Sprite2D.new()
		var sp_path: String = str(sdef.get("sprite", "res://assets/v4_sprites/v4_challenge_shrine.png"))
		if ResourceLoader.exists(sp_path):
			sp.texture = load(sp_path) as Texture2D
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.global_position = chunk_mgr.cell_to_world_center(cell)
		sp.modulate = Color(0.55, 0.60, 0.58, 0.72) if cleared_shrines.has(sid) else Color.WHITE
		add_child(sp)
		_shrine_nodes[sid] = sp


func try_interact_shrine(target_cell: Vector2i, player_cell: Vector2i) -> bool:
	if micro_pois != null and micro_pois.try_interact_poi(target_cell, player_cell):
		return true
	if chunk_mgr == null:
		return false
	for sdef: Dictionary in SHRINE_DEFS:
		if int(sdef["floor"]) != chunk_mgr.active_floor:
			continue
		var sid: String = str(sdef["id"])
		var scell: Vector2i = sdef["cell"] as Vector2i
		if Vector2(target_cell).distance_to(Vector2(scell)) > 2.0 and Vector2(player_cell).distance_to(Vector2(scell)) > 2.2:
			continue
		var eb: Node = get_node_or_null("/root/EventBus")
		if cleared_shrines.has(sid):
			if eb != null:
				eb.emit_signal(&"toast_requested", "Ancient Challenge Shrine already conquered!", UIThemeV4.TEXT_MUTED)
			return true
		if not _active_shrine_id.is_empty():
			if eb != null:
				eb.emit_signal(&"toast_requested", "Challenge Shrine ambush already underway! (%d/%d)" % [_wave_kills_done, _wave_kills_needed], UIThemeV4.TEXT_GOLD)
			return true
		_start_shrine_ambush(sdef)
		return true
	return false


func _start_shrine_ambush(sdef: Dictionary) -> void:
	_active_shrine_id = str(sdef["id"])
	_active_shrine_cell = sdef["cell"] as Vector2i
	_active_shrine_biome = str(sdef["biome"])
	_active_shrine_gold = int(sdef["gold"])
	_wave_index = 0
	_wave_kills_needed = 0
	_wave_kills_done = 0
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "shrine_activate")
	_spawn_next_wave()


func _spawn_next_wave() -> void:
	_wave_index += 1
	var count: int = 2 + _wave_index
	_wave_kills_needed = count
	_wave_kills_done = 0
	var center: Vector2 = chunk_mgr.cell_to_world_center(_active_shrine_cell)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"toast_requested", "Challenge Shrine — Wave %d/3! Defeat %d guardians!" % [_wave_index, count], UIThemeV4.TEXT_CRIMSON)
		eb.emit_signal(&"vfx_burst_requested", center, Color(0.95, 0.36, 0.28), 16, 72.0)
	if spawner != null:
		for i: int in range(count):
			var ang: float = TAU * float(i) / float(count)
			spawner.spawn_shrine_enemy(center + Vector2(cos(ang), sin(ang)) * 54.0, _active_shrine_biome)


func _on_enemy_killed(_eid: String, _pos: Vector2) -> void:
	if _active_shrine_id.is_empty() or _wave_delay > 0.0:
		return
	_wave_kills_done += 1
	if _wave_kills_done < _wave_kills_needed:
		return
	if _wave_index < 3:
		_wave_delay = 1.6
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null:
			eb.emit_signal(&"toast_requested", "Wave %d cleared! Next wave incoming..." % _wave_index, UIThemeV4.TEXT_GOLD)
		return
	_complete_active_shrine()


func _complete_active_shrine() -> void:
	var sid: String = _active_shrine_id
	var center: Vector2 = chunk_mgr.cell_to_world_center(_active_shrine_cell)
	cleared_shrines[sid] = true
	_active_shrine_id = ""
	if _shrine_nodes.has(sid) and is_instance_valid(_shrine_nodes[sid]):
		(_shrine_nodes[sid] as Sprite2D).modulate = Color(0.55, 0.60, 0.58, 0.72)
	if spawner != null:
		spawner.spawn_drop(center, "item_infusion_core", 2)
		spawner.spawn_drop(center + Vector2(10.0, 0.0), "mat_scrap_parts", 6)
	if player != null and player.inventory != null:
		player.inventory.gold += _active_shrine_gold
		player.emit_stats()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"toast_requested", "Challenge Shrine Conquered! +2 Infusion Cores, +6 Scrap, +%dg!" % _active_shrine_gold, UIThemeV4.TEXT_SAGE)
		eb.emit_signal(&"vfx_burst_requested", center, Color(0.55, 0.96, 0.68), 22, 86.0)


func to_dict() -> Dictionary:
	return {"stamped_vaults": stamped_vaults.duplicate(true), "cleared_shrines": cleared_shrines.duplicate(true), "micro_pois": micro_pois.to_dict() if micro_pois != null else {}}


func apply_dict(d: Dictionary) -> void:
	stamped_vaults = (d.get("stamped_vaults", {}) as Dictionary).duplicate(true)
	cleared_shrines = (d.get("cleared_shrines", {}) as Dictionary).duplicate(true)
	if micro_pois != null:
		micro_pois.apply_dict(d.get("micro_pois", {}) as Dictionary)
