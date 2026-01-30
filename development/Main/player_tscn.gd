extends CharacterBody2D

const SPEED = 200
const GRAVITY = 1000
const JUMP_FORCE = -700

func _physics_process(delta):
	velocity.y += GRAVITY * delta

	var direction = 0
	if Input.is_action_pressed("ui_right"):
		direction += 1
	if Input.is_action_pressed("ui_left"):
		direction -= 1

	velocity.x = direction * SPEED

	if is_on_floor() and Input.is_action_just_pressed("ui_accept"):
		velocity.y = JUMP_FORCE

	move_and_slide()
