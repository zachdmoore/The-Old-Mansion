extends CanvasLayer
## Autoload (registered as "SceneManager" in project.godot).
## Handles fading between rooms and remembers state that must survive scene changes.

const FADE_TIME := 0.35
const HUB_SCENE := "res://scenes/conservatory_scenes/main_hub.tscn"
## After the last candle goes out: pause this long (s), then fade out this slowly (s).
const LEVEL_END_PAUSE := 1.0
const LEVEL_END_FADE := 1.2
## One-time hint prompts: visible this long (s), then fade out over PROMPT_FADE (s).
const PROMPT_DURATION := 4.0
const PROMPT_FADE := 0.6
const PROMPT_FONT := preload("res://assets/fonts/PixelOperator8.ttf")

## Background music: started once here and never stopped, so it keeps
## playing across scene changes.
const MUSIC := preload("res://assets/sounds/geoffharvey-finding-mithral-openworld-game-375527.mp3")
const MUSIC_VOLUME_DB := -8.0
## Sound effects, played through play_sfx().
const SFX_JUMP := preload("res://assets/sounds/u_qqkrn9bn55-jumplanding-398256.mp3")
const SFX_CANDLE_OUT := preload("res://assets/sounds/freesound_community-match-sizzle-02-104778.mp3")
const SFX_DOOR := preload("res://assets/sounds/two_hats-door-creak_1-632520.mp3")
## The jump clip has ~0.24 s of near-silence before the sound; skip it.
const SFX_JUMP_START := 0.23

## door_id of the last door the player went through ("" if none yet).
var last_door_id: String = ""
## Level scene the player just completed, so the hub can place them at its
## door. Cleared by the hub once used.
var return_from_scene: String = ""
## True once the hub's "how to enter a door" prompt has been shown this session.
var hub_prompt_shown := false
## True once the "douse the candle" prompt has been shown this session.
var candle_prompt_shown := false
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
	_start_music()


func _start_music() -> void:
	var stream: AudioStreamMP3 = MUSIC
	stream.loop = true
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = MUSIC_VOLUME_DB
	add_child(player)
	player.play()


## Play a one-shot sound effect. The player lives on this autoload, so the
## sound isn't cut off when the scene changes (e.g. the door creak).
## start_at skips that many seconds of the clip (to trim leading silence).
func play_sfx(stream: AudioStream, volume_db: float = 0.0, start_at: float = 0.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play(start_at)


func is_transitioning() -> bool:
	return _transitioning


## On-screen hint text: a label in the game's pixel font with a black outline.
func make_prompt_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", PROMPT_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", maxi(font_size / 4, 4))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	return label


## Keep node visible for PROMPT_DURATION seconds, fade it out, then free it.
func fade_out_prompt(node: CanvasItem) -> void:
	var tween := node.create_tween()
	tween.tween_interval(PROMPT_DURATION)
	tween.tween_property(node, "modulate:a", 0.0, PROMPT_FADE)
	tween.tween_callback(node.queue_free)


## Show a hint at the bottom of the screen in the current scene (freed with the scene).
func show_screen_prompt(text: String) -> void:
	var layer := CanvasLayer.new()
	get_tree().current_scene.add_child(layer)
	var label := make_prompt_label(text, 32)
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.position.y -= 60
	layer.add_child(label)
	fade_out_prompt(label)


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
	play_sfx(SFX_DOOR)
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
