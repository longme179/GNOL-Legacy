class_name ProgressionHub
extends Node
## ProgressionHub — Unified coordinator for v4.2-v4.5 progression modules so SandboxWorld stays clean (<=250 lines).

var state: ProgressionState = ProgressionState.new()
var skills: SkillMasterySystem = null
var seasons: SeasonWeatherSystem = null
var bundles: ArchiveBundleSystem = null
var quests: GuildQuestSystem = null


func _init() -> void:
	skills = SkillMasterySystem.new()
	seasons = SeasonWeatherSystem.new()
	bundles = ArchiveBundleSystem.new()
	quests = GuildQuestSystem.new()
	skills.setup(state)
	bundles.setup(state)
	quests.setup(state)


func _ready() -> void:
	add_child(skills)
	add_child(seasons)
	add_child(bundles)
	add_child(quests)


func sync_world_day(day: int, seed_val: int, day_night: DayNightCycle2D, crop_mgr: CropManager2D, chunk_mgr: ChunkManager2D, emit_toast: bool = false) -> void:
	seasons.world_seed = seed_val
	seasons.sync_for_day(day, day_night, crop_mgr, chunk_mgr, emit_toast)
	quests.sync_day(day)


func on_new_day(day: int, day_night: DayNightCycle2D, crop_mgr: CropManager2D, chunk_mgr: ChunkManager2D) -> void:
	var keep_wet: float = 0.25 if skills.has_perk("green_thumb") else 0.0
	crop_mgr.on_new_day(chunk_mgr, seasons, bundles.has_greenhouse(), keep_wet)
	seasons.sync_for_day(day, day_night, crop_mgr, chunk_mgr, true)
	quests.sync_day(day)


func get_fishing_zone_bonus_px() -> float:
	var b: float = skills.get_fishing_zone_bonus_px()
	if bundles.has_quality_tackle():
		b += 16.0
	return b


func get_global_damage_mult(wclass: String) -> float:
	var m: float = skills.get_combat_damage_mult(wclass)
	if bundles.has_guild_blessing():
		m *= 1.12
	return m


func get_minion_cap(inv: InventoryComponent) -> int:
	var cap: int = skills.get_minion_cap()
	if bundles.has_guild_blessing():
		cap += 1
	if inv != null:
		cap += int(inv.compute_stat_bonuses().get("minion_bonus", 0))
	return cap


func on_tile_broken(res: Dictionary, floor_idx: int, world_pos: Vector2, spawn_drop_cb: Callable) -> void:
	skills.on_tile_broken(res, floor_idx, world_pos, spawn_drop_cb)
	if bool(res.get("broken", false)) and state.eclipse_awakened and floor_idx >= 15 and spawn_drop_cb.is_valid():
		var did: String = str(res.get("drop_id", ""))
		if did.begins_with("ore_") and randf() < (0.35 if floor_idx >= 21 else 0.16):
			spawn_drop_cb.call(world_pos, "ore_astral_shard", 1)


func on_enemy_killed(world_pos: Vector2, floor_idx: int, active_event: StringName, spawn_drop_cb: Callable) -> void:
	if state.eclipse_awakened and spawn_drop_cb.is_valid():
		var chance: float = 0.28 if floor_idx >= 21 else (0.22 if (active_event == &"BLOOD_MOON" or active_event == &"STARFALL") else 0.05)
		if randf() < chance:
			spawn_drop_cb.call(world_pos, "mat_eclipse_core", 1)


func on_fish_caught(inv: InventoryComponent) -> void:
	skills.on_fish_caught(inv)
	if inv != null and bundles.has_quality_tackle():
		inv.gold += 20
	if inv != null and skills.has_perk("relic_dredger") and randf() < 0.08:
		inv.add_item("item_starlight_crystal", 1)
