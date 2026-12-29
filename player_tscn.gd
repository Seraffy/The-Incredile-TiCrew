extends CharacterBody2D
## Player do Gla — movimento de plataforma simples + peido-boost.
## Aperte Shift (ou F) para soltar um peido que impulsiona o Gla pra frente.
## Cada boost gasta 1 carga; pegar café recarrega as cargas (main.gd chama
## recarregar_boost() quando o Gla pega um café).

signal cargas_boost_mudaram(atual: int, maximo: int)

const SPEED := 260.0
const GRAVITY := 1500.0
const JUMP_FORCE := -720.0

# --- Peido-boost (ajuste os valores pra deixar mais forte/fraco) ---
const BOOST_CARGAS_MAX := 3 ## quantas cargas o Gla pode guardar
const BOOST_VELOCIDADE := 780.0 ## velocidade horizontal durante o boost
const BOOST_DURACAO := 0.32 ## segundos que cada peido impulsiona
const BOOST_RECARGA := 0.45 ## tempo mínimo entre um boost e outro
const BOOST_SUBIDA_AEREA := -170.0 ## empurrãozinho pra cima ao peidar no ar

# --- Dano (valores do empurrão e da invencibilidade) ---
const DANO_EMPURRAO_X := 320.0
const DANO_EMPURRAO_Y := -380.0
const DANO_INVENCIVEL := 1.5 ## segundos piscando sem levar outro dano

var ativo := false ## vira true quando a fase começa (main.gd controla)
var invencivel := false
var cargas_boost := BOOST_CARGAS_MAX

var _boost_restante := 0.0
var _boost_recarga_restante := 0.0
var _ultima_direcao := 1.0 ## pra onde o Gla está virado (1 = direita)
var _boost_tecla_antes := false
var _particulas_peido: CPUParticles2D
var _tween_boost: Tween
var _tween_dano: Tween

@onready var animation: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	_criar_particulas_peido()
	cargas_boost_mudaram.emit(cargas_boost, BOOST_CARGAS_MAX)


func _criar_particulas_peido() -> void:
	# Nuvem verdinha que sai atrás do Gla durante o boost (sem precisar de asset)
	_particulas_peido = CPUParticles2D.new()
	_particulas_peido.amount = 34
	_particulas_peido.lifetime = 0.5
	_particulas_peido.emitting = false
	_particulas_peido.local_coords = false
	_particulas_peido.direction = Vector2(-1, 0)
	_particulas_peido.spread = 28.0
	_particulas_peido.initial_velocity_min = 140.0
	_particulas_peido.initial_velocity_max = 260.0
	_particulas_peido.gravity = Vector2(0, -40) # a nuvem sobe devagarinho
	_particulas_peido.scale_amount_min = 1.0
	_particulas_peido.scale_amount_max = 2.0
	_particulas_peido.color = Color(0.62, 0.85, 0.38, 0.5)
	_particulas_peido.position = Vector2(0, -45)
	_particulas_peido.z_index = -1
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_particulas_peido.texture = tex
	add_child(_particulas_peido)


func sincronizar_tecla_boost() -> void:
	# Shift/F já segurado ao começar não conta como "apertou agora"
	# (antes, segurar Shift na tela inicial gastava um peido-boost)
	_boost_tecla_antes = _tecla_boost_pressionada()


func _tecla_boost_pressionada() -> bool:
	var tecla := false
	if InputMap.has_action("peido_boost"):
		tecla = Input.is_action_pressed("peido_boost")
	return tecla or Input.is_physical_key_pressed(KEY_SHIFT) \
		or Input.is_physical_key_pressed(KEY_F)


func _physics_process(delta: float) -> void:
	if not ativo:
		# Inativo (título/chegada/game over): só a gravidade age, pra o Gla
		# não congelar no ar atrás do painel
		if _particulas_peido:
			_particulas_peido.emitting = false
		if is_on_floor():
			velocity = Vector2.ZERO
		else:
			velocity.x = 0.0
			velocity.y += GRAVITY * delta
			move_and_slide()
		return

	_boost_restante = maxf(_boost_restante - delta, 0.0)
	_boost_recarga_restante = maxf(_boost_recarga_restante - delta, 0.0)

	# Gravidade mais leve durante o boost, pra ele deslizar mais longe
	var gravidade := GRAVITY * (0.35 if _boost_restante > 0.0 else 1.0)
	velocity.y += gravidade * delta

	var direction := Input.get_axis("ui_left", "ui_right")
	# Aceita A/D além das setas
	if Input.is_key_pressed(KEY_A):
		direction = -1.0
	elif Input.is_key_pressed(KEY_D):
		direction = 1.0
	if direction != 0.0:
		_ultima_direcao = direction

	# Peido-boost: Shift ou F (ação "peido_boost" do projeto também vale)
	var tecla_boost := _tecla_boost_pressionada()
	if tecla_boost and not _boost_tecla_antes:
		tentar_boost(direction)
	_boost_tecla_antes = tecla_boost

	if is_on_floor() and (Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)):
		velocity.y = JUMP_FORCE
		get_tree().call_group("jogo", "tocar", "pulo")

	if _boost_restante > 0.0:
		velocity.x = _ultima_direcao * BOOST_VELOCIDADE
		velocity.y = minf(velocity.y, 40.0)
		animation.flip_h = _ultima_direcao < 0.0
		_particulas_peido.direction = Vector2(-_ultima_direcao, 0)
		_particulas_peido.emitting = true
	else:
		_particulas_peido.emitting = false
		if direction != 0.0:
			velocity.x = direction * SPEED
			animation.flip_h = direction < 0.0
		else:
			velocity.x = move_toward(velocity.x, 0.0, SPEED)

	# Animação conforme o estado (só troca quando muda, pra não travar no frame 1)
	var alvo := "Gla Parado"
	animation.speed_scale = 1.0
	if _boost_restante > 0.0:
		alvo = "Gla_Corre"
		animation.speed_scale = 1.8
	elif not is_on_floor():
		alvo = "jump"
	elif direction != 0.0:
		alvo = "Gla_Corre"
	if animation.animation != alvo:
		animation.play(alvo)

	move_and_slide()


func tentar_boost(direcao_input: float) -> bool:
	## Solta o peido-boost se tiver carga. Retorna true se o boost aconteceu.
	if cargas_boost <= 0 or _boost_recarga_restante > 0.0:
		return false
	if direcao_input != 0.0:
		_ultima_direcao = direcao_input
	cargas_boost -= 1
	cargas_boost_mudaram.emit(cargas_boost, BOOST_CARGAS_MAX)
	_boost_restante = BOOST_DURACAO
	_boost_recarga_restante = BOOST_RECARGA
	velocity.x = _ultima_direcao * BOOST_VELOCIDADE
	if not is_on_floor():
		velocity.y = minf(velocity.y, BOOST_SUBIDA_AEREA)
	_particulas_peido.direction = Vector2(-_ultima_direcao, 0)
	_particulas_peido.emitting = true
	get_tree().call_group("jogo", "tocar", "peido")
	# Esticadinha cômica do sprite durante o impulso (mata o tween anterior
	# para boosts seguidos não brigarem pela escala do sprite)
	if _tween_boost and _tween_boost.is_valid():
		_tween_boost.kill()
	_tween_boost = create_tween()
	_tween_boost.tween_property(animation, "scale", Vector2(1.45, 0.95), 0.08)
	_tween_boost.tween_property(animation, "scale", Vector2(1.1, 1.1), 0.22)
	return true


func recarregar_boost(qtd: int = 1) -> int:
	## Recarrega cargas do peido-boost (o café chama isso). Retorna quantas voltaram.
	var antes := cargas_boost
	cargas_boost = mini(BOOST_CARGAS_MAX, cargas_boost + qtd)
	if cargas_boost != antes:
		cargas_boost_mudaram.emit(cargas_boost, BOOST_CARGAS_MAX)
	return cargas_boost - antes


func levar_dano(origem_x: float, forcar := false) -> void:
	## Empurrão pra trás + piscando invencível por 1.5s. Quem conta as vidas é o main.gd.
	## forcar renova a proteção mesmo já invencível (respawn do buraco).
	if invencivel and not forcar:
		return
	invencivel = true
	_boost_restante = 0.0
	if _particulas_peido:
		_particulas_peido.emitting = false
	velocity.x = signf(global_position.x - origem_x) * DANO_EMPURRAO_X
	if velocity.x == 0.0:
		velocity.x = -DANO_EMPURRAO_X
	velocity.y = DANO_EMPURRAO_Y
	# O fim da invencibilidade vem pelo próprio tween (sem await: se a cena
	# recarregar no meio, nada tenta acessar um nó já liberado)
	if _tween_dano and _tween_dano.is_valid():
		_tween_dano.kill()
	_tween_dano = create_tween()
	var piscadas := 6
	for i in piscadas:
		_tween_dano.tween_property(animation, "modulate:a", 0.25, DANO_INVENCIVEL / (piscadas * 2.0))
		_tween_dano.tween_property(animation, "modulate:a", 1.0, DANO_INVENCIVEL / (piscadas * 2.0))
	_tween_dano.tween_callback(_fim_invencibilidade)


func _fim_invencibilidade() -> void:
	invencivel = false
	animation.modulate.a = 1.0
