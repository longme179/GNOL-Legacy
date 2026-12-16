class_name Ring2VerticalSlice
extends Node2D
## Ring2VerticalSlice — Stage C: 3-Minute Vertical Slice ("The Ring-2 Breach") showcase & playtest harness (v4.7.0).
## Spawns a pre-seeded Ring-2 Iron/Aqueduct breach with a 2x2 Bulk Ore Boulder, Powered Drills, 4-Dir Conveyors,
## a Core Conduit, a Linked Stratum Vault, and a pre-equipped Tier-2 Explorer ready to test all 5 Bridges in 3 minutes!

var world: SandboxWorld = null


func _ready() -> void:
	world = SandboxWorld.new()
	add_child(world)
	call_deferred("_setup_ring2_breach")


func _setup_ring2_breach() -> void:
	if world == null or world.player == null or world.chunk_mgr == null:
		return
	var inv: InventoryComponent = world.player.inventory
	inv.add_item("tool_iron_pick", 1)
	inv.add_item("wpn_iron_halberd", 1)
	inv.add_item("place_powered_drill", 4)
	inv.add_item("place_conveyor", 12)
	inv.add_item("place_core_conduit", 2)
	inv.add_item("item_infusion_core", 3)
	inv.add_item("item_fracture_detonator", 1)
	inv.add_item("off_flare_lantern", 1)
	world.prog_hub.state.record_boss_kill("boss_briar_stag", "Briar Stag Sovereign")
	# Place a live 2x2 Iron Boulder + Drill + Conveyor Line -> Core Conduit right next to player
	world.boulders.register_boulder(0, Vector2i(4, 1), "ore_iron", 1800)
	world.chunk_mgr.set_tile_at(&"object", Vector2i(3, 1), 15)
	world.drills.register_drill(0, Vector2i(3, 1))
	world.conveyors.place_conveyor(0, Vector2i(2, 1), 2)
	world.conveyors.place_conveyor(0, Vector2i(1, 1), 2)
	world.conveyors.place_core_conduit(0, Vector2i(0, 1))
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"toast_requested", "Ring-2 Breach Vertical Slice Ready! Test Drills, Conveyors, Heavy Charge & Infusion!", UIThemeV4.TEXT_TITLE)
