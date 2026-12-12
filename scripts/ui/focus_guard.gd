class_name FocusGuard
extends Node
## FocusGuard — Zero-Mouse keyboard focus keeper for modals and menus.
##
## Ensures that whenever an active modal/menu root is visible, keyboard focus never
## escapes to null (e.g., after window Alt-Tab or scene visibility transitions).
## Never binds or checks mouse buttons.

var _active_root: Control = null
var _preferred_control: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.gui_focus_changed.connect(_on_gui_focus_changed)


func _process(_delta: float) -> void:
	if _active_root == null or not _active_root.is_visible_in_tree():
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var current_owner: Control = viewport.gui_get_focus_owner()
	if current_owner == null or not _is_valid_child_focus(current_owner):
		restore_focus()


func set_active_focus_root(root: Control, preferred: Control = null) -> void:
	_active_root = root
	_preferred_control = preferred
	restore_focus()


func clear_active_focus_root(root: Control) -> void:
	if _active_root == root:
		_active_root = null
		_preferred_control = null
		var viewport: Viewport = get_viewport()
		if viewport != null:
			var owner_ctrl: Control = viewport.gui_get_focus_owner()
			if owner_ctrl != null and root.is_ancestor_of(owner_ctrl):
				owner_ctrl.release_focus()


func restore_focus() -> void:
	if _active_root == null or not _active_root.is_visible_in_tree():
		return
	if _preferred_control != null and _can_grab_focus(_preferred_control):
		_preferred_control.grab_focus()
		return
	var first_valid: Control = _find_first_focusable(_active_root)
	if first_valid != null:
		first_valid.grab_focus()


static func wire_vertical_focus_loop(buttons: Array[Button]) -> void:
	var count: int = buttons.size()
	if count == 0:
		return
	for i: int in range(count):
		var btn: Button = buttons[i]
		btn.focus_mode = Control.FOCUS_ALL
		var prev_btn: Button = buttons[(i - 1 + count) % count]
		var next_btn: Button = buttons[(i + 1) % count]
		btn.focus_neighbor_top = btn.get_path_to(prev_btn)
		btn.focus_neighbor_bottom = btn.get_path_to(next_btn)
		btn.focus_previous = btn.get_path_to(prev_btn)
		btn.focus_next = btn.get_path_to(next_btn)


func _on_gui_focus_changed(control: Control) -> void:
	if _active_root == null or not _active_root.is_visible_in_tree():
		return
	if control != null and _is_valid_child_focus(control):
		_preferred_control = control
	else:
		call_deferred("restore_focus")


func _is_valid_child_focus(control: Control) -> bool:
	if _active_root == null:
		return false
	return (_active_root == control or _active_root.is_ancestor_of(control)) and _can_grab_focus(control)


func _can_grab_focus(control: Control) -> bool:
	if control == null or not control.is_visible_in_tree():
		return false
	if control.focus_mode == Control.FOCUS_NONE:
		return false
	if control is BaseButton and (control as BaseButton).disabled:
		return false
	return true


func _find_first_focusable(node: Node) -> Control:
	if node is Control and _can_grab_focus(node as Control):
		return node as Control
	for child: Node in node.get_children():
		var found: Control = _find_first_focusable(child)
		if found != null:
			return found
	return null
