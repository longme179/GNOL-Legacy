class_name HideoutLivingGuildHub
extends Node
## HideoutLivingGuildHub — Manages v3.0/v3.1 Guild NPCs, Stations, Farm Planters, Crafting, Bundles, Fishing & Lore Codex in Hideout.

var crafting_modal: CraftingModal = null
var bundles_modal: ArchiveBundlesModal = null
var fishing_modal: FishingMinigameModal = null
var dialogue_modal: RpgDialogueModal = null
var lore_modal: LoreCodexModal = null
var loot_banner: LootCelebrationBanner = null
var _npcs_data: Array = []


func setup(hideout: Node3D, props_root: Node3D) -> void:
	crafting_modal = CraftingModal.new(); crafting_modal.name = "CraftingModal"; hideout.add_child(crafting_modal)
	bundles_modal = ArchiveBundlesModal.new(); bundles_modal.name = "ArchiveBundlesModal"; hideout.add_child(bundles_modal)
	fishing_modal = FishingMinigameModal.new(); fishing_modal.name = "FishingMinigameModal"; hideout.add_child(fishing_modal)
	dialogue_modal = RpgDialogueModal.new(); dialogue_modal.name = "RpgDialogueModal"; hideout.add_child(dialogue_modal)
	lore_modal = LoreCodexModal.new(); lore_modal.name = "LoreCodexModal"; hideout.add_child(lore_modal)
	loot_banner = LootCelebrationBanner.ensure_in_scene(hideout)

	var npc_doc: Dictionary = DialogueGraphRunner.load_all_data()
	_npcs_data = npc_doc.get("npcs", []) as Array
	if props_root != null:
		_spawn_living_props(props_root)


func handle_shortcut(event: InputEvent, hideout: Node3D) -> bool:
	if not (event is InputEventKey): return false
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo: return false
	var gs: Node = HideoutPropBuilder.al(hideout, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	match kev.keycode:
		KEY_C:
			crafting_modal.open_modal(0); return true
		KEY_U:
			bundles_modal.open_modal(); return true
		KEY_F:
			fishing_modal.open_fishing("mossy_guildlands"); return true
		KEY_M:
			_tend_herb_farm(meta); return true
		KEY_T:
			_talk_nearest_or_first_npc(gs); return true
		KEY_L:
			lore_modal.open_modal(); return true
	return false


func _tend_herb_farm(meta: Dictionary) -> void:
	if meta == null: return
	var harv: Dictionary = HideoutFarmSystem.harvest_all_ready(meta)
	if bool(harv.get("ok", false)):
		loot_banner.show_loot_drop("Guild Garden Harvest!", str(harv.get("message", "")), &"RARE", ["[HERB FARM]"])
		return
	var pl: Dictionary = HideoutFarmSystem.plant_first_available_seed(meta)
	loot_banner.show_loot_drop("Guild Herb Planter", str(pl.get("message", "")), &"UNCOMMON" if bool(pl.get("ok", false)) else &"COMMON", ["[HERB FARM]"])


func _talk_nearest_or_first_npc(gs: Node) -> void:
	if _npcs_data.is_empty(): return
	var pcell: Vector2i = gs.get("player_cell") as Vector2i if gs != null else Vector2i(5, 5)
	var best: Dictionary = _npcs_data[0] as Dictionary
	var best_d: int = 999
	for n_v: Variant in _npcs_data:
		var nd: Dictionary = n_v as Dictionary
		var arr: Array = nd.get("cell", [2, 2]) as Array
		var d: int = GridCoords.manhattan_distance(pcell, Vector2i(int(arr[0]), int(arr[1])))
		if d < best_d:
			best_d = d; best = nd
	dialogue_modal.open_dialogue(best.get("dialogue", {}) as Dictionary, str(best.get("sprite", "")), str(best.get("id", "")))


func _spawn_living_props(props_root: Node3D) -> void:
	if props_root.get_node_or_null("V3LivingGuildRoot") != null: return
	var root: Node3D = Node3D.new(); root.name = "V3LivingGuildRoot"; props_root.add_child(root)
	var stations: Array[Dictionary] = [
		{"name": "Station_Anvil", "tex": "res://assets/sprites/environment/station_runesmith_anvil.png", "cell": Vector2i(4, 1)},
		{"name": "Station_Cauldron", "tex": "res://assets/sprites/environment/station_alchemist_cauldron.png", "cell": Vector2i(6, 1)},
		{"name": "Station_Workbench", "tex": "res://assets/sprites/environment/station_carpenter_bench.png", "cell": Vector2i(8, 1)},
		{"name": "Station_BundleBoard", "tex": "res://assets/sprites/environment/station_bundle_board.png", "cell": Vector2i(1, 5)},
		{"name": "Station_HerbPlanter", "tex": "res://assets/sprites/environment/station_herb_planter.png", "cell": Vector2i(1, 7)},
	]
	for st: Dictionary in stations:
		_add_spr(root, str(st["name"]), str(st["tex"]), st["cell"] as Vector2i)
	for n_v: Variant in _npcs_data:
		var nd: Dictionary = n_v as Dictionary
		var c: Array = nd.get("cell", [2, 2]) as Array
		_add_spr(root, "NPC_" + str(nd["id"]), str(nd["sprite"]), Vector2i(int(c[0]), int(c[1])))


func _add_spr(parent: Node3D, n_name: String, tex_path: String, cell: Vector2i) -> void:
	var spr: Sprite3D = Sprite3D.new()
	spr.name = n_name; spr.texture = load(tex_path) as Texture2D
	spr.pixel_size = 0.03125; spr.centered = false; spr.offset = Vector2(-32.0, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST; spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD; spr.shaded = true
	spr.position = GridCoords.cell_to_world(cell, 0.02)
	parent.add_child(spr)
