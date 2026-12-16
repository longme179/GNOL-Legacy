class_name FoodBuffSystem
extends Node
## FoodBuffSystem — Core Keeper 2-Ingredient Timed Meal Buffs (300s duration, persisted in WorldSave) (v4.8.0).

const MEAL_DURATION_SEC: float = 300.0
const BUFF_DEFS: Dictionary = {
	"delver": {"name": "Delver's Stew", "short": "Delver", "mining_mult": 1.25, "glow_mult": 1.20, "desc": "+25% Mining & +20% Glow"},
	"vanguard": {"name": "Vanguard Feast", "short": "Vanguard", "dmg_mult": 1.18, "defense": 5, "desc": "+18% DMG & +5 DEF"},
	"starlit": {"name": "Starlit Broth", "short": "Starlit", "max_mana": 35, "mana_regen": 4.0, "desc": "+35 MP & +4/s Regen"},
	"zephyr": {"name": "Zephyr Skewer", "short": "Zephyr", "speed": 24.0, "dodge": 0.10, "desc": "+24 Speed & +10% Dodge"},
}

var active_buff_id: String = ""
var remaining_sec: float = 0.0
var _player: PlayerController2D = null


func setup(p_player: PlayerController2D) -> void:
	_player = p_player


func _process(delta: float) -> void:
	if active_buff_id.is_empty() or remaining_sec <= 0.0:
		return
	remaining_sec = maxf(0.0, remaining_sec - delta)
	if remaining_sec <= 0.0:
		var expired_name: String = str((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("name", active_buff_id))
		active_buff_id = ""
		if _player != null:
			_player.emit_stats()
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null:
			eb.emit_signal(&"toast_requested", "%s buff wore off." % expired_name, UIThemeV4.TEXT_MUTED)


func apply_meal_buff(buff_id: String, duration: float = MEAL_DURATION_SEC) -> bool:
	if not BUFF_DEFS.has(buff_id):
		return false
	active_buff_id = buff_id
	remaining_sec = maxf(10.0, duration)
	var bdef: Dictionary = BUFF_DEFS[buff_id] as Dictionary
	if _player != null:
		_player.emit_stats()
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal(&"toast_requested", "Ate %s: %s (5:00)" % [str(bdef["name"]), str(bdef["desc"])], UIThemeV4.TEXT_SAGE)
	return true


func is_active() -> bool:
	return not active_buff_id.is_empty() and remaining_sec > 0.0


func get_mining_mult() -> float:
	if not is_active():
		return 1.0
	return float((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("mining_mult", 1.0))


func get_damage_mult() -> float:
	if not is_active():
		return 1.0
	return float((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("dmg_mult", 1.0))


func get_defense_bonus() -> int:
	if not is_active():
		return 0
	return int((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("defense", 0))


func get_max_mana_bonus() -> int:
	if not is_active():
		return 0
	return int((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("max_mana", 0))


func get_mana_regen_bonus() -> float:
	if not is_active():
		return 0.0
	return float((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("mana_regen", 0.0))


func get_speed_bonus() -> float:
	if not is_active():
		return 0.0
	return float((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("speed", 0.0))


func get_dodge_bonus() -> float:
	if not is_active():
		return 0.0
	return float((BUFF_DEFS.get(active_buff_id, {}) as Dictionary).get("dodge", 0.0))


func get_hud_text() -> String:
	if not is_active():
		return ""
	var bdef: Dictionary = BUFF_DEFS.get(active_buff_id, {}) as Dictionary
	var mins: int = int(remaining_sec / 60.0)
	var secs: int = int(fmod(remaining_sec, 60.0))
	return "Meal: %s (%s) · %d:%02d" % [str(bdef.get("short", active_buff_id)), str(bdef.get("desc", "")), mins, secs]


func to_dict() -> Dictionary:
	return {"active_buff_id": active_buff_id, "remaining_sec": remaining_sec}


func apply_dict(d: Dictionary) -> void:
	active_buff_id = str(d.get("active_buff_id", ""))
	remaining_sec = maxf(0.0, float(d.get("remaining_sec", 0.0)))
	if not BUFF_DEFS.has(active_buff_id) or remaining_sec <= 0.0:
		active_buff_id = ""
		remaining_sec = 0.0
