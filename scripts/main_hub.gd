extends Node2D
## Main hub: puts the player in front of the door they last used (or the door
## of the level they just completed) and shows the "how to enter" prompt once
## per play session. The candles above the doors show level completion
## themselves (see candle.gd, level_scene).

const PROMPT_TEXT := "Press SPACE or the RIGHT button on a controller at a door to enter"
## World-space area of the hub's floor tile row (y -180..0) across the visible room.
const PROMPT_RECT := Rect2(0, -180, 3840, 180)
## In world pixels; the hub camera's 0.5 zoom shows it at half this size.
const PROMPT_FONT_SIZE := 52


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


## The prompt is placed in the world, inside the strip of dark floor tiles
## below the knight's feet, so it never covers the knight whatever the window shape.
func _show_prompt() -> void:
	var label := SceneManager.make_prompt_label(PROMPT_TEXT, PROMPT_FONT_SIZE)
	label.position = PROMPT_RECT.position
	label.size = PROMPT_RECT.size
	label.z_index = 25
	add_child(label)
	SceneManager.fade_out_prompt(label)
