class_name PlayerController2D
extends CharacterBody2D
## PlayerController2D — Top-Down 2D player: 3-Hit Combo, Perfect Parry, Grappling Hook, Dash Ghosts & Food Buffs (v4.8.1).
const BASE_SPEED: float = 84.0; const DASH_SPEED: float = 200.0; const DASH_DURATION: float = 0.16
const DASH_COOLDOWN: float = 0.65; const HEAVY_CHARGE_SEC: float = 0.70; const REACH_TILES: float = 4.2
const PARRY_WINDOW_SEC: float = 0.22; const COMBO_WINDOW_SEC: float = 0.85
signal action_requested(kind: StringName, target_cell: Vector2i, aim_dir: Vector2, item_def: Dictionary)
signal interact_requested(target_cell: Vector2i)
signal player_died()
var inventory: InventoryComponent = InventoryComponent.new(); var progression: ProgressionState = null; var skills: SkillMasterySystem = null
var food_buffs: FoodBuffSystem = null; var hud_ref: Hud2D = null; var vfx_ref: VfxDirector2D = null
var paper_doll: PaperDoll2D = null; var camera: Camera2D = null
var _grapple_line: Line2D = null; var _grapple_vis_t: float = 0.0
var _dash_spd_cur: float = DASH_SPEED; var _swing_timer: float = 0.0; var base_max_hp: int = 100; var base_max_mana: int = 50
var hp: int = 100; var mana: int = 50; var stamina: float = 100.0; var respawn_cell: Vector2i = Vector2i.ZERO
var _mana_regen_accum: float = 0.0; var _dash_timer: float = 0.0; var _dash_cd: float = 0.0; var _ghost_cd: float = 0.0
var _guard_timer: float = 0.0; var _parry_window: float = 0.0; var _combo_step: int = 0; var _combo_reset_t: float = 0.0
var _dash_dir: Vector2 = Vector2.DOWN; var _use_cd: float = 0.0; var _invuln_timer: float = 0.0
var _charge_timer: float = 0.0; var _charging_heavy: bool = false; var _knockback_vel: Vector2 = Vector2.ZERO; var ui_blocks_world: bool = false
func _ready() -> void:
	add_to_group("player"); y_sort_enabled = true; collision_layer = 2; collision_mask = 1
	var cs: CollisionShape2D = CollisionShape2D.new(); var circ: CircleShape2D = CircleShape2D.new(); circ.radius = 4.8; cs.shape = circ; add_child(cs)
	paper_doll = PaperDoll2D.new(); paper_doll.name = "PaperDoll2D"; add_child(paper_doll)
	add_child(ActorShadow.make(11.0))
	_grapple_line = Line2D.new(); _grapple_line.width = 2.0; _grapple_line.default_color = Color(0.92, 0.78, 0.42, 0.92); _grapple_line.visible = false; add_child(_grapple_line)
	camera = Camera2D.new(); camera.name = "Camera2D"; camera.zoom = Vector2(3.0, 3.0); camera.position_smoothing_enabled = true; camera.position_smoothing_speed = 9.0; add_child(camera)
	emit_stats()
func _physics_process(delta: float) -> void:
	if _use_cd > 0.0: _use_cd = maxf(0.0, _use_cd - delta)
	if _dash_cd > 0.0: _dash_cd = maxf(0.0, _dash_cd - delta)
	if _guard_timer > 0.0: _guard_timer = maxf(0.0, _guard_timer - delta)
	if _parry_window > 0.0: _parry_window = maxf(0.0, _parry_window - delta)
	if _invuln_timer > 0.0: _invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _combo_reset_t > 0.0:
		_combo_reset_t = maxf(0.0, _combo_reset_t - delta)
		if _combo_reset_t <= 0.0: _combo_step = 0
	if _grapple_vis_t > 0.0:
		_grapple_vis_t = maxf(0.0, _grapple_vis_t - delta)
		if _grapple_vis_t <= 0.0 and _grapple_line != null: _grapple_line.visible = false
	if _swing_timer > 0.0: _swing_timer = maxf(0.0, _swing_timer - delta)
	var max_m: int = get_max_mana()
	if mana < max_m:
		var regen_rate: float = (8.0 if (skills != null and skills.has_perk("archmage")) else 5.0) + (food_buffs.get_mana_regen_bonus() if food_buffs != null else 0.0)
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
		_dash_timer = maxf(0.0, _dash_timer - delta); velocity = _dash_dir * _dash_spd_cur
		_ghost_cd -= delta
		if _ghost_cd <= 0.0 and vfx_ref != null:
			_ghost_cd = 0.04; vfx_ref.spawn_dash_ghost(global_position, Color(1.0, 0.86, 0.48, 0.6) if _grapple_vis_t > 0.0 else Color(0.62, 0.88, 1.0, 0.6), paper_doll.get_sprite() if paper_doll != null else null)
	else:
		var spd_b: float = float(bonus.get("speed", 0.0)) + (skills.get_speed_bonus() if skills != null else 0.0) + (food_buffs.get_speed_bonus() if food_buffs != null else 0.0)
		velocity = move_dir * (BASE_SPEED + spd_b) + _knockback_vel
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 480.0 * delta)
	move_and_slide()
	if paper_doll != null: paper_doll.update_motion(velocity, _swing_timer > 0.0, delta); paper_doll.set_charge(_charge_timer / HEAVY_CHARGE_SEC if _charging_heavy else 0.0)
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
	var eb: Node = get_node_or_null("/root/EventBus"); var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "shield_raise" if off_id == "off_aegis_shield" else "dash", 1.0, -2.0)
	if off_id == "off_aegis_shield":
		_guard_timer = 0.65; _parry_window = PARRY_WINDOW_SEC
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position, Color(0.94, 0.82, 0.42), 10, 48.0)
	elif off_id == "off_flare_lantern":
		if eb != null:
			eb.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.92, 0.56), 16, 110.0)
			eb.emit_signal(&"toast_requested", "Flare Pulse illuminated nearby caverns!", Color(1.0, 0.90, 0.55))
	elif off_id == "off_grappling_hook":
		var to_m: Vector2 = get_global_mouse_position() - global_position
		var gdir: Vector2 = to_m.normalized() if to_m.length_squared() > 1.0 else Vector2.DOWN
		var dist: float = clampf(to_m.length(), 48.0, 128.0)
		_dash_dir = gdir; _dash_spd_cur = DASH_SPEED * 1.65; _dash_timer = clampf(dist / _dash_spd_cur, 0.14, 0.24)
		_ghost_cd = 0.0; _invuln_timer = maxf(_invuln_timer, _dash_timer + 0.08)
		if _grapple_line != null:
			_grapple_line.points = PackedVector2Array([Vector2.ZERO, gdir * dist])
			_grapple_line.visible = true; _grapple_vis_t = 0.22
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position + gdir * dist, Color(0.95, 0.80, 0.42), 10, 62.0)
	else:
		_dash_spd_cur = DASH_SPEED; _dash_timer = DASH_DURATION; _ghost_cd = 0.0; _invuln_timer = maxf(_invuln_timer, DASH_DURATION + 0.06)
		var dir: Vector2 = velocity.normalized() if velocity.length_squared() > 4.0 else (get_global_mouse_position() - global_position).normalized()
		_dash_dir = dir if dir.length_squared() > 0.01 else Vector2.DOWN
		if eb != null: eb.emit_signal(&"vfx_burst_requested", global_position, Color(0.68, 0.90, 1.0), 8, 64.0)
	emit_stats()
func _trigger_primary_action(heavy_charge: bool = false) -> void:
	var sl: Dictionary = inventory.get_selected_slot(); var gd: Node = get_node_or_null("/root/GameData"); var item_id: String = str(sl.get("id", ""))
	var def: Dictionary = (gd.call("get_item", item_id) as Dictionary).duplicate() if (gd != null and not item_id.is_empty()) else {}
	if heavy_charge: def["heavy_charge"] = true
	var aim_pos: Vector2 = get_global_mouse_position(); var aim_dir: Vector2 = (aim_pos - global_position).normalized()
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
		if global_position.distance_to(aim_pos) <= REACH_TILES * 16.0: _show_swing(aim_dir, 0); action_requested.emit(&"tool", target_cell, aim_dir, def)
		return
	if itype == "weapon":
		var is_fin: bool = false
		if str(def.get("weapon_class", "melee")) == "melee":
			_combo_step = (_combo_step + 1) % 3; _combo_reset_t = COMBO_WINDOW_SEC
			is_fin = (_combo_step == 0)
			if is_fin: def["combo_finisher"] = true
		_show_swing(aim_dir, 3 if (heavy_charge or is_fin) else (1 + _combo_step % 2)); action_requested.emit(&"weapon", target_cell, aim_dir, def); return
	_show_swing(aim_dir, 1)
	action_requested.emit(&"weapon", target_cell, aim_dir, {"id": "hand", "weapon_class": "melee", "damage": 5, "knockback": 90.0, "range": 22.0})
func _trigger_interact() -> void:
	var aim_pos: Vector2 = get_global_mouse_position()
	if global_position.distance_to(aim_pos) > (REACH_TILES + 1.0) * 16.0: aim_pos = global_position + (aim_pos - global_position).normalized() * 20.0
	interact_requested.emit(Vector2i(floori(aim_pos.x / 16.0), floori(aim_pos.y / 16.0)))
func _consume_potion(def: Dictionary) -> void:
	if str(def.get("id", "")) == "item_fracture_detonator":
		action_requested.emit(&"place", Vector2i(floori(global_position.x / 16.0), floori(global_position.y / 16.0)), Vector2.DOWN, def); return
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
	var bid: String = str(def.get("buff_id", ""))
	if not bid.is_empty() and food_buffs != null: food_buffs.apply_meal_buff(bid)
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "consume")
	AnimatedFx2D.spawn(vfx_ref, "heal_aura", global_position, 0.42); emit_stats()
func _show_swing(aim_dir: Vector2, style: int) -> void:
	_swing_timer = 0.16 if style == 3 else 0.12
	if vfx_ref != null: vfx_ref.spawn_swing_trail(global_position + Vector2(0.0, -5.0), aim_dir, style)
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null and style == 0: ad.call("play", "swing_tool")
func pickup_item(item_id: String, qty: int) -> bool:
	if inventory.add_item(item_id, qty) > 0:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("play_pickup")
		return true
	return false
func take_damage(raw_dmg: int, knockback: Vector2 = Vector2.ZERO) -> void:
	if _invuln_timer > 0.0: return
	if _parry_window > 0.0:
		_parry_window = 0.0; _invuln_timer = 0.45; stamina = minf(100.0, stamina + 15.0); mana = mini(get_max_mana(), mana + 10)
		var ebp: Node = get_node_or_null("/root/EventBus")
		if ebp != null:
			ebp.emit_signal(&"damage_number_requested", global_position, "PARRY!", Color(1.0, 0.86, 0.32))
			ebp.emit_signal(&"screen_shake_requested", 3.6); ebp.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.88, 0.36), 14, 88.0)
		if vfx_ref != null: vfx_ref.spawn_shockwave(global_position, Color(1.0, 0.86, 0.34, 0.92), 2.6); vfx_ref.trigger_hitstop(0.07); vfx_ref.flash_screen(Color(1.0, 0.9, 0.5, 0.28), 0.22)
		var adp: Node = get_node_or_null("/root/AudioDirector")
		if adp != null: adp.call("play", "parry")
		AnimatedFx2D.spawn(vfx_ref, "shield_parry", global_position, 0.72)
		if is_inside_tree():
			for en: Node in get_tree().get_nodes_in_group("enemies"):
				if en is Node2D and (en as Node2D).global_position.distance_to(global_position) <= 58.0 and en.has_method("take_damage"):
					en.call("take_damage", maxi(8, int(roundf(float(raw_dmg) * 1.5))), ((en as Node2D).global_position - global_position).normalized() * 170.0, true)
		emit_stats(); return
	var bonus: Dictionary = inventory.compute_stat_bonuses()
	var dodge_chance: float = minf(InventoryComponent.MAX_DODGE_CAP, float(bonus.get("dodge", 0.0)) + (food_buffs.get_dodge_bonus() if food_buffs != null else 0.0))
	if dodge_chance > 0.0 and randf() < dodge_chance:
		var addg: Node = get_node_or_null("/root/AudioDirector")
		if addg != null: addg.call("play", "dodge_whoosh")
		var ebd: Node = get_node_or_null("/root/EventBus")
		if ebd != null: ebd.emit_signal(&"damage_number_requested", global_position, "DODGE!", Color(0.62, 0.92, 1.0))
		_invuln_timer = 0.35; return
	var guarded: bool = _guard_timer > 0.0; var dmg: int = maxi(1, raw_dmg - int(get_defense() / 2))
	if guarded: dmg = maxi(1, int(roundf(float(dmg) * 0.25)))
	hp = maxi(0, hp - dmg); _invuln_timer = 0.45; _knockback_vel = knockback
	if paper_doll != null: paper_doll.trigger_hit_flash()
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "shield_block" if guarded else "hurt")
	if vfx_ref != null and not guarded: vfx_ref.trigger_hitstop(0.035); vfx_ref.flash_screen(Color(0.85, 0.08, 0.06, 0.20), 0.24); vfx_ref.camera_kick(knockback, 3.0)
	var ebh: Node = get_node_or_null("/root/EventBus")
	if ebh != null:
		ebh.emit_signal(&"damage_number_requested", global_position, ("GUARD! -%d" if guarded else "-%d") % dmg, Color(0.95, 0.84, 0.44) if guarded else Color(1.0, 0.36, 0.36))
		ebh.emit_signal(&"screen_shake_requested", 1.8 if guarded else 3.5); ebh.emit_signal(&"vfx_burst_requested", global_position, Color(1.0, 0.42, 0.38), 7, 56.0)
	var thorns_dmg: int = int(bonus.get("thorns", 0))
	if thorns_dmg > 0 and is_inside_tree():
		for en2: Node in get_tree().get_nodes_in_group("enemies"):
			if en2 is Node2D and (en2 as Node2D).global_position.distance_to(global_position) <= 44.0 and en2.has_method("take_damage"):
				en2.call("take_damage", thorns_dmg, ((en2 as Node2D).global_position - global_position).normalized() * 60.0)
	if hp <= 0:
		if ad != null: ad.call("play", "player_death")
		player_died.emit(); hp = get_max_hp(); mana = get_max_mana()
		position = Vector2(float(respawn_cell.x) * 16.0 + 8.0, float(respawn_cell.y) * 16.0 + 8.0)
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal(&"toast_requested", "Knocked out! Kept gear & hotbar — backpack stored in Tombstone.", Color(1.0, 0.62, 0.48))
	emit_stats()
func get_max_hp() -> int: return base_max_hp + int(inventory.compute_stat_bonuses().get("max_hp", 0)) + (progression.get_perm_hp_bonus() if progression != null else 0)
func get_max_mana() -> int: return base_max_mana + int(inventory.compute_stat_bonuses().get("max_mana", 0)) + (progression.get_perm_mana_bonus() if progression != null else 0) + (food_buffs.get_max_mana_bonus() if food_buffs != null else 0)
func get_defense() -> int: return int(inventory.compute_stat_bonuses().get("defense", 0)) + (skills.get_defense_bonus() if skills != null else 0) + (food_buffs.get_defense_bonus() if food_buffs != null else 0)
func get_damage_bonus() -> int: return int(inventory.compute_stat_bonuses().get("damage", 0))
func get_magnet_bonus() -> float: return float(inventory.compute_stat_bonuses().get("magnet_radius", 0.0))
func emit_stats() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.emit_signal(&"player_stats_changed", hp, get_max_hp(), mana, get_max_mana(), stamina, get_defense())
