extends Node
## InputManager — programmatic, keyboard-only InputMap owner (Autoload #3).
##
## - Registers every gameplay action in InputMap at _ready(); no [input] section in project.godot.
## - Two presets: STANDARD_WASD (WASD/Arrows + 1-6/JKL skills) and VIM_HJKL (HJKL/Arrows + 1-6).
## - Zero-mouse UX: hides the cursor on any key press. Mouse buttons are never bound.
## - Mirrors the preset's movement letters into ui_up/ui_down/ui_left/ui_right for focus navigation.

const PRESET_STANDARD: StringName = &"STANDARD_WASD"
const PRESET_VIM: StringName = &"VIM_HJKL"
const ACTION_DEADZONE: float = 0.5
const ALLOW_HOLD_REPEAT: bool = true
const MOVE_STEPS: Dictionary = {
	&"move_north": Vector2i(0, -1),
	&"move_south": Vector2i(0, 1),
	&"move_west": Vector2i(-1, 0),
	&"move_east": Vector2i(1, 0),
}
const UI_MIRROR: Dictionary = {
	&"move_north": &"ui_up",
	&"move_south": &"ui_down",
	&"move_west": &"ui_left",
	&"move_east": &"ui_right",
}

var current_preset: StringName = PRESET_STANDARD
var _ui_mirror_events: Dictionary = {} # ui action StringName -> Array[InputEventKey]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rebuild_input_map()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed:
		_hide_cursor_for_keyboard()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Switches STANDARD_WASD <-> VIM_HJKL, rebuilds InputMap, emits EventBus.input_preset_changed.
func toggle_preset() -> StringName:
	set_preset(PRESET_VIM if current_preset == PRESET_STANDARD else PRESET_STANDARD)
	return current_preset


func set_preset(preset_id: StringName) -> void:
	if preset_id != PRESET_STANDARD and preset_id != PRESET_VIM:
		push_warning("InputManager: unknown preset '%s', keeping '%s'." % [preset_id, current_preset])
		return
	current_preset = preset_id
	_rebuild_input_map()
	EventBus.input_preset_changed.emit(current_preset)


## i18n key for the HUD preset label (HUD_PRESET_WASD / HUD_PRESET_VIM).
func get_preset_title_key() -> StringName:
	return &"HUD_PRESET_VIM" if current_preset == PRESET_VIM else &"HUD_PRESET_WASD"


## (0,-1) North, (0,1) South, (-1,0) West, (1,0) East, else Vector2i.ZERO.
func get_cardinal_step_from_event(event: InputEvent) -> Vector2i:
	if event == null:
		return Vector2i.ZERO
	for action: StringName in MOVE_STEPS.keys():
		if event.is_action_pressed(action, ALLOW_HOLD_REPEAT):
			return MOVE_STEPS[action] as Vector2i
	return Vector2i.ZERO


## Full action -> keycode table for a preset (also used by docs/tests to print the keymap).
func get_bindings(preset_id: StringName) -> Dictionary:
	var vim: bool = preset_id == PRESET_VIM
	var bindings: Dictionary = {
		&"move_north": [KEY_K, KEY_UP] if vim else [KEY_W, KEY_UP],
		&"move_south": [KEY_J, KEY_DOWN] if vim else [KEY_S, KEY_DOWN],
		&"move_west": [KEY_H, KEY_LEFT] if vim else [KEY_A, KEY_LEFT],
		&"move_east": [KEY_L, KEY_RIGHT] if vim else [KEY_D, KEY_RIGHT],
		&"action_confirm": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE],
		&"action_wait": [KEY_SPACE, KEY_PERIOD],
		&"action_pause": [KEY_ESCAPE],
		&"action_toggle_mute": [KEY_M],
		&"action_cycle_dye": [KEY_F2],
		&"action_toggle_preset": [KEY_F3],
		&"action_quick_save": [KEY_F5],
		&"action_photo_mode": [KEY_F12],
		&"target_next": [KEY_TAB],
		&"action_inventory": [KEY_I],
		&"action_codex": [KEY_C],
		&"action_runesmith": [KEY_G],
		&"action_wardrobe": [KEY_U],
		&"ui_tab_prev": [KEY_Q],
		&"ui_tab_next": [KEY_E],
		&"action_socket_rune": [KEY_R],
		&"action_drop_item": [KEY_X, KEY_BACKSPACE],
		&"action_filter_inventory": [KEY_F],
		&"action_hideout_build": [KEY_B],
		&"action_rotate_furniture": [KEY_R],
		&"action_stow_furniture": [KEY_X, KEY_BACKSPACE],
		&"action_catalog_prev": [KEY_BRACKETLEFT],
		&"action_catalog_next": [KEY_BRACKETRIGHT],
		&"action_daily_terminal": [KEY_T],
		&"action_hall_of_fame": [KEY_V],
		&"action_commend_hideout": [KEY_C],
		&"action_prestige": [KEY_P],
	}
	var standard_skill_letters: Array[int] = [KEY_J, KEY_K, KEY_L]
	for i: int in range(6):
		var keys: Array[int] = [KEY_1 + i]
		if not vim and i < standard_skill_letters.size():
			keys.append(standard_skill_letters[i])
		bindings[StringName("skill_%d" % (i + 1))] = keys
	return bindings


func _rebuild_input_map() -> void:
	var bindings: Dictionary = get_bindings(current_preset)
	for action: StringName in bindings.keys():
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, ACTION_DEADZONE)
		for keycode: int in bindings[action]:
			InputMap.action_add_event(action, _make_key_event(keycode))
	_rebuild_ui_mirror(bindings)


## Letters use physical keycodes in STANDARD (ZQSD on AZERTY), logical keycodes in VIM (h/j/k/l letters).
func _make_key_event(keycode: int) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	var is_letter: bool = keycode >= KEY_A and keycode <= KEY_Z
	if is_letter and current_preset == PRESET_STANDARD:
		event.physical_keycode = keycode as Key
	else:
		event.keycode = keycode as Key
	return event


func _rebuild_ui_mirror(bindings: Dictionary) -> void:
	for ui_action: StringName in _ui_mirror_events.keys():
		if not InputMap.has_action(ui_action):
			continue
		for old_event: InputEventKey in _ui_mirror_events[ui_action]:
			InputMap.action_erase_event(ui_action, old_event)
	_ui_mirror_events.clear()
	for move_action: StringName in UI_MIRROR.keys():
		var ui_action: StringName = UI_MIRROR[move_action]
		if not InputMap.has_action(ui_action):
			continue
		var added: Array[InputEventKey] = []
		for keycode: int in bindings[move_action]:
			if keycode < KEY_A or keycode > KEY_Z:
				continue # arrows are already part of the built-in ui_* actions
			var event: InputEventKey = _make_key_event(keycode)
			InputMap.action_add_event(ui_action, event)
			added.append(event)
		_ui_mirror_events[ui_action] = added


func _hide_cursor_for_keyboard() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE):
		return
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
