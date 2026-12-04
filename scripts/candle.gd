extends Node2D
## A candle.
## In a level: the player puts it out with "interact". When every candle in the
## level is out, the level is complete and the player is sent back to the hub.
## In the hub: set level_scene and the candle instead shows whether that level
## is complete (lit = not yet, out = complete). Hub candles can't be interacted with.

@export var lit_texture: Texture2D
@export var unlit_texture: Texture2D
## Hub only: the level this candle tracks. Leave empty for a candle inside a level.
@export_file("*.tscn") var level_scene: String = ""

var lit := true


func _ready() -> void:
	if level_scene != "":
		$InteractArea.queue_free()
		_set_lit(not SceneManager.is_level_complete(level_scene))
		return
	add_to_group("level_candles")
	$InteractArea.body_entered.connect(_on_body_entered)
	$InteractArea.body_exited.connect(_on_body_exited)
	_set_lit(true)


func interact(player: Node) -> void:
	if not lit:
		return
	_set_lit(false)
	SceneManager.play_sfx(SceneManager.SFX_CANDLE_OUT)
	if player.current_interactable == self:
		player.current_interactable = null
	if _all_candles_out():
		SceneManager.complete_level(get_tree().current_scene.scene_file_path)


func _set_lit(value: bool) -> void:
	lit = value
	$Sprite2D.texture = lit_texture if lit else unlit_texture


func _all_candles_out() -> bool:
	for candle in get_tree().get_nodes_in_group("level_candles"):
		if candle.lit:
			return false
	return true


const PROMPT_TEXT := "Press SPACE or the RIGHT button to douse the candle"


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and lit:
		body.current_interactable = self
		if not SceneManager.candle_prompt_shown:
			SceneManager.candle_prompt_shown = true
			SceneManager.show_screen_prompt(PROMPT_TEXT)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.current_interactable == self:
		body.current_interactable = null
