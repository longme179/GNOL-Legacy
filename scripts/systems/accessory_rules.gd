class_name AccessoryRules
extends RefCounted
## AccessoryRules — Mechanical Accessories (10/10 wired), Boss Summoners & Tactical Rift Potions (6/6 wired) (v3.3).


static func activate_boss_summoner(meta: Dictionary, summoner_id: String) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	var sums: Dictionary = meta["v3_summoners"] as Dictionary
	if int(sums.get(summoner_id, 0)) <= 0:
		return {"ok": false, "message": "Craft this Boss Summoner at the Runesmith Anvil [Z] first."}
	var cat: Dictionary = CraftingSystem.load_catalog()
	for s_v: Variant in cat.get("boss_summoners", []) as Array:
		if s_v is Dictionary and str((s_v as Dictionary).get("id", "")) == summoner_id:
			var boss_id: String = str((s_v as Dictionary).get("boss_id", ""))
			sums[summoner_id] = int(sums[summoner_id]) - 1
			meta["v3_pending_boss_summon"] = boss_id
			return {"ok": true, "boss_id": boss_id, "message": "Summon armed! Enter Archive Rift [R] to face %s!" % boss_id.replace("_", " ").capitalize()}
	return {"ok": false, "message": "Unknown summoner."}


static func consume_pending_boss_summon(meta: Dictionary) -> String:
	GuildBagState.ensure_v3_defaults(meta)
	var boss_id: String = str(meta.get("v3_pending_boss_summon", ""))
	meta["v3_pending_boss_summon"] = ""
	return boss_id


static func apply_floor_clear_accessory_bonuses(meta: Dictionary, player: CombatActorState = null) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	var bonus_shards: int = 0
	var bonus_gold: int = 0
	var bonus_fame: int = 0
	var bonus_hp: int = 0
	var bonus_armor: int = 0
	if GuildBagState.has_accessory_equipped(meta, "acc_magnet_charm"):
		bonus_shards += 2; bonus_gold += 15
	if GuildBagState.has_accessory_equipped(meta, "acc_explorers_compass"):
		bonus_shards += 1; bonus_gold += 10
	if GuildBagState.has_accessory_equipped(meta, "acc_frost_skates"):
		bonus_armor += 1
	if GuildBagState.has_accessory_equipped(meta, "acc_ember_lantern"):
		bonus_shards += 2
	if GuildBagState.has_accessory_equipped(meta, "acc_grappling_hook"):
		bonus_gold += 10
	if GuildBagState.has_accessory_equipped(meta, "acc_mirror_brooch"):
		bonus_hp += 2
	if GuildBagState.has_accessory_equipped(meta, "acc_sunforged_signet"):
		bonus_gold += 20; bonus_fame += 2
	if GuildBagState.has_accessory_equipped(meta, "acc_chrono_compass"):
		bonus_shards += 3
	if GuildBagState.has_accessory_equipped(meta, "acc_first_keeper_mantle"):
		bonus_gold += 15; bonus_shards += 2; bonus_fame += 2
	if GuildBagState.has_accessory_equipped(meta, "acc_aqueduct_mist_cloak"):
		bonus_hp += 2; bonus_armor += 1

	if bonus_shards > 0:
		meta["archive_shards"] = int(meta.get("archive_shards", 0)) + bonus_shards
	if bonus_gold > 0:
		meta["guild_gold"] = int(meta.get("guild_gold", 0)) + bonus_gold
	if bonus_fame > 0:
		MetaProgressionState.add_fame(meta, bonus_fame)
	if player != null and player.alive:
		if bonus_hp > 0:
			player.hp = mini(player.max_hp, player.hp + bonus_hp)
		if bonus_armor > 0:
			player.armor += bonus_armor
	return {"bonus_shards": bonus_shards, "bonus_gold": bonus_gold, "bonus_fame": bonus_fame, "bonus_hp": bonus_hp, "bonus_armor": bonus_armor}


static func use_first_tactical_potion(meta: Dictionary, pipe: CombatTurnPipeline) -> Dictionary:
	GuildBagState.ensure_v3_defaults(meta)
	if pipe == null:
		return {"ok": false, "message": "No active combat."}
	var player: CombatActorState = pipe.get_player()
	if player == null or not player.alive:
		return {"ok": false, "message": "Player unavailable."}
	var belt: Dictionary = meta["v3_potions"] as Dictionary
	for pid: String in ["pot_hearth_tea", "pot_ironbark_brew", "pot_lantern_flare", "pot_frost_vial", "pot_oil_flask", "pot_blink_tonic"]:
		if int(belt.get(pid, 0)) <= 0:
			continue
		belt[pid] = int(belt[pid]) - 1
		match pid:
			"pot_hearth_tea":
				player.hp = mini(player.max_hp, player.hp + 4)
				player.statuses.erase("burn"); player.statuses.erase("chill")
				return {"ok": true, "potion": pid, "message": "Drank Hearth Blossom Tea (+4 HP & cleansed)!"}
			"pot_ironbark_brew":
				player.armor += 2
				return {"ok": true, "potion": pid, "message": "Drank Ironbark Guard Brew (+2 Armor)!"}
			"pot_lantern_flare":
				for sid: StringName in PlayerSkillKit.SKILL_ORDER:
					player.statuses["cd_" + String(sid)] = 0
				return {"ok": true, "potion": pid, "message": "Archive Lantern Flare reset all cooldowns!"}
			"pot_frost_vial":
				player.armor += 1; player.hp = mini(player.max_hp, player.hp + 2)
				return {"ok": true, "potion": pid, "message": "Cracked Frostglass Vial (+2 HP, +1 Armor)!"}
			"pot_oil_flask":
				player.hp = mini(player.max_hp, player.hp + 3); player.armor += 1
				return {"ok": true, "potion": pid, "message": "Alchemist Oil Flask invigorated (+3 HP, +1 Armor)!"}
			"pot_blink_tonic":
				player.hp = mini(player.max_hp, player.hp + 2)
				player.statuses["cd_skill_3"] = 0; player.statuses["cd_skill_6"] = 0
				return {"ok": true, "potion": pid, "message": "Phase-Blink Tonic (+2 HP, Vault & Swap ready)!"}
	return {"ok": false, "message": "Potion belt empty — brew potions at the Alchemist Cauldron [Z]!"}
