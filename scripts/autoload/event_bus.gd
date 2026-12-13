extends Node
## EventBus — global, logic-free signal hub (Autoload #1).
##
## Rules (see docs/07_VIBECODING_GUARDRAILS.md):
## - Views (HUD, Sprite3D rigs, modals) LISTEN here; they never call each other directly.
## - Logic autoloads (GameState, TurnManager, SaveManager, InputManager) EMIT here.
## - Signal signatures are a frozen contract: adding a signal is fine, renaming or
##   re-typing an existing one requires updating docs/03_GODOT4_ARCHITECTURE.md first.
## - This script must stay free of state and game logic.

## Emitted by TurnManager right after GameState.current_turn is incremented.
signal turn_started(turn_index: int)

## Emitted by TurnManager after the player action has been applied to GameState.
signal turn_ended(turn_index: int)

## Emitted exactly once per resolved movement/facing change (TurnManager or snapshot restore).
signal actor_moved(actor_id: StringName, from_cell: Vector2i, to_cell: Vector2i, facing: Vector2i)

## Emitted by TurnManager.set_paused(); PauseModal opens/closes from this signal only.
signal pause_toggled(is_paused: bool)

## Emitted by SaveManager after a successful atomic write of user://saves/autosave.json.
signal autosave_completed(turn_index: int, iso_time: String)

## Emitted by InputManager after InputMap has been rebuilt for a new preset.
signal input_preset_changed(preset_id: StringName)

## Emitted by GameState.cycle_dye_palette() and snapshot restore.
signal dye_palette_changed(palette_index: int, palette_id: StringName)

## Emitted by TurnManager after CombatTurnPipeline resolves a 6-step tactical turn.
signal combat_turn_resolved(report: Dictionary)

## Emitted by TacticalCursorController when Tab cycles the focused enemy telegraph.
signal tactical_target_changed(actor_id: StringName, readout_data: Dictionary)

## Emitted by GameState when inventory items or rune pouch contents change.
signal inventory_changed()

## Emitted by GameState when an item is equipped or swapped into a gear slot.
signal item_equipped(slot: StringName, item_id: String)

## Emitted by GameState when an item is dropped from inventory.
signal item_dropped(item_id: String)

## Emitted by GameState when a Resonance Rune is socketed into a T3+ item.
signal rune_socketed(item_id: String, rune_id: StringName)

## Emitted by GameState when the LIFO modal stack pushes or pops a modal.
signal modal_stack_changed(top_modal: StringName)

## Emitted by WaypointExtractor / ArchiveRiftRun when the active Rift floor changes.
signal rift_floor_changed(floor_index: int, loot_tier: int, is_waypoint: bool)

## Emitted by WaypointExtractor when run loot is banked at an Archive Waypoint.
signal waypoint_extracted(floor_index: int, banked_count: int, total_banked: int)

## Emitted by RelicArchiveManager when a relic is donated to the Guild Archive.
signal relic_donated(relic_id: StringName, item_id: String, rewards: Dictionary)

## Emitted by MasteryTracker when a mastery milestone unlocks permanent rewards.
signal mastery_milestone_unlocked(quest_id: StringName, tier_index: int, reward_data: Dictionary)

## Emitted by progression systems for HUDOverlay localized unlock toast display.
signal unlock_toast_requested(title_text: String, body_text: String, category: StringName)

## Emitted when a tactical encounter in a biome floor is cleared.
signal biome_floor_cleared(biome_id: StringName, floor_index: int)

## Emitted by GuildHallManager when a Guild Hall station is upgraded.
signal guild_station_upgraded(station_id: StringName, new_level: int)

## Emitted by GuildHallManager when a TacticalAffix is extracted and transferred.
signal affix_transferred(donor_id: String, target_id: String, affix_id: StringName)

## Emitted by SaveManager when a run finishes or is abandoned (autosave cleared, profile preserved).
signal run_finished_or_abandoned(completed: bool)

## Emitted by TurnManager when GameState.current_mode transitions between exploration and combat.
signal game_mode_changed(new_mode: int)

## Emitted by TransmogProfile / WardrobeModal when active cosmetic preset or dye changes.
signal transmog_changed(showcase: Dictionary)

## Emitted by DailyRunSession when a Daily Seeded Run finishes (VICTORY / DEFEATED / RETIRED).
signal daily_run_completed(summary: Dictionary)

## Emitted by AsyncVisitorController when Hideout Visit Mode starts or ends.
signal hideout_visit_changed(is_visiting: bool, share_code: String)

## Emitted by AsyncVisitorController when a Cozy Commendation succeeds.
signal hideout_commendation_sent(share_code: String, emote_tag: String, count: int)

## Emitted by GameSettings when player settings (e.g. screen shake, audio) change.
signal settings_changed(settings: Dictionary)

## Emitted when master audio mute state changes (P4-T3).
signal mute_toggled(is_muted: bool)

## Emitted when UI or gameplay requests a named SFX clip via AudioDirector (P4-T3).
signal sfx_requested(sfx_id: StringName)

## Emitted when Archive Resonance Prestige Heat level changes (P4-T4).
signal prestige_heat_changed(heat_level: int, tier_data: Dictionary)
