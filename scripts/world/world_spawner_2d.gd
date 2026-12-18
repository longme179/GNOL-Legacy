class_name WorldSpawner2D
extends Node
## WorldSpawner2D — Day/Night Spawns, Shrine Waves, Boomerang, Critical Hits, 3-Hit Combo & Micro-Hitstop (v4.8.1).

var entities_root: Node2D = null
var chunk_mgr: ChunkManager2D = null
var player: PlayerController2D = null
var day_night: DayNightCycle2D = null
var vfx: VfxDirector2D = null
var prog_hub: ProgressionHub = null
var housed_npcs: Dictionary = {} # npc_id -> {"x": int, "y": int}
var _spawn_timer: float = 3.5


func _ready() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null: eb.connect(&"enemy_killed", _on_enemy_killed)


func _exit_tree() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null and eb.is_connected(&"enemy_killed", _on_enemy_killed): eb.disconnect(&"enemy_killed", _on_enemy_killed)


func _on_enemy_killed(_eid: String, pos: Vector2) -> void:
	if prog_hub != null and chunk_mgr != null:
		var ev: StringName = day_night.active_event if day_night != null else &"NONE"
		prog_hub.on_enemy_killed(pos, chunk_mgr.active_floor, ev, spawn_drop)


func setup(p_root: Node2D, p_chunks: ChunkManager2D, p_player: PlayerController2D, p_dn: DayNightCycle2D) -> void:
	entities_root = p_root; chunk_mgr = p_chunks; player = p_player; day_night = p_dn


func _process(delta: float) -> void:
	if player == null or chunk_mgr == null or entities_root == null: return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var is_mine: bool = chunk_mgr.active_floor > 0
		var phase: StringName = day_night.get_phase_name() if day_night != null else &"DAY"
		var is_night: bool = (day_night != null and day_night.is_night()) or phase == &"DUSK"
		var is_bm: bool = day_night != null and day_night.active_event == &"BLOOD_MOON"
		_spawn_timer = 2.8 if is_bm else (4.2 if (is_night or is_mine) else 18.0)
		_try_spawn_ambient_enemy(is_night, is_bm, is_mine)


func spawn_drop(world_pos: Vector2, item_id: String, qty: int = 1) -> void:
	if entities_root == null or item_id.is_empty() or qty <= 0: return
	var d: DroppedItem2D = DroppedItem2D.new()
	d.setup(world_pos + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)), item_id, qty)
	entities_root.add_child(d)


func spawn_projectile(origin: Vector2, dir: Vector2, speed: float, dmg: int, kb: float, player_owned: bool, col: Color, pierce: int = 1, pierce_terrain: bool = false, proj_kind: String = "") -> void:
	if entities_root == null: return
	var p: Projectile2D = Projectile2D.new()
	p.setup(origin, dir, speed, dmg, kb, player_owned, col, pierce, pierce_terrain, proj_kind)
	entities_root.add_child(p)


func spawn_boomerang(origin: Vector2, dir: Vector2, speed: float, dmg: int, kb: float) -> void:
	if entities_root == null or player == null: return
	var p: Projectile2D = Projectile2D.new()
	p.setup_boomerang(origin, dir, speed, dmg, kb, player)
	entities_root.add_child(p)


func spawn_shrine_enemy(sp_pos: Vector2, biome_id: String) -> void:
	if entities_root == null: return
	var gd: Node = get_node_or_null("/root/GameData")
	var enemies: Dictionary = gd.get("enemies_by_id") as Dictionary if gd != null else {}
	if enemies.is_empty(): return
	var pool: Array[Dictionary] = []
	for ed_v: Variant in enemies.values():
		var ed: Dictionary = ed_v as Dictionary
		if str(ed.get("biome", "")) == biome_id: pool.append(ed)
	if pool.is_empty(): pool.append(enemies.values()[0] as Dictionary)
	var chosen: Dictionary = pool[randi() % pool.size()]
	var fl: int = chunk_mgr.active_floor if chunk_mgr != null else 0
	var mult: float = 1.0 + float(fl) * 0.12
	var e: EnemyAI2D = EnemyAI2D.new()
	e.setup(chosen, sp_pos, spawn_drop, spawn_projectile, mult)
	e.chunk_mgr = chunk_mgr
	entities_root.add_child(e)


func perform_melee_swing(origin: Vector2, aim_dir: Vector2, dmg: int, kb: float, is_crit: bool = false, is_heavy: bool = false) -> int:
	var dir_n: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.DOWN
	var hits: int = 0
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if not (n is Node2D): continue
		var e: Node2D = n as Node2D
		var diff: Vector2 = e.global_position - origin
		if diff.length() <= 42.0 and (diff.length() < 10.0 or diff.normalized().dot(dir_n) >= 0.08):
			if e.has_method("take_damage"):
				var kdir: Vector2 = (dir_n * 0.6 + diff.normalized() * 0.4).normalized() if diff.length() > 1.0 else dir_n
				e.call("take_damage", dmg, kdir * kb, is_crit)
				hits += 1
				if vfx != null: vfx.spawn_hit_spark(e.global_position - kdir * 4.0, kdir, Color(1.0, 0.78, 0.30) if is_crit else Color(1.0, 0.92, 0.70), is_crit or is_heavy)
	if vfx != null: vfx.melee_impact(origin, dir_n, hits, is_crit, is_heavy)
	return hits


func summon_minion(dmg: int) -> void:
	if entities_root == null or player == null: return
	var cap: int = prog_hub.get_minion_cap(player.inventory) if prog_hub != null else 2
	var existing: Array[Node] = get_tree().get_nodes_in_group("summons")
	while existing.size() >= cap:
		var old: Node = existing.pop_front() as Node
		if is_instance_valid(old): old.queue_free()
	var m: SummonMinion2D = SummonMinion2D.new()
	m.add_to_group("summons"); m.setup(player, dmg, spawn_projectile); entities_root.add_child(m)


func spawn_boss(boss_id: String, around_pos: Vector2) -> bool:
	if entities_root == null: return false
	if not get_tree().get_nodes_in_group("bosses").is_empty():
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal(&"toast_requested", "A Boss is already active!", Color(1.0, 0.55, 0.45))
		return false
	var gd: Node = get_node_or_null("/root/GameData")
	var bosses: Dictionary = gd.get("bosses_by_id") as Dictionary if gd != null else {}
	var def: Dictionary = bosses.get(boss_id, {}) as Dictionary
	if def.is_empty(): return false
	var b: BossStateMachine2D = BossStateMachine2D.new()
	b.setup(def, around_pos + Vector2(0.0, -96.0), spawn_drop, spawn_projectile)
	entities_root.add_child(b)
	return true


func spawn_initial_npcs(saved_housed: Dictionary = {}) -> void:
	housed_npcs = saved_housed.duplicate(true)
	if not housed_npcs.has("npc_guide_lyra"): housed_npcs["npc_guide_lyra"] = {"x": -2, "y": -2}
	_rebuild_surface_npcs()


func try_assign_npc_to_room(center_cell: Vector2i) -> String:
	for pos_v: Variant in housed_npcs.values():
		var pd: Dictionary = pos_v as Dictionary
		if Vector2(center_cell).distance_to(Vector2(float(pd.get("x", 0)), float(pd.get("y", 0)))) <= 5.0: return ""
	var gd: Node = get_node_or_null("/root/GameData")
	var npcs: Dictionary = gd.get("npcs_by_id") as Dictionary if gd != null else {}
	for nid_v: Variant in npcs.keys():
		var nid: String = str(nid_v)
		if not housed_npcs.has(nid):
			housed_npcs[nid] = {"x": center_cell.x, "y": center_cell.y}
			_rebuild_surface_npcs()
			var eb: Node = get_node_or_null("/root/EventBus")
			if eb != null: eb.emit_signal(&"npc_housing_updated", housed_npcs.size())
			return str((npcs[nid] as Dictionary).get("name", nid))
	return ""


func clear_floor_entities(keep_npcs_on_surface: bool) -> void:
	if not get_tree().get_nodes_in_group("bosses").is_empty():
		var eb: Node = get_node_or_null("/root/EventBus")
		if eb != null: eb.emit_signal(&"boss_defeated", "", "")
	for grp: String in ["enemies", "bosses", "projectiles", "dropped_items"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n): n.queue_free()
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n):
			(n as Node2D).visible = keep_npcs_on_surface
			(n as Node2D).set_physics_process(keep_npcs_on_surface)


func _rebuild_surface_npcs() -> void:
	for n: Node in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n): n.queue_free()
	var gd: Node = get_node_or_null("/root/GameData")
	var npcs: Dictionary = gd.get("npcs_by_id") as Dictionary if gd != null else {}
	for nid_v: Variant in housed_npcs.keys():
		var nid: String = str(nid_v)
		var def: Dictionary = npcs.get(nid, {}) as Dictionary
		if def.is_empty(): continue
		var pos_d: Dictionary = housed_npcs[nid] as Dictionary
		var actor: NpcActor2D = NpcActor2D.new()
		actor.setup(def, chunk_mgr.cell_to_world_center(Vector2i(int(pos_d.get("x", -2)), int(pos_d.get("y", -2)))))
		entities_root.add_child(actor)


func _try_spawn_ambient_enemy(is_night: bool, is_bm: bool, is_mine: bool) -> void:
	if not is_mine and not is_night and not is_bm:
		if randf() > 0.06: return
	var cap: int = 12 if is_bm else (8 if (is_night or is_mine) else 1)
	if get_tree().get_nodes_in_group("enemies").size() >= cap: return
	var pcell: Vector2i = chunk_mgr.world_to_cell(player.global_position)
	if not is_mine and Vector2(pcell).length() < (18.0 if not is_night else 9.0) and not is_bm: return
	var ang: float = randf() * TAU; var dist: float = randf_range(125.0, 210.0)
	var sp_pos: Vector2 = player.global_position + Vector2(cos(ang), sin(ang)) * dist
	var sp_cell: Vector2i = chunk_mgr.world_to_cell(sp_pos)
	var c: Dictionary = chunk_mgr.get_cell_data(sp_cell)
	if int(c.get("wall", -1)) >= 0 or int(c.get("ground", 0)) in [5, 6, 13]: return
	var gd: Node = get_node_or_null("/root/GameData")
	var enemies: Dictionary = gd.get("enemies_by_id") as Dictionary if gd != null else {}
	if enemies.is_empty(): return
	var bm: Dictionary = chunk_mgr.generator.get_biome_for_cell(sp_cell, chunk_mgr.active_floor)
	var bm_id: String = str(bm.get("id", "mossy_guildlands"))
	var pool: Array[Dictionary] = []
	for ed_v: Variant in enemies.values():
		var ed: Dictionary = ed_v as Dictionary
		if str(ed.get("biome", "")) == bm_id or is_night: pool.append(ed)
	if pool.is_empty(): pool.append(enemies.values()[0] as Dictionary)
	var chosen: Dictionary = pool[randi() % pool.size()]
	var mult: float = (1.0 + float(chunk_mgr.active_floor) * 0.12) * (1.35 if is_bm else 1.0)
	var e: EnemyAI2D = EnemyAI2D.new()
	e.setup(chosen, sp_pos, spawn_drop, spawn_projectile, mult)
	e.chunk_mgr = chunk_mgr
	entities_root.add_child(e)


func handle_weapon_attack(aim_dir: Vector2, dmg: int, item_def: Dictionary) -> void:
	var wclass: String = str(item_def.get("weapon_class", "melee"))
	var mult: float = prog_hub.get_global_damage_mult(wclass) if prog_hub != null else 1.0
	var bonus: Dictionary = player.inventory.compute_stat_bonuses() if player != null else {}
	if wclass == "magic": mult *= float(bonus.get("magic_mult", 1.0))
	if player != null and player.food_buffs != null: mult *= player.food_buffs.get_damage_mult()
	var sel_sl: Dictionary = player.inventory.get_selected_slot() if player != null else {}
	var pref_id: String = str(sel_sl.get("prefix", ""))
	if not pref_id.is_empty(): mult *= float(ReforgeTinkerSystem.get_prefix_def(pref_id).get("dmg_mult", 1.0))
	mult *= StratumSaveManager.get_infusion_mult(sel_sl)
	var is_heavy: bool = bool(item_def.get("heavy_charge", false))
	var is_fin: bool = bool(item_def.get("combo_finisher", false))
	if is_heavy: mult *= 1.40
	if is_fin: mult *= 1.25
	var crit_chance: float = 0.10 + (0.12 if (prog_hub != null and prog_hub.skills.get_level("combat") >= 3) else 0.0)
	var is_crit: bool = is_heavy or (randf() < crit_chance)
	if is_crit: mult *= 1.50
	var scaled_dmg: int = maxi(1, int(roundf(float(dmg) * mult)))
	var mcost: int = int(item_def.get("mana_cost", 0))
	if mcost > 0:
		if player.mana < mcost:
			var eb: Node = get_node_or_null("/root/EventBus")
			if eb != null: eb.emit_signal(&"toast_requested", "Not enough Mana!", Color(0.55, 0.72, 1.0))
			return
		player.mana -= mcost; player.emit_stats()
	var ad: Node = get_node_or_null("/root/AudioDirector")
	if ad != null: ad.call("play", "bow_shoot" if wclass == "ranged" else ("magic_cast" if wclass == "magic" else ("boomerang_throw" if wclass == "boomerang" else ("swing_heavy" if (is_heavy or is_fin) else "swing"))))
	if wclass == "ranged": spawn_projectile(player.global_position, aim_dir, 260.0, scaled_dmg, 90.0, true, Color(1.0, 0.80, 0.30) if is_crit else Color(0.95, 0.86, 0.45), 1)
	elif wclass == "magic": spawn_projectile(player.global_position, aim_dir, 225.0, scaled_dmg, 80.0, true, Color(0.48, 0.85, 1.0), 2)
	elif wclass == "boomerang": spawn_boomerang(player.global_position, aim_dir, float(item_def.get("proj_speed", 250.0)), scaled_dmg, 95.0)
	elif wclass == "summon": summon_minion(scaled_dmg)
	else:
		perform_melee_swing(player.global_position, aim_dir, scaled_dmg, 240.0 if (is_heavy or is_fin) else 150.0, is_crit, is_heavy or is_fin)
