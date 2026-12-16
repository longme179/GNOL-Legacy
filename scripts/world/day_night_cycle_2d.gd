class_name DayNightCycle2D
extends CanvasModulate
## DayNightCycle2D — Stardew x Terraria 24h lighting cycle, Blood Moon / Starfall events & mine darkness (v4.0).

signal new_day_started(day_index: int)

const HOURS_PER_REAL_SEC: float = 24.0 / 360.0 # 6 real minutes per full day

var day: int = 1
var hour: float = 8.0 # Starts at 08:00 AM
var active_event: StringName = &"NONE" # NONE, BLOOD_MOON, STARFALL
var in_mine: bool = false
var season_tint: Color = Color.WHITE
var _emit_accum: float = 0.0
var mine_floor: int = 0


func _ready() -> void:
	color = _compute_tint()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.connect(&"mine_floor_changed", _on_floor_changed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected(&"mine_floor_changed", _on_floor_changed):
		eb.disconnect(&"mine_floor_changed", _on_floor_changed)


func _on_floor_changed(f: int) -> void:
	mine_floor = f
	color = _compute_tint()


func _process(delta: float) -> void:
	hour += delta * HOURS_PER_REAL_SEC
	if hour >= 24.0:
		hour -= 24.0
		_advance_to_next_day()
	color = color.lerp(_compute_tint(), minf(1.0, delta * 2.5))
	_emit_accum += delta
	if _emit_accum >= 0.5:
		_emit_accum = 0.0
		_emit_time()


func sleep_until_morning() -> void:
	hour = 6.0
	_advance_to_next_day()
	color = _compute_tint()
	_emit_time()


func is_night() -> bool:
	return in_mine or hour < 5.5 or hour >= 20.0


func get_phase_name() -> StringName:
	if in_mine: return &"MINE"
	if hour >= 5.5 and hour < 8.5: return &"DAWN"
	if hour >= 8.5 and hour < 17.5: return &"DAY"
	if hour >= 17.5 and hour < 20.0: return &"DUSK"
	return &"NIGHT"


func to_dict() -> Dictionary:
	return {"day": day, "hour": hour, "event": String(active_event)}


func apply_dict(d: Dictionary) -> void:
	day = maxi(1, int(d.get("day", 1)))
	hour = clampf(float(d.get("hour", 8.0)), 0.0, 23.99)
	active_event = StringName(str(d.get("event", "NONE")))
	color = _compute_tint()
	_emit_time()


func _advance_to_next_day() -> void:
	day += 1
	active_event = &"NONE"
	if day > 1 and day % 5 == 0:
		active_event = &"BLOOD_MOON"
	elif day > 1 and day % 3 == 0:
		active_event = &"STARFALL"
	new_day_started.emit(day)
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		var msg: String = "Day %d has dawned!" % day
		if active_event == &"BLOOD_MOON": msg = "Day %d — A Blood Moon rises tonight! Stronger foes await!" % day
		elif active_event == &"STARFALL": msg = "Day %d — Starfall Forecast! Extra luminous drops tonight!" % day
		eb.emit_signal(&"toast_requested", msg, Color(0.98, 0.86, 0.56))


func _compute_tint() -> Color:
	if in_mine:
		return mine_tint(mine_floor)
	var base_c: Color = Color(0.25, 0.27, 0.44, 1.0)
	if hour >= 8.5 and hour < 17.0:
		base_c = Color(1.0, 0.99, 0.96, 1.0)
	elif hour >= 5.5 and hour < 8.5:
		var t: float = (hour - 5.5) / 3.0
		base_c = Color(0.32, 0.34, 0.52, 1.0).lerp(Color(1.0, 0.94, 0.86, 1.0), t)
	elif hour >= 17.0 and hour < 20.0:
		var t2: float = (hour - 17.0) / 3.0
		base_c = Color(1.0, 0.82, 0.62, 1.0).lerp(Color(0.28, 0.28, 0.48, 1.0), t2)
	elif active_event == &"BLOOD_MOON":
		base_c = Color(0.48, 0.22, 0.28, 1.0)
	return Color(clampf(base_c.r * season_tint.r, 0.0, 1.0), clampf(base_c.g * season_tint.g, 0.0, 1.0), clampf(base_c.b * season_tint.b, 0.0, 1.0), 1.0)


static func mine_tint(fl: int) -> Color:
	# Each depth band gets its own mood: warm copper, teal iron, cold frost, red ember, violet abyss.
	if fl > 20: return Color(0.26, 0.20, 0.36, 1.0)
	if fl >= 15: return Color(0.34, 0.22, 0.20, 1.0)
	if fl >= 10: return Color(0.22, 0.28, 0.40, 1.0)
	if fl >= 5: return Color(0.22, 0.27, 0.30, 1.0)
	return Color(0.30, 0.27, 0.25, 1.0)


func _emit_time() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"world_time_changed", day, hour, get_phase_name(), active_event)
