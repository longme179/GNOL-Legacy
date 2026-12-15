class_name FishingMinigameModal
extends CanvasLayer
## FishingMinigameModal — 1-button [Space] cozy rhythm fishing minigame (Stardew-inspired, v3.0).

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _lbl_head: Label = null
var _lbl_bar: Label = null
var _track_bg: Control = null
var _sweet_zone: ColorRect = null
var _bobber: ColorRect = null
var _lbl_result: Label = null
var _cursor: float = 0.0
var _dir: float = 1.0
var _zone_min: float = 0.36
var _zone_max: float = 0.64
var _biome_id: String = "mossy_guildlands"
var is_open: bool = false
var last_catch: Dictionary = {}


func _ready() -> void:
	layer = 27
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("gnol_modals")
	_build_ui()


func open_fishing(biome_id: String = "mossy_guildlands") -> void:
	_build_ui()
	_biome_id = biome_id
	_cursor = 0.1
	_dir = 1.0
	is_open = true
	if _backdrop != null: _backdrop.visible = true
	_panel.visible = true
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("push_modal"):
		gs.call("push_modal", &"fishing")
	_lbl_head.text = "COZY GUILD ANGLING — %s" % biome_id.replace("_", " ").capitalize()
	_lbl_result.text = "Press [Space] or [Enter] when the gold bobber hits the green zone!  ([Esc] Cancel)"
	_redraw_bar()


func close_fishing() -> void:
	if not is_open: return
	is_open = false
	if _backdrop != null: _backdrop.visible = false
	if _panel != null: _panel.visible = false
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	if gs != null and gs.has_method("pop_modal"):
		gs.call("pop_modal", &"fishing")


func _process(delta: float) -> void:
	if not is_open: return
	_cursor += _dir * delta * 1.15
	if _cursor >= 1.0: _cursor = 1.0; _dir = -1.0
	elif _cursor <= 0.0: _cursor = 0.0; _dir = 1.0
	_redraw_bar()


func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey): return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo: return
	if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_F:
		close_fishing(); get_viewport().set_input_as_handled(); return
	if kev.keycode == KEY_SPACE or kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
		var res: Dictionary = attempt_reel_in(_cursor)
		_lbl_result.text = str(res.get("message", ""))
		get_viewport().set_input_as_handled()


func attempt_reel_in(pos: float) -> Dictionary:
	var hit: bool = pos >= _zone_min and pos <= _zone_max
	if not hit:
		return {"ok": false, "message": "Splash! It slipped away — try [Space] inside [===] again!"}
	var gs: Node = HideoutPropBuilder.al(self, "GameState")
	var meta: Dictionary = gs.get("meta_progression") as Dictionary if gs != null else {}
	var catch_item: Dictionary = _pick_biome_fish(_biome_id, hash("%s::%d::%d" % [_biome_id, int(pos * 1000.0), int(meta.get("guild_gold", 0)) if meta != null else 0]))
	last_catch = catch_item
	if meta != null:
		GuildBagState.add_material(meta, str(catch_item["id"]), 1)
		meta["guild_gold"] = int(meta.get("guild_gold", 0)) + int(catch_item.get("gold", 15))
	return {"ok": true, "catch": catch_item, "message": "CAUGHT %s! (+%d Gold, added to Satchel for Bundles & Gifts!)" % [str(catch_item["name"]), int(catch_item.get("gold", 15))]}


static func _pick_biome_fish(biome_id: String, seed_val: int = 0) -> Dictionary:
	var doc: Dictionary = HideoutFarmSystem.load_data()
	var pool: Array[Dictionary] = []
	for f_v: Variant in doc.get("fish", []) as Array:
		if f_v is Dictionary:
			var fd: Dictionary = f_v as Dictionary
			var fb: String = str(fd.get("biome", "any"))
			if fb == biome_id or fb == "any":
				pool.append(fd)
	if pool.is_empty():
		return {"id": "fish_moss_carp", "name": "Moss River Carp", "gold": 15}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val if seed_val != 0 else hash(biome_id)
	return pool[rng.randi_range(0, pool.size() - 1)]


func _build_ui() -> void:
	if _panel != null: return
	_backdrop = UiTextFormatter.make_modal_backdrop(self, "FishingBackdrop")
	_panel = PanelContainer.new(); _panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH; _panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(540.0, 178.0); _panel.visible = false
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.10, 0.14, 0.96); st.border_color = Color(0.42, 0.80, 0.92, 0.92)
	st.set_border_width_all(2); st.set_corner_radius_all(8); st.set_content_margin_all(16.0)
	_panel.add_theme_stylebox_override("panel", st); add_child(_panel)
	var v: VBoxContainer = VBoxContainer.new(); v.add_theme_constant_override("separation", 12); _panel.add_child(v)
	_lbl_head = Label.new(); _lbl_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _lbl_head.add_theme_font_size_override("font_size", 16); _lbl_head.add_theme_color_override("font_color", Color(0.74, 0.95, 1.0)); v.add_child(_lbl_head)
	_track_bg = Control.new(); _track_bg.custom_minimum_size = Vector2(480.0, 28.0); v.add_child(_track_bg)
	var water_rect: ColorRect = ColorRect.new(); water_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); water_rect.color = Color(0.08, 0.22, 0.34, 1.0); _track_bg.add_child(water_rect)
	_sweet_zone = ColorRect.new(); _sweet_zone.color = Color(0.24, 0.82, 0.56, 0.85); _track_bg.add_child(_sweet_zone)
	_bobber = ColorRect.new(); _bobber.color = Color(1.0, 0.88, 0.32, 1.0); _track_bg.add_child(_bobber)
	_lbl_bar = Label.new(); _lbl_bar.visible = false; v.add_child(_lbl_bar)
	_lbl_result = Label.new(); _lbl_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _lbl_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _lbl_result.add_theme_font_size_override("font_size", 12); _lbl_result.add_theme_color_override("font_color", Color(0.88, 0.94, 0.98)); v.add_child(_lbl_result)


func _redraw_bar() -> void:
	if _track_bg == null or _sweet_zone == null or _bobber == null: return
	var w: float = maxf(480.0, _track_bg.size.x)
	var h: float = maxf(28.0, _track_bg.size.y)
	_sweet_zone.position = Vector2(_zone_min * w, 3.0)
	_sweet_zone.size = Vector2((_zone_max - _zone_min) * w, h - 6.0)
	_bobber.position = Vector2(clampf(_cursor * w - 4.0, 0.0, w - 8.0), 0.0)
	_bobber.size = Vector2(8.0, h)
