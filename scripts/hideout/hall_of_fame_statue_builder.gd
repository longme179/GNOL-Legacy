class_name HallOfFameStatueBuilder
extends RefCounted
## HallOfFameStatueBuilder — 12x10 Guild Hall floor, Top-3 PaperDollRig plinths & offline showcase helpers (P3-T6).

const GRID_SIZE: Vector2i = Vector2i(12, 10)
const SPAWN_CELL: Vector2i = Vector2i(6, 7)
const RETURN_PORTAL_CELL: Vector2i = Vector2i(6, 9)
const STATUE_SLOTS: Array[Dictionary] = [
	{"slot": 1, "cell": Vector2i(6, 2), "color": Color("#FFD166"), "height": 0.62},
	{"slot": 2, "cell": Vector2i(3, 3), "color": Color("#DCE6F2"), "height": 0.54},
	{"slot": 3, "cell": Vector2i(9, 3), "color": Color("#D88A52"), "height": 0.54},
]


static func build_guild_floor(floor_root: Node3D) -> void:
	if floor_root == null: return
	for child: Node in floor_root.get_children(): child.queue_free()
	var tex_stone: Texture2D = load("res://assets/sprites/placeholders/tile_stone_floor.png") as Texture2D
	var mat_floor: StandardMaterial3D = HideoutPropBuilder.make_mat(tex_stone, Color(0.92, 0.87, 0.79), 0.86)
	var mat_carpet: StandardMaterial3D = HideoutPropBuilder.make_mat(tex_stone, Color(0.56, 0.25, 0.24), 0.90)
	var mat_portal: StandardMaterial3D = HideoutPropBuilder.make_mat(tex_stone, Color(0.92, 0.76, 0.38), 0.68)
	var mat_wall: StandardMaterial3D = HideoutPropBuilder.make_mat(tex_stone, Color(0.42, 0.36, 0.42), 0.92)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GridCoords.TILE_SIZE, GridCoords.TILE_SIZE)
	var wall_mesh: BoxMesh = BoxMesh.new()
	wall_mesh.size = Vector3(1.0, 1.55, 0.18)
	for z: int in range(GRID_SIZE.y):
		for x: int in range(GRID_SIZE.x):
			var cell: Vector2i = Vector2i(x, z)
			var tile: MeshInstance3D = MeshInstance3D.new()
			tile.mesh = plane
			var is_aisle: bool = (x == 6 and z >= 3 and z <= 8)
			tile.material_override = mat_portal if cell == RETURN_PORTAL_CELL else (mat_carpet if is_aisle else mat_floor)
			tile.position = GridCoords.cell_to_world(cell, 0.0)
			floor_root.add_child(tile)
	for wx: int in range(GRID_SIZE.x):
		var wall: MeshInstance3D = MeshInstance3D.new()
		wall.mesh = wall_mesh; wall.material_override = mat_wall
		wall.position = Vector3(float(wx), 0.775, -0.58)
		floor_root.add_child(wall)


static func build_statue_plinths(statues_root: Node3D) -> Array[Dictionary]:
	var plinths: Array[Dictionary] = []
	if statues_root == null: return plinths
	for child: Node in statues_root.get_children(): child.queue_free()
	for spec: Dictionary in STATUE_SLOTS:
		var slot: int = int(spec["slot"])
		var cell: Vector2i = spec["cell"] as Vector2i
		var col: Color = spec["color"] as Color
		var h: float = float(spec["height"])
		var root_node: Node3D = Node3D.new()
		root_node.name = "StatueSlot%d" % slot
		root_node.position = GridCoords.cell_to_world(cell, 0.0)
		statues_root.add_child(root_node)

		var base: MeshInstance3D = MeshInstance3D.new()
		var base_box: BoxMesh = BoxMesh.new()
		base_box.size = Vector3(0.76, h, 0.76)
		base.mesh = base_box; base.position = Vector3(0.0, h * 0.5, 0.0)
		base.material_override = HideoutPropBuilder.make_mat(null, Color(0.28, 0.25, 0.34), 0.78)
		root_node.add_child(base)

		var halo: MeshInstance3D = MeshInstance3D.new()
		var halo_box: BoxMesh = BoxMesh.new()
		halo_box.size = Vector3(0.62, 0.06, 0.62)
		halo.mesh = halo_box; halo.position = Vector3(0.0, h + 0.03, 0.0)
		var halo_mat: StandardMaterial3D = StandardMaterial3D.new()
		halo_mat.albedo_color = col; halo_mat.emission_enabled = true
		halo_mat.emission = col; halo_mat.emission_energy_multiplier = 0.75
		halo.material_override = halo_mat
		root_node.add_child(halo)

		var light: OmniLight3D = OmniLight3D.new()
		light.position = Vector3(0.0, h + 0.85, 0.25)
		light.light_color = col; light.light_energy = 0.85; light.omni_range = 3.8
		root_node.add_child(light)

		var rig: PaperDollRig = PaperDollRig.new()
		rig.name = "PaperDollRig"; rig.follow_global_events = false
		rig.position = Vector3(0.0, h, 0.0)
		root_node.add_child(rig)
		plinths.append({"slot": slot, "cell": cell, "root": root_node, "rig": rig, "halo": halo_mat, "light": light, "color": col, "entry": {}, "is_empty": true})
	return plinths


static func normalize_showcase(entry: Dictionary) -> Dictionary:
	var raw_sc: Variant = entry.get("showcase", entry.get("owner_showcase", entry))
	var sc: Dictionary = (raw_sc as Dictionary).duplicate(true) if raw_sc is Dictionary else {}
	var raw_cos: Variant = sc.get("equipped_cosmetics", sc.get("cosmetics", {}))
	var cos_dict: Dictionary = (raw_cos as Dictionary).duplicate(true) if raw_cos is Dictionary else {}
	if str(cos_dict.get("body", "")).strip_edges().is_empty():
		cos_dict["body"] = "cosmetic_body_base"
	var dye_id: String = str(sc.get("active_dye_palette_id", sc.get("global_dye_id", ""))).strip_edges()
	var inline_pal: Dictionary = {}
	var raw_pal: Variant = sc.get("dye_palette", null)
	if raw_pal is Dictionary:
		inline_pal = (raw_pal as Dictionary).duplicate(true)
		if dye_id.is_empty(): dye_id = str(inline_pal.get("palette_id", "")).strip_edges()
	elif sc.get("dye") is Array and (sc.get("dye") as Array).size() >= 6:
		var arr: Array = sc.get("dye") as Array
		inline_pal = {"primary_hex": str(arr[0]), "secondary_hex": str(arr[1]), "accent_hex": str(arr[2]), "metallic": float(arr[3]), "roughness": float(arr[4]), "glow_strength": float(arr[5])}
	if dye_id.is_empty(): dye_id = TransmogProfile.DEFAULT_DYE_ID
	var title_key: String = str(sc.get("title_key", entry.get("title_id", sc.get("title_id", "TITLE_NOVICE_ARCHIVIST")))).strip_edges()
	if title_key.is_empty(): title_key = "TITLE_NOVICE_ARCHIVIST"
	var frame_id: String = str(sc.get("title_frame_id", cos_dict.get("title_frame", TitleFrameBadge.DEFAULT_FRAME_ID))).strip_edges()
	if frame_id.is_empty(): frame_id = TitleFrameBadge.DEFAULT_FRAME_ID
	var dname: String = str(entry.get("display_name", sc.get("display_name", "Archivist"))).strip_edges()
	var raw_sd: Variant = sc.get("slot_dyes", {})
	return {
		"player_id": str(entry.get("player_id", sc.get("player_id", ""))),
		"display_name": dname if not dname.is_empty() else "Archivist",
		"title_key": title_key, "title_frame_id": frame_id,
		"active_dye_palette_id": dye_id, "equipped_cosmetics": cos_dict,
		"slot_dyes": (raw_sd as Dictionary).duplicate(true) if raw_sd is Dictionary else {},
		"inline_palette": inline_pal,
	}


static func apply_showcase_to_rig(rig: PaperDollRig, entry: Dictionary, registry: ResourceRegistry, facing: Vector2i = GridCoords.DIR_SOUTH) -> Dictionary:
	var norm: Dictionary = normalize_showcase(entry)
	if rig != null:
		TransmogProfile.apply_showcase_to_rig(rig, norm, registry)
		var inline_pal: Dictionary = norm.get("inline_palette", {}) as Dictionary
		var dye_id: String = str(norm.get("active_dye_palette_id", ""))
		if not inline_pal.is_empty() and (registry == null or registry.get_dye_palette(dye_id).is_empty()):
			rig.apply_palette_dict(inline_pal)
		rig.apply_facing(facing)
		rig.set_anim_state(&"idle")
	return norm


static func apply_entries_to_plinths(plinths: Array[Dictionary], entries: Array, registry: ResourceRegistry, use_offline_fallback: bool = false, category: String = "DAILY_SEED") -> Array[Dictionary]:
	var by_slot: Dictionary = {}
	for i: int in range(entries.size()):
		if not (entries[i] is Dictionary): continue
		var e: Dictionary = entries[i] as Dictionary
		var slot_v: Variant = e.get("hall_of_fame_statue_slot", null)
		var slot: int = int(slot_v) if slot_v != null else int(e.get("rank", i + 1))
		if slot >= 1 and slot <= 3 and not by_slot.has(slot):
			by_slot[slot] = e.duplicate(true)
	if use_offline_fallback:
		for fb: Dictionary in get_offline_champions(category):
			var fb_slot: int = int(fb.get("hall_of_fame_statue_slot", fb.get("rank", 0)))
			if fb_slot >= 1 and fb_slot <= 3 and not by_slot.has(fb_slot):
				by_slot[fb_slot] = fb
	var champions: Array[Dictionary] = []
	for p: Dictionary in plinths:
		var slot: int = int(p["slot"])
		var rig: PaperDollRig = p["rig"] as PaperDollRig
		var halo: StandardMaterial3D = p["halo"] as StandardMaterial3D
		var light: OmniLight3D = p["light"] as OmniLight3D
		if by_slot.has(slot):
			var entry: Dictionary = by_slot[slot] as Dictionary
			p["entry"] = entry; p["is_empty"] = false
			apply_showcase_to_rig(rig, entry, registry, GridCoords.DIR_SOUTH)
			if halo != null: halo.emission_energy_multiplier = 0.85
			if light != null: light.light_energy = 0.9
			champions.append(entry)
		else:
			p["entry"] = {}; p["is_empty"] = true
			if rig != null:
				rig.apply_cosmetic_slots({"body": "cosmetic_body_base"}, registry)
				rig.apply_palette_by_id(&"DYE_SLATE_VELVET", registry)
				rig.apply_facing(GridCoords.DIR_SOUTH)
			if halo != null: halo.emission_energy_multiplier = 0.2
			if light != null: light.light_energy = 0.25
	return champions


static func get_offline_champions(category: String = "DAILY_SEED") -> Array[Dictionary]:
	var cat: String = category.strip_edges().to_upper()
	var bonus: int = 1800 if cat == "ENDLESS_RIFT" else (900 if cat == "RELIC_MASTERY" else 0)
	return [
		{
			"rank": 1, "hall_of_fame_statue_slot": 1, "player_id": "plr_archivist_0001",
			"display_name": "Archivist Rowan", "title_id": "QUEST_TITLE_STORM_ARCHIVIST",
			"share_code": "GNOL-ARCH-0001", "score": 11400 + bonus, "floors_cleared": 5, "total_turns": 24,
			"environmental_kills": 6, "outcome": "VICTORY",
			"showcase": {"active_dye_palette_id": "dye_ember_gold", "title_frame_id": "cosmetic_frame_twilight_crown", "equipped_cosmetics": {"body": "cosmetic_body_astral_novice", "hair": "cosmetic_hair_silver_cascade", "hat": "cosmetic_hat_archivist_crown", "armor": "cosmetic_armor_starlight_mantle", "cloak_wings": "cosmetic_cloak_star_cape", "weapon": "cosmetic_weapon_relic_staff", "aura_vfx": "cosmetic_aura_astral_sigil", "title_frame": "cosmetic_frame_twilight_crown"}},
		},
		{
			"rank": 2, "hall_of_fame_statue_slot": 2, "player_id": "plr_champ_offline_2",
			"display_name": "Scholar Mira", "title_id": "TITLE_NOVICE_ARCHIVIST",
			"share_code": "GNOL-ARCH-0001", "score": 9850 + bonus, "floors_cleared": 5, "total_turns": 29,
			"environmental_kills": 4, "outcome": "VICTORY",
			"showcase": {"active_dye_palette_id": "dye_celestial_mint", "title_frame_id": "cosmetic_frame_storm_crest", "equipped_cosmetics": {"body": "cosmetic_body_scholar_robe", "hair": "cosmetic_hair_braided_crown", "hat": "cosmetic_hat_laurel_circlet", "armor": "cosmetic_armor_frostglass_mail", "cloak_wings": "cosmetic_cloak_wisp_wings", "weapon": "cosmetic_weapon_storm_rod", "aura_vfx": "cosmetic_aura_storm_sparks", "title_frame": "cosmetic_frame_storm_crest"}},
		},
		{
			"rank": 3, "hall_of_fame_statue_slot": 3, "player_id": "plr_champ_offline_3",
			"display_name": "Warden Kael", "title_id": "TITLE_NOVICE_ARCHIVIST",
			"share_code": "", "score": 8400 + bonus, "floors_cleared": 4, "total_turns": 33,
			"environmental_kills": 3, "outcome": "RETIRED",
			"showcase": {"active_dye_palette_id": "dye_guild_classic", "title_frame_id": "cosmetic_frame_brass_astrolabe", "equipped_cosmetics": {"body": "cosmetic_body_ranger_garb", "hair": "cosmetic_hair_windswept_crop", "hat": "cosmetic_hat_brass_goggles", "armor": "cosmetic_armor_bastion_plate", "cloak_wings": "cosmetic_cloak_ember_shawl", "weapon": "cosmetic_weapon_chronicle_hook", "aura_vfx": "cosmetic_aura_fireflies", "title_frame": "cosmetic_frame_brass_astrolabe"}},
		},
	]


static func format_statue_inspection(ctx: Node, entry: Dictionary, slot: int) -> String:
	if entry.is_empty():
		return "%s\n%s" % [HideoutPropBuilder.t(ctx, &"HALL_STATUE_EMPTY_TITLE", {"slot": slot}), HideoutPropBuilder.t(ctx, &"HALL_STATUE_EMPTY_DESC", {"slot": slot})]
	var sc: Dictionary = normalize_showcase(entry)
	var raw_code: Variant = entry.get("share_code", null)
	var code: String = str(raw_code).strip_edges() if raw_code is String else ""
	var hint: String = HideoutPropBuilder.t(ctx, &"HALL_STATUE_VISIT_HINT", {"code": code}) if not code.is_empty() else HideoutPropBuilder.t(ctx, &"HALL_STATUE_NO_HIDEOUT_HINT")
	return HideoutPropBuilder.t(ctx, &"HALL_STATUE_INSPECT", {
		"slot": slot, "name": str(sc["display_name"]),
		"title": HideoutPropBuilder.t(ctx, StringName(str(sc["title_key"]))),
		"score": int(entry.get("score", 0)), "floors": int(entry.get("floors_cleared", 0)),
		"turns": int(entry.get("total_turns", 0)), "kills": int(entry.get("environmental_kills", 0)),
		"hideout_hint": hint,
	})
