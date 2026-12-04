extends Area2D
## Climbable zone, used by ladders and hanging vines. Tells the player when
## they overlap it and exposes the climbable range from the Top/Bottom markers.
## Move the Top/Bottom markers if an instance's climbable range needs adjusting.
## Zones rotated sideways (e.g. a vine laid horizontally as decoration) disable
## themselves, since there's nothing to climb up or down.

const MAX_TILT := 0.3  # radians


func _ready() -> void:
	if absf(wrapf(global_rotation, -PI, PI)) > MAX_TILT:
		monitoring = false
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_top_y() -> float:
	return $Top.global_position.y


func get_bottom_y() -> float:
	return $Bottom.global_position.y


func get_center_x() -> float:
	return $Top.global_position.x


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and not body.ladders.has(self):
		body.ladders.append(self)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		body.ladders.erase(self)
