class_name BossEncounterRules
extends RefCounted
## BossEncounterRules — deterministic Biome Boss spawning & special/conditional loot drops (v1.1.0).

const BIOME_BOSS_MAP: Dictionary = {
	&"mossy_guildlands": "boss_briar_stag",
	&"sunken_aqueducts": "boss_tide_automaton",
	&"ember_basalt_ruins": "boss_cinder_colossus",
	&"frostglass_conservatory": "boss_clockwork_warden",
}
const MIN_BOSS_HP: int = 12
const MAX_BOSS_HP: int = 40


static func is_boss_floor(floor_index: int) -> bool:
	return floor_index > 0 and (floor_index % RiftFloorGenerator.WAYPOINT_INTERVAL == 0)


static func get_boss_id_for_biome(biome_id: StringName) -> String:
	return str(BIOME_BOSS_MAP.get(biome_id, "boss_briar_stag"))


static func is_boss_dict(ed: Dictionary) -> bool:
	var tags_v: Variant = ed.get("tags", [])
	return (tags_v is Array) and (tags_v as Array).has("BOSS")


static func clamp_enemy_hp(ed: Dictionary) -> int:
	var raw_hp: int = int(ed.get("max_hp", 4))
	if is_boss_dict(ed):
		return clampi(raw_hp, MIN_BOSS_HP, MAX_BOSS_HP)
	return clampi(raw_hp, RiftSquadPlanner.MIN_ENEMY_HP, RiftSquadPlanner.MAX_ENEMY_HP)


static func inject_biome_boss(
	enemy_list: Array[Dictionary],
	biome_id: StringName,
	floor_index: int,
	enemies_by_id: Dictionary,
	force_boss_id: String = ""
) -> void:
	if (force_boss_id.is_empty() and not is_boss_floor(floor_index)) or enemy_list.is_empty():
		return
	var boss_id: String = force_boss_id if not force_boss_id.is_empty() else get_boss_id_for_biome(biome_id)
	if not enemies_by_id.has(boss_id):
		return
	var bdef: Dictionary = enemies_by_id[boss_id] as Dictionary
	var slot_idx: int = 0
	var best_x: int = 999
	for i: int in range(enemy_list.size()):
		var c: Vector2i = enemy_list[i].get("cell", Vector2i(6, 5)) as Vector2i
		if c.x < best_x:
			best_x = c.x
			slot_idx = i
	var anchor: Dictionary = enemy_list[slot_idx]
	var tags: Array = (bdef.get("tags", ["BOSS"]) as Array).duplicate(true)
	if not tags.has("BOSS"):
		tags.append("BOSS")
	enemy_list[slot_idx] = {
		"actor_id": "rift_f%d_boss_%s" % [floor_index, boss_id],
		"def_id": boss_id,
		"archetype": str(bdef.get("archetype", "BOSS")),
		"cell": anchor.get("cell", Vector2i(8, 5)) as Vector2i,
		"facing": anchor.get("facing", GridCoords.DIR_WEST) as Vector2i,
		"max_hp": clampi(int(bdef.get("max_hp", 22)), MIN_BOSS_HP, MAX_BOSS_HP),
		"armor": clampi(int(bdef.get("armor", 1)), 0, RiftSquadPlanner.MAX_ENEMY_ARMOR),
		"weight_class": str(bdef.get("weight_class", "HEAVY")).to_lower(),
		"tags": tags,
		"is_elite": true,
		"is_boss": true,
		"initiative_rank": slot_idx + 1,
	}


static func resolve_floor_special_drops(
	gs: Node,
	pipe: CombatTurnPipeline,
	floor_data: Dictionary,
	floor_index: int
) -> Array[Dictionary]:
	if gs == null:
		return []
	var meta: Dictionary = gs.get("meta_progression") as Dictionary
	if meta == null:
		return []
	MetaProgressionState.ensure_defaults(meta)
	var context_tags: Array[String] = []
	if pipe != null:
		var player: CombatActorState = pipe.get_player()
		if player != null and player.alive and player.hp >= player.max_hp:
			context_tags.append("no_damage_clear")
	var seed_str: String = "%s::SPECIAL_DROPS_F%d" % [str(floor_data.get("run_seed", "GNOL-PHASE0-SEED")), floor_index]
	var rng: DeterministicRNG = DeterministicRNG.new(seed_str)
	var granted: Array[Dictionary] = []
	for ed_v: Variant in floor_data.get("enemies", []) as Array:
		if not (ed_v is Dictionary):
			continue
		var ed: Dictionary = ed_v as Dictionary
		var def_id: String = str(ed.get("def_id", ""))
		if def_id.is_empty():
			continue
		var drops: Array[Dictionary] = LootDropTables.roll_enemy_and_conditional_drops(def_id, context_tags, meta, rng.loot_stream)
		for d: Dictionary in drops:
			_apply_special_drop(meta, d)
			granted.append(d)
		if is_boss_dict(ed):
			MetaProgressionState.record_boss_clear(meta, def_id)
		else:
			MetaProgressionState.append_unique(meta["bestiary_seen_ids"] as Array, def_id)
	return granted


static func _apply_special_drop(meta: Dictionary, drop: Dictionary) -> void:
	var rtype: String = str(drop.get("reward_type", "ITEM")).to_upper()
	var amt: int = maxi(1, int(drop.get("amount", 1)))
	var item_id: String = str(drop.get("item_id", ""))
	if rtype == "ARCHIVE_SHARDS":
		meta["archive_shards"] = maxi(0, int(meta.get("archive_shards", 0))) + amt
	elif rtype == "COSMETIC" and not item_id.is_empty():
		MetaProgressionState.append_unique(meta["unlocked_cosmetic_ids"] as Array, item_id)
	elif rtype == "DYE_PALETTE" and not item_id.is_empty():
		MetaProgressionState.append_unique(meta["unlocked_dye_ids"] as Array, item_id)
