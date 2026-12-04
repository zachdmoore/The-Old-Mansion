extends Area2D
## A door the player can enter by pressing "interact" while standing in it.
## Leave target_scene empty for a door that does nothing (yet).

## Scene to load when entered, e.g. "res://scenes/library.tscn".
@export_file("*.tscn") var target_scene: String = ""
## Unique name used to put the player back in front of this door.
@export var door_id: String = ""


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func is_active() -> bool:
	return target_scene != ""


## Where the player should stand when coming back through this door.
func get_spawn_position() -> Vector2:
	return $SpawnPoint.global_position


func interact(player: Node) -> void:
	if not is_active() or SceneManager.is_transitioning():
		return
	player.set_physics_process(false)
	SceneManager.play_sfx(SceneManager.SFX_DOOR)
	SceneManager.go_to(target_scene, door_id)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and is_active():
		body.current_interactable = self


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") and body.current_interactable == self:
		body.current_interactable = null
