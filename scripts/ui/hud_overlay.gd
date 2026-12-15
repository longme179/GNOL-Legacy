class_name HUDOverlay
extends CanvasLayer
## HUDOverlay — Day-1 localized, zero-mouse Cozy Fantasy HUD overlay.
##
## Displays turn counter, grid cell + facing, standing tile name, active keyboard preset,
## active Paper-Doll dye palette, atomic auto-save status, and keyboard control hints.
## 100% of visible strings resolve through TranslationHelper.t().

var _lbl_title: Label = null
var _lbl_mode: Label = null
var _lbl_turn: Label = null
var _lbl_grid_pos: Label = null
var _lbl_tile: Label = null
var _lbl_preset: Label = null
var _lbl_dye: Label = null
var _lbl_autosave: Label = null
var _lbl_mute: Label = null
var _lbl_hint: Label = null
var _bottom_card: PanelContainer = null
var _autosave_fade_timer: float = 0.0
var _toast_panel: PanelContainer = null
var _lbl_toast_title: Label = null
var _lbl_toast_body: Label = null
var _toast_timer: float = 0.0
var _last_toast_text: String = ""

func _ready() -> void:
	layer = 10
	_build_hud_tree()
	EventBus.turn_ended.connect(_on_turn_ended)
	EventBus.actor_moved.connect(_on_actor_moved)
	EventBus.input_preset_changed.connect(_on_input_preset_changed)
	EventBus.dye_palette_changed.connect(_on_dye_palette_changed)
	EventBus.autosave_completed.connect(_on_autosave_completed)
	EventBus.unlock_toast_requested.connect(_on_unlock_toast_requested)
	EventBus.game_mode_changed.connect(_on_game_mode_changed)
	EventBus.mute_toggled.connect(_on_mute_state_changed)
	EventBus.settings_changed.connect(_on_mute_state_changed)
	refresh_all()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	if _autosave_fade_timer > 0.0:
		_autosave_fade_timer -= delta
		if _autosave_fade_timer <= 0.0 and _lbl_autosave != null:
			_lbl_autosave.visible = false

func _exit_tree() -> void:
	var b: Node = get_node_or_null("/root/EventBus")
	if b == null: return
	for p: Array in [[&"turn_ended", _on_turn_ended], [&"actor_moved", _on_actor_moved], [&"input_preset_changed", _on_input_preset_changed], [&"dye_palette_changed", _on_dye_palette_changed], [&"autosave_completed", _on_autosave_completed], [&"unlock_toast_requested", _on_unlock_toast_requested], [&"game_mode_changed", _on_game_mode_changed], [&"mute_toggled", _on_mute_state_changed], [&"settings_changed", _on_mute_state_changed]]:
		if b.is_connected(p[0], p[1]): b.disconnect(p[0], p[1])
func refresh_all() -> void:
	if not is_inside_tree(): return
	_lbl_title.text = TranslationHelper.t(&"GAME_TITLE")
	_refresh_mode_and_hint()
	_refresh_turn_and_cell()
	_refresh_preset()
	_refresh_dye()
	if SaveManager.last_saved_turn > 0:
		_lbl_autosave.text = UiTextFormatter.format_save_label(SaveManager.last_saved_turn, SaveManager.last_save_iso)
		_lbl_autosave.visible = false
	else:
		_lbl_autosave.text = TranslationHelper.t(&"HUD_AUTOSAVE_READY")
		_lbl_autosave.visible = false
	_refresh_mute()

func _refresh_mode_and_hint() -> void:
	var pname: String = get_parent().name if get_parent() != null else ""
	var dedicated_bar: bool = GameState.current_mode == GameState.Mode.TACTICAL_COMBAT or GameState.current_mode == GameState.Mode.HIDEOUT_BUILD or pname in ["PersonalHideout", "OverworldExpedition", "ArchiveRiftRun", "Phase1CombatArena"]
	if GameState.current_mode == GameState.Mode.TACTICAL_COMBAT:
		_lbl_mode.text = "Tactical Combat"
		_lbl_hint.text = TranslationHelper.t(&"ARENA_CONTROLS_HINT")
	elif GameState.current_mode == GameState.Mode.HIDEOUT_BUILD:
		_lbl_mode.text = "Build Mode"
		_lbl_hint.text = TranslationHelper.t(&"HIDEOUT_BUILD_HINT")
	else:
		_lbl_mode.text = "Guild Hideout" if pname == "PersonalHideout" else ("Overworld" if pname == "OverworldExpedition" else TranslationHelper.t(&"HUD_MODE_EXPLORATION"))
		_lbl_hint.text = TranslationHelper.t(&"HUD_CONTROLS_HINT")
	if _bottom_card != null:
		_bottom_card.visible = not dedicated_bar

func _refresh_turn_and_cell() -> void:
	_refresh_mode_and_hint()
	var gold: int = int((GameState.meta_progression as Dictionary).get("guild_gold", 0)) if GameState.meta_progression is Dictionary else 0
	var turn_str: String = TranslationHelper.t(&"HUD_TURN_COUNTER", {"turn": GameState.current_turn})
	_lbl_turn.text = "%s  ·  %dg" % [turn_str, gold] if GameState.current_mode != GameState.Mode.TACTICAL_COMBAT else turn_str
	var cell: Vector2i = GameState.player_cell
	var dir_label: String = GridCoords.facing_to_label(GameState.player_facing)
	_lbl_grid_pos.text = TranslationHelper.t(&"HUD_GRID_POS", {"x": cell.x, "z": cell.y, "dir": dir_label})
	var tile_key: StringName = _resolve_standing_tile_key(cell)
	_lbl_tile.text = TranslationHelper.t(tile_key)

func _resolve_standing_tile_key(cell: Vector2i) -> StringName:
	if TurnManager.active_pipeline != null and TurnManager.active_pipeline.grid != null:
		var tile: TileState = TurnManager.active_pipeline.grid.get_tile(cell)
		if tile != null:
			var raw_key: String = String(tile.surface_state) if tile.surface_state != &"" and tile.surface_state != &"none" else String(tile.base_terrain)
			var candidate: StringName = StringName("TILE_" + raw_key.to_upper())
			if TranslationHelper.has_key(candidate):
				return candidate
	return GridActorController.get_tile_i18n_key_for_cell(cell)

func _refresh_preset() -> void:
	var preset_name: String = TranslationHelper.t(InputManager.get_preset_title_key())
	_lbl_preset.text = TranslationHelper.t(&"HUD_PRESET_LABEL", {"preset": preset_name})

func _refresh_dye() -> void:
	var palette_name: String = TranslationHelper.t(GameState.get_active_dye_id())
	_lbl_dye.text = TranslationHelper.t(&"HUD_DYE_LABEL", {"palette": palette_name})

func _build_hud_tree() -> void:
	var root: Control = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var left_card: PanelContainer = _make_card(root, Vector2(14.0, 12.0), Control.PRESET_TOP_LEFT)
	var left_vbox: VBoxContainer = _make_vbox(left_card)
	_lbl_title = _make_label(left_vbox, 14, Color(0.98, 0.90, 0.68)); _lbl_title.visible = false
	_lbl_mode = _make_label(left_vbox, 13, Color(0.98, 0.90, 0.68))
	_lbl_grid_pos = _make_label(left_vbox, 12, Color(0.86, 0.92, 0.86)); _lbl_grid_pos.visible = false
	_lbl_tile = _make_label(left_vbox, 12, Color(0.76, 0.86, 0.78)); _lbl_tile.visible = false

	var right_card: PanelContainer = _make_card(root, Vector2(-14.0, 12.0), Control.PRESET_TOP_RIGHT)
	right_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var right_vbox: VBoxContainer = _make_vbox(right_card)
	_lbl_turn = _make_label(right_vbox, 13, Color(0.96, 0.94, 0.86))
	_lbl_dye = _make_label(right_vbox, 12, Color(0.98, 0.88, 0.66)); _lbl_dye.visible = false
	_lbl_preset = _make_label(right_vbox, 12, Color(0.88, 0.92, 0.98)); _lbl_preset.visible = false
	_lbl_autosave = _make_label(right_vbox, 11, Color(0.68, 0.90, 0.76)); _lbl_autosave.visible = false
	_lbl_mute = _make_label(right_vbox, 12, Color(0.99, 0.74, 0.44)); _lbl_mute.visible = false

	_bottom_card = _make_card(root, Vector2(0.0, -14.0), Control.PRESET_CENTER_BOTTOM)
	_bottom_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bottom_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var bottom_vbox: VBoxContainer = _make_vbox(_bottom_card)
	_lbl_hint = _make_label(bottom_vbox, 12, Color(0.92, 0.90, 0.84))
	_lbl_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_toast_panel = _make_card(root, Vector2(0.0, 58.0), Control.PRESET_CENTER_TOP)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.visible = false
	var toast_vbox: VBoxContainer = _make_vbox(_toast_panel)
	_lbl_toast_title = _make_label(toast_vbox, 15, Color(0.99, 0.89, 0.48))
	_lbl_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast_body = _make_label(toast_vbox, 13, Color(0.86, 0.96, 0.88))
	_lbl_toast_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _make_card(parent: Control, pos_offset: Vector2, anchor_preset: Control.LayoutPreset) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.12, 0.78)
	style.border_color = Color(0.76, 0.62, 0.38, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	panel.set_anchors_and_offsets_preset(anchor_preset)
	panel.offset_left += pos_offset.x
	panel.offset_right += pos_offset.x
	panel.offset_top += pos_offset.y
	panel.offset_bottom += pos_offset.y
	return panel

func _make_vbox(parent: Container) -> VBoxContainer:
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	parent.add_child(vbox)
	return vbox

func _make_label(parent: Container, font_size: int, font_color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", font_color)
	parent.add_child(lbl)
	return lbl

func _on_turn_ended(_turn_index: int) -> void:
	_refresh_turn_and_cell()

func _on_actor_moved(actor_id: StringName, _from: Vector2i, _to: Vector2i, _facing: Vector2i) -> void:
	if actor_id == GameState.PLAYER_ACTOR_ID:
		_refresh_turn_and_cell()

func _on_input_preset_changed(_preset_id: StringName) -> void:
	_refresh_preset()

func _on_dye_palette_changed(_palette_index: int, _palette_id: StringName) -> void:
	_refresh_dye()

func _on_autosave_completed(turn_index: int, iso_time: String) -> void:
	_lbl_autosave.text = UiTextFormatter.format_save_label(turn_index, iso_time)
	_lbl_autosave.visible = true
	_autosave_fade_timer = 2.0

func show_unlock_toast(title_text: String, body_text: String, duration: float = 4.0) -> void:
	if _toast_panel == null:
		return
	_lbl_toast_title.text = title_text
	_lbl_toast_body.text = body_text
	_last_toast_text = "%s — %s" % [title_text, body_text]
	_toast_panel.visible = true
	_toast_timer = maxf(0.5, duration)

func is_toast_visible() -> bool: return _toast_panel != null and _toast_panel.visible
func get_last_toast_text() -> String: return _last_toast_text
func _on_unlock_toast_requested(title_text: String, body_text: String, _category: StringName) -> void: show_unlock_toast(title_text, body_text)
func _on_game_mode_changed(_new_mode: int) -> void: _refresh_mode_and_hint()
func _on_mute_state_changed(_arg: Variant = null) -> void: _refresh_mute()
func is_mute_badge_visible() -> bool: return _lbl_mute != null and _lbl_mute.visible
func get_mute_badge_text() -> String: return _lbl_mute.text if _lbl_mute != null else ""
func get_mute_label() -> Label: return _lbl_mute

func _refresh_mute() -> void:
	if _lbl_mute == null: return
	var ad: Node = get_node_or_null("/root/AudioDirector")
	var muted: bool = bool(ad.call("is_muted")) if ad != null else GameSettings.is_muted(GameState)
	_lbl_mute.text = TranslationHelper.t(&"HUD_MUTED_BADGE")
	_lbl_mute.visible = muted
