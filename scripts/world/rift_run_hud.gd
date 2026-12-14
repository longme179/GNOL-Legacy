class_name RiftRunHud
extends CanvasLayer
## RiftRunHud — localized Rift floor banner & keyboard-only Archive Waypoint choice modal (P2-T4 / v3.1).

signal waypoint_choice_confirmed(option_index: int)

const WAYPOINT_MODAL_ID: StringName = &"waypoint_choice"

var _banner_panel: PanelContainer = null
var _lbl_floor: Label = null
var _lbl_mods: Label = null
var _lbl_status: Label = null
var _wp_backdrop: ColorRect = null
var _wp_card: PanelContainer = null
var _wp_title: Label = null
var _wp_desc: Label = null
var _btn_extract: Button = null
var _btn_descend: Button = null
var _focus_guard: FocusGuard = null
var _wp_open: bool = false
var _selected_option: int = 0
var _ui_built: bool = false

func _ready() -> void:
	layer = 18
	_ensure_ui()

func get_banner_panel() -> PanelContainer:
	_ensure_ui()
	return _banner_panel

func refresh_banner(floor_data: Dictionary, pending_count: int, banked_count: int, status_text: String = "") -> void:
	_ensure_ui()
	var floor_idx: int = int(floor_data.get("floor_index", 1))
	var loot_tier: int = int(floor_data.get("loot_tier", 1))
	var budget: int = int(floor_data.get("threat_budget", 4))
	var heat: int = int(floor_data.get("prestige_heat", 0))
	var heat_badge: String = ArenaSessionBridge.t(self, &"RIFT_HEAT_BADGE", {"heat": heat, "mythic": ResonancePrestigeModifier.get_mythic_weight_bonus(heat)}) if heat > 0 else ""
	_lbl_floor.text = ArenaSessionBridge.t(self, &"RIFT_FLOOR_BANNER", {
		"floor": floor_idx,
		"tier": loot_tier,
		"budget": budget,
		"pending": pending_count,
		"banked": banked_count,
	}) + heat_badge

	var biome_def: Dictionary = floor_data.get("biome_def", {}) as Dictionary
	var biome_name: String = ArenaSessionBridge.t(self, StringName(str(biome_def.get("i18n_name_key", "BIOME_MOSSY_GUILDLANDS_NAME"))))
	var combo: Dictionary = floor_data.get("hazard_combo", {}) as Dictionary
	var combo_name: String = ArenaSessionBridge.t(self, StringName(str(combo.get("i18n_name_key", "COMBO_DOMINO_COLONNADE_NAME"))))
	var squad: Dictionary = floor_data.get("squad_synergy", {}) as Dictionary
	var squad_name: String = ArenaSessionBridge.t(self, StringName(str(squad.get("i18n_name_key", "SQUAD_SKIRMISH_PAIR_NAME"))))
	_lbl_mods.text = ArenaSessionBridge.t(self, &"RIFT_MODIFIERS_BANNER", {
		"biome": biome_name,
		"hazard": combo_name,
		"squad": squad_name,
	})

	if not status_text.is_empty():
		_lbl_status.text = status_text
		_lbl_status.visible = true
	elif bool(floor_data.get("is_waypoint_floor", false)):
		_lbl_status.text = ArenaSessionBridge.t(self, &"WAYPOINT_FLOOR_HINT", {"floor": floor_idx})
		_lbl_status.visible = true
	else:
		_lbl_status.text = ""
		_lbl_status.visible = false

func open_waypoint_modal(floor_idx: int, pending_count: int, next_tier: int) -> void:
	_ensure_ui()
	_wp_open = true
	_selected_option = 0
	_wp_title.text = ArenaSessionBridge.t(self, &"WAYPOINT_MODAL_TITLE", {"floor": floor_idx})
	_wp_desc.text = ArenaSessionBridge.t(self, &"WAYPOINT_MODAL_DESC", {
		"floor": floor_idx,
		"pending": pending_count,
		"next_floor": floor_idx + 1,
		"next_tier": next_tier,
	})
	_btn_extract.text = ArenaSessionBridge.t(self, &"WAYPOINT_BTN_EXTRACT")
	_btn_descend.text = ArenaSessionBridge.t(self, &"WAYPOINT_BTN_DESCEND", {"next_floor": floor_idx + 1, "next_tier": next_tier})
	_wp_backdrop.visible = true
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null:
		gs.call("push_modal", WAYPOINT_MODAL_ID)
	_focus_guard.set_active_focus_root(_wp_card, _btn_extract)
	_refresh_waypoint_button_visuals()

func close_waypoint_modal() -> void:
	_wp_open = false
	if _wp_backdrop != null:
		_wp_backdrop.visible = false
	if _focus_guard != null and _wp_card != null:
		_focus_guard.clear_active_focus_root(_wp_card)
	var gs: Node = ArenaSessionBridge.al(self, "GameState")
	if gs != null:
		gs.call("pop_modal", WAYPOINT_MODAL_ID)

func is_waypoint_open() -> bool:
	return _wp_open

func get_selected_option() -> int:
	return _selected_option

func step_selection(delta: int) -> void:
	if not _wp_open:
		return
	_selected_option = posmod(_selected_option + delta, 2)
	var target: Button = _btn_extract if _selected_option == 0 else _btn_descend
	_focus_guard.set_active_focus_root(_wp_card, target)
	_refresh_waypoint_button_visuals()

func confirm_selection() -> void:
	if not _wp_open:
		return
	var chosen: int = _selected_option
	close_waypoint_modal()
	waypoint_choice_confirmed.emit(chosen)

func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	_build_banner()
	_build_waypoint_modal()

func _build_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.name = "RiftFloorBannerPanel"
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_banner_panel.offset_left = 320.0
	_banner_panel.offset_right = -320.0
	_banner_panel.offset_top = 132.0
	_banner_panel.custom_minimum_size = Vector2(480.0, 0.0)
	_banner_panel.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.08, 0.14, 0.88), Color(0.76, 0.62, 0.38, 0.80), 1, 8.0))
	add_child(_banner_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	_banner_panel.add_child(vbox)
	_lbl_floor = _make_label(vbox, 13, Color(0.98, 0.90, 0.66))
	_lbl_mods = _make_label(vbox, 11, Color(0.82, 0.90, 0.94))
	_lbl_status = _make_label(vbox, 12, Color(0.76, 0.92, 0.78))
	_lbl_status.visible = false

func _build_waypoint_modal() -> void:
	add_to_group(&"gnol_modals")
	_focus_guard = FocusGuard.new()
	_focus_guard.name = "WaypointFocusGuard"
	add_child(_focus_guard)

	_wp_backdrop = ColorRect.new()
	_wp_backdrop.name = "WaypointBackdrop"
	_wp_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wp_backdrop.color = Color(0.05, 0.04, 0.09, 0.76)
	_wp_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wp_backdrop.visible = false
	add_child(_wp_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wp_backdrop.add_child(center)

	_wp_card = PanelContainer.new()
	_wp_card.custom_minimum_size = Vector2(520.0, 0.0)
	_wp_card.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.10, 0.16, 0.96), Color(0.86, 0.70, 0.42, 0.95), 2, 12.0))
	center.add_child(_wp_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_wp_card.add_child(vbox)

	_wp_title = _make_label(vbox, 20, Color(0.99, 0.90, 0.65))
	_wp_desc = _make_label(vbox, 14, Color(0.88, 0.90, 0.94))
	_btn_extract = _make_button(vbox, _on_waypoint_button_pressed.bind(0))
	_btn_descend = _make_button(vbox, _on_waypoint_button_pressed.bind(1))
	_btn_extract.focus_entered.connect(_on_waypoint_button_focused.bind(0))
	_btn_descend.focus_entered.connect(_on_waypoint_button_focused.bind(1))
	FocusGuard.wire_vertical_focus_loop([_btn_extract, _btn_descend])

func _on_waypoint_button_focused(option_idx: int) -> void:
	if not _wp_open:
		return
	_selected_option = clampi(option_idx, 0, 1)
	_refresh_waypoint_button_visuals()

func _on_waypoint_button_pressed(option_idx: int) -> void:
	if not _wp_open:
		return
	_selected_option = clampi(option_idx, 0, 1)
	confirm_selection()

func _refresh_waypoint_button_visuals() -> void:
	if _btn_extract == null or _btn_descend == null:
		return
	var btns: Array[Button] = [_btn_extract, _btn_descend]
	for i: int in range(btns.size()):
		var active: bool = i == _selected_option
		var col: Color = Color(0.99, 0.90, 0.56) if active else Color(0.78, 0.80, 0.86)
		btns[i].add_theme_color_override("font_color", col)
		btns[i].add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.65))

func _make_style(bg: Color, border: Color, bw: int, pad: float = 12.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(pad)
	return s

func _make_label(parent: Container, font_size: int, col: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	parent.add_child(lbl)
	return lbl

func _make_button(parent: Container, callback: Callable) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 40.0)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 15)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn
