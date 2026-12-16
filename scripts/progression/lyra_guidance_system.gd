class_name LyraGuidanceSystem
extends RefCounted
## LyraGuidanceSystem — Dynamic state-aware progression advisor for Lyra the Archivist (v4.8.0).

const MILESTONE_ORDER: Array[String] = [
	"wood_workbench",
	"stone_furnace",
	"copper_pick",
	"iron_anvil",
	"npc_housing",
	"boss_briar_stag",
	"iron_pick",
	"boss_tide_automaton",
	"gold_pick",
	"boss_frost_archon",
	"boss_ember_titan",
	"boss_astral_wyrm",
]


static func get_next_hint(inv: InventoryComponent, state: ProgressionState, housed_count: int = 1) -> Dictionary:
	if inv == null or state == null:
		return {"step": "explore", "title": "Explore Mossy Guildlands", "hint": "Gather Wood, Stone, and Copper Ore around spawn."}
	var has_copper_pick: bool = _has_any(inv, ["tool_copper_pick", "tool_iron_pick", "tool_gold_pick", "tool_crystal_pick", "tool_astral_pick"])
	var has_iron_pick: bool = _has_any(inv, ["tool_iron_pick", "tool_gold_pick", "tool_crystal_pick", "tool_astral_pick"])
	var has_gold_pick: bool = _has_any(inv, ["tool_gold_pick", "tool_crystal_pick", "tool_astral_pick"])
	var has_crystal_pick: bool = _has_any(inv, ["tool_crystal_pick", "tool_astral_pick"])
	if not has_copper_pick:
		if inv.count_item("bar_copper") < 5 and inv.count_item("ore_copper") < 12:
			return {
				"step": "copper_ore",
				"title": "Mine Copper & Craft a Furnace",
				"hint": "Chop Oak trees for Wood, mine Stone (16) + Copper Ore (15) near spawn, and craft a Stone Furnace at your Workbench [I]."
			}
		return {
			"step": "copper_pick",
			"title": "Smelt Copper Bars & Forge Copper Pickaxe",
			"hint": "Stand near a Stone Furnace to smelt Copper Bars, then forge a Copper Pickaxe (Power 28) at your Workbench — it unlocks Iron Ore!"
		}
	if not state.has_defeated_boss("boss_briar_stag"):
		if housed_count < 2:
			return {
				"step": "npc_housing",
				"title": "Build a Guild Room & Hunt Ruined Vaults",
				"hint": "Enclose a 12+ tile room with walls, floor, torch & workbench, then press [H] inside to invite Blacksmith Bram! Also scout Surface Ruined Vaults for Relics."
			}
		return {
			"step": "boss_briar_stag",
			"title": "Challenge the Briar Stag Sovereign",
			"hint": "Use the Briar Idol from your starter chest (or craft one) in Mossy Guildlands. Cook a Delver's Stew or Vanguard Feast first for 5-min buffs!"
		}
	if not has_iron_pick:
		return {
			"step": "iron_pick",
			"title": "Descend to Mine F5 & Forge Iron Pickaxe",
			"hint": "Mine Iron Ore in the Sunken Aqueduct (Ring 2) or Mine Floors F1-F5, smelt Iron Bars, build an Iron Anvil, and forge an Iron Pickaxe (Power 48)."
		}
	if not state.has_defeated_boss("boss_tide_automaton"):
		return {
			"step": "boss_tide_automaton",
			"title": "Defeat the Sunken Tide Automaton",
			"hint": "Craft Iron Armor & Tide Core, then summon the Sunken Tide Automaton in Ring 2 (Sunken Aqueduct) to unlock Mine Elevator F10!"
		}
	if not has_gold_pick:
		return {
			"step": "gold_pick",
			"title": "Mine Gold Ore in Frostglass Hollow",
			"hint": "Push into Ring 3 (Frostglass Hollow) or Mine F11-F15 for Gold Ore, smelt Gold Bars, and forge a Gold Pickaxe (Power 68)."
		}
	if not state.has_defeated_boss("boss_frost_archon"):
		return {
			"step": "boss_frost_archon",
			"title": "Vanquish the Frostglass Archon",
			"hint": "Prepare Frostglass gear + Starlight Broth and summon the Frostglass Archon to unlock Mine Elevator F15 and Crystal mining!"
		}
	if not has_crystal_pick:
		return {
			"step": "crystal_pick",
			"title": "Forge a Crystal Pickaxe",
			"hint": "Harvest Crystal Shards in Frostglass Hollow / Mine F15 and forge a Crystal Pickaxe (Power 90) to break Obsidian in Ember Caldera."
		}
	if not state.has_defeated_boss("boss_ember_titan"):
		return {
			"step": "boss_ember_titan",
			"title": "Slay the Ember Basalt Titan",
			"hint": "Venture to Ring 4 (Ember Caldera) or Mine F16-F20 and defeat the Ember Basalt Titan to trigger Eclipse Awakening and unseal Abyssal Mines F21-F30!"
		}
	if not state.has_defeated_boss("boss_astral_wyrm"):
		return {
			"step": "boss_astral_wyrm",
			"title": "Conquer the Astral Archive Wyrm",
			"hint": "Eclipse Awakening is active! Delve into Abyssal Mines F21-F30 for Astral Bars, infuse your gear, and face the Astral Archive Wyrm."
		}
	return {
		"step": "complete",
		"title": "Master of the Archive",
		"hint": "All 5 Archive Core sockets are lit! Complete remaining Archive Bundles [J], clear Challenge Shrines, and collect all Exploration Relics."
	}


static func _has_any(inv: InventoryComponent, ids: Array[String]) -> bool:
	for iid: String in ids:
		if inv.count_item(iid) > 0:
			return true
	return false
