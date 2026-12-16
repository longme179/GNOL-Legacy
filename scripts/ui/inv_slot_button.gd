class_name InvSlotButton
extends Button
## InvSlotButton — Drag-and-Drop enabled Inventory/Hotbar slot button (v4.7.0).

signal slot_dropped(from_idx: int, to_idx: int)

var slot_index: int = -1
var item_id: String = ""
var item_qty: int = 0
var preview_icon: Texture2D = null


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_id.is_empty() or item_qty <= 0 or slot_index < 0:
		return null
	var preview: Control = Control.new()
	preview.custom_minimum_size = Vector2(36, 36)
	var tr: TextureRect = TextureRect.new()
	tr.texture = preview_icon
	tr.custom_minimum_size = Vector2(32, 32)
	tr.position = Vector2(-16, -16)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.modulate = Color(1.0, 1.0, 1.0, 0.88)
	preview.add_child(tr)
	set_drag_preview(preview)
	return {"kind": "inv_slot", "from_idx": slot_index}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var d: Dictionary = data as Dictionary
	return str(d.get("kind", "")) == "inv_slot" and int(d.get("from_idx", -1)) >= 0


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var from_idx: int = int((data as Dictionary).get("from_idx", -1))
	if from_idx >= 0 and slot_index >= 0 and from_idx != slot_index:
		slot_dropped.emit(from_idx, slot_index)
