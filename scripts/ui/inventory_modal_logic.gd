class_name InventoryModalLogic
extends RefCounted
## InventoryModalLogic — filtering, grid cursor stepping & header refresh for InventoryModal (P2-T2).


static func filter_items(
	gs: Node, tab: StringName, flt: StringName
) -> Array[ItemInstance]:
	var out: Array[ItemInstance] = []
	if gs == null:
		return out
	for item_v: Variant in gs.get("inventory_items") as Array:
		if not (item_v is ItemInstance):
			continue
		var item: ItemInstance = item_v as ItemInstance
		if tab != &"ALL" and item.equip_slot != tab:
			continue
		if flt == &"SOCKETABLE" and item.rune_socket_count <= 0:
			continue
		if flt == &"RELIC_MYTHIC" and item.rarity != &"RELIC" and item.rarity != &"MYTHIC":
			continue
		out.append(item)
	return out


static func step_grid_index(current: int, count: int, cols: int, step: Vector2i) -> int:
	if count <= 0:
		return 0
	var next_idx: int = current
	if step.x != 0:
		next_idx = posmod(current + step.x, count)
	elif step.y > 0:
		next_idx = current + cols if current + cols < count else current % cols
	elif step.y < 0:
		next_idx = current - cols
		while next_idx < 0:
			next_idx += cols
		while next_idx + cols < count and current - cols < 0:
			next_idx += cols
	return clampi(next_idx, 0, count - 1)


static func refresh_headers(
	modal: Node, ui: Dictionary, gs: Node, tab_keys: Array[StringName],
	active_tab_idx: int, filter_key: StringName, status_msg: String
) -> void:
	(ui["lbl_title"] as Label).text = InventoryModalView.t(modal, &"INV_TITLE")
	(ui["lbl_hints"] as Label).text = InventoryModalView.t(modal, &"INV_CONTROLS_HINT")
	var tabs: Array = ui["tab_labels"] as Array
	for i: int in range(tabs.size()):
		var lbl: Label = tabs[i] as Label
		var tab_text: String = InventoryModalView.t(modal, tab_keys[i])
		lbl.text = "[%s]" % tab_text if i == active_tab_idx else tab_text
		InventoryModalView.style_tab_label(lbl, i == active_tab_idx)
	(ui["lbl_filter"] as Label).text = InventoryModalView.t(modal, &"INV_FILTER_LABEL", {"filter": InventoryModalView.t(modal, filter_key)})
	var eq_parts: PackedStringArray = PackedStringArray()
	for slot: StringName in ItemInstance.VALID_SLOTS:
		var eq: ItemInstance = gs.call("get_equipped_item", slot) as ItemInstance if gs != null else null
		var nm: String = InventoryModalView.item_label(modal, eq) if eq != null else InventoryModalView.t(modal, &"INV_SLOT_EMPTY")
		eq_parts.append("%s: %s" % [String(slot).capitalize(), nm])
	(ui["lbl_equipped"] as Label).text = InventoryModalView.t(modal, &"INV_EQUIPPED_BAR", {"summary": " | ".join(eq_parts)})
	var r_parts: PackedStringArray = PackedStringArray()
	for rid: StringName in InventoryState.RUNE_ORDER:
		var cnt: int = int(gs.call("get_rune_count", rid)) if gs != null else 0
		if cnt > 0:
			var r_def: Dictionary = InventoryState.get_rune_def(rid)
			r_parts.append("%s x%d" % [InventoryModalView.t(modal, r_def.get("name_key", rid) as StringName), cnt])
	(ui["lbl_rune_pouch"] as Label).text = InventoryModalView.t(modal, &"INV_RUNE_POUCH_LABEL", {
		"runes": ", ".join(r_parts) if not r_parts.is_empty() else InventoryModalView.t(modal, &"INV_RUNE_POUCH_EMPTY"),
	})
	(ui["lbl_status"] as Label).text = status_msg


static func collect_available_runes(gs: Node) -> Array[StringName]:
	var out: Array[StringName] = []
	if gs == null:
		return out
	for rid: StringName in InventoryState.RUNE_ORDER:
		if int(gs.call("get_rune_count", rid)) > 0:
			out.append(rid)
	return out
