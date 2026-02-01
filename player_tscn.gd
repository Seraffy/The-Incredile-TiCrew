extends CharacterBody2D

const SPEED = 200
const GRAVITY = 1500
const JUMP_FORCE = -700

@onready var animation :=$AnimatedSprite2D as AnimatedSprite2D
var is_jump := false
func _physics_process(delta):
	velocity.y += GRAVITY * delta

	var direction = 0
	if Input.is_action_pressed("ui_right"):
		direction += 1
	if Input.is_action_pressed("ui_left"):
		direction -= 1

	

	if is_on_floor() and Input.is_action_just_pressed("ui_accept"):
		velocity.y = JUMP_FORCE
		is_jump = true
	elif is_on_floor():
		is_jump = false	
	if direction !=0:
		velocity.x = direction * SPEED
		animation.scale.x = direction
		if !is_jump:
			animation.play("Gla_Corre")
	elif is_jump:
		animation.play("jump")		
	else:  
		velocity.x = move_toward(velocity.x, 0, SPEED)	
		animation.play("Gla Parado")


	move_and_slide()
