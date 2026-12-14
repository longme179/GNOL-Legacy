class_name UiTextFormatter
extends RefCounted
## UiTextFormatter — humanizes internal IDs, unlock sources, conditions & timestamps for player-facing UI (v3.2).

const PREFIXES: Array[String] = [
	"cosmetic_body_", "cosmetic_hair_", "cosmetic_hat_", "cosmetic_armor_",
	"cosmetic_cloak_", "cosmetic_weapon_", "cosmetic_aura_", "cosmetic_pet_",
	"cosmetic_frame_", "furn_", "mat_", "pot_", "acc_", "sum_", "fish_", "herb_",
	"seed_", "relic_", "item_", "boss_", "enemy_",
]

const SPECIAL_LABELS: Dictionary = {
	"no_damage_clear": "Flawless Clear (No Damage)",
	"wall_slam_kill": "Wall Slam KO",
	"pit_drop_kill": "Chasm Pit KO",
	"chain_reaction_kill": "Elemental Chain KO",
	"DAILY_SEED_COMPLETION": "Complete a Daily Archive Run",
	"DEFAULT_STARTER": "Starter Unlock",
	"BOSS_DROP": "Biome Boss Drop",
	"ARCHIVE_MASTERY": "Archive Mastery Milestone",
	"HIDEOUT_FAME": "Hideout Fame Milestone",
	"RIFT_DEPTH": "Archive Rift Depth Milestone",
	"cosmetic_body_base": "Archivist Base Tunic",
	"cosmetic_armor_guild": "Guild Archivist Armor",
	"cosmetic_hat_base": "Guild Archivist Cap",
	"frame_twilight_crown": "Twilight Crown Frame",
}


static func humanize_id(raw: String) -> String:
	var s: String = raw.strip_edges()
	if s.is_empty():
		return ""
	if SPECIAL_LABELS.has(s):
		return str(SPECIAL_LABELS[s])
	var lower: String = s.to_lower()
	for p: String in PREFIXES:
		if lower.begins_with(p):
			s = s.substr(p.length())
			break
	return s.replace("_", " ").capitalize()


static func format_save_label(turn_num: int, raw_time: String) -> String:
	var clean_t: String = raw_time.strip_edges()
	if clean_t.contains("T") and clean_t.length() >= 16:
		return "Turn %d · %s" % [turn_num, clean_t.substr(11, 5)]
	if turn_num > 0:
		return "Saved · Turn %d" % turn_num
	return "Auto-Save Ready"


static func make_modal_backdrop(parent: CanvasLayer, name_str: String = "DimBackdrop") -> ColorRect:
	var bg: ColorRect = ColorRect.new()
	bg.name = name_str
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.06, 0.72)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	parent.add_child(bg)
	return bg
