extends CharacterBody2D

const SCALE = 4
const SPEED = 200.0 * SCALE
const JUMP_VELOCITY = -450.0 * SCALE
const CLIMB_SPEED = 150.0 * SCALE

## Small upward hop when climbing off the top of a ladder, so the player
## lands on the floor above even if the ladder top is slightly misaligned.
const LADDER_TOP_HOP = -700.0
## How close (px) the feet must be to a ladder's top to count as "at the top".
const LADDER_TOP_ZONE = 60.0
## The ladder can still be grabbed with feet up to this far (px) below its bottom.
const LADDER_BOTTOM_TOLERANCE = 30.0
## After leaving a ladder, it can't be grabbed again for this long (s).
const REGRAB_DELAY = 0.25
## Climbing down through a floor: the spot this far (px) below the feet must
## be empty (so solid ground is never dropped through), and collisions stay
## off until the player is this far plus their own height below the floor.
const DROP_CHECK_DEPTH = 150.0
const PLAYER_HEIGHT = 100.0

## The door/candle the player is standing at, if any (set by door.gd / candle.gd).
## Must have an interact(player) method.
var current_interactable: Node = null
## Ladders the player currently overlaps; maintained by ladder.gd.
var ladders: Array[Node] = []

var climbing := false
var _ladder: Node = null
var _regrab_timer := 0.0
## While dropping through a floor: collisions come back once feet pass this y (INF = not dropping).
var _drop_until_y := INF
var _default_collision_mask := 0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	_default_collision_mask = collision_mask


func _physics_process(delta: float) -> void:
	_regrab_timer = maxf(_regrab_timer - delta, 0.0)

	if climbing:
		_climb(delta)
		return

	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta * SCALE

	if _try_grab_ladder():
		return

	# Enter a door / put out a candle. Checked before jumping so Space
	# interacts instead of jumping.
	if current_interactable and is_on_floor() and Input.is_action_just_pressed("interact"):
		current_interactable.interact(self)
		return

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		SceneManager.play_sfx(SceneManager.SFX_JUMP, 0.0, SceneManager.SFX_JUMP_START)

	# Get the input direction and handle the movement/deceleration.
	# Actions are defined in scene_manager.gd (_register_input_actions).
	var direction := Input.get_axis("move_left", "move_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
	_update_animation(direction)


## Pick idle/run/jump/fall and face the way the player is moving.
## Facing is kept when no direction is held, so the player stays turned left.
func _update_animation(direction: float) -> void:
	if direction < 0.0:
		_sprite.flip_h = true
	elif direction > 0.0:
		_sprite.flip_h = false

	if not is_on_floor():
		_sprite.play("jump" if velocity.y < 0.0 else "fall")
	elif direction != 0.0:
		_sprite.play("run")
	else:
		_sprite.play("idle")


# --- Ladders -----------------------------------------------------------------
# The player's origin is at their feet, so global_position.y is compared
# directly against each ladder's top/bottom.

func _try_grab_ladder() -> bool:
	if _regrab_timer > 0.0 or ladders.is_empty():
		return false
	var ladder := _nearest_ladder()
	var feet := global_position.y
	var top: float = ladder.get_top_y()

	# Hold up anywhere along the ladder (on the ground or in the air) to grab it.
	# Not from below a vine's dangling end, or the player would grab and fall repeatedly.
	if Input.is_action_pressed("move_up") and feet > top + LADDER_TOP_ZONE \
			and feet < ladder.get_bottom_y() + LADDER_BOTTOM_TOLERANCE:
		_start_climbing(ladder)
		return true

	# Hold down while standing on a thin floor with the ladder/vine continuing
	# below it to climb down through the floor.
	if Input.is_action_pressed("move_down") and is_on_floor() \
			and top <= feet + LADDER_TOP_ZONE \
			and ladder.get_bottom_y() > feet + DROP_CHECK_DEPTH \
			and _is_point_free(global_position + Vector2(0.0, DROP_CHECK_DEPTH)):
		_start_climbing(ladder)
		_drop_until_y = feet + DROP_CHECK_DEPTH + PLAYER_HEIGHT
		collision_mask = 0
		return true

	return false


func _is_point_free(point: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collision_mask = _default_collision_mask
	return get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _climb(_delta: float) -> void:
	if _drop_until_y != INF and global_position.y >= _drop_until_y:
		_drop_until_y = INF
		collision_mask = _default_collision_mask

	# Jump off: jump + left/right leaps that way; jump alone just lets go.
	if Input.is_action_just_pressed("jump"):
		var side := Input.get_axis("move_left", "move_right")
		_stop_climbing()
		if side != 0.0:
			velocity = Vector2(signf(side) * SPEED, JUMP_VELOCITY)
			SceneManager.play_sfx(SceneManager.SFX_JUMP, 0.0, SceneManager.SFX_JUMP_START)
		move_and_slide()
		return

	var vertical := Input.get_axis("move_up", "move_down")
	velocity = Vector2(0.0, vertical * CLIMB_SPEED)
	move_and_slide()

	# No climb animation yet: use idle, animating only while moving.
	if vertical != 0.0:
		_sprite.play("idle")
	else:
		_sprite.pause()

	var feet := global_position.y
	if feet <= _ladder.get_top_y():
		# Reached the top: step off onto the floor above.
		_stop_climbing()
		velocity.y = LADDER_TOP_HOP
	elif vertical > 0.0 and (feet >= _ladder.get_bottom_y() or is_on_floor()):
		# Climbed down past the bottom end, or onto a floor.
		_stop_climbing()


func _start_climbing(ladder: Node) -> void:
	climbing = true
	_ladder = ladder
	velocity = Vector2.ZERO
	_sprite.play("idle")
	global_position.x = ladder.get_center_x()


func _stop_climbing() -> void:
	climbing = false
	_ladder = null
	_regrab_timer = REGRAB_DELAY
	_drop_until_y = INF
	collision_mask = _default_collision_mask
	velocity = Vector2.ZERO
	_sprite.play()


func _nearest_ladder() -> Node:
	var best: Node = ladders[0]
	for ladder in ladders:
		if absf(ladder.get_center_x() - global_position.x) < absf(best.get_center_x() - global_position.x):
			best = ladder
	return best
