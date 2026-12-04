extends Node2D
## Main hub: puts the player in front of the door they last used (or the door
## of the level they just completed) and shows the "how to enter" prompt once
## per play session. The candles above the doors show level completion
## themselves (see candle.gd, level_scene).

const PROMPT_TEXT := "Press SPACE or the RIGHT button on a controller at a door to enter"
const PROMPT_DURATION := 4.0
const PROMPT_FADE := 0.6


func _ready() -> void:
	_place_player_at_last_door()
	if not SceneManager.hub_prompt_shown:
		SceneManager.hub_prompt_shown = true
		_show_prompt()


func _place_player_at_last_door() -> void:
	var returning_from := SceneManager.return_from_scene
	SceneManager.return_from_scene = ""
	if SceneManager.last_door_id == "" and returning_from == "":
		return
	for door in $Doors.get_children():
		if (returning_from != "" and door.target_scene == returning_from) \
				or (returning_from == "" and door.door_id == SceneManager.last_door_id):
			$Player.global_position = door.get_spawn_position()
			$Player.velocity = Vector2.ZERO
			return


func _show_prompt() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var label := Label.new()
	label.text = PROMPT_TEXT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.position.y -= 80
	label.add_theme_font_override("font", load("res://assets/fonts/PixelOperator8.ttf"))
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)

	var tween := create_tween()
	tween.tween_interval(PROMPT_DURATION)
	tween.tween_property(label, "modulate:a", 0.0, PROMPT_FADE)
	tween.tween_callback(layer.queue_free)
