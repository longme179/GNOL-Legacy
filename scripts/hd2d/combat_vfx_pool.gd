class_name CombatVfxPool
extends Node3D
## CombatVfxPool — fixed-size (<= 4) gl_compatibility CPUParticles3D burst pool & water shock director (P4-T2).

const MAX_POOL: int = 4
const BURST_SCENE_PATH: String = "res://scenes/vfx/elemental_burst_vfx.tscn"

const ELEMENTAL_EVENT_TYPES: Array[String] = [
	"lightning_hit",
	"lightning_arc",
	"oil_ignited",
	"tile_reaction",
	"actor_element_hit",
	"rune_triggered",
	"rune_storm_arc",
	"rune_glacier_ice",
	"arcane_water_pulse",
	"firestorm_spread",
	"mortar_hit",
	"elemental_seed",
]
const IMPACT_EVENT_TYPES: Array[String] = [
	"displacement_wall_slam",
	"displacement_pillar_slam",
	"displacement_pillar_toppled",
	"pillar_crush",
	"displacement_unit_collision",
	"player_skill_hit",
]

var _pool: Array[ElementalBurstVfx] = []
var _cursor: int = 0
var _tiles_root: Node3D = null
var _water_tween: Tween = null


func _ready() -> void:
	_prewarm_pool()
	var bus: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if bus != null and bus.has_signal(&"combat_turn_resolved"):
		var cb: Callable = Callable(self, "_on_combat_turn_resolved")
		if not bus.is_connected(&"combat_turn_resolved", cb):
			bus.connect(&"combat_turn_resolved", cb)


static func ensure_in_scene(parent: Node3D, tiles_root: Node3D = null) -> CombatVfxPool:
	if parent == null:
		return null
	var existing: CombatVfxPool = parent.get_node_or_null("CombatVfxPool") as CombatVfxPool
	if existing != null:
		if tiles_root != null:
			existing.set_tiles_root(tiles_root)
		return existing
	var pool: CombatVfxPool = CombatVfxPool.new()
	pool.name = "CombatVfxPool"
	pool.set_tiles_root(tiles_root)
	parent.add_child(pool)
	return pool


func set_tiles_root(tiles_root: Node3D) -> void:
	_tiles_root = tiles_root


func get_pool_size() -> int:
	return _pool.size()


func get_active_burst_count() -> int:
	var active: int = 0
	for burst: ElementalBurstVfx in _pool:
		if burst != null and burst.is_busy():
			active += 1
	return active


func play_burst_at_cell(element: StringName, cell: Vector2i) -> void:
	_prewarm_pool()
	if _pool.is_empty():
		return
	var chosen: ElementalBurstVfx = _pool[_cursor % _pool.size()]
	_cursor = (_cursor + 1) % _pool.size()
	if chosen != null:
		chosen.play_burst(element, GridCoords.cell_to_world(cell, 0.0))


func play_turn_report(report: Dictionary, tiles_override: Node3D = null) -> int:
	_prewarm_pool()
	var raw_events: Variant = report.get("events", [])
	if not (raw_events is Array):
		return 0
	var burst_queue: Array[Dictionary] = []
	var has_lightning_water: bool = false
	for ev_var: Variant in raw_events as Array:
		if not (ev_var is Dictionary):
			continue
		var ev: Dictionary = ev_var as Dictionary
		var ev_type: String = str(ev.get("type", ""))
		if ev_type in ["lightning_hit", "lightning_arc", "arcane_water_pulse", "rune_storm_arc"] or str(ev.get("bfs_chain_kind", "")) == "FLOOD_LIGHTNING":
			has_lightning_water = true
		if not ELEMENTAL_EVENT_TYPES.has(ev_type) and not IMPACT_EVENT_TYPES.has(ev_type):
			continue
		var cell: Vector2i = _extract_event_cell(ev)
		if cell.x < 0 or cell.y < 0:
			continue
		var el: StringName = _resolve_event_element(ev, ev_type)
		burst_queue.append({"element": el, "cell": cell, "priority": 0 if ELEMENTAL_EVENT_TYPES.has(ev_type) else 1})
	if has_lightning_water:
		pulse_water_shock(tiles_override if tiles_override != null else _tiles_root)
	var triggered: int = 0
	var seen_cells: Dictionary = {}
	for pass_prio: int in [0, 1]:
		for item: Dictionary in burst_queue:
			if triggered >= MAX_POOL:
				break
			if int(item["priority"]) != pass_prio:
				continue
			var c: Vector2i = item["cell"] as Vector2i
			if seen_cells.has(c) and burst_queue.size() > MAX_POOL:
				continue
			seen_cells[c] = true
			play_burst_at_cell(item["element"] as StringName, c)
			triggered += 1
	return triggered


func pulse_water_shock(tiles_root: Node3D = null) -> void:
	var root_node: Node3D = tiles_root if tiles_root != null else (get_parent().get_node_or_null("ArenaTiles") as Node3D if get_parent() != null else null)
	if root_node == null:
		return
	if _water_tween != null and _water_tween.is_valid():
		_water_tween.kill()
	_water_tween = null
	var matched_mats: Array[ShaderMaterial] = []
	for child: Node in root_node.get_children():
		if child is GeometryInstance3D:
			var mat: Material = (child as GeometryInstance3D).material_override
			if mat is ShaderMaterial:
				var smat: ShaderMaterial = mat as ShaderMaterial
				if smat.shader != null and smat.shader.resource_path.ends_with("water_ripple_compat.gdshader"):
					smat.set_shader_parameter("shock_pulse", 1.2)
					if not matched_mats.has(smat):
						matched_mats.append(smat)
	if not matched_mats.is_empty() and is_inside_tree() and DisplayServer.get_name() != "headless":
		_water_tween = create_tween()
		_water_tween.set_parallel(true)
		for smat: ShaderMaterial in matched_mats:
			_water_tween.tween_method(Callable(self, "_set_water_shock_param").bind(smat), 1.2, 0.0, 0.35)


func _set_water_shock_param(val: float, smat: ShaderMaterial) -> void:
	if smat != null:
		smat.set_shader_parameter("shock_pulse", val)


func _on_combat_turn_resolved(report: Dictionary) -> void:
	play_turn_report(report)


func _prewarm_pool() -> void:
	if _pool.size() >= MAX_POOL:
		return
	var packed: PackedScene = load(BURST_SCENE_PATH) as PackedScene
	if packed == null:
		return
	while _pool.size() < MAX_POOL:
		var inst: ElementalBurstVfx = packed.instantiate() as ElementalBurstVfx
		if inst == null:
			break
		inst.name = "BurstPool_%d" % _pool.size()
		add_child(inst)
		_pool.append(inst)


func _extract_event_cell(ev: Dictionary) -> Vector2i:
	for k: String in ["cell", "to_cell", "pillar_cell", "from_cell"]:
		if ev.has(k):
			var raw: Variant = ev[k]
			if raw is Vector2i:
				return raw as Vector2i
			if raw is Array and (raw as Array).size() >= 2:
				return Vector2i(int((raw as Array)[0]), int((raw as Array)[1]))
	return Vector2i(-1, -1)


func _resolve_event_element(ev: Dictionary, ev_type: String) -> StringName:
	for k: String in ["element", "damage_type"]:
		var val: String = str(ev.get(k, "")).strip_edges().to_upper()
		if not val.is_empty():
			return StringName(val)
	if ev_type == "lightning_hit" or ev_type == "lightning_arc" or ev_type == "rune_storm_arc":
		return &"LIGHTNING"
	if ev_type == "oil_ignited" or ev_type == "firestorm_spread" or ev_type == "mortar_hit":
		return &"FIRE"
	if ev_type == "rune_glacier_ice":
		return &"FROST"
	if ev_type == "arcane_water_pulse":
		return &"WATER"
	if ev_type == "displacement_pillar_slam" or ev_type == "displacement_pillar_toppled" or ev_type == "pillar_crush":
		return &"PILLAR"
	if ev_type == "displacement_wall_slam" or ev_type == "displacement_unit_collision":
		return &"FORCE"
	return &"PHYSICAL"

func _exit_tree() -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null and bus.is_connected(&"combat_turn_resolved", _on_combat_turn_resolved): bus.disconnect(&"combat_turn_resolved", _on_combat_turn_resolved)
