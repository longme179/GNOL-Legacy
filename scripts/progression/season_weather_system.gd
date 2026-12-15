class_name SeasonWeatherSystem
extends Node
## SeasonWeatherSystem — 4-Season 14-day Stardew Calendar, Rain auto-watering, Snow & seasonal crop rules (v4.3.0).

const DAYS_PER_SEASON: int = 14
const SEASON_ORDER: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]

var current_season: StringName = &"spring"
var day_in_season: int = 1
var year: int = 1
var current_weather: StringName = &"SUNNY" # SUNNY, RAIN, SNOW, STARFALL
var world_seed: int = 20260401
var in_mine: bool = false
var _weather_layer: CanvasLayer = null
var _weather_ctrl: Control = null
var _drops: Array[Vector2] = []


func _ready() -> void:
	_weather_layer = CanvasLayer.new()
	_weather_layer.layer = 8
	add_child(_weather_layer)
	_weather_ctrl = Control.new()
	_weather_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_weather_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_ctrl.draw.connect(_draw_weather)
	_weather_layer.add_child(_weather_ctrl)
	for i: int in range(42):
		_drops.append(Vector2(float((i * 73) % 1280), float((i * 131) % 720)))
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"mine_floor_changed", _on_floor_changed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected(&"mine_floor_changed", _on_floor_changed):
		eb.disconnect(&"mine_floor_changed", _on_floor_changed)


func _on_floor_changed(floor_idx: int) -> void:
	in_mine = (floor_idx > 0)


func _process(delta: float) -> void:
	if _weather_ctrl == null:
		return
	var active: bool = (not in_mine) and (current_weather == &"RAIN" or current_weather == &"SNOW")
	_weather_ctrl.visible = active
	if not active:
		return
	var vy: float = 340.0 if current_weather == &"RAIN" else 52.0
	var vx: float = -60.0 if current_weather == &"RAIN" else -18.0
	for i: int in range(_drops.size()):
		var p: Vector2 = _drops[i] + Vector2(vx, vy) * delta
		if p.y > 740.0:
			p.y = -10.0
			p.x = fposmod(p.x + 173.0, 1280.0)
		if p.x < -10.0:
			p.x += 1290.0
		_drops[i] = p
	_weather_ctrl.queue_redraw()


func sync_for_day(day: int, day_night: DayNightCycle2D, crop_mgr: CropManager2D = null, chunk_mgr: ChunkManager2D = null, emit_toast: bool = false) -> void:
	var d_clamped: int = maxi(1, day)
	var s_idx: int = int((d_clamped - 1) / DAYS_PER_SEASON) % SEASON_ORDER.size()
	var prev_season: StringName = current_season
	current_season = SEASON_ORDER[s_idx]
	day_in_season = ((d_clamped - 1) % DAYS_PER_SEASON) + 1
	year = int((d_clamped - 1) / (DAYS_PER_SEASON * SEASON_ORDER.size())) + 1
	current_weather = _roll_weather(d_clamped, day_night)
	if day_night != null:
		day_night.season_tint = get_season_tint()
	if current_weather == &"RAIN" and crop_mgr != null:
		crop_mgr.water_all_surface_crops(chunk_mgr)
	var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if eb != null:
		eb.emit_signal(&"season_changed", current_season, day_in_season, current_weather)
		if emit_toast:
			if current_season != prev_season and d_clamped > 1:
				eb.emit_signal(&"toast_requested", "Welcome to %s (Year %d)!" % [get_season_name(), year], Color(0.98, 0.88, 0.56))
			elif current_weather == &"RAIN":
				eb.emit_signal(&"toast_requested", "Gentle Rain — All surface crops watered automatically!", Color(0.56, 0.86, 1.0))
			elif day_in_season == DAYS_PER_SEASON:
				var sd: Dictionary = get_season_def()
				eb.emit_signal(&"toast_requested", "Festival Today: %s!" % str(sd.get("festival", "Guild Festival")), Color(1.0, 0.84, 0.45))


func is_crop_in_season(crop_id: String, has_greenhouse: bool) -> bool:
	if has_greenhouse:
		return true
	var gd: Node = _gd()
	var cdef: Dictionary = (gd.get("crops_by_id") as Dictionary).get(crop_id, {}) as Dictionary if gd != null else {}
	var req_s: String = str(cdef.get("season", ""))
	return req_s.is_empty() or req_s == String(current_season)


func get_season_def() -> Dictionary:
	var gd: Node = _gd()
	var pdata: Dictionary = gd.call("get_progression_data") as Dictionary if gd != null else {}
	for s_v: Variant in pdata.get("seasons", []) as Array:
		var sd: Dictionary = s_v as Dictionary
		if str(sd.get("id", "")) == String(current_season):
			return sd
	return {"id": String(current_season), "name": String(current_season).capitalize(), "tint": [1.0, 1.0, 0.96]}


func get_season_name() -> String:
	return str(get_season_def().get("name", String(current_season).capitalize()))


func get_season_tint() -> Color:
	var arr: Array = get_season_def().get("tint", [1.0, 1.0, 0.96]) as Array
	if arr.size() >= 3:
		return Color(float(arr[0]), float(arr[1]), float(arr[2]), 1.0)
	return Color.WHITE


func _roll_weather(day: int, day_night: DayNightCycle2D) -> StringName:
	if day_night != null and day_night.active_event == &"STARFALL":
		return &"STARFALL"
	var sd: Dictionary = get_season_def()
	var h: float = float(absi(hash("%d:weather:%d" % [world_seed, day])) % 1000) / 1000.0
	var snow_ch: float = float(sd.get("snow_chance", 0.0))
	if snow_ch > 0.0 and h < snow_ch:
		return &"SNOW"
	var rain_ch: float = float(sd.get("rain_chance", 0.25))
	if rain_ch > 0.0 and h < rain_ch:
		return &"RAIN"
	return &"SUNNY"


func _draw_weather() -> void:
	if _weather_ctrl == null:
		return
	if current_weather == &"RAIN":
		var col: Color = Color(0.68, 0.86, 1.0, 0.34)
		for p: Vector2 in _drops:
			_weather_ctrl.draw_line(p, p + Vector2(-4.0, 14.0), col, 1.2)
	elif current_weather == &"SNOW":
		var col2: Color = Color(0.94, 0.98, 1.0, 0.55)
		for p2: Vector2 in _drops:
			_weather_ctrl.draw_circle(p2, 2.0, col2)


func _gd() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("/root/GameData") if Engine.get_main_loop() is SceneTree else null
