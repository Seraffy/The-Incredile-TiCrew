extends Node2D
## FASE 2 — Corrida estilo Top Gear até a Pif Paf. (CONTROLLER)
## Trajeto pseudo-3D de segmentos (algoritmo clássico tipo Lou's Pseudo 3D
## Racer): percurso único até a Pif Paf (sem voltas), tráfego, buracos na
## pista, poderes (pão de queijo escudo, estrela), minimapa do trajeto e
## seleção de carros (com Uno de escada, claro).
##
## Estrutura MVC: este arquivo só orquestra — lê a entrada, avança o
## fluxo (seleção -> transição -> embarque -> contagem -> corrida ->
## chegada) e liga o model à view.
##   model: scripts/model/dados_carros.gd, pista.gd, estado_corrida.gd
##   view:  scripts/view/tela_corrida.gd, desenho_carros.gd,
##          hud_corrida.gd, audio_corrida.gd
## Roda dentro de uma CanvasLayer (coordenadas de tela 1152x648).

signal corrida_terminada(resultado: Dictionary)

var dados := DadosCarros.new()
var pista := Pista.new()
var corrida := EstadoCorrida.new(pista)
var tela := TelaCorrida.new()
var hud := HudCorrida.new()
var audio := AudioCorrida.new()

var entrada_forcada := {} ## para o teste automatizado
var _teclas_antes := {}

# --- atalhos de leitura/escrita pro model (testes e depuração) ---
var estado: String:
	get: return corrida.estado_nome()
var carro_idx: int:
	get: return corrida.carro_idx
	set(v): corrida.carro_idx = v
var distancia: float:
	get: return corrida.distancia
	set(v): corrida.distancia = v
var player_x: float:
	get: return corrida.player_x
	set(v): corrida.player_x = v
var speed: float:
	get: return corrida.speed
	set(v): corrida.speed = v
var max_speed: float:
	get: return corrida.max_speed
	set(v): corrida.max_speed = v
var escudo: bool:
	get: return corrida.escudo
	set(v): corrida.escudo = v
var invencivel_timer: float:
	get: return corrida.invencivel_timer
	set(v): corrida.invencivel_timer = v
var tempo_corrida: float:
	get: return corrida.tempo_corrida
	set(v): corrida.tempo_corrida = v
var colisoes: int:
	get: return corrida.colisoes
var buracos_acertados: int:
	get: return corrida.buracos_acertados
var player_z: float:
	get: return corrida.player_z
var trafego: Array:
	get: return corrida.trafego
var pickups: Array:
	get: return pista.pickups
var buracos: Array:
	get: return pista.buracos
var total_segmentos: int:
	get: return pista.total_segmentos
var finish_z: float:
	get: return pista.finish_z


func _ready() -> void:
	tela.configurar(corrida, pista, dados)
	add_child(tela)
	add_child(audio)
	add_child(hud)
	hud.montar()
	hud.carro_anterior.connect(func() -> void: mudar_carro(-1))
	hud.carro_proximo.connect(func() -> void: mudar_carro(1))
	hud.confirmar.connect(confirmar_selecao)
	corrida.som.connect(audio.tocar)
	corrida.som_jogo.connect(func(nome: String) -> void:
		get_tree().call_group("jogo", "tocar", nome))
	hud.atualizar_visibilidade(estado)


func iniciar(dados_inicio: Dictionary) -> void:
	# Reinicia tudo e abre na seleção de carro (Uno por padrão)
	tela.gla_frames = dados_inicio.get("gla_frames", null)
	corrida.reiniciar()
	_sincronizar_teclas()
	hud.atualizar_visibilidade(estado)
	tela.queue_redraw()


func reiniciar_corrida() -> void:
	# REINICIAR A FASE (pausa da fase 2): mesmo carro, corrida do zero,
	# direto pra contagem — sem voltar pra seleção.
	var carro := corrida.carro_idx
	corrida.reiniciar()
	corrida.carro_idx = carro
	corrida.max_speed = 12000.0 * float(carro_atual().vel)
	_sincronizar_teclas()
	audio.motor_tocar()
	audio.motor_pitch(0.7)
	_iniciar_contagem()
	tela.queue_redraw()


func pausar() -> void:
	# Pausa de verdade: congela o loop e cala o motor.
	set_process(false)
	audio.motor_parar()


func retomar() -> void:
	set_process(true)
	_sincronizar_teclas()
	if corrida.estado in [EstadoCorrida.Estado.CONTAGEM, EstadoCorrida.Estado.CORRIDA]:
		audio.motor_tocar()


func carro_atual() -> Dictionary:
	return dados.carro(corrida.carro_idx)


func vista_atual() -> int:
	return corrida.vista_atual()


func minimapa_marcador() -> Vector2:
	return pista.minimapa_marcador(pista.find_segment(corrida.distancia + corrida.player_z))


# ---------------------------------------------------------------- entrada
func _ler_entrada() -> Dictionary:
	if not entrada_forcada.is_empty():
		return {
			"esquerda": bool(entrada_forcada.get("esquerda", false)),
			"direita": bool(entrada_forcada.get("direita", false)),
			"acelerar": bool(entrada_forcada.get("acelerar", false)),
			"frear": bool(entrada_forcada.get("frear", false)),
		}
	return {
		"esquerda": Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A),
		"direita": Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D),
		"acelerar": Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W),
		"frear": Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S),
	}


func _tecla_apertou(codigo: int) -> bool:
	var agora := Input.is_physical_key_pressed(codigo)
	var antes: bool = _teclas_antes.get(codigo, false)
	_teclas_antes[codigo] = agora
	return agora and not antes


func _sincronizar_teclas() -> void:
	# Tecla já segurada ao entrar na fase/confirmação não conta como
	# "apertou agora" (segurar ESPAÇO na seleção e clicar em CORRER
	# pulava o embarque no primeiro frame)
	for codigo in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_teclas_antes[codigo] = Input.is_physical_key_pressed(codigo)


# ---------------------------------------------------------------- seleção
func mudar_carro(dir: int) -> void:
	if corrida.estado != EstadoCorrida.Estado.SELECAO:
		return
	corrida.carro_idx = wrapi(corrida.carro_idx + dir, 0, dados.quantidade())
	get_tree().call_group("jogo", "tocar", "pulo")
	tela.queue_redraw()


func confirmar_selecao() -> void:
	if corrida.estado != EstadoCorrida.Estado.SELECAO:
		return
	corrida.max_speed = 12000.0 * float(carro_atual().vel)
	corrida.estado = EstadoCorrida.Estado.TRANSICAO
	corrida.transicao_t = 0.0
	_sincronizar_teclas()
	audio.motor_tocar()
	audio.motor_pitch(0.7)
	hud.atualizar_visibilidade(estado)
	tela.queue_redraw()


func _iniciar_contagem() -> void:
	corrida.estado = EstadoCorrida.Estado.CONTAGEM
	corrida.contagem_t = 0.0
	corrida.contagem_num = 4
	hud.atualizar_visibilidade(estado)
	tela.queue_redraw()


func pular_embarque() -> void:
	# ENTER/Espaço pula a transição e o embarque (e o teste usa também)
	if corrida.estado in [EstadoCorrida.Estado.TRANSICAO, EstadoCorrida.Estado.EMBARQUE]:
		_iniciar_contagem()


func pular_contagem() -> void:
	# Usado pelo teste automatizado (e não atrapalha o jogo normal)
	if corrida.estado == EstadoCorrida.Estado.CONTAGEM:
		_comecar_corrida()


func _comecar_corrida() -> void:
	corrida.comecar_corrida()
	audio.motor_tocar()
	hud.atualizar_visibilidade(estado)


# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	# Trava o passo: num engasgo (hitch) a colisão/pickup não é atravessado
	delta = minf(delta, 1.0 / 30.0)
	corrida.tempo_total += delta
	corrida.atualizar_particulas(delta)
	tela.entrada = _ler_entrada()
	match corrida.estado:
		EstadoCorrida.Estado.SELECAO:
			corrida.rot_angulo = fposmod(corrida.rot_angulo + delta * 0.5, TAU) # gira devagar
			if _tecla_apertou(KEY_LEFT) or _tecla_apertou(KEY_A):
				mudar_carro(-1)
			elif _tecla_apertou(KEY_RIGHT) or _tecla_apertou(KEY_D):
				mudar_carro(1)
			elif _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER):
				confirmar_selecao()
			tela.queue_redraw()
		EstadoCorrida.Estado.TRANSICAO:
			corrida.transicao_t += delta
			audio.motor_pitch(0.7 + 1.8 * clampf(corrida.transicao_t / 1.2, 0.0, 1.0))
			if _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER) or _tecla_apertou(KEY_SPACE):
				pular_embarque()
			elif corrida.transicao_t >= 1.2:
				corrida.estado = EstadoCorrida.Estado.EMBARQUE
				corrida.embarque_t = 0.0
				corrida.embarque_arranque_tocado = false
				audio.motor_parar()
			tela.queue_redraw()
		EstadoCorrida.Estado.EMBARQUE:
			_atualizar_embarque(delta)
			if _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER) or _tecla_apertou(KEY_SPACE):
				pular_embarque()
			tela.queue_redraw()
		EstadoCorrida.Estado.CONTAGEM:
			_atualizar_contagem(delta)
			tela.queue_redraw()
		EstadoCorrida.Estado.CORRIDA:
			corrida.atualizar_corrida(delta, _ler_entrada(), carro_atual())
			audio.motor_pitch(0.6 + 1.7 * (corrida.speed / corrida.max_speed))
			tela.queue_redraw()
		EstadoCorrida.Estado.CHEGADA:
			# Desacelera com a faixa de chegada na tela, depois avisa o main
			corrida.speed = move_toward(corrida.speed, 0.0, corrida.max_speed * 0.8 * delta)
			corrida.distancia += corrida.speed * delta
			corrida.atualizar_trafego(delta)
			corrida.chegada_timer -= delta
			if corrida.chegada_timer <= 0.0 and not corrida.sinal_emitido:
				corrida.sinal_emitido = true
				audio.motor_parar()
				corrida_terminada.emit({"carro_nome": carro_atual().nome, "tempo_corrida": corrida.tempo_corrida})
			tela.queue_redraw()
	hud.atualizar_labels(corrida, dados)


func _atualizar_embarque(delta: float) -> void:
	# Linha do tempo: 0-1.6 Gla caminha; 1.6-2.0 porta abre e ele entra;
	# 2.0-2.3 porta fecha; 2.3-3.2 arranque; 3.2-4.0 motor ligado -> contagem
	corrida.embarque_t += delta
	if corrida.embarque_t >= 2.3 and not corrida.embarque_arranque_tocado:
		corrida.embarque_arranque_tocado = true
		audio.tocar("arranque")
	if corrida.embarque_t >= 3.2 and not audio.motor_tocando():
		audio.motor_tocar()
		audio.motor_pitch(0.75)
	if corrida.embarque_t >= 4.0:
		_iniciar_contagem()


func _atualizar_contagem(delta: float) -> void:
	corrida.contagem_t += delta
	var num := 3 - int(corrida.contagem_t)
	if num != corrida.contagem_num and num >= 0:
		corrida.contagem_num = num
		audio.tocar("bipe_final" if num == 0 else "bipe")
	# Pode acelerar o motor parado (o pitch sobe, mas o carro não anda)
	var entrada := _ler_entrada()
	if entrada.acelerar:
		audio.motor_tocar()
	audio.motor_pitch(1.6 if entrada.acelerar else 0.7)
	if corrida.contagem_t >= 3.4:
		_comecar_corrida()
