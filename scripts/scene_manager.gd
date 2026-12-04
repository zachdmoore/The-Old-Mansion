extends CanvasLayer
## Autoload (registered as "SceneManager" in project.godot).
## Handles fading between rooms and remembers state that must survive scene changes.

const FADE_TIME := 0.35
const HUB_SCENE := "res://scenes/conservatory_scenes/main_hub.tscn"
## After the last candle goes out: pause this long (s), then fade out this slowly (s).
const LEVEL_END_PAUSE := 1.0
const LEVEL_END_FADE := 1.2

## door_id of the last door the player went through ("" if none yet).
var last_door_id: String = ""
## Level scene the player just completed, so the hub can place them at its
## door. Cleared by the hub once used.
var return_from_scene: String = ""
## True once the hub's "how to enter a door" prompt has been shown this session.
var hub_prompt_shown := false
## Scene paths of completed levels (this play session only).
var completed_levels: Dictionary = {}

var _fade: ColorRect
var _transitioning := false
var _level_ending := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	_register_input_actions()


func is_transitioning() -> bool:
	return _transitioning


func is_level_complete(level_scene: String) -> bool:
	return completed_levels.has(level_scene)


## Mark a level complete, pause, then fade slowly back to the hub.
func complete_level(level_scene: String) -> void:
	if _level_ending:
		return
	_level_ending = true
	completed_levels[level_scene] = true
	await get_tree().create_timer(LEVEL_END_PAUSE).timeout
	return_from_scene = level_scene
	await go_to(HUB_SCENE, "", LEVEL_END_FADE)
	_level_ending = false


## Fade to black (over fade_out seconds), switch to scene_path, then fade back in.
func go_to(scene_path: String, from_door_id: String = "", fade_out: float = FADE_TIME) -> void:
	if _transitioning:
		return
	_transitioning = true
	last_door_id = from_door_id

	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, fade_out)
	await tween.finished

	get_tree().change_scene_to_file(scene_path)
	# Wait for the new scene to be in the tree before revealing it.
	await get_tree().process_frame
	await get_tree().process_frame

	tween = create_tween()
	tween.tween_property(_fade, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	_transitioning = false


## Gameplay input actions, defined here so they don't depend on hand-editing
## the input map in project.godot.
##   move_left / move_right: arrow keys, D-pad, left stick
##   move_up / move_down:    arrow keys, D-pad, left stick (ladder climbing)
##   jump:       Space, bottom face button (Xbox A / PlayStation Cross)
##   interact:   Space, right face button (Xbox B / PlayStation Circle) — doors, candles
## Space is in both jump and interact; character.gd gives interact priority
## while the player is standing in a door.
func _register_input_actions() -> void:
	_add_action("move_left", 0.25, [
		_key(KEY_LEFT), _joy_button(JOY_BUTTON_DPAD_LEFT), _joy_axis(JOY_AXIS_LEFT_X, -1.0)])
	_add_action("move_right", 0.25, [
		_key(KEY_RIGHT), _joy_button(JOY_BUTTON_DPAD_RIGHT), _joy_axis(JOY_AXIS_LEFT_X, 1.0)])
	_add_action("move_up", 0.5, [
		_key(KEY_UP), _joy_button(JOY_BUTTON_DPAD_UP), _joy_axis(JOY_AXIS_LEFT_Y, -1.0)])
	_add_action("move_down", 0.5, [
		_key(KEY_DOWN), _joy_button(JOY_BUTTON_DPAD_DOWN), _joy_axis(JOY_AXIS_LEFT_Y, 1.0)])
	_add_action("jump", 0.5, [_key(KEY_SPACE), _joy_button(JOY_BUTTON_A)])
	_add_action("interact", 0.5, [_key(KEY_SPACE), _joy_button(JOY_BUTTON_B)])


func _add_action(action: StringName, deadzone: float, events: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, deadzone)
	for event in events:
		InputMap.action_add_event(action, event)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	return event


func _joy_button(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event


func _joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event
