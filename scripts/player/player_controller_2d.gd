class_name PlayerController2D
extends CharacterBody2D
## PlayerController2D — Real-time Top-Down 2D player: 0.7s Heavy Melee Charge (+40% dmg), Singular Off-Hand & 90% Dodge Cap (v4.7.0).

const BASE_SPEED: float = 108.0
const DASH_SPEED: float = 245.0
const DASH_DURATION: float = 0.16
const DASH_COOLDOWN: float = 0.65
const HEAVY_CHARGE_SEC: float = 0.70
const REACH_TILES: float = 4.2

signal action_requested(kind: StringName, target_cell: Vector2i, aim_dir: Vector2, item_def: Dictionary)
signal interact_requested(target_cell: Vector2i)
signal player_died()

var inventory: InventoryComponent = InventoryComponent.new()
var progression: ProgressionState = null
var skills: SkillMasterySystem = null
var hud_ref: Hud2D = null
var paper_doll: PaperDoll2D = null
var camera: Camera2D = null
var _swing_arc: Polygon2D = null
var _swing_timer: float = 0.0
var base_max_hp: int = 100
var base_max_mana: int = 50
var hp: int = 100
var mana: int = 50
var stamina: float = 100.0
var respawn_cell: Vector2i = Vector2i.ZERO
var _mana_regen_accum: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd: float = 0.0
var _guard_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.DOWN
var _use_cd: float = 0.0
var _invuln_timer: float = 0.0
var _charge_timer: float = 0.0
var _charging_heavy: bool = false
var _knockback_vel: Vector2 = Vector2.ZERO
var ui_blocks_world: bool = false
func _ready() -> void:
	add_to_group("player"); y_sort_enabled = true
	var cs: CollisionShape2D = CollisionShape2D.new(); var circ: CircleShape2D = CircleShape2D.new()
	circ.radius = 5.5; cs.shape = circ; add_child(cs)
	paper_doll = PaperDoll2D.new(); paper_doll.name = "PaperDoll2D"; add_child(paper_doll)
	_swing_arc = Polygon2D.new()
	_swing_arc.polygon = PackedVector2Array([Vector2(4, -12), Vector2(22, -8), Vector2(26, 0), Vector2(22, 8), Vector2(4, 12)])
	_swing_arc.color = Color(1.0, 0.92, 0.65, 0.55); _swing_arc.visible = false; add_child(_swing_arc)
	camera = Camera2D.new(); camera.name = "Camera2D"; camera.zoom = Vector2(3.0, 3.0)
	camera.position_smoothing_enabled = true; camera.position_smoothing_speed = 9.0; add_child(camera)
	emit_stats()
func _physics_process(delta: float) -> void:
	if _use_cd > 0.0: _use_cd = maxf(0.0, _use_cd - delta)
	if _dash_cd > 0.0: _dash_cd = maxf(0.0, _dash_cd - delta)
	if _guard_timer > 0.0: _guard_timer = maxf(0.0, _guard_timer - delta)
	if _invuln_timer > 0.0: _invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _swing_timer > 0.0:
		_swing_timer = maxf(0.0, _swing_timer - delta)
		if _swing_timer <= 0.0 and _swing_arc != null: _swing_arc.visible = false
	var max_m: int = get_max_mana()
	if mana < max_m:
		var regen_rate: float = 8.0 if (skills != null and skills.has_perk("archmage")) else 5.0
		_mana_regen_accum += delta * regen_rate
		if _mana_regen_accum >= 1.0:
			var add_m: int = int(_mana_regen_accum); _mana_regen_accum -= float(add_m)
			mana = mini(max_m, mana + add_m); emit_stats()
	stamina = minf(100.0, stamina + delta * 24.0)
	var move_dir: Vector2 = Vector2.ZERO
	if not ui_blocks_world:
		move_dir.x = (1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0)
		move_dir.y = (1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0)
		if move_dir.length_squared() > 0.0: move_dir = move_dir.normalized()
	var bonus: Dictionary = inventory.compute_stat_bonuses()
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta); velocity = _dash_dir * DASH_SPEED
	else:
		var spd_b: float = float(bonus.get("speed", 0.0)) + (skills.get_speed_bonus() if skills != null else 0.0)
		velocity = move_dir * (BASE_SPEED + spd_b) + _knockback_vel
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()
	if paper_doll != null: paper_doll.update_motion(velocity, _swing_timer > 0.0, delta)
	var over_hud: bool = hud_ref != null and hud_ref.is_mouse_over_hud()
	if not ui_blocks_world and not over_hud and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if _is_holding_melee_weapon() and _use_cd <= 0.0:
			_charging_heavy = true; _charge_timer += delta
			if _charge_timer >= HEAVY_CHARGE_SEC:
				_trigger_primary_action(true); _charge_timer = 0.0; _charging_heavy = false
		elif _use_cd <= 0.0: _trigger_primary_action(false)
	elif _charging_heavy:
		if _use_cd <= 0.0 and not over_hud and not ui_blocks_world: _trigger_primary_action(_charge_timer >= HEAVY_CHARGE_SEC)
		_charge_timer = 0.0; _charging_heavy = false
func _is_holding_melee_weapon() -> bool:
	var gd: Node = get_node_or_null("/root/GameData")
	var iid: String = str(inventory.get_selected_slot().get("id", ""))
	if gd == null or iid.is_empty(): return false
	var d: Dictionary = gd.call("get_item", iid) as Dictionary
	return str(d.get("type", "")) == "weapon" and str(d.get("weapon_class", "melee")) == "melee"
func _unhandled_input(event: InputEvent) -> void:
	if ui_blocks_world: return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: int = (event as InputEventKey).keycode
		if kc >= KEY_1 and kc <= KEY_9: inventory.select_hotbar(kc - KEY_1)
		elif kc == KEY_0: inventory.select_hotbar(9)
		elif kc == KEY_SPACE or kc == KEY_SHIFT: _trigger_offhand_active()
		elif kc == KEY_E: _trigger_interact()
		elif kc == KEY_F2 and paper_doll != null:
			var did: String = paper_doll.cycle_dye_palette()
			var eb: Node = get_node_or_null("/root/EventBus")
			if eb != null: eb.emit_signal(&"toast_requested", "Dye Palette: %s" % did.replace("dye_", "").replace("_", " ").capitalize(), Color(0.95, 0.85, 0.55))
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP: inventory.select_hotbar(inventory.selected_hotbar - 1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN: inventory.select_hotbar(inventory.selected_hotbar + 1)
		elif mb.button_index == MOUSE_BUTTON_RIGHT: _trigger_interact()
func _trigger_offhand_active() -> void:
	if _dash_cd > 0.0 or stamina < 20.0: return
	var off_id: String = str(inventory.equip.get("offhand", "off_dash_feather"))
	stamina -= 20.0; _dash_cd = DASH_COOLDOWN
	var eb: Node = get_node_or_null("/root/EventBus")
	if off_id == "off_aegis_shield":
		_guard_timer = 0.65
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position, Color(0.94, 0.82, 0.42), 10, 48.0)
	elif off_id == "off_flare_lantern":
		if eb != null:
			eb.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.92, 0.56), 16, 110.0)
			eb.emit_signal(&"toast_requested", "Flare Pulse illuminated nearby caverns!", Color(1.0, 0.90, 0.55))
	else:
		_dash_timer = DASH_DURATION; _invuln_timer = maxf(_invuln_timer, DASH_DURATION + 0.06)
		var dir: Vector2 = velocity.normalized() if velocity.length_squared() > 4.0 else (get_global_mouse_position() - global_position).normalized()
		_dash_dir = dir if dir.length_squared() > 0.01 else Vector2.DOWN
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position, Color(0.68, 0.90, 1.0), 8, 64.0)
	emit_stats()
func _trigger_primary_action(heavy_charge: bool = false) -> void:
	var sl: Dictionary = inventory.get_selected_slot()
	var gd: Node = get_node_or_null("/root/GameData")
	var item_id: String = str(sl.get("id", ""))
	var def: Dictionary = (gd.call("get_item", item_id) as Dictionary).duplicate() if (gd != null and not item_id.is_empty()) else {}
	if heavy_charge: def["heavy_charge"] = true
	var aim_pos: Vector2 = get_global_mouse_position()
	var aim_dir: Vector2 = (aim_pos - global_position).normalized()
	if aim_dir.length_squared() < 0.01: aim_dir = Vector2.DOWN
	var target_cell: Vector2i = Vector2i(floori(aim_pos.x / 16.0), floori(aim_pos.y / 16.0))
	_use_cd = float(def.get("cooldown", 0.25)) * DurabilityScrapSystem.get_cooldown_multiplier(sl)
	var itype: String = str(def.get("type", ""))
	if itype == "consumable": _consume_potion(def); return
	if itype == "summoner": action_requested.emit(&"summon_boss", target_cell, aim_dir, def); return
	if itype == "placeable" or itype == "seed":
		if global_position.distance_to(aim_pos) <= REACH_TILES * 16.0: action_requested.emit(&"place", target_cell, aim_dir, def)
		return
	if itype == "tool":
		if global_position.distance_to(aim_pos) <= REACH_TILES * 16.0:
			_show_swing(aim_dir, false); action_requested.emit(&"tool", target_cell, aim_dir, def)
		return
	if itype == "weapon":
		_show_swing(aim_dir, heavy_charge); action_requested.emit(&"weapon", target_cell, aim_dir, def); return
	_show_swing(aim_dir, false)
	action_requested.emit(&"weapon", target_cell, aim_dir, {"id": "hand", "weapon_class": "melee", "damage": 5, "knockback": 90.0, "range": 22.0})
func _trigger_interact() -> void:
	var aim_pos: Vector2 = get_global_mouse_position()
	if global_position.distance_to(aim_pos) > (REACH_TILES + 1.0) * 16.0:
		aim_pos = global_position + (aim_pos - global_position).normalized() * 20.0
	interact_requested.emit(Vector2i(floori(aim_pos.x / 16.0), floori(aim_pos.y / 16.0)))
func _consume_potion(def: Dictionary) -> void:
	if str(def.get("id", "")) == "item_fracture_detonator":
		action_requested.emit(&"place", Vector2i(floori(global_position.x / 16.0), floori(global_position.y / 16.0)), Vector2.DOWN, def)
		return
	var perm_hp: int = int(def.get("perm_max_hp", 0)); var perm_mp: int = int(def.get("perm_max_mana", 0))
	if perm_hp > 0 and progression != null:
		var r: Dictionary = progression.use_heart_crystal()
		if not bool(r.get("ok", false)):
			var ebf: Node = get_node_or_null("/root/EventBus")
			if ebf != null: ebf.emit_signal(&"toast_requested", str(r.get("reason", "Max HP cap")), Color(1.0, 0.55, 0.45))
			return
	if perm_mp > 0 and progression != null:
		var r2: Dictionary = progression.use_starlight_crystal()
		if not bool(r2.get("ok", false)):
			var ebf2: Node = get_node_or_null("/root/EventBus")
			if ebf2 != null: ebf2.emit_signal(&"toast_requested", str(r2.get("reason", "Max Mana cap")), Color(1.0, 0.55, 0.45))
			return
	if not inventory.consume_selected(1): return
	var heal_mult: float = 1.20 if (skills != null and skills.has_perk("artisan")) else 1.0
	hp = mini(get_max_hp(), hp + int(roundf(float(int(def.get("heal_hp", 0))) * heal_mult)))
	mana = mini(get_max_mana(), mana + int(roundf(float(int(def.get("heal_mana", 0))) * heal_mult)))
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play_pickup")
	emit_stats()
func _show_swing(aim_dir: Vector2, heavy: bool = false) -> void:
	if _swing_arc == null: return
	_swing_arc.rotation = aim_dir.angle()
	_swing_arc.scale = Vector2(1.45, 1.45) if heavy else Vector2.ONE
	_swing_arc.color = Color(1.0, 0.72, 0.34, 0.78) if heavy else Color(1.0, 0.92, 0.65, 0.55)
	_swing_arc.visible = true; _swing_timer = 0.16 if heavy else 0.12
func pickup_item(item_id: String, qty: int) -> bool:
	if inventory.add_item(item_id, qty) > 0:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("play_pickup")
		return true
	return false
func take_damage(raw_dmg: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if _invuln_timer > 0.0: return
	var bonus: Dictionary = inventory.compute_stat_bonuses()
	var dodge_chance: float = minf(InventoryComponent.MAX_DODGE_CAP, float(bonus.get("dodge", 0.0)))
	if dodge_chance > 0.0 and randf() < dodge_chance:
		var ebd: Node = get_node_or_null("/root/EventBus")
		if ebd != null: ebd.emit_signal(&"damage_number_requested", global_position, "DODGE!", Color(0.62, 0.92, 1.0))
		_invuln_timer = 0.35; return
	var guarded: bool = _guard_timer > 0.0
	var dmg: int = maxi(1, raw_dmg - int(get_defense() / 2))
	if guarded: dmg = maxi(1, int(roundf(float(dmg) * 0.25)))
	hp = maxi(0, hp - dmg); _invuln_timer = 0.45; _knockback_vel = knockback
	if paper_doll != null: paper_doll.trigger_hit_flash()
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play_hit")
	var ebh: Node = get_node_or_null("/root/EventBus")
	if ebh != null:
		ebh.emit_signal(&"damage_number_requested", global_position, ("GUARD! -%d" if guarded else "-%d") % dmg, Color(0.95, 0.84, 0.44) if guarded else Color(1.0, 0.36, 0.36))
		ebh.emit_signal(&"screen_shake_requested", 1.8 if guarded else 3.5)
		ebh.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.42, 0.38), 7, 56.0)
	var thorns_dmg: int = int(bonus.get("thorns", 0))
	if thorns_dmg > 0 and is_inside_tree():
		for en: Node in get_tree().get_nodes_in_group("enemies"):
			if en is Node2D and (en as Node2D).global_position.distance_to(global_position) <= 44.0 and en.has_method("take_damage"):
				en.call("take_damage", thorns_dmg, ((en as Node2D).global_position - global_position).normalized() * 60.0)
	if hp <= 0:
		player_died.emit(); hp = get_max_hp(); mana = get_max_mana()
		position = Vector2(float(respawn_cell.x) * 16.0 + 8.0, float(respawn_cell.y) * 16.0 + 8.0)
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal(&"toast_requested", "Knocked out! Kept gear & hotbar — backpack stored in Tombstone.", Color(1.0, 0.62, 0.48))
	emit_stats()
func get_max_hp() -> int: return base_max_hp + int(inventory.compute_stat_bonuses().get("max_hp", 0)) + (progression.get_perm_hp_bonus() if progression != null else 0)
func get_max_mana() -> int: return base_max_mana + int(inventory.compute_stat_bonuses().get("max_mana", 0)) + (progression.get_perm_mana_bonus() if progression != null else 0)
func get_defense() -> int: return int(inventory.compute_stat_bonuses().get("defense", 0)) + (skills.get_defense_bonus() if skills != null else 0)
func get_damage_bonus() -> int: return int(inventory.compute_stat_bonuses().get("damage", 0))
func emit_stats() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"player_stats_changed", hp, get_max_hp(), mana, get_max_mana(), stamina, get_defense())
