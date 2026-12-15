class_name FocusGuard
extends Node
## FocusGuard — Zero-Mouse keyboard focus keeper for modals and menus.
##
## Ensures that whenever an active modal/menu root is visible, keyboard focus never
## escapes to null (e.g., after window Alt-Tab or scene visibility transitions).
## Never binds or checks mouse buttons.

static var _next_seq: int = 0

var _active_root: Control = null
var _preferred_control: Control = null
var _activation_seq: int = 0
var _restore_pending: bool = false
var _is_restoring: bool = false
var _suppressed: bool = false
var _last_restore_frame: int = -1
var _consecutive_restores: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"gnol_focus_guards")
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.gui_focus_changed.connect(_on_gui_focus_changed)


func _process(_delta: float) -> void:
	if not _is_active() or _suppressed:
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var current_owner: Control = viewport.gui_get_focus_owner()
	if _should_yield_to_other_guard(current_owner):
		return
	if current_owner == null or not _is_valid_child_focus(current_owner):
		restore_focus()


func set_active_focus_root(root: Control, preferred: Control = null) -> void:
	_next_seq += 1
	_activation_seq = _next_seq
	_active_root = root
	_preferred_control = preferred
	_suppressed = false
	_consecutive_restores = 0
	restore_focus()


func clear_active_focus_root(root: Control) -> void:
	if _active_root == root:
		_active_root = null
		_preferred_control = null
		_restore_pending = false
		_suppressed = false
		_consecutive_restores = 0
		var viewport: Viewport = get_viewport()
		if viewport != null:
			var owner_ctrl: Control = viewport.gui_get_focus_owner()
			if owner_ctrl != null and is_instance_valid(root) and root.is_ancestor_of(owner_ctrl):
				owner_ctrl.release_focus()


func restore_focus() -> void:
	if not _is_active() or _is_restoring or _suppressed:
		return
	var viewport: Viewport = get_viewport()
	var current_owner: Control = viewport.gui_get_focus_owner() if viewport != null else null
	if _should_yield_to_other_guard(current_owner):
		return
	var frame_now: int = Engine.get_process_frames()
	if frame_now - _last_restore_frame <= 1:
		_consecutive_restores += 1
		if _consecutive_restores > 4:
			_suppressed = true
			return
	else:
		_consecutive_restores = 1
	_last_restore_frame = frame_now
	var target: Control = null
	if _preferred_control != null and _can_grab_focus(_preferred_control):
		target = _preferred_control
	else:
		target = _find_first_focusable(_active_root)
	if target != null:
		_is_restoring = true
		target.grab_focus()
		_is_restoring = false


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


func _deferred_restore_focus() -> void:
	_restore_pending = false
	restore_focus()


func _on_gui_focus_changed(control: Control) -> void:
	if not _is_active():
		return
	if control != null and _is_valid_child_focus(control):
		_preferred_control = control
		_consecutive_restores = 0
		_suppressed = false
		return
	if _is_restoring or _suppressed or _restore_pending:
		return
	if _should_yield_to_other_guard(control):
		return
	_restore_pending = true
	call_deferred("_deferred_restore_focus")


func _is_active() -> bool:
	return _active_root != null and is_instance_valid(_active_root) and _active_root.is_visible_in_tree()


func _should_yield_to_other_guard(focus_ctrl: Control) -> bool:
	if focus_ctrl != null and is_instance_valid(focus_ctrl) and focus_ctrl.is_visible_in_tree() and not _is_valid_child_focus(focus_ctrl):
		if _get_canvas_layer(focus_ctrl) > _get_canvas_layer(_active_root):
			return true
	if not is_inside_tree() or get_tree() == null:
		return false
	var my_layer: int = _get_canvas_layer(_active_root)
	for node: Node in get_tree().get_nodes_in_group(&"gnol_focus_guards"):
		if node == self or not (node is FocusGuard):
			continue
		var other: FocusGuard = node as FocusGuard
		if not other._is_active():
			continue
		var other_layer: int = other._get_canvas_layer(other._active_root)
		if other_layer > my_layer:
			return true
		if other_layer == my_layer and other._activation_seq > _activation_seq:
			return true
		if focus_ctrl != null and other._is_valid_child_focus(focus_ctrl) and other._activation_seq >= _activation_seq:
			return true
	return false


func _get_canvas_layer(node: Node) -> int:
	var cur: Node = node
	while cur != null and is_instance_valid(cur):
		if cur is CanvasLayer:
			return (cur as CanvasLayer).layer
		cur = cur.get_parent()
	return 0


func _is_valid_child_focus(control: Control) -> bool:
	if not _is_active() or control == null or not is_instance_valid(control):
		return false
	return (_active_root == control or _active_root.is_ancestor_of(control)) and _can_grab_focus(control)


func _can_grab_focus(control: Control) -> bool:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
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

func _exit_tree() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_focus_changed.is_connected(_on_gui_focus_changed): vp.gui_focus_changed.disconnect(_on_gui_focus_changed)
