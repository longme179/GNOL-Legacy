extends SceneTree
## Headless verification suite for P4-T2: Biome Lighting, WebGL2 Shaders, VFX Pool, <150 Draw Calls & Micro-Shake.

var _failures: PackedStringArray = PackedStringArray()
var _assertions: int = 0
var _ran: bool = false

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	_clean_meta()
	_test_shaders_compile_and_compat()
	_test_biome_and_hideout_lighting()
	_test_settings_persistence_and_camera_shake()
	_test_worst_case_8_enemy_draw_call_budget()
	_clean_meta()
	_assert(_assertions >= 45, "Expected >= 45 assertions, got %d" % _assertions)
	if _failures.is_empty():
		print("[PASS] test_p4_t2_lighting_vfx_budget.gd: %d assertions passed." % _assertions)
		quit(0)
	else:
		for msg: String in _failures:
			push_error("[FAIL] " + msg)
		quit(1)
	return true

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_assertions += 1
	else:
		_failures.append(msg)

func _clean_meta() -> void:
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("delete_run_snapshot")
		sm.call("delete_meta_progression")

func _test_shaders_compile_and_compat() -> void:
	for path: String in ["res://assets/shaders/water_ripple_compat.gdshader", "res://assets/shaders/paper_doll_dye.gdshader"]:
		var sh: Shader = load(path) as Shader
		_assert(sh != null, "Shader resource loads: " + path)
		if sh != null:
			var uniforms: Array = sh.get_shader_uniform_list()
			_assert(not uniforms.is_empty(), "Shader compiles with uniforms: " + path)
			if path.ends_with("water_ripple_compat.gdshader"):
				var names: PackedStringArray = PackedStringArray()
				for u: Variant in uniforms:
					if u is Dictionary:
						names.append(str((u as Dictionary).get("name", "")))
				for req: String in ["albedo_texture", "tint_color", "ripple_speed", "ripple_amp", "texel_grid", "shock_pulse"]:
					_assert(names.has(req), "water_ripple_compat.gdshader exposes uniform " + req)
				var code: String = sh.code
				_assert(not code.contains("ALPHA") and not code.contains("hint_depth_texture") and not code.contains("hint_screen_texture") and not code.contains("discard"), "water_ripple_compat.gdshader stays opaque & WebGL2-safe")

func _test_biome_and_hideout_lighting() -> void:
	var reg: ResourceRegistry = ResourceRegistry.new()
	_assert(reg.load_all(), "ResourceRegistry loads biomes.json")
	var dummy: Node3D = Node3D.new()
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = Environment.new()
	var dl: DirectionalLight3D = DirectionalLight3D.new()
	dl.name = "DirectionalLight3D"
	dl.shadow_enabled = true
	var fl: OmniLight3D = OmniLight3D.new()
	fl.name = "HearthFillLight"
	dummy.add_child(we); dummy.add_child(dl); dummy.add_child(fl)
	root.add_child(dummy)
	var motes: CozyDustMotes = BiomeLightingDirector.ensure_dust_motes(dummy)
	_assert(motes != null and dummy.get_node_or_null("CozyDustMotes") != null, "BiomeLightingDirector attaches single CozyDustMotes")
	_assert(BiomeLightingDirector.ensure_dust_motes(dummy) == motes, "ensure_dust_motes is idempotent")
	for preset: StringName in [&"mossy_guildlands", &"sunken_aqueducts", &"ember_basalt_ruins", &"frostglass_conservatory", &"guild_library", &"arena_tactical", &"dawn", &"day", &"dusk", &"night"]:
		BiomeLightingDirector.apply_preset(dummy, preset, reg)
		var env: Environment = we.environment
		_assert(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC, "Preset %s uses TONE_MAPPER_FILMIC (not AGX)" % String(preset))
		_assert(not env.ssao_enabled and not env.ssil_enabled and not env.sdfgi_enabled and not env.ssr_enabled and not env.volumetric_fog_enabled and not env.fog_enabled, "Preset %s disables Forward+-only Environment FX" % String(preset))
		_assert(dl.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL and not fl.shadow_enabled, "Preset %s enforces SHADOW_ORTHOGONAL & unshadowed fill light" % String(preset))
	BiomeLightingDirector.apply_palette_dict(we, dl, fl, {"background_color": "BAD_HEX", "ambient_color": "NOPE", "directional_color": "???", "fill_color": "", "tint_color": "INVALID"}, motes)
	_assert(we.environment.background_color.is_equal_approx(Color("#1C1A26")) and dl.light_color.is_equal_approx(Color("#FFECC9")), "apply_palette_dict falls back cleanly on malformed hex")
	dummy.queue_free()
	for sc_path: String in ["res://scenes/main/overworld_expedition.tscn", "res://scenes/main/archive_rift_run.tscn", "res://scenes/main/personal_hideout.tscn", "res://scenes/main/hall_of_fame_gallery.tscn"]:
		var inst: Node3D = (load(sc_path) as PackedScene).instantiate() as Node3D
		root.add_child(inst)
		var sc_dl: DirectionalLight3D = inst.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
		var sc_we: WorldEnvironment = inst.get_node_or_null("WorldEnvironment") as WorldEnvironment
		_assert(sc_dl != null and sc_dl.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, sc_path + " uses SHADOW_ORTHOGONAL")
		_assert(sc_we != null and sc_we.environment.tonemap_mode == Environment.TONE_MAPPER_FILMIC, sc_path + " uses FILMIC tonemapper")
		_assert(inst.get_node_or_null("CozyDustMotes") != null, sc_path + " attaches CozyDustMotes")
		if sc_path.ends_with("overworld_expedition.tscn"):
			var streamer: ChunkStreamer3D = inst.get_node_or_null("ChunkStreamer3D") as ChunkStreamer3D
			_assert(streamer != null and streamer._get_material(&"shallow_water") is ShaderMaterial, "ChunkStreamer3D uses water_ripple_compat ShaderMaterial")
		inst.queue_free()

func _test_settings_persistence_and_camera_shake() -> void:
	var gs: Node = root.get_node("GameState")
	var sm: Node = root.get_node("SaveManager")
	var tm: Node = root.get_node("TurnManager")
	var bus: Node = root.get_node("EventBus")
	_assert(GameSettings.is_screen_shake_enabled(gs), "Default screen_shake_enabled is true")
	var rig: HD2DCameraRig = HD2DCameraRig.new()
	root.add_child(rig)
	var pm_script: GDScript = load("res://scripts/ui/pause_modal.gd") as GDScript
	var pm: CanvasLayer = pm_script.new() as CanvasLayer
	root.add_child(pm)
	tm.call("set_paused", true)
	var shake_btn: Button = pm.call("get_shake_toggle_button") as Button
	_assert(shake_btn != null and shake_btn.text.contains("ON"), "PauseModal shows Screen Shake: ON initially")
	shake_btn.emit_signal("pressed")
	_assert(not GameSettings.is_screen_shake_enabled(gs) and shake_btn.text.contains("OFF"), "PauseModal toggle disables screen shake & updates button label")
	_assert(not rig.shake_enabled, "HD2DCameraRig receives EventBus.settings_changed and disables shake")
	gs.set("meta_progression", {})
	sm.call("load_meta_progression")
	_assert(not GameSettings.is_screen_shake_enabled(gs), "SaveManager profile_meta.json persists screen_shake_enabled=false across reload")
	shake_btn.emit_signal("pressed")
	_assert(GameSettings.is_screen_shake_enabled(gs) and rig.shake_enabled, "Toggling back ON re-enables rig shake")
	tm.call("set_paused", false)
	rig.add_trauma(0.45)
	_assert(is_equal_approx(rig.get_trauma(), 0.45), "add_trauma accumulates bounded trauma")
	rig.step_shake(0.016)
	_assert(rig.get_camera().position != rig.camera_offset, "Active trauma offsets Camera3D position")
	Engine.time_scale = 0.05
	var t_before: float = rig.get_trauma()
	rig.step_shake(0.01)
	Engine.time_scale = 1.0
	_assert(rig.get_trauma() < t_before, "Trauma decays using real unscaled time during hit-stop time_scale=0.05")
	for _i: int in range(30):
		rig.step_shake(0.05)
	_assert(rig.get_trauma() == 0.0 and rig.get_camera().position.is_equal_approx(rig.camera_offset), "Trauma decays cleanly to 0 and snaps camera to rest")
	bus.emit_signal("combat_turn_resolved", {"events": [{"type": "displacement_wall_slam"}, {"type": "lightning_hit"}]})
	_assert(rig.get_trauma() > 0.35, "combat_turn_resolved slam + lightning events trigger micro-shake")
	rig.set_shake_enabled(false)
	_assert(rig.get_trauma() == 0.0 and rig.get_camera().position.is_equal_approx(rig.camera_offset), "Disabling shake clears trauma & snaps camera to rest immediately")
	pm.queue_free()
	rig.queue_free()
	for bad_val: Variant in [null, [], {}]:
		var parsed: Dictionary = MetaProgressionState.deserialize_meta({"schema_version": 1, "settings": {"screen_shake_enabled": bad_val}})
		_assert(GameSettings.is_screen_shake_enabled(parsed), "Corrupt settings.screen_shake_enabled defaults true without error")
	gs.set("meta_progression", {})
	var emitted: Array[Dictionary] = []
	var cb_emit: Callable = func(s: Dictionary) -> void: emitted.append(s)
	bus.connect("settings_changed", cb_emit)
	_assert(not GameSettings.set_screen_shake_enabled(gs, false, sm, bus), "set_screen_shake_enabled returns false on empty meta_progression")
	bus.disconnect("settings_changed", cb_emit)
	_assert(not GameSettings.is_screen_shake_enabled(gs) and emitted.size() == 1 and not bool(emitted[0].get("screen_shake_enabled", true)), "Empty meta_progression mutates, emits settings_changed & persists")
	sm.call("load_meta_progression")
	_assert(not GameSettings.is_screen_shake_enabled(gs), "Persisted false survives load_meta_progression after empty-dict set")
	GameSettings.set_screen_shake_enabled(gs, true, sm, bus)

func _test_worst_case_8_enemy_draw_call_budget() -> void:
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	var arena: Phase1CombatArena = (load("res://scenes/main/phase1_combat_arena.tscn") as PackedScene).instantiate() as Phase1CombatArena
	root.add_child(arena)
	arena.reset_battle("GNOL-P4T2-BUDGET")

	var grid: TacticalGrid = ArenaWaveBuilder.build_arena_grid()
	for x: int in range(3, 8):
		grid.set_base_terrain(Vector2i(x, 6), &"shallow_water")
	var actors: Dictionary = {}
	var player: CombatActorState = CombatActorState.new(&"player", &"player", Vector2i(2, 6), 14, &"normal", PackedStringArray(["PLAYER"]))
	actors[&"player"] = player
	grid.set_occupant(player.cell, &"player")
	var e_types: Array[String] = ["enemy_ruin_beetle", "enemy_conduit_wisp", "enemy_tether_hooker", "enemy_mortar_sentinel", "enemy_rune_cantor", "enemy_archive_golem", "enemy_ruin_beetle", "enemy_conduit_wisp"]
	var e_cells: Array[Vector2i] = [Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6), Vector2i(8, 3), Vector2i(7, 4), Vector2i(9, 2), Vector2i(8, 8)]
	for i: int in range(8):
		var aid: StringName = StringName("e_%d" % i)
		var edef: Dictionary = reg.enemies_by_id.get(e_types[i], {}) as Dictionary
		var ea: CombatActorState = CombatActorState.new(aid, &"enemy", e_cells[i], int(edef.get("max_hp", 4)), &"normal", PackedStringArray([e_types[i]]))
		ea.facing = GridCoords.DIR_WEST
		ea.initiative_rank = i + 1
		actors[aid] = ea
		grid.set_occupant(e_cells[i], aid)

	var pipe: CombatTurnPipeline = CombatTurnPipeline.new(grid, actors, DeterministicRNG.new("GNOL-8ENEMY-BUDGET"), reg.enemies_by_id)
	pipe.plan_initial_intents()
	var tiles_root: Node3D = arena.get_node("ArenaTiles") as Node3D
	var actors_root: Node3D = arena.get_node("ArenaActors") as Node3D
	var player_actor: Node3D = arena.get_node("PlayerActor") as Node3D
	var telegraph: TelegraphOverlay3D = arena.get_node("TelegraphOverlay3D") as TelegraphOverlay3D
	var enemy_scene: PackedScene = load("res://scenes/actors/enemy_actor.tscn") as PackedScene
	var enemy_nodes: Dictionary = {}
	var tex_cache: Dictionary = {}
	var mat_cache: Dictionary = {}
	ArenaSessionBridge.sync_visuals(pipe, tiles_root, actors_root, player_actor, enemy_scene, reg.enemies_by_id, enemy_nodes, tex_cache, mat_cache, telegraph, null, null, null, false)

	var report: Dictionary = pipe.execute_turn(1, PlayerSkillKit.build_pipeline_action(&"skill_2", Vector2i(4, 6)))
	var vfx_pool: CombatVfxPool = arena.get_node_or_null("CombatVfxPool") as CombatVfxPool
	_assert(vfx_pool != null and vfx_pool.get_pool_size() == 4, "CombatVfxPool pre-warms exactly 4 pooled ElementalBurstVfx nodes")
	var bursts_fired: int = vfx_pool.play_turn_report(report, tiles_root)
	_assert(bursts_fired >= 1 and bursts_fired <= 4, "FLOOD_LIGHTNING chain triggers <= 4 pooled bursts (got %d)" % bursts_fired)

	var water_mm: MultiMeshInstance3D = tiles_root.get_node_or_null("Floor_shallow_water") as MultiMeshInstance3D
	_assert(water_mm != null and water_mm.material_override is ShaderMaterial, "ArenaTiles Floor_shallow_water uses batched MultiMeshInstance3D + ShaderMaterial")
	if water_mm != null and water_mm.material_override is ShaderMaterial:
		_assert(float((water_mm.material_override as ShaderMaterial).get_shader_parameter("shock_pulse")) > 0.5, "FLOOD_LIGHTNING pulses water shock_pulse uniform")

	var non_mm_tiles: int = 0
	for c: Node in tiles_root.get_children():
		if not (c is MultiMeshInstance3D):
			non_mm_tiles += 1
	_assert(non_mm_tiles == 0, "ArenaTiles uses 100%% MultiMeshInstance3D batching (non-MM=%d)" % non_mm_tiles)
	var tel_mm: int = 0
	for tc: Node in telegraph.get_children():
		if tc is MultiMeshInstance3D:
			tel_mm += 1
	_assert(tel_mm >= 1 and tel_mm <= 3, "TelegraphOverlay3D uses <= 3 MultiMeshInstance3D batches (got %d)" % tel_mm)

	var draw_calls: int = _estimate_gl_compat_draw_calls(arena)
	_assert(draw_calls < 150, "Worst-case 8-enemy + FLOOD_LIGHTNING + 3D shadows + VFX draw calls < 150 (computed=%d)" % draw_calls)
	print("INFO [P4-T2 Budget] Worst-case 8-enemy + BFS + ortho shadows + VFX draw calls = %d (< 150)" % draw_calls)
	grid.set_base_terrain(Vector2i(2, 2), &"deep_water")
	ArenaWaveBuilder.sync_grid_visuals(tiles_root, grid, tex_cache, mat_cache)
	vfx_pool.pulse_water_shock(tiles_root)
	var deep_mm: MultiMeshInstance3D = tiles_root.get_node_or_null("Floor_deep_water") as MultiMeshInstance3D
	var shallow_mm2: MultiMeshInstance3D = tiles_root.get_node_or_null("Floor_shallow_water") as MultiMeshInstance3D
	_assert(shallow_mm2 != null and deep_mm != null and shallow_mm2.material_override is ShaderMaterial and deep_mm.material_override is ShaderMaterial and shallow_mm2.material_override != deep_mm.material_override, "Dual shallow_water + deep_water use distinct ShaderMaterials")
	_assert(float((shallow_mm2.material_override as ShaderMaterial).get_shader_parameter("shock_pulse")) > 0.5 and float((deep_mm.material_override as ShaderMaterial).get_shader_parameter("shock_pulse")) > 0.5, "pulse_water_shock sets shock_pulse on both shallow and deep water")
	arena.queue_free()

func _estimate_gl_compat_draw_calls(scene_root: Node3D) -> int:
	var dir_light: DirectionalLight3D = scene_root.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	var shadow_splits: int = 0
	if dir_light != null and dir_light.shadow_enabled:
		shadow_splits = 1 if dir_light.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL else (2 if dir_light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS else 4)
	var total: int = 20 # Conservative CanvasLayer 2D HUD budget
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back() as Node
		for ch: Node in n.get_children():
			stack.append(ch)
		if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
			continue
		if n is GeometryInstance3D:
			var g: GeometryInstance3D = n as GeometryInstance3D
			var add_cost: int = 1
			if n is CPUParticles3D and not (n as CPUParticles3D).emitting:
				add_cost = 0
			total += add_cost
			if add_cost > 0 and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				total += shadow_splits
		elif n is SpriteBase3D or n is Label3D:
			total += 1
			if n is GeometryInstance3D and (n as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				total += shadow_splits
	return total
