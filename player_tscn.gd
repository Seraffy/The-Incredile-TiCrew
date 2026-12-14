extends CharacterBody2D
## Player do Gla — movimento de plataforma simples.

const SPEED := 260.0
const GRAVITY := 1500.0
const JUMP_FORCE := -720.0

var ativo := false ## vira true quando a fase começa (main.gd controla)
var invencivel := false

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D


func _physics_process(delta: float) -> void:
	if not ativo:
		velocity = Vector2.ZERO
		return

	velocity.y += GRAVITY * delta

	var direction := Input.get_axis("ui_left", "ui_right")
	# Aceita A/D além das setas
	if Input.is_key_pressed(KEY_A):
		direction = -1.0
	elif Input.is_key_pressed(KEY_D):
		direction = 1.0

	if is_on_floor() and (Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)):
		velocity.y = JUMP_FORCE
		get_tree().call_group("jogo", "tocar", "pulo")

	if direction != 0.0:
		velocity.x = direction * SPEED
		animation.flip_h = direction < 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED)

	# Animação conforme o estado (só troca quando muda, pra não travar no frame 1)
	var alvo := "Gla Parado"
	if not is_on_floor():
		alvo = "jump"
	elif direction != 0.0:
		alvo = "Gla_Corre"
	if animation.animation != alvo:
		animation.play(alvo)

	move_and_slide()


func levar_dano(origem_x: float) -> void:
	## Empurrão pra trás + piscando invencível por 1.5s. Quem conta as vidas é o main.gd.
	if invencivel:
		return
	invencivel = true
	velocity.x = signf(global_position.x - origem_x) * 320.0
	if velocity.x == 0.0:
		velocity.x = -320.0
	velocity.y = -380.0
	var tween := create_tween().set_loops(6)
	tween.tween_property(animation, "modulate:a", 0.25, 0.125)
	tween.tween_property(animation, "modulate:a", 1.0, 0.125)
	await get_tree().create_timer(1.5).timeout
	invencivel = false
	animation.modulate.a = 1.0
