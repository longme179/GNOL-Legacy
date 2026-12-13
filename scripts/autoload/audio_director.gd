extends Node
## AudioDirector — Cozy Office Audio, Web autoplay unlock, EventBus SFX & <1 frame M Mute (Autoload #8).

const BGM_DEFAULT_DB: float = -8.0
const BGM_PAUSED_DB: float = -14.0
const SFX_DEFAULT_DB: float = -2.0
const SFX_POOL_SIZE: int = 4
const PITCH_RNG_SEED: int = 0x50345433
const PILLAR_EVENTS: Array[String] = ["displacement_pillar_slam", "displacement_pillar_toppled", "pillar_crush", "pillar_topple_stopped"]
const HIT_EVENTS: Array[String] = ["player_skill_hit", "intent_hit", "reactive_counter", "displacement_wall_slam", "displacement_unit_collision", "lightning_hit", "lightning_arc", "oil_ignited", "firestorm_spread", "mortar_hit", "rune_triggered"]

var _muted: bool = false
var _unlocked: bool = false
var _bgm_enabled: bool = true
var _bgm_volume: float = 1.0
var _sfx_volume: float = 1.0
var _sfx_bank: Dictionary = {}
var _bgm_player: AudioStreamPlayer = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _last_sfx_id: StringName = &""
var _pitch_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pitch_rng.seed = PITCH_RNG_SEED
	_ensure_buses()
	_sfx_bank = AudioSynth.build_sfx_bank()
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.bus = &"BGM"
	_bgm_player.stream = AudioSynth.build_lofi_bgm()
	add_child(_bgm_player)
	for i: int in range(SFX_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SFXPlayer_%d" % i
		player.bus = &"SFX"
		add_child(player)
		_sfx_players.append(player)
	sync_from_settings()
	_connect_event_bus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ek: InputEventKey = event as InputEventKey
		if ek.pressed and not ek.echo:
			unlock_audio_from_input()
	var vp: Viewport = get_viewport()
	var focused: Control = vp.gui_get_focus_owner() if vp != null else null
	if focused is LineEdit or focused is TextEdit:
		return
	if event.is_action_pressed(&"action_toggle_mute", false):
		toggle_mute()
		if vp != null:
			vp.set_input_as_handled()
		return
	if not GameState.is_paused() and GameState.has_open_modals() and GameState.get_top_modal() != &"archive_codex":
		if event.is_action_pressed(&"ui_tab_prev", false) or event.is_action_pressed(&"ui_tab_next", false):
			play_sfx(&"page_flip")


func is_muted() -> bool: return _muted
func is_unlocked() -> bool: return _unlocked
func is_bgm_playing() -> bool: return _bgm_player != null and _bgm_player.playing
func get_last_sfx_id() -> StringName: return _last_sfx_id
func get_sfx_pool() -> Array[AudioStreamPlayer]: return _sfx_players
func set_bgm_playing(enabled: bool) -> void: _bgm_enabled = enabled; _sync_bgm_playback()
func unlock_audio_from_input() -> void: _unlocked = true; _sync_bgm_playback()

func set_muted(muted: bool, persist: bool = true) -> void:
	_apply_mute_state(muted)
	GameSettings.set_muted(GameState, muted, SaveManager if persist else null, EventBus)

func toggle_mute() -> bool:
	set_muted(not _muted, true)
	return _muted

func sync_from_settings() -> void:
	_bgm_volume = GameSettings.get_bgm_volume(GameState)
	_sfx_volume = GameSettings.get_sfx_volume(GameState)
	_apply_bus_volumes(GameState.is_paused())
	_apply_mute_state(GameSettings.is_muted(GameState))
	EventBus.mute_toggled.emit(_muted)

func play_sfx(sfx_id: StringName) -> void:
	if _muted or not _sfx_bank.has(sfx_id) or _sfx_players.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = _sfx_bank[sfx_id] as AudioStream
	var vary: bool = sfx_id == &"step_stone" or sfx_id == &"step_water" or sfx_id == &"combat_hit"
	player.pitch_scale = _pitch_rng.randf_range(0.96, 1.04) if vary else 1.0
	player.play()
	_last_sfx_id = sfx_id

func _apply_mute_state(muted: bool) -> void:
	_muted = muted
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	if master_idx >= 0: AudioServer.set_bus_mute(master_idx, muted)
	_sync_bgm_playback()


func _apply_bus_volumes(is_paused: bool) -> void:
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	if bgm_idx >= 0:
		var base_bgm: float = BGM_PAUSED_DB if is_paused else BGM_DEFAULT_DB
		AudioServer.set_bus_mute(bgm_idx, _bgm_volume <= 0.001)
		AudioServer.set_bus_volume_db(bgm_idx, base_bgm + linear_to_db(maxf(_bgm_volume, 0.0001)))
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, _sfx_volume <= 0.001)
		AudioServer.set_bus_volume_db(sfx_idx, SFX_DEFAULT_DB + linear_to_db(maxf(_sfx_volume, 0.0001)))

func _sync_bgm_playback() -> void:
	if _bgm_player == null: return
	var should_play: bool = _unlocked and _bgm_enabled and not _muted
	if should_play and not _bgm_player.playing: _bgm_player.play()
	elif not should_play and _bgm_player.playing: _bgm_player.stop()

func _ensure_buses() -> void:
	for pair: Array in [[&"BGM", BGM_DEFAULT_DB], [&"SFX", SFX_DEFAULT_DB]]:
		var bname: StringName = pair[0] as StringName
		if AudioServer.get_bus_index(bname) == -1:
			var idx: int = AudioServer.get_bus_count()
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, String(bname))
			AudioServer.set_bus_send(idx, &"Master")
			AudioServer.set_bus_volume_db(idx, float(pair[1]))


func _connect_event_bus() -> void:
	EventBus.actor_moved.connect(_on_actor_moved)
	EventBus.combat_turn_resolved.connect(_on_combat_turn_resolved)
	EventBus.pause_toggled.connect(_on_pause_toggled)
	EventBus.modal_stack_changed.connect(_on_modal_stack_changed)
	EventBus.relic_donated.connect(_on_chime_event)
	EventBus.mastery_milestone_unlocked.connect(_on_chime_event)
	EventBus.item_equipped.connect(_on_confirm_event)
	EventBus.rune_socketed.connect(_on_confirm_event)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.sfx_requested.connect(_on_sfx_requested)


func _on_actor_moved(_actor_id: StringName, from_cell: Vector2i, to_cell: Vector2i, _facing: Vector2i) -> void:
	if from_cell == to_cell:
		return
	if TurnManager.active_pipeline != null and TurnManager.active_pipeline.grid != null:
		var tile: TileState = TurnManager.active_pipeline.grid.get_tile(to_cell)
		play_sfx(&"step_water" if _is_water_tile(tile) else &"step_stone")
		return
	var streamer: ChunkStreamer3D = _find_scene_node("ChunkStreamer3D") as ChunkStreamer3D
	if streamer != null:
		var otile: TileState = streamer.get_tile_at_world_cell(to_cell)
		play_sfx(&"step_water" if _is_water_tile(otile) else &"step_stone")
		return
	if _find_scene_node("PlayerActor") is GridActorController:
		var kind: GridActorController.TileKind = GridActorController.classify_arena_cell(to_cell)
		play_sfx(&"step_water" if kind == GridActorController.TileKind.SHALLOW_WATER else &"step_stone")
		return
	play_sfx(&"step_stone")


func _is_water_tile(tile: TileState) -> bool:
	return tile != null and (tile.base_terrain == &"shallow_water" or tile.base_terrain == &"deep_water" or tile.surface_state == &"water")


func _find_scene_node(node_name: String) -> Node:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		var direct: Node = tree.current_scene.get_node_or_null(node_name)
		if direct != null:
			return direct
	if tree.root != null:
		for child: Node in tree.root.get_children():
			var found: Node = child.get_node_or_null(node_name)
			if found != null:
				return found
	return null


func _on_combat_turn_resolved(report: Dictionary) -> void:
	var events_var: Variant = report.get("events", [])
	if not (events_var is Array):
		return
	var has_pillar: bool = false
	var has_hit: bool = false
	for ev: Variant in (events_var as Array):
		if not (ev is Dictionary):
			continue
		var ev_type: String = str((ev as Dictionary).get("type", ""))
		if PILLAR_EVENTS.has(ev_type):
			has_pillar = true
		elif HIT_EVENTS.has(ev_type):
			has_hit = true
	if has_pillar:
		play_sfx(&"pillar_collapse")
	if has_hit:
		play_sfx(&"combat_hit")


func _on_pause_toggled(is_paused: bool) -> void:
	_apply_bus_volumes(is_paused)
	if _unlocked: play_sfx(&"ui_confirm")

func _on_modal_stack_changed(top_modal: StringName) -> void:
	if _unlocked and top_modal != &"": play_sfx(&"page_flip" if top_modal == &"archive_codex" else &"ui_confirm")

func _on_chime_event(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: play_sfx(&"ui_chime")
func _on_confirm_event(_a: Variant = null, _b: Variant = null) -> void:
	if _unlocked: play_sfx(&"ui_confirm")
func _on_sfx_requested(sfx_id: StringName) -> void: play_sfx(sfx_id)

func _on_settings_changed(_settings: Dictionary) -> void:
	_bgm_volume = GameSettings.get_bgm_volume(GameState)
	_sfx_volume = GameSettings.get_sfx_volume(GameState)
	_apply_bus_volumes(GameState.is_paused())
	var next_muted: bool = GameSettings.is_muted(GameState)
	if next_muted != _muted:
		_apply_mute_state(next_muted)
		EventBus.mute_toggled.emit(_muted)
