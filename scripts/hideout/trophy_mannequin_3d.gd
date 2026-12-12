class_name TrophyMannequin3D
extends Node3D
## TrophyMannequin3D — non-input 9-slot PaperDollRig display stand for outfits & visitor mannequins (P3-T4).

var mannequin_id: String = ""
var preset_index: int = -1
var display_label: String = ""
var dye_palette_id: String = TransmogProfile.DEFAULT_DYE_ID
var slot_dyes: Dictionary = {}
var equipped_cosmetics: Dictionary = {}
var facing_rot: int = 0
var grid_cell: Vector2i = Vector2i.ZERO

var _entry: Dictionary = {}
var _registry: ResourceRegistry = null
var _rig: PaperDollRig = null
var _stand_base: MeshInstance3D = null


func _ready() -> void:
	_bind_nodes()
	if _rig != null:
		_rig.follow_global_events = false


func configure(entry: Dictionary, registry: ResourceRegistry = null) -> void:
	_bind_nodes()
	_registry = registry if registry != null else _load_fallback_registry()
	_entry = entry.duplicate(true)
	mannequin_id = str(entry.get("mannequin_id", ""))
	grid_cell = Vector2i(int(entry.get("x", 0)), int(entry.get("z", 0)))
	facing_rot = HideoutGridManager.normalize_rot(int(entry.get("rot", 0)))
	preset_index = int(entry.get("preset_index", -1))
	display_label = str(entry.get("label", "")).strip_edges()
	dye_palette_id = str(entry.get("dye_palette_id", entry.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID))).strip_edges()
	if dye_palette_id.is_empty():
		dye_palette_id = TransmogProfile.DEFAULT_DYE_ID
	var raw_sd: Variant = entry.get("slot_dyes", {})
	slot_dyes = (raw_sd as Dictionary).duplicate(true) if raw_sd is Dictionary else {}
	var raw_cos: Variant = entry.get("equipped_cosmetics", entry.get("cosmetics", {}))
	equipped_cosmetics = (raw_cos as Dictionary).duplicate(true) if raw_cos is Dictionary else {}
	if str(equipped_cosmetics.get("body", "")).strip_edges().is_empty():
		equipped_cosmetics["body"] = "cosmetic_body_base"
	_apply_to_rig()


func apply_transmog_preset(gs: Node, p_idx: int, registry: ResourceRegistry = null) -> void:
	var idx: int = clampi(p_idx, 0, TransmogProfile.PRESET_COUNT - 1)
	var preset: Dictionary = TransmogProfile.get_preset(gs, idx)
	var updated: Dictionary = _entry.duplicate(true)
	updated["preset_index"] = idx
	updated["label"] = str(preset.get("label", ""))
	updated["dye_palette_id"] = str(preset.get("global_dye_id", TransmogProfile.DEFAULT_DYE_ID))
	updated["slot_dyes"] = (preset.get("slot_dyes", {}) as Dictionary).duplicate(true)
	updated["equipped_cosmetics"] = (preset.get("cosmetics", {}) as Dictionary).duplicate(true)
	configure(updated, registry)


func set_facing_rot(rot: int) -> void:
	facing_rot = HideoutGridManager.normalize_rot(rot)
	if _rig != null:
		_rig.apply_facing(rot_to_facing(facing_rot))


static func rot_to_facing(rot: int) -> Vector2i:
	var r: int = HideoutGridManager.normalize_rot(rot)
	if r == 90:
		return GridCoords.DIR_WEST
	if r == 180:
		return GridCoords.DIR_NORTH
	if r == 270:
		return GridCoords.DIR_EAST
	return GridCoords.DIR_SOUTH


func get_rig() -> PaperDollRig:
	_bind_nodes()
	return _rig


func get_cell() -> Vector2i:
	return grid_cell


func get_entry() -> Dictionary:
	return _entry.duplicate(true)


func get_inspection_text() -> String:
	var reg: ResourceRegistry = _registry if _registry != null else _load_fallback_registry()
	var label_txt: String = display_label
	if label_txt.is_empty():
		if preset_index >= 0:
			label_txt = HideoutPropBuilder.t(self, &"MANNEQUIN_PRESET_LABEL", {"index": preset_index + 1})
		else:
			label_txt = HideoutPropBuilder.t(self, &"MANNEQUIN_DEFAULT_LABEL")
	var facing_dir: String = GridCoords.facing_to_label(rot_to_facing(facing_rot))
	var header: String = HideoutPropBuilder.t(self, &"MANNEQUIN_INSPECT_HEADER", {
		"label": label_txt,
		"dir": facing_dir,
	})
	var dye_rec: Dictionary = reg.get_dye_palette(dye_palette_id)
	var dye_key: String = str(dye_rec.get("name_key", dye_palette_id.to_upper()))
	var dye_line: String = HideoutPropBuilder.t(self, &"MANNEQUIN_INSPECT_DYE", {
		"dye": HideoutPropBuilder.t(self, StringName(dye_key)),
	})
	var slot_names: PackedStringArray = PackedStringArray()
	for s: StringName in ResourceRegistryCosmetics.VALID_SLOTS:
		var cid: String = str(equipped_cosmetics.get(String(s), "")).strip_edges()
		if cid.is_empty():
			continue
		var cdef: Dictionary = reg.get_cosmetic(cid)
		var nk: String = str(cdef.get("name_key", ""))
		slot_names.append(HideoutPropBuilder.t(self, StringName(nk)) if not nk.is_empty() else cid)
	var slots_line: String = HideoutPropBuilder.t(self, &"MANNEQUIN_INSPECT_SLOTS", {
		"count": slot_names.size(),
		"slots": ", ".join(slot_names),
	})
	return HideoutPropBuilder.t(self, &"MANNEQUIN_INSPECT_BODY", {
		"header": header,
		"dye": dye_line,
		"slots": slots_line,
	})


func _apply_to_rig() -> void:
	if _rig == null:
		return
	_rig.follow_global_events = false
	var preset: Dictionary = {
		"cosmetics": equipped_cosmetics,
		"global_dye_id": dye_palette_id,
		"slot_dyes": slot_dyes,
	}
	TransmogProfile.apply_preset_to_rig(_rig, preset, _registry, null)
	_rig.apply_facing(rot_to_facing(facing_rot))
	_rig.set_anim_state(&"idle")
	if _stand_base != null:
		_stand_base.rotation_degrees.y = -float(facing_rot)


func _load_fallback_registry() -> ResourceRegistry:
	var reg: ResourceRegistry = ResourceRegistry.new()
	reg.load_all()
	return reg


func _bind_nodes() -> void:
	_stand_base = get_node_or_null("StandBase") as MeshInstance3D
	_rig = get_node_or_null("PaperDollRig") as PaperDollRig
	if _rig != null:
		_rig.follow_global_events = false
