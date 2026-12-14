extends Node2D
## FASE 2 — Corrida estilo Top Gear até a Pif Paf.
## Trajeto pseudo-3D de segmentos (algoritmo clássico tipo Lou's Pseudo 3D
## Racer): percurso único até a Pif Paf (sem voltas), tráfego, buracos na
## pista, poderes (pão de queijo escudo, estrela), minimapa do trajeto e
## seleção de carros (com Uno de escada, claro). Tudo desenhado e
## sonorizado por código, sem arquivos novos.
## Roda dentro de uma CanvasLayer (coordenadas de tela 1152x648).

signal corrida_terminada(resultado: Dictionary)

const LARGURA := 1152.0
const ALTURA := 648.0

# --- constantes da pista pseudo-3D ---
const SEG := 200.0 ## comprimento de cada segmento
const RUMBLE := 3 ## segmentos por troca de cor da zebra
const ROAD_W := 2100.0 ## meia-largura da pista
const CAM_H := 1050.0
const FOV := 100.0
const DRAW_DIST := 180 ## segmentos desenhados à frente
const DISTANCIA_KM := 26.0 ## distância fictícia mostrada no HUD
const BURACO_MEIA_LARGURA := 0.26 ## meia-largura do buraco (unidades de offset)
const BURACO_TOLERANCIA_CARRO := 0.16 ## meia-largura efetiva do carro no acerto

var camera_depth := 0.0
var player_z := 0.0

# --- carros selecionáveis (atributos distintos de propósito) ---
var carros: Array = [
	{"nome": "Uno com Escada", "estilo": "uno", "cor": Color(0.94, 0.94, 0.96),
		"vel": 0.90, "acel": 1.25, "aderencia": 0.85, "vel_exibida": 185,
		"stats": [7, 10, 8],
		"desc": "O carro mais rápido do Brasil. A escada é aerodinâmica (confia)."},
	{"nome": "Chevette Antigo", "estilo": "chevette", "cor": Color(0.55, 0.62, 0.35),
		"vel": 0.72, "acel": 0.85, "aderencia": 0.55, "vel_exibida": 140,
		"stats": [5, 7, 4],
		"desc": "Clássico raiz: devagar, mas chega com estilo e cheiro de gasolina."},
	{"nome": "Supra Turbo", "estilo": "supra", "cor": Color(0.95, 0.5, 0.12),
		"vel": 1.00, "acel": 1.05, "aderencia": 0.80, "vel_exibida": 250,
		"stats": [8, 8, 7],
		"desc": "Clássico dos anos 90, equilíbrio perfeito."},
	{"nome": "Skyline GT-R", "estilo": "skyline", "cor": Color(0.15, 0.35, 0.85),
		"vel": 1.05, "acel": 1.00, "aderencia": 1.00, "vel_exibida": 290,
		"stats": [9, 8, 10],
		"desc": "Gruda nas curvas como se tivesse cola."},
	{"nome": "Ferrari F40", "estilo": "ferrari", "cor": Color(0.85, 0.08, 0.08),
		"vel": 1.15, "acel": 1.10, "aderencia": 0.60, "vel_exibida": 324,
		"stats": [10, 9, 5],
		"desc": "Um foguete com rodas. Segura firme!"},
]
var carro_idx := 0

# --- pista ---
var seg_curve: Array = []
var seg_y1: Array = []
var seg_y2: Array = []
var seg_sprites: Array = []
var total_segmentos := 0 ## inclui os segmentos retos depois da chegada
var finish_seg := 0 ## segmento da linha de chegada
var finish_z := 0.0 ## z da chegada (fim do trajeto)
var proj: Dictionary = {} ## projeção do frame atual: índice -> dados de tela

# --- estado da corrida ---
var estado := "selecao" ## selecao | transicao | embarque | contagem | corrida | chegada
var rot_angulo := 0.0 ## rotação do carro na seleção (turntable)
var transicao_t := 0.0
var embarque_t := 0.0
var embarque_arranque_tocado := false
var gla_frames: SpriteFrames ## frames do Gla vindos da fase 1 (pode ser nulo)
var na_grama := false
var poeira: Array = []
var distancia := 0.0 ## distância da câmera (sem wrap)
var player_x := 0.0 ## -1..1 dentro da pista (fora até ±2.6)
var speed := 0.0
var max_speed := 12000.0
var escudo := false
var invencivel_timer := 0.0
var tempo_corrida := 0.0
var _pz_anterior := 0.0 ## z do jogador no frame anterior (acerto de buraco)
var buracos_acertados := 0
var colisoes := 0
var colisao_cooldown := 0.0
var empurrao := 0.0
var tremida := 0.0
var sky_offset := 0.0
var hill_offset := 0.0
var tempo_total := 0.0
var direcao_visual := 0.0 ## inclinação do carro do jogador ao virar
var _rng_faiscas := RandomNumberGenerator.new()

# contagem / banners / textos flutuantes / partículas
var contagem_t := 0.0
var contagem_num := 4
var banner_texto := ""
var banner_timer := 0.0
var chegada_timer := 0.0
var sinal_emitido := false
var textos_flutuantes: Array = []
var faiscas: Array = []

var trafego: Array = []
var pickups: Array = []
var buracos: Array = []
var buracos_por_seg := {}
var minimapa_pontos: Array = []

var entrada_forcada := {} ## para o teste automatizado
var _teclas_antes := {}

# --- UI e áudio ---
var fonte: Font
var lbl_velocidade: Label
var lbl_tempo: Label
var btn_esq: Button
var btn_dir: Button
var btn_correr: Button
var motor_player: AudioStreamPlayer
var sfx_players: Array = []
var sfx_idx := 0
var som_bipe: AudioStreamWAV
var som_bipe_final: AudioStreamWAV
var som_batida: AudioStreamWAV
var som_powerup: AudioStreamWAV
var som_escudo_quebra: AudioStreamWAV
var som_arranque: AudioStreamWAV
var som_buraco: AudioStreamWAV


func _ready() -> void:
	camera_depth = 1.0 / tan(deg_to_rad(FOV / 2.0))
	player_z = CAM_H * camera_depth
	fonte = ThemeDB.fallback_font
	_montar_pista()
	_montar_buracos()
	_montar_trafego()
	_montar_pickups()
	_montar_minimapa()
	_montar_audio()
	_montar_ui()


func iniciar(dados: Dictionary) -> void:
	# Reinicia tudo e abre na seleção de carro (Uno por padrão)
	gla_frames = dados.get("gla_frames", null)
	carro_idx = 0
	rot_angulo = 0.0
	transicao_t = 0.0
	embarque_t = 0.0
	embarque_arranque_tocado = false
	na_grama = false
	poeira.clear()
	distancia = 0.0
	player_x = 0.0
	speed = 0.0
	escudo = false
	invencivel_timer = 0.0
	tempo_corrida = 0.0
	_pz_anterior = player_z
	buracos_acertados = 0
	for b in buracos:
		b.acertado = false
	colisoes = 0
	colisao_cooldown = 0.0
	empurrao = 0.0
	tremida = 0.0
	direcao_visual = 0.0
	contagem_t = 0.0
	contagem_num = 4
	banner_texto = ""
	banner_timer = 0.0
	chegada_timer = 0.0
	sinal_emitido = false
	textos_flutuantes.clear()
	faiscas.clear()
	for p in pickups:
		p.coletado = false
	_montar_trafego()
	estado = "selecao"
	_atualizar_visibilidade_ui()
	queue_redraw()


func carro_atual() -> Dictionary:
	return carros[carro_idx]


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


# ---------------------------------------------------------------- seleção
func mudar_carro(dir: int) -> void:
	carro_idx = wrapi(carro_idx + dir, 0, carros.size())
	get_tree().call_group("jogo", "tocar", "pulo")
	queue_redraw()


func vista_atual() -> int:
	# 0 = traseira, 1 = lateral, 2 = frente, 3 = lateral espelhada
	return int(round(rot_angulo / (PI / 2.0))) % 4


func confirmar_selecao() -> void:
	if estado != "selecao":
		return
	max_speed = 12000.0 * float(carro_atual().vel)
	estado = "transicao"
	transicao_t = 0.0
	if motor_player:
		motor_player.play()
		motor_player.pitch_scale = 0.7
	_atualizar_visibilidade_ui()
	queue_redraw()


func _iniciar_contagem() -> void:
	estado = "contagem"
	contagem_t = 0.0
	contagem_num = 4
	_atualizar_visibilidade_ui()
	queue_redraw()


func pular_embarque() -> void:
	# ENTER/Espaço pula a transição e o embarque (e o teste usa também)
	if estado in ["transicao", "embarque"]:
		_iniciar_contagem()


func pular_contagem() -> void:
	# Usado pelo teste automatizado (e não atrapalha o jogo normal)
	if estado == "contagem":
		_comecar_corrida()


func _comecar_corrida() -> void:
	estado = "corrida"
	tempo_corrida = 0.0
	_pz_anterior = distancia + player_z
	if motor_player and not motor_player.playing:
		motor_player.play()
	_atualizar_visibilidade_ui()


# ---------------------------------------------------------------- pista
func _ultimo_y() -> float:
	return seg_y2[seg_y2.size() - 1] if seg_y2.size() > 0 else 0.0


func _add_segment(curve: float, y: float) -> void:
	var n := seg_curve.size()
	seg_curve.append(curve)
	seg_y1.append(_ultimo_y())
	seg_y2.append(y)
	seg_sprites.append([])
	# Objetos de beira de pista
	if n % 7 == 3:
		var lado := 1.0 if (n / 7) % 2 == 0 else -1.0
		seg_sprites[n].append({"tipo": "arvore", "offset": lado * 2.5})
	if n % 12 == 5:
		seg_sprites[n].append({"tipo": "poste", "offset": -1.75})
	if n % 25 == 10:
		var textos := ["PIF PAF →", "26 km", "Curva!", "Pão de queijo →", "PIF PAF →"]
		seg_sprites[n].append({"tipo": "placa", "offset": 1.9, "texto": textos[(n / 25) % textos.size()]})


func _ease_in(a: float, b: float, p: float) -> float:
	return a + (b - a) * p * p


func _ease_in_out(a: float, b: float, p: float) -> float:
	return a + (b - a) * (-cos(p * PI) / 2.0 + 0.5)


func _add_road(enter: int, hold: int, leave: int, curve: float, y: float) -> void:
	var start_y := _ultimo_y()
	var end_y := start_y + y * SEG
	var total := enter + hold + leave
	if total <= 0:
		return
	for i in enter:
		_add_segment(_ease_in(0.0, curve, float(i) / maxi(enter, 1)), _ease_in_out(start_y, end_y, float(i) / total))
	for i in hold:
		_add_segment(curve, _ease_in_out(start_y, end_y, float(enter + i) / total))
	for i in leave:
		_add_segment(_ease_in_out(curve, 0.0, float(i) / maxi(leave, 1)), _ease_in_out(start_y, end_y, float(enter + hold + i) / total))


func _montar_pista() -> void:
	# Trajeto único (sem voltas): ~1.970 segmentos até a Pif Paf, com reta
	# final longa. Depois da chegada vão 240 segmentos retos extras para a
	# câmera nunca ficar sem pista para desenhar no fim.
	_add_road(25, 25, 25, 0.0, 0.0)    # reta da largada
	_add_road(20, 20, 20, 2.0, 10.0)   # curva fácil à direita, subindo
	_add_road(15, 15, 15, 0.0, -5.0)   # reta com tráfego
	_add_road(20, 20, 20, -3.0, 15.0)  # curva média à esquerda, subindo
	_add_road(12, 12, 12, 4.0, 0.0)    # S: direita
	_add_road(12, 12, 12, -4.0, -10.0) # S: esquerda descendo
	_add_road(30, 30, 30, 0.0, 0.0)    # reta longa
	_add_road(20, 20, 20, 5.0, -20.0)  # curva forte à direita, descendo
	_add_road(15, 15, 15, -2.0, 10.0)  # esquerda leve subindo
	_add_road(25, 25, 25, 0.0, 5.0)    # reta subindo de leve
	_add_road(18, 18, 18, -4.0, -5.0)  # esquerda média
	_add_road(18, 18, 18, 3.0, 15.0)   # direita subindo
	_add_road(20, 20, 20, 0.0, -10.0)  # reta descendo
	_add_road(20, 20, 20, -5.0, 0.0)   # curva forte à esquerda
	_add_road(12, 12, 12, 5.0, 10.0)   # S: direita subindo
	_add_road(12, 12, 12, -5.0, -5.0)  # S: esquerda
	_add_road(30, 30, 30, 0.0, -15.0)  # reta longa descendo
	_add_road(20, 20, 20, 4.0, 20.0)   # direita subindo forte
	_add_road(15, 15, 15, -3.0, -20.0) # esquerda descendo
	_add_road(25, 25, 25, 0.0, 0.0)    # reta
	_add_road(18, 18, 18, 5.0, -10.0)  # curva forte à direita
	_add_road(18, 18, 18, -2.0, 5.0)   # esquerda leve
	_add_road(20, 20, 20, 0.0, 10.0)   # reta subindo
	_add_road(20, 20, 20, -4.0, -15.0) # esquerda descendo
	_add_road(15, 15, 15, 3.0, 5.0)    # direita média
	_add_road(25, 25, 25, 0.0, -5.0)   # reta
	_add_road(20, 20, 20, 4.0, 15.0)   # direita subindo
	_add_road(15, 15, 15, -4.0, -10.0) # esquerda descendo
	_add_road(20, 20, 20, 0.0, 5.0)    # reta
	_add_road(18, 18, 18, -5.0, 0.0)   # última curva forte, à esquerda
	_add_road(18, 18, 18, 2.0, -10.0)  # direita leve descendo
	_add_road(25, 25, 25, 0.0, 0.0)    # reta de aproximação
	_add_road(40, 40, 40, 0.0, 0.0)    # reta final até o pórtico da Pif Paf
	finish_seg = seg_curve.size()
	finish_z = finish_seg * SEG
	_add_road(80, 80, 80, 0.0, 0.0)    # reta depois da chegada (só para a câmera)
	total_segmentos = seg_curve.size()


func _montar_buracos() -> void:
	buracos.clear()
	buracos_por_seg.clear()
	# (fração do trajeto, offset lateral) — mais frequentes na segunda metade
	var lista := [
		[0.070, -0.50], [0.130, 0.35], [0.190, -0.20], [0.250, 0.60],
		[0.310, -0.65], [0.370, 0.15], [0.430, -0.35], [0.480, 0.50],
		[0.530, -0.55], [0.570, 0.25], [0.610, -0.10], [0.650, 0.65],
		[0.690, -0.45], [0.730, 0.40], [0.770, -0.60], [0.810, 0.20],
		[0.850, -0.30], [0.890, 0.55], [0.930, -0.50], [0.965, 0.30],
	]
	for i in lista.size():
		var seg := int(float(lista[i][0]) * finish_seg)
		var b := {
			"seg": seg, "offset": float(lista[i][1]),
			"largura": BURACO_MEIA_LARGURA, "acertado": false,
			"jitter": sin(float(i) * 2.39), # irregularidade fixa do desenho
		}
		buracos.append(b)
		buracos_por_seg[seg] = b
		# Placa de aviso um pouco antes, do mesmo lado do buraco
		var seg_placa := maxi(seg - 14, 1)
		var lado_placa := 1.9 if float(lista[i][1]) >= 0.0 else -1.9
		seg_sprites[seg_placa].append({"tipo": "placa", "offset": lado_placa, "texto": "BURACO!"})


func _montar_trafego() -> void:
	trafego.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cores := [
		Color(0.75, 0.75, 0.8), Color(0.2, 0.5, 0.9), Color(0.9, 0.3, 0.25),
		Color(0.25, 0.7, 0.35), Color(0.95, 0.6, 0.15), Color(0.55, 0.3, 0.75),
		Color(0.3, 0.3, 0.35), Color(0.9, 0.85, 0.3),
	]
	var estilos := ["chevette", "uno", "supra", "skyline", "ferrari"]
	for i in 34:
		var seg := 70 + i * 56
		if seg >= finish_seg - 30:
			break
		var vel := 12000.0 * rng.randf_range(0.35, 0.55)
		trafego.append({
			"z": seg * SEG, "offset": rng.randf_range(-0.8, 0.8),
			"alvo_offset": 0.0, "speed": vel, "base_speed": vel,
			"cor": cores[i % cores.size()], "estilo": estilos[i % estilos.size()],
			"troca_cooldown": 0.0, "dz_anterior": 99999.0, "ativo": true,
		})
		trafego[trafego.size() - 1].alvo_offset = trafego[trafego.size() - 1].offset


func _montar_pickups() -> void:
	pickups.clear()
	# (fração do trajeto, tipo, offset) — pão de queijo (escudo) e estrela
	# (invencível) alternados; alguns fora da linha ideal, pra premiar risco
	var lista := [
		[0.05, "pao", 0.0], [0.11, "estrela", -0.7], [0.18, "pao", 0.7],
		[0.25, "estrela", -0.4], [0.32, "pao", 0.5], [0.39, "estrela", 0.75],
		[0.46, "pao", -0.75], [0.53, "estrela", 0.2], [0.60, "pao", -0.5],
		[0.66, "estrela", 0.0], [0.72, "pao", 0.65], [0.78, "estrela", -0.65],
		[0.84, "pao", 0.3], [0.90, "estrela", -0.3], [0.95, "pao", 0.0],
	]
	for item in lista:
		pickups.append({
			"seg": int(float(item[0]) * finish_seg),
			"tipo": item[1], "offset": float(item[2]), "coletado": false,
		})


func _montar_minimapa() -> void:
	# Integra as curvas dos segmentos para gerar o contorno 2D do trajeto
	# (percurso aberto: da largada até a Pif Paf, sem fechar loop).
	if finish_seg <= 0:
		return
	var k := 0.011
	var pontos: Array = []
	var rumo := 0.0
	var pos := Vector2.ZERO
	for i in finish_seg:
		rumo += seg_curve[i] * k
		pos += Vector2(sin(rumo), -cos(rumo))
		pontos.append(pos)
	# Normaliza para o retângulo do minimapa (canto superior direito)
	var min_p := Vector2(1e9, 1e9)
	var max_p := Vector2(-1e9, -1e9)
	for p in pontos:
		min_p = min_p.min(p)
		max_p = max_p.max(p)
	var caixa := Rect2(888, 66, 240, 148)
	var tamanho := max_p - min_p
	var escala := Vector2(
		(caixa.size.x - 24.0) / maxf(tamanho.x, 1.0),
		(caixa.size.y - 24.0) / maxf(tamanho.y, 1.0))
	var centro_caixa := caixa.get_center()
	var centro_pontos := (min_p + max_p) / 2.0
	minimapa_pontos.clear()
	for p in pontos:
		minimapa_pontos.append(centro_caixa + (p - centro_pontos) * escala)


func minimapa_marcador() -> Vector2:
	return minimapa_pontos[mini(_segmento_jogador(), minimapa_pontos.size() - 1)]


# ---------------------------------------------------------------- helpers
func _find_segment(z: float) -> int:
	return clampi(int(floor(z / SEG)), 0, total_segmentos - 1)


func _segmento_jogador() -> int:
	return _find_segment(distancia + player_z)


func _progresso() -> float:
	return clampf((distancia + player_z) / finish_z, 0.0, 1.0)


func _fmt_tempo(segundos: float) -> String:
	if segundos < 0.0:
		return "--:--"
	var s := int(segundos)
	return "%d:%02d" % [s / 60, s % 60]


func _texto_flutuante(txt: String, cor: Color) -> void:
	# Mesmo texto repetido só renova o tempo (nada de pilha de "QUASE!")
	for t in textos_flutuantes:
		if t.texto == txt:
			t.vida = 1.4
			return
	textos_flutuantes.append({"texto": txt, "vida": 1.4, "cor": cor})


# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	tempo_total += delta
	_atualizar_particulas(delta)
	match estado:
		"selecao":
			rot_angulo = fposmod(rot_angulo + delta * 0.5, TAU) # gira devagar
			if _tecla_apertou(KEY_LEFT) or _tecla_apertou(KEY_A):
				mudar_carro(-1)
			elif _tecla_apertou(KEY_RIGHT) or _tecla_apertou(KEY_D):
				mudar_carro(1)
			elif _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER):
				confirmar_selecao()
			queue_redraw()
		"transicao":
			transicao_t += delta
			if motor_player:
				motor_player.pitch_scale = 0.7 + 1.8 * clampf(transicao_t / 1.2, 0.0, 1.0)
			if _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER) or _tecla_apertou(KEY_SPACE):
				pular_embarque()
			elif transicao_t >= 1.2:
				estado = "embarque"
				embarque_t = 0.0
				embarque_arranque_tocado = false
				if motor_player:
					motor_player.stop()
			queue_redraw()
		"embarque":
			_atualizar_embarque(delta)
			if _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER) or _tecla_apertou(KEY_SPACE):
				pular_embarque()
			queue_redraw()
		"contagem":
			_atualizar_contagem(delta)
			queue_redraw()
		"corrida":
			_atualizar_corrida(delta)
			queue_redraw()
		"chegada":
			# Desacelera com a faixa de chegada na tela, depois avisa o main
			speed = move_toward(speed, 0.0, max_speed * 0.8 * delta)
			distancia += speed * delta
			_atualizar_trafego(delta)
			chegada_timer -= delta
			if chegada_timer <= 0.0 and not sinal_emitido:
				sinal_emitido = true
				if motor_player:
					motor_player.stop()
				corrida_terminada.emit({"carro_nome": carro_atual().nome, "tempo_corrida": tempo_corrida})
			queue_redraw()
	_atualizar_labels()


func _atualizar_embarque(delta: float) -> void:
	# Linha do tempo: 0-1.6 Gla caminha; 1.6-2.0 porta abre e ele entra;
	# 2.0-2.3 porta fecha; 2.3-3.2 arranque; 3.2-4.0 motor ligado -> contagem
	embarque_t += delta
	if embarque_t >= 2.3 and not embarque_arranque_tocado:
		embarque_arranque_tocado = true
		_tocar_sfx(som_arranque)
	if embarque_t >= 3.2 and motor_player and not motor_player.playing:
		motor_player.play()
		motor_player.pitch_scale = 0.75
	if embarque_t >= 4.0:
		_iniciar_contagem()


func _atualizar_contagem(delta: float) -> void:
	contagem_t += delta
	var num := 3 - int(contagem_t)
	if num != contagem_num and num >= 0:
		contagem_num = num
		_tocar_sfx(som_bipe_final if num == 0 else som_bipe)
	# Pode acelerar o motor parado (o pitch sobe, mas o carro não anda)
	var entrada := _ler_entrada()
	if motor_player:
		if entrada.acelerar and not motor_player.playing:
			motor_player.play()
		motor_player.pitch_scale = 1.6 if entrada.acelerar else 0.7
	if contagem_t >= 3.4:
		_comecar_corrida()


func _atualizar_corrida(delta: float) -> void:
	var carro := carro_atual()
	var entrada := _ler_entrada()
	tempo_corrida += delta
	if invencivel_timer > 0.0:
		invencivel_timer -= delta
	if colisao_cooldown > 0.0:
		colisao_cooldown -= delta
	if banner_timer > 0.0:
		banner_timer -= delta

	var speed_percent := speed / max_speed
	var seg_jogador := _segmento_jogador()
	var curva := float(seg_curve[seg_jogador])

	# Direção + força centrífuga (aderência maior = menos empurrão pra fora)
	# Na grama a direção fica mais pesada
	var dx := delta * 2.0 * speed_percent * (0.72 if absf(player_x) > 1.0 else 1.0)
	var direcao := 0.0
	if entrada.esquerda:
		direcao -= 1.0
	if entrada.direita:
		direcao += 1.0
	player_x += dx * direcao
	direcao_visual = direcao * speed_percent
	player_x -= dx * speed_percent * curva * 0.31 * (1.18 - float(carro.aderencia))
	if empurrao != 0.0:
		player_x += empurrao * delta
		empurrao = move_toward(empurrao, 0.0, 3.0 * delta)
	player_x = clampf(player_x, -2.6, 2.6)

	# Aceleração / freio / fora da pista
	var limite := max_speed
	if invencivel_timer > 0.0:
		limite *= 1.10
	var accel := max_speed / 5.0 * float(carro.acel)
	if absf(player_x) > 1.0:
		accel *= 0.35 # na grama o motor rende bem menos
	if entrada.acelerar:
		speed += accel * delta
	elif entrada.frear:
		speed -= max_speed * delta
	else:
		speed -= max_speed / 5.0 * delta
	# Grama: perde velocidade aos poucos até ~30% da máxima, sem parar de vez
	var agora_na_grama := absf(player_x) > 1.0
	if agora_na_grama and not na_grama:
		_texto_flutuante("GRAMA!", Color(0.62, 0.92, 0.4))
	na_grama = agora_na_grama
	if na_grama:
		var alvo_grama := max_speed * 0.30
		if speed > alvo_grama:
			speed = alvo_grama + (speed - alvo_grama) * exp(-2.2 * delta)
		else:
			speed = minf(speed, alvo_grama)
		if speed > max_speed * 0.08:
			_soltar_poeira()
			tremida = maxf(tremida, 0.14)
	speed = clampf(speed, 0.0, limite)

	var pos_antes := distancia
	distancia += speed * delta
	# Parallax do fundo acompanha a curva
	var desloc := distancia - pos_antes
	sky_offset = fposmod(sky_offset + 0.001 * curva * desloc / SEG, 1.0)
	hill_offset = fposmod(hill_offset + 0.002 * curva * desloc / SEG, 1.0)

	_atualizar_trafego(delta)
	_checar_colisoes()
	_checar_pickups()
	_checar_buracos()
	_checar_chegada()

	if motor_player:
		motor_player.pitch_scale = 0.6 + 1.7 * (speed / max_speed)


func _checar_chegada() -> void:
	# Trajeto único: chegou ao fim, acabou (sem voltas)
	if distancia + player_z >= finish_z:
		estado = "chegada"
		chegada_timer = 1.2
		banner_texto = "CHEGOU NA PIF PAF!"
		banner_timer = 1.2
		_tocar_sfx(som_bipe_final)


func _checar_buracos() -> void:
	var pz := distancia + player_z
	for b in buracos:
		if b.acertado:
			continue
		var centro_z: float = b.seg * SEG + SEG * 0.5
		if _pz_anterior < centro_z and pz >= centro_z:
			b.acertado = true # um acerto por buraco (o trajeto não se repete)
			if invencivel_timer > 0.0:
				continue # estrela: passa voando, sem efeito
			if absf(player_x - float(b.offset)) >= float(b.largura) + BURACO_TOLERANCIA_CARRO:
				continue # desviou a tempo
			# Pancada: perde velocidade (mais forte quanto mais rápido)
			var f := clampf(speed / max_speed, 0.0, 1.0)
			speed *= lerpf(0.88, 0.55, f)
			buracos_acertados += 1
			tremida = 0.5
			empurrao = (1.0 if player_x >= float(b.offset) else -1.0) * 0.8
			_soltar_faiscas(Color(0.62, 0.46, 0.26), 16)
			_soltar_poeira()
			_soltar_poeira()
			_tocar_sfx(som_buraco)
			_texto_flutuante("BURACO!", Color(1.0, 0.62, 0.25))
	_pz_anterior = pz


# ---------------------------------------------------------------- tráfego
func _carro_a_frente(carro: Dictionary) -> Dictionary:
	var melhor := {}
	var melhor_dz := 1800.0
	for outro in trafego:
		if outro == carro or not outro.ativo:
			continue
		var dz: float = outro.z - carro.z
		if dz > 0.0 and dz < melhor_dz and absf(outro.offset - carro.offset) < 0.6:
			melhor = outro
			melhor_dz = dz
	return melhor


func _faixa_livre(carro: Dictionary, novo_offset: float) -> bool:
	for outro in trafego:
		if outro == carro or not outro.ativo:
			continue
		if absf(outro.z - carro.z) < 900.0 and absf(outro.offset - novo_offset) < 0.6:
			return false
	return true


func _respawn_trafego(carro: Dictionary) -> void:
	# Recoloca o carro bem à frente do jogador (mantém o tráfego presente);
	# perto do fim do trajeto, aposenta o carro em vez de ressuscitá-lo.
	var pz := distancia + player_z
	var novo_z := -1.0
	for tentativa in 8:
		var cand := pz + randf_range(6000.0, 16000.0)
		if cand > finish_z - 3000.0:
			continue
		var livre := true
		for outro in trafego:
			if outro != carro and outro.ativo and absf(outro.z - cand) < 1300.0:
				livre = false
				break
		if livre:
			novo_z = cand
			break
	if novo_z < 0.0:
		carro.ativo = false
		return
	carro.z = novo_z
	carro.offset = randf_range(-0.8, 0.8)
	carro.alvo_offset = carro.offset
	carro.speed = carro.base_speed
	carro.dz_anterior = 99999.0


func _atualizar_trafego(delta: float) -> void:
	var pz := distancia + player_z
	for carro in trafego:
		if not carro.ativo:
			continue
		carro.troca_cooldown = maxf(carro.troca_cooldown - delta, 0.0)
		var alvo_vel: float = carro.base_speed
		var frente := _carro_a_frente(carro)
		if not frente.is_empty() and carro.speed > frente.speed:
			# Alcançou alguém: reduz e tenta trocar de faixa em vez de atravessar
			alvo_vel = frente.speed
			if carro.troca_cooldown <= 0.0:
				var novo: float = clampf(carro.offset + (0.8 if carro.offset <= 0.0 else -0.8), -0.85, 0.85)
				if _faixa_livre(carro, novo):
					carro.alvo_offset = novo
					carro.troca_cooldown = 2.0
		carro.speed = move_toward(carro.speed, alvo_vel, 4000.0 * delta)
		carro.offset = move_toward(carro.offset, carro.alvo_offset, 0.45 * delta)
		carro.z += carro.speed * delta
		# Passou da chegada ou ficou muito para trás: volta à frente do jogador
		if carro.z > finish_z + 1000.0 or carro.z < pz - 25000.0:
			_respawn_trafego(carro)
	# Empurrões laterais e trava anti-sobreposição entre carros do tráfego
	for i in trafego.size():
		if not trafego[i].ativo:
			continue
		for j in range(i + 1, trafego.size()):
			if not trafego[j].ativo:
				continue
			var a: Dictionary = trafego[i]
			var b: Dictionary = trafego[j]
			var dz: float = a.z - b.z
			var doff: float = a.offset - b.offset
			if absf(dz) < 460.0 and absf(doff) < 0.5:
				var dir := 1.0 if doff >= 0.0 else -1.0
				a.offset = clampf(a.offset + dir * 0.3 * delta, -0.9, 0.9)
				b.offset = clampf(b.offset - dir * 0.3 * delta, -0.9, 0.9)
				a.alvo_offset = a.offset
				b.alvo_offset = b.offset
			if absf(dz) < 460.0 and absf(doff) < 0.62:
				# Quem está atrás nunca invade o da frente
				if dz > 0.0:
					b.speed = minf(b.speed, a.speed)
					b.z = a.z - 460.0
				else:
					a.speed = minf(a.speed, b.speed)
					a.z = b.z - 460.0


func _checar_colisoes() -> void:
	var pz := distancia + player_z
	for carro in trafego:
		if not carro.ativo:
			continue
		var dz: float = carro.z - pz
		var dist_lat := absf(player_x - carro.offset)
		# Ultrapassagem raspando: passou do carro coladinho
		if carro.dz_anterior > 0.0 and dz <= 0.0 and dist_lat >= 0.55 and dist_lat < 0.95 \
				and speed > carro.speed and invencivel_timer <= 0.0:
			_texto_flutuante("QUASE!", Color(0.6, 0.95, 0.4))
		carro.dz_anterior = dz
		if absf(dz) >= 240.0 or dist_lat >= 0.55 or speed <= carro.speed * 0.9:
			continue
		if invencivel_timer > 0.0:
			continue # estrela: atravessa sem colidir
		if colisao_cooldown > 0.0:
			continue
		colisao_cooldown = 0.6
		colisoes += 1
		var dir := 1.0 if player_x >= carro.offset else -1.0
		if escudo:
			# Pão de queijo absorve a batida: escudo quebra, velocidade fica
			escudo = false
			_tocar_sfx(som_escudo_quebra)
			_soltar_faiscas(Color(0.5, 0.8, 1.0), 18)
			_texto_flutuante("ESCUDO QUEBROU!", Color(0.6, 0.85, 1.0))
			carro.alvo_offset = clampf(carro.offset - dir * 0.5, -0.85, 0.85)
			empurrao = dir * 0.5
		else:
			# Batida: perde velocidade proporcional à diferença, empurra pro lado
			var diff: float = speed - float(carro.speed)
			speed = carro.speed + diff * 0.25
			empurrao = dir * 1.7
			tremida = 0.35
			_soltar_faiscas(Color(1.0, 0.85, 0.3), 26)
			_tocar_sfx(som_batida)
			get_tree().call_group("jogo", "tocar", "dano")
			_texto_flutuante("BATEU!", Color(1.0, 0.45, 0.35))


# ---------------------------------------------------------------- poderes
func _checar_pickups() -> void:
	var seg := _segmento_jogador()
	for p in pickups:
		if p.coletado:
			continue
		var dseg := absi(p.seg - seg)
		if dseg <= 1 and absf(player_x - p.offset) < 0.5:
			p.coletado = true
			_tocar_sfx(som_powerup)
			match p.tipo:
				"pao":
					escudo = true
					_texto_flutuante("ESCUDO!", Color(0.6, 0.85, 1.0))
				"estrela":
					invencivel_timer = 5.0
					_texto_flutuante("INVENCÍVEL!", Color(1.0, 0.9, 0.3))


# ---------------------------------------------------------------- partículas
func _pos_carro_jogador() -> Vector2:
	return Vector2(LARGURA / 2.0, ALTURA - 26.0)


func _soltar_faiscas(cor: Color, qtd: int) -> void:
	var base := _pos_carro_jogador() + Vector2(0, -70)
	for i in qtd:
		faiscas.append({
			"pos": base + Vector2(_rng_faiscas.randf_range(-90, 90), _rng_faiscas.randf_range(-30, 30)),
			"vel": Vector2(_rng_faiscas.randf_range(-260, 260), _rng_faiscas.randf_range(-320, 60)),
			"vida": _rng_faiscas.randf_range(0.3, 0.7), "cor": cor,
		})


func _soltar_poeira() -> void:
	# Poeira marrom atrás das rodas ao andar na grama
	var base := _pos_carro_jogador()
	for lado in [-120.0, 120.0]:
		poeira.append({
			"pos": base + Vector2(lado + _rng_faiscas.randf_range(-14, 14), -6),
			"vel": Vector2(_rng_faiscas.randf_range(-30, 30), _rng_faiscas.randf_range(30, 90)),
			"raio": _rng_faiscas.randf_range(7, 13), "vida": 0.7,
		})


func _atualizar_particulas(delta: float) -> void:
	if tremida > 0.0:
		tremida -= delta
	for i in range(faiscas.size() - 1, -1, -1):
		var f: Dictionary = faiscas[i]
		f.vida -= delta
		f.pos += f.vel * delta
		f.vel.y += 500.0 * delta
		if f.vida <= 0.0:
			faiscas.remove_at(i)
	for i in range(textos_flutuantes.size() - 1, -1, -1):
		textos_flutuantes[i].vida -= delta
		if textos_flutuantes[i].vida <= 0.0:
			textos_flutuantes.remove_at(i)
	for i in range(poeira.size() - 1, -1, -1):
		var p: Dictionary = poeira[i]
		p.vida -= delta
		p.raio += 55.0 * delta
		p.pos += p.vel * delta
		if p.vida <= 0.0:
			poeira.remove_at(i)


# ---------------------------------------------------------------- áudio por código
func _wav(dados: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.stereo = false
	w.data = dados
	return w


func _empacotar(amostras: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(amostras.size() * 2)
	for i in amostras.size():
		var v := int(clampf(amostras[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	return bytes


func _gerar_senoidal(freq: float, dur: float, vol := 0.5) -> AudioStreamWAV:
	var n := int(22050 * dur)
	var amostras: Array = []
	for i in n:
		var t := float(i) / 22050.0
		var env := 1.0 - float(i) / n * 0.4
		amostras.append(sin(TAU * freq * t) * vol * env)
	return _wav(_empacotar(amostras))


func _gerar_motor() -> AudioStreamWAV:
	# Dente-de-serra 55Hz + harmônicos, em loop de 0,5s
	var n := int(22050 * 0.5)
	var amostras: Array = []
	for i in n:
		var t := float(i) / 22050.0
		var serra := fposmod(55.0 * t, 1.0) * 2.0 - 1.0
		var serra2 := fposmod(110.0 * t, 1.0) * 2.0 - 1.0
		amostras.append((serra * 0.45 + serra2 * 0.2 + sin(TAU * 165.0 * t) * 0.12) * 0.7)
	var w := _wav(_empacotar(amostras))
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


func _gerar_arranque() -> AudioStreamWAV:
	# Arranque: motor de partida girando (~0,7s) e o motor pegando
	var n := int(22050 * 1.1)
	var amostras: Array = []
	for i in n:
		var t := float(i) / 22050.0
		var v := 0.0
		if t < 0.7:
			# "nhe-nhe-nhe": dente-de-serra grave pulsando ~11x/s
			var pulso := 0.55 + 0.45 * sin(TAU * 11.0 * t)
			v = (fposmod(48.0 * t, 1.0) * 2.0 - 1.0) * 0.5 * pulso
		else:
			# Motor pega e sobe de giro
			var f := lerpf(55.0, 95.0, (t - 0.7) / 0.4)
			v = ((fposmod(f * t, 1.0) * 2.0 - 1.0) * 0.45 + sin(TAU * f * 3.0 * t) * 0.12) * 0.8
		amostras.append(v)
	return _wav(_empacotar(amostras))


func _gerar_batida() -> AudioStreamWAV:
	# Ruído curto com decaimento (som de colisão)
	var n := int(22050 * 0.3)
	var amostras: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var anterior := 0.0
	for i in n:
		var env := exp(-float(i) / n * 5.0)
		var ruido := rng.randf_range(-1.0, 1.0)
		anterior = anterior * 0.6 + ruido * 0.4 # suaviza (passa-baixa simples)
		amostras.append(anterior * env * 0.9)
	return _wav(_empacotar(amostras))


func _gerar_buraco() -> AudioStreamWAV:
	# Pancada seca de buraco: baque grave curto + clique (diferente da batida)
	var n := int(22050 * 0.22)
	var amostras: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in n:
		var t := float(i) / 22050.0
		var env := exp(-t * 26.0)
		var baque := sin(TAU * 62.0 * t) * env
		var clique := rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.5
		amostras.append((baque * 0.85 + clique) * 0.9)
	return _wav(_empacotar(amostras))


func _gerar_arpejo(notas: Array) -> AudioStreamWAV:
	var amostras: Array = []
	for freq in notas:
		var n := int(22050 * 0.09)
		for i in n:
			var t := float(i) / 22050.0
			var env := 1.0 - float(i) / n * 0.5
			amostras.append(sin(TAU * freq * t) * 0.45 * env)
	return _wav(_empacotar(amostras))


func _montar_audio() -> void:
	som_bipe = _gerar_senoidal(440.0, 0.12)
	som_bipe_final = _gerar_senoidal(880.0, 0.25)
	som_batida = _gerar_batida()
	som_powerup = _gerar_arpejo([523.25, 659.25, 783.99])
	som_escudo_quebra = _gerar_arpejo([783.99, 659.25, 523.25])
	som_arranque = _gerar_arranque()
	som_buraco = _gerar_buraco()
	motor_player = AudioStreamPlayer.new()
	motor_player.stream = _gerar_motor()
	motor_player.volume_db = -14.0
	add_child(motor_player)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		sfx_players.append(p)


func _tocar_sfx(stream: AudioStreamWAV) -> void:
	if sfx_players.is_empty() or stream == null:
		return
	var p: AudioStreamPlayer = sfx_players[sfx_idx % sfx_players.size()]
	sfx_idx += 1
	p.stream = stream
	p.play()


# ---------------------------------------------------------------- UI
func _montar_ui() -> void:
	lbl_velocidade = Label.new()
	lbl_velocidade.position = Vector2(862, 556)
	lbl_velocidade.size = Vector2(270, 60)
	lbl_velocidade.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_velocidade.add_theme_font_size_override("font_size", 46)
	lbl_velocidade.add_theme_color_override("font_color", Color.WHITE)
	lbl_velocidade.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	lbl_velocidade.add_theme_constant_override("shadow_offset_x", 2)
	lbl_velocidade.add_theme_constant_override("shadow_offset_y", 2)
	add_child(lbl_velocidade)
	lbl_tempo = Label.new()
	lbl_tempo.position = Vector2(20, 10)
	lbl_tempo.add_theme_font_size_override("font_size", 24)
	lbl_tempo.add_theme_color_override("font_color", Color.WHITE)
	lbl_tempo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	lbl_tempo.add_theme_constant_override("shadow_offset_x", 2)
	lbl_tempo.add_theme_constant_override("shadow_offset_y", 2)
	add_child(lbl_tempo)
	# Botões da seleção
	btn_esq = _botao_selecao("◀", Vector2(56, 288), Vector2(76, 96))
	btn_esq.pressed.connect(func() -> void: mudar_carro(-1))
	btn_dir = _botao_selecao("▶", Vector2(1020, 288), Vector2(76, 96))
	btn_dir.pressed.connect(func() -> void: mudar_carro(1))
	btn_correr = _botao_selecao("CORRER ▶", Vector2(476, 598), Vector2(200, 44))
	btn_correr.pressed.connect(confirmar_selecao)
	_atualizar_visibilidade_ui()


func _botao_selecao(txt: String, pos: Vector2, tam: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = tam
	b.add_theme_font_size_override("font_size", 30)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.95, 0.65, 0.1)
	estilo.corner_radius_top_left = 12
	estilo.corner_radius_top_right = 12
	estilo.corner_radius_bottom_left = 12
	estilo.corner_radius_bottom_right = 12
	b.add_theme_stylebox_override("normal", estilo)
	var hover := estilo.duplicate()
	hover.bg_color = Color(1.0, 0.75, 0.2)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_color_override("font_color", Color(0.15, 0.1, 0.0))
	add_child(b)
	return b


func _atualizar_visibilidade_ui() -> void:
	var selecao := estado == "selecao"
	btn_esq.visible = selecao
	btn_dir.visible = selecao
	btn_correr.visible = selecao
	var hud := estado in ["contagem", "corrida", "chegada"]
	lbl_velocidade.visible = hud
	lbl_tempo.visible = hud


var _txt_velocidade := ""
var _txt_tempo := ""


func _atualizar_labels() -> void:
	if estado == "selecao":
		return
	# Só reescreve o texto dos labels quando ele realmente muda
	var kmh := int(speed / max_speed * float(carro_atual().vel_exibida))
	var txt_vel := "%d km/h" % kmh
	if txt_vel != _txt_velocidade:
		_txt_velocidade = txt_vel
		lbl_velocidade.text = txt_vel
	var restante := DISTANCIA_KM * (1.0 - _progresso())
	var txt_tempo := "Tempo: %s\nFaltam: %.1f km" % [
		_fmt_tempo(tempo_corrida), restante]
	if txt_tempo != _txt_tempo:
		_txt_tempo = txt_tempo
		lbl_tempo.text = txt_tempo


# ---------------------------------------------------------------- desenho
func _draw() -> void:
	match estado:
		"selecao":
			_desenhar_selecao()
		"transicao":
			_desenhar_transicao()
		"embarque":
			_desenhar_embarque()
		_:
			_desenhar_corrida()


func _texto_centro(txt: String, cx: float, y: float, tamanho: int, cor: Color) -> void:
	var w := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	draw_string(fonte, Vector2(cx - w / 2.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, cor)


func _elipse(centro: Vector2, rx: float, ry: float, cor: Color) -> void:
	var pontos := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pontos.append(centro + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pontos, cor)


func _quad(x1: float, y1: float, x2: float, y2: float, x3: float, y3: float, x4: float, y4: float, cor: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x1, y1), Vector2(x2, y2), Vector2(x3, y3), Vector2(x4, y4)]), cor)


# ---------------------------------------------------------------- seleção
func _desenhar_selecao() -> void:
	# Garagem: parede escura + chão com holofote
	for i in 8:
		var c := Color(0.10, 0.12, 0.20).lerp(Color(0.20, 0.22, 0.32), float(i) / 7.0)
		draw_rect(Rect2(0, i * 60, LARGURA, 60), c)
	draw_rect(Rect2(0, 472, LARGURA, ALTURA - 472), Color(0.14, 0.14, 0.17))
	draw_line(Vector2(0, 472), Vector2(LARGURA, 472), Color(0.4, 0.42, 0.5), 3.0)
	_elipse(Vector2(576, 478), 340, 42, Color(1, 1, 1, 0.10))
	_texto_centro("ESCOLHA SEU CARRO", 576, 56, 40, Color(1.0, 0.85, 0.25))
	_texto_centro("◀ ▶ para trocar  •  ENTER para correr", 576, 86, 19, Color(0.75, 0.78, 0.85))
	var carro := carro_atual()
	_texto_centro(carro.nome, 576, 132, 46, Color.WHITE)
	_desenhar_carro_girando(Vector2(576, 478), 540.0, carro)
	_texto_centro("Vel. máxima: %d km/h" % int(carro.vel_exibida), 576, 494, 20, Color(1.0, 0.9, 0.4))
	# Barras de stats
	var nomes := ["Velocidade", "Aceleração", "Curva"]
	for i in 3:
		var y := 506.0 + i * 22.0
		var valor: int = carro.stats[i]
		draw_string(fonte, Vector2(356, y + 15), nomes[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.88, 0.95))
		draw_rect(Rect2(500, y, 300, 15), Color(0.25, 0.27, 0.35))
		var cor := Color(0.35, 0.85, 0.35) if valor >= 8 else (Color(0.95, 0.8, 0.25) if valor >= 6 else Color(0.9, 0.4, 0.3))
		draw_rect(Rect2(500, y, 300.0 * valor / 10.0, 15), cor)
	_texto_centro(carro.desc, 576, 586, 20, Color(0.9, 0.92, 0.98))


# ---------------------------------------------------------------- transição e embarque
func _desenhar_transicao() -> void:
	# O carro acelera saindo da garagem e a tela escurece
	for i in 8:
		var c := Color(0.10, 0.12, 0.20).lerp(Color(0.20, 0.22, 0.32), float(i) / 7.0)
		draw_rect(Rect2(0, i * 60, LARGURA, 60), c)
	draw_rect(Rect2(0, 472, LARGURA, ALTURA - 472), Color(0.14, 0.14, 0.17))
	draw_line(Vector2(0, 472), Vector2(LARGURA, 472), Color(0.4, 0.42, 0.5), 3.0)
	_elipse(Vector2(576, 478), 340, 42, Color(1, 1, 1, 0.10))
	var p := clampf(transicao_t / 1.2, 0.0, 1.0)
	var carro := carro_atual()
	var cx := 576.0 + p * p * 820.0
	var tam := lerpf(540.0, 430.0, p)
	# Linhas de velocidade
	if p > 0.25:
		for i in 7:
			var ly := 300.0 + i * 26.0 + sin(tempo_total * 30.0 + i) * 4.0
			var lx := cx - tam * 0.85 - p * 160.0
			draw_line(Vector2(lx, ly), Vector2(lx + 90.0 + p * 120.0, ly), Color(1, 1, 1, 0.35 * p), 3.0)
	_desenhar_carro_lateral(Vector2(cx, 478), tam, carro, false, 1.0)
	_texto_centro(carro.nome + "!", 576, 120, 40, Color(1.0, 0.85, 0.25))
	# Escurece no fim
	var escuro := smoothstep(0.72, 1.0, p)
	if escuro > 0.0:
		draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0, 0, 0, escuro))


func _desenhar_embarque() -> void:
	# Vista lateral: Gla caminha até o carro, entra, dá a partida
	var t := embarque_t
	# Céu da manhã e rua
	for i in 8:
		var c := Color(0.45, 0.68, 0.98).lerp(Color(0.85, 0.92, 1.0), float(i) / 7.0)
		draw_rect(Rect2(0, i * 60, LARGURA, 60), c)
	draw_circle(Vector2(130, 90), 30, Color(1.0, 0.88, 0.35))
	draw_rect(Rect2(0, 480, LARGURA, 168), Color(0.42, 0.42, 0.46)) # rua
	draw_rect(Rect2(0, 470, LARGURA, 12), Color(0.55, 0.55, 0.58)) # calçada
	for i in 12:
		draw_rect(Rect2(i * 110 + 20, 556, 56, 8), Color(0.95, 0.9, 0.5, 0.7))
	_texto_centro("Hora de ir pra Pif Paf!", 576, 60, 30, Color(0.12, 0.25, 0.45))
	var carro := carro_atual()
	var carro_base := Vector2(700, 478)
	var porta := 0.0
	if t >= 1.6 and t < 2.0:
		porta = (t - 1.6) / 0.4
	elif t >= 2.0 and t < 2.3:
		porta = 1.0 - (t - 2.0) / 0.3
	# Baforadas do escapamento na partida
	if t >= 2.3:
		for i in 5:
			var fase := fposmod((t - 2.3) * 1.6 + i * 0.22, 1.1)
			var px := carro_base.x - 415.0 - fase * 60.0
			var py := 462.0 - fase * 26.0
			draw_circle(Vector2(px, py), 8.0 + fase * 22.0, Color(0.75, 0.75, 0.78, 0.5 * (1.0 - fase)))
	var treme := 0.0
	if t >= 3.2:
		treme = sin(tempo_total * 55.0) * 1.6
	_desenhar_carro_lateral(carro_base + Vector2(0, treme), 520.0, carro, false, 1.0, porta)
	# O Gla caminhando até a porta
	var porta_x := carro_base.x + 40.0
	if t < 2.0:
		var gx := lerpf(170.0, porta_x, clampf(t / 1.6, 0.0, 1.0))
		var entrando := clampf((t - 1.7) / 0.3, 0.0, 1.0)
		var escala_gla := 1.0 - entrando * 0.35
		_desenhar_gla(Vector2(gx + entrando * 26.0, 478), escala_gla, t < 1.6)
	_texto_centro("[ENTER] pular", 1050, 630, 17, Color(1, 1, 1, 0.75))
	# Clareia a partir do preto da transição
	if t < 0.3:
		draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0, 0, 0, 1.0 - t / 0.3))


func _desenhar_gla(base: Vector2, escala: float, caminhando: bool) -> void:
	var altura := 152.0 * escala
	var balanco := sin(tempo_total * 11.0) * 3.0 if caminhando else 0.0
	if gla_frames and gla_frames.has_animation("Gla_Corre"):
		var total := gla_frames.get_frame_count("Gla_Corre")
		var idx := int(tempo_total * 9.0) % maxi(total, 1) if caminhando else 0
		var tex := gla_frames.get_frame_texture("Gla_Corre", idx)
		if tex:
			var larg := altura * tex.get_width() / maxf(tex.get_height(), 1.0)
			draw_texture_rect(tex, Rect2(base.x - larg / 2.0, base.y - altura + balanco, larg, altura), false)
			return
	# Reserva: Gla desenhado por código (camiseta azul, joinha)
	var pe := sin(tempo_total * 11.0) * 9.0 * escala if caminhando else 0.0
	draw_circle(base + Vector2(0, -altura * 0.88), altura * 0.13, Color(0.98, 0.76, 0.55)) # cabeça
	draw_rect(Rect2(base.x - altura * 0.16, base.y - altura * 0.78, altura * 0.32, altura * 0.42), Color(0.12, 0.4, 0.85)) # camiseta
	draw_rect(Rect2(base.x - altura * 0.14, base.y - altura * 0.38, altura * 0.11, altura * 0.38 - pe), Color(0.2, 0.3, 0.4))
	draw_rect(Rect2(base.x + altura * 0.03, base.y - altura * 0.38, altura * 0.11, altura * 0.38 + pe), Color(0.2, 0.3, 0.4))


# ---------------------------------------------------------------- corrida
func _project(world_y: float, world_z: float, camera_x: float, camera_y: float, camera_z: float) -> Dictionary:
	var cz := world_z - camera_z
	var escala := camera_depth / maxf(cz, 1.0)
	return {
		"scale": escala, "cam_z": cz,
		"x": LARGURA / 2.0 + escala * (0.0 - camera_x) * LARGURA / 2.0,
		"y": ALTURA / 2.0 - escala * (world_y - camera_y) * ALTURA / 2.0,
		"w": escala * ROAD_W * LARGURA / 2.0,
	}


func _desenhar_corrida() -> void:
	# Tremida de tela nas batidas
	var shake := Vector2.ZERO
	if tremida > 0.0:
		shake = Vector2(sin(tempo_total * 95.0) * 7.0, cos(tempo_total * 115.0) * 5.0) * minf(tremida * 3.0, 1.0)
	draw_set_transform(shake, 0.0, Vector2.ONE)
	# Fundo completo: nada da fase 1 pode vazar pelos buracos da projeção
	draw_rect(Rect2(-60, -60, LARGURA + 120, ALTURA + 120), Color(0.34, 0.62, 0.29))
	_desenhar_ceu()
	_desenhar_predio_pifpaf()
	_desenhar_pista()
	_desenhar_carro_jogador()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_desenhar_hud()
	# Contagem regressiva
	if estado == "contagem":
		var txt := "VAI!" if contagem_num == 0 else str(maxi(contagem_num, 1))
		_texto_centro(txt, 578, 342, 120, Color(0, 0, 0, 0.55))
		_texto_centro(txt, 576, 340, 120, Color(1.0, 0.9, 0.25))
	# Banner de chegada
	if banner_timer > 0.0 and banner_texto != "":
		_texto_centro(banner_texto, 578, 202, 54, Color(0, 0, 0, 0.55))
		_texto_centro(banner_texto, 576, 200, 54, Color(1.0, 0.9, 0.25))
	# Textos flutuantes (poderes, quase, batida)
	var ty := 300.0
	for t in textos_flutuantes:
		var alfa: float = clampf(t.vida / 1.4, 0.0, 1.0)
		var cor: Color = t.cor
		cor.a = alfa
		_texto_centro(t.texto, 576, ty - (1.4 - t.vida) * 30.0, 34, cor)
		ty += 40.0


func _desenhar_ceu() -> void:
	for i in 8:
		var c := Color(0.32, 0.58, 0.94).lerp(Color(0.74, 0.87, 1.0), float(i) / 7.0)
		draw_rect(Rect2(0, i * 42, LARGURA, 42), c)
	draw_circle(Vector2(818, 112), 36, Color(1.0, 0.9, 0.45, 0.35))
	draw_circle(Vector2(818, 112), 26, Color(1.0, 0.87, 0.3))
	# Montanhas e colinas em parallax
	_camada_montanhas(sky_offset, 332.0, Color(0.45, 0.56, 0.72), 90.0)
	_camada_montanhas(hill_offset, 342.0, Color(0.34, 0.58, 0.34), 46.0)


func _camada_montanhas(offset: float, base_y: float, cor: Color, altura_max: float) -> void:
	var passo := 120.0
	var desl := fposmod(offset * passo * 3.0, passo)
	for i in 12:
		var cx := i * passo - desl
		var h := altura_max * (0.45 + 0.55 * absf(sin(i * 2.7)))
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - passo * 0.7, base_y), Vector2(cx, base_y - h), Vector2(cx + passo * 0.7, base_y),
		]), cor)


func _desenhar_predio_pifpaf() -> void:
	# Na reta final do trajeto, o prédio da Pif Paf cresce no horizonte
	var prog := _progresso()
	if prog < 0.84:
		return
	var s := (prog - 0.84) / 0.16
	var w := 120.0 + 230.0 * s
	var h := 55.0 + 130.0 * s
	var x := 576.0 - w / 2.0
	var base := 338.0
	draw_rect(Rect2(x, base - h, w, h), Color(0.28, 0.4, 0.62))
	var wy := base - h + 14.0
	while wy < base - 16.0:
		var wx := x + 12.0
		while wx < x + w - 18.0:
			draw_rect(Rect2(wx, wy, 14, 16), Color(0.9, 0.95, 1.0, 0.9))
			wx += 26.0
		wy += 30.0
	draw_rect(Rect2(x - 6, base - h - 30.0 * s - 8.0, w + 12, 30.0 * s + 8.0), Color(0.85, 0.2, 0.2))
	_texto_centro("PIF PAF", 576, base - h - 2.0, int(16 + 22 * s), Color.WHITE)


func _desenhar_pista() -> void:
	var pos := distancia ## trajeto linear: a câmera anda sem wrap
	var base := _find_segment(pos)
	var base_percent := fposmod(pos, SEG) / SEG
	var seg_jogador := _segmento_jogador()
	var player_percent := fposmod(distancia + player_z, SEG) / SEG
	var player_y: float = seg_y1[seg_jogador] + (seg_y2[seg_jogador] - seg_y1[seg_jogador]) * player_percent
	var maxy := ALTURA
	var x := 0.0
	var dx := -float(seg_curve[base]) * base_percent
	proj.clear()
	for n in DRAW_DIST:
		var idx := base + n
		if idx >= total_segmentos:
			break
		var p1 := _project(seg_y1[idx], idx * SEG, player_x * ROAD_W - x, player_y + CAM_H, pos)
		var p2 := _project(seg_y2[idx], (idx + 1) * SEG, player_x * ROAD_W - x - dx, player_y + CAM_H, pos)
		x += dx
		dx += float(seg_curve[idx])
		var ok: bool = not (p1.cam_z <= camera_depth or p2.y >= p1.y or p2.y >= maxy)
		proj[idx] = {
			"x1": p1.x, "y1": p1.y, "w1": p1.w, "x2": p2.x, "y2": p2.y, "w2": p2.w,
			"scale": p1.scale, "clip": maxy, "ok": ok,
		}
		if ok:
			_desenhar_segmento(idx, p1, p2)
			maxy = p1.y
	# Sprites do fundo para a frente
	var carros_por_seg := {}
	for c in trafego:
		if not c.ativo:
			continue
		var s := _find_segment(c.z)
		if not carros_por_seg.has(s):
			carros_por_seg[s] = []
		carros_por_seg[s].append(c)
	for n in range(DRAW_DIST - 1, -1, -1):
		var idx := base + n
		if idx >= total_segmentos:
			continue
		var pr: Dictionary = proj.get(idx, {})
		if pr.is_empty() or not pr.ok:
			continue
		for spr in seg_sprites[idx]:
			_desenhar_sprite_beira(spr, pr)
		if idx == 0 or idx == finish_seg:
			_desenhar_portico(pr)
		if buracos_por_seg.has(idx):
			_desenhar_buraco(buracos_por_seg[idx], pr)
		for p in pickups:
			if p.seg == idx and not p.coletado:
				_desenhar_pickup(p, pr)
		if carros_por_seg.has(idx):
			for c in carros_por_seg[idx]:
				_desenhar_carro_trafego(c, pr)
		# Névoa de distância sobre a faixa do segmento
		var alfa := pow(float(n) / DRAW_DIST, 2.0) * 0.35
		if alfa > 0.02:
			draw_rect(Rect2(0, pr.y2, LARGURA, pr.y1 - pr.y2), Color(0.85, 0.9, 1.0, alfa))


func _desenhar_buraco(b: Dictionary, pr: Dictionary) -> void:
	# Mancha escura irregular no asfalto, com borda de asfalto quebrado:
	# desenhada mais alta que o segmento para dar para ver de longe e desviar.
	var off: float = b.offset
	var hw: float = b.largura
	var cx1: float = pr.x1 + off * pr.w1
	var cx2: float = pr.x2 + off * pr.w2
	var hw1: float = hw * pr.w1
	var hw2: float = hw * pr.w2
	if hw1 < 3.0 or pr.y1 - pr.y2 < 0.5:
		return
	var j: float = b.jitter * 0.18
	var prof: float = pr.y1 - pr.y2
	var y_topo: float = pr.y2 - prof * 1.15
	var y_base: float = pr.y1 + prof * 0.22
	var altura: float = y_base - y_topo
	# Borda clara (asfalto quebrado ao redor)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx1 - hw1 * 1.18, y_base), Vector2(cx1 - hw1 * 0.5, y_base - altura * 0.3),
		Vector2(cx2 - hw2 * 0.98, y_topo), Vector2(cx2 + hw2 * 0.3, y_topo + altura * 0.1),
		Vector2(cx2 + hw2 * 1.18, y_topo), Vector2(cx1 + hw1 * 0.92, y_base),
		Vector2(cx1 + hw1 * 0.3, y_base + altura * 0.08),
	]), Color(0.7, 0.66, 0.56))
	# Fundo escuro do buraco
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx1 - hw1, y_base), Vector2(cx1 - hw1 * (0.4 + j), y_base - altura * 0.22),
		Vector2(cx2 - hw2 * 0.88, y_topo), Vector2(cx2 + hw2 * (0.2 - j), y_topo + altura * 0.06),
		Vector2(cx2 + hw2, y_topo), Vector2(cx1 + hw1 * 0.82, y_base),
		Vector2(cx1 + hw1 * 0.3, y_base + altura * 0.05),
	]), Color(0.12, 0.12, 0.14))
	_elipse(Vector2((cx1 + cx2) / 2.0, (y_topo + y_base) / 2.0), hw1 * 0.52, maxf(altura * 0.3, 1.2), Color(0.05, 0.05, 0.07))
	# Rachaduras e pedrinhas ao redor
	if hw1 > 14.0:
		var cy: float = (y_topo + y_base) / 2.0
		draw_line(Vector2(cx1 - hw1 * 0.7, cy), Vector2(cx1 - hw1 * 1.4, cy + altura * 0.35), Color(0.18, 0.18, 0.2), maxf(hw1 * 0.05, 1.2))
		draw_line(Vector2(cx1 + hw1 * 0.6, cy), Vector2(cx1 + hw1 * 1.3, cy - altura * 0.25), Color(0.18, 0.18, 0.2), maxf(hw1 * 0.05, 1.2))
		draw_circle(Vector2(cx1 - hw1 * 1.25, y_base - altura * 0.1), maxf(hw1 * 0.07, 1.5), Color(0.55, 0.52, 0.46))
		draw_circle(Vector2(cx1 + hw1 * 1.2, y_base - altura * 0.3), maxf(hw1 * 0.06, 1.5), Color(0.5, 0.47, 0.42))


func _desenhar_segmento(idx: int, p1: Dictionary, p2: Dictionary) -> void:
	if p1.y - p2.y < 0.75 or p1.w < 0.5:
		return # segmento distante demais: polígono degenerado
	var alt := (idx / RUMBLE) % 2 == 0
	var grama := Color(0.36, 0.66, 0.30) if alt else Color(0.31, 0.59, 0.27)
	var zebra := Color(0.92, 0.92, 0.92) if alt else Color(0.82, 0.16, 0.16)
	var asfalto := Color(0.43, 0.43, 0.46) if alt else Color(0.39, 0.39, 0.42)
	draw_rect(Rect2(0, p2.y, LARGURA, p1.y - p2.y), grama)
	var r1: float = p1.w / 6.0
	var r2: float = p2.w / 6.0
	_quad(p1.x - p1.w - r1, p1.y, p1.x + p1.w + r1, p1.y, p2.x + p2.w + r2, p2.y, p2.x - p2.w - r2, p2.y, zebra)
	_quad(p1.x - p1.w, p1.y, p1.x + p1.w, p1.y, p2.x + p2.w, p2.y, p2.x - p2.w, p2.y, asfalto)
	if idx == finish_seg:
		# Linha de chegada quadriculada atravessando a pista
		var cols := 10
		for c in cols:
			var fx1: float = p1.x - p1.w + 2.0 * p1.w * c / cols
			var fx1b: float = p1.x - p1.w + 2.0 * p1.w * (c + 1) / cols
			var fx2: float = p2.x - p2.w + 2.0 * p2.w * c / cols
			var fx2b: float = p2.x - p2.w + 2.0 * p2.w * (c + 1) / cols
			_quad(fx1, p1.y, fx1b, p1.y, fx2b, p2.y, fx2, p2.y, Color(0.95, 0.95, 0.95) if c % 2 == 0 else Color(0.08, 0.08, 0.08))
	if alt and p1.w > 12.0:
		# Faixas que separam as 3 pistas
		var f1: float = p1.w / 40.0
		var f2: float = p2.w / 40.0
		for lado in [-1.0, 1.0]:
			var fx1: float = p1.x + lado * p1.w / 3.0
			var fx2: float = p2.x + lado * p2.w / 3.0
			_quad(fx1 - f1, p1.y, fx1 + f1, p1.y, fx2 + f2, p2.y, fx2 - f2, p2.y, Color(0.95, 0.95, 0.95))


func _desenhar_sprite_beira(spr: Dictionary, pr: Dictionary) -> void:
	var dest_x: float = pr.x1 + float(spr.offset) * pr.w1
	var dest_w: float = pr.w1 * 0.55
	var dest_h := dest_w * 1.3
	var base_y: float = pr.y1
	if dest_h < 4.0 or base_y - dest_h >= pr.clip:
		return
	match spr.tipo:
		"arvore":
			draw_rect(Rect2(dest_x - dest_w * 0.06, base_y - dest_h * 0.45, dest_w * 0.12, dest_h * 0.45), Color(0.4, 0.28, 0.16))
			draw_circle(Vector2(dest_x, base_y - dest_h * 0.72), dest_w * 0.42, Color(0.2, 0.5, 0.22))
			draw_circle(Vector2(dest_x - dest_w * 0.3, base_y - dest_h * 0.55), dest_w * 0.3, Color(0.25, 0.58, 0.26))
			draw_circle(Vector2(dest_x + dest_w * 0.3, base_y - dest_h * 0.55), dest_w * 0.3, Color(0.23, 0.54, 0.24))
		"poste":
			draw_rect(Rect2(dest_x - 2, base_y - dest_h, 4, dest_h), Color(0.3, 0.3, 0.34))
			draw_rect(Rect2(dest_x - 2, base_y - dest_h, dest_w * 0.35, 4), Color(0.3, 0.3, 0.34))
			draw_circle(Vector2(dest_x + dest_w * 0.35, base_y - dest_h + 4), maxf(dest_w * 0.06, 2.0), Color(1.0, 0.95, 0.6))
		"placa":
			draw_rect(Rect2(dest_x - 2, base_y - dest_h * 0.7, 4, dest_h * 0.7), Color(0.35, 0.35, 0.38))
			var bw := dest_w * 0.95
			var bh := dest_h * 0.34
			draw_rect(Rect2(dest_x - bw / 2.0, base_y - dest_h * 0.7 - bh, bw, bh), Color(0.12, 0.35, 0.7))
			draw_rect(Rect2(dest_x - bw / 2.0, base_y - dest_h * 0.7 - bh, bw, bh), Color.WHITE, false, 2.0)
			if bw > 46.0:
				_texto_centro(spr.texto, dest_x, base_y - dest_h * 0.7 - bh * 0.32, int(clampf(bh * 0.42, 9, 26)), Color.WHITE)


func _desenhar_portico(pr: Dictionary) -> void:
	# Pórtico quadriculado da largada/chegada com faixa "PIF PAF"
	var xl: float = pr.x1 - pr.w1 * 1.3
	var xr: float = pr.x1 + pr.w1 * 1.3
	var topo: float = pr.y1 - pr.w1 * 0.9
	var pw: float = maxf(pr.w1 * 0.07, 2.0)
	draw_rect(Rect2(xl, topo, pw, pr.y1 - topo), Color(0.25, 0.25, 0.3))
	draw_rect(Rect2(xr - pw, topo, pw, pr.y1 - topo), Color(0.25, 0.25, 0.3))
	var bh: float = maxf(pr.w1 * 0.2, 6.0)
	draw_rect(Rect2(xl, topo, xr - xl, bh), Color(0.9, 0.2, 0.2))
	# Quadriculado nas bordas da faixa
	var quad := bh / 2.0
	var qx := xl
	var par := false
	while qx < xr - quad:
		if par:
			draw_rect(Rect2(qx, topo, quad, quad), Color(0.1, 0.1, 0.1))
			draw_rect(Rect2(qx, topo + quad, quad, quad), Color(1, 1, 1))
		else:
			draw_rect(Rect2(qx, topo, quad, quad), Color(1, 1, 1))
			draw_rect(Rect2(qx, topo + quad, quad, quad), Color(0.1, 0.1, 0.1))
		par = not par
		qx += quad
	if xr - xl > 90.0:
		_texto_centro("PIF PAF", (xl + xr) / 2.0, topo + bh * 0.78, int(clampf(bh * 0.62, 10, 44)), Color.WHITE)


func _desenhar_pickup(p: Dictionary, pr: Dictionary) -> void:
	var cx: float = pr.x1 + float(p.offset) * pr.w1
	var tam: float = pr.w1 * 0.36
	if tam < 5.0:
		return
	var flutua := sin(tempo_total * 3.0 + p.seg) * tam * 0.12
	var cy: float = pr.y1 - tam * 0.9 + flutua
	if cy - tam >= pr.clip:
		return
	# Brilho pulsante atrás do ícone
	var pulso := 0.5 + 0.5 * sin(tempo_total * 5.0 + p.seg)
	draw_circle(Vector2(cx, cy), tam * (0.62 + pulso * 0.1), Color(1, 1, 1, 0.18 + pulso * 0.12))
	match p.tipo:
		"pao":
			# Pão de queijo dourado
			draw_circle(Vector2(cx, cy), tam * 0.42, Color(0.93, 0.72, 0.32))
			draw_circle(Vector2(cx - tam * 0.12, cy - tam * 0.12), tam * 0.2, Color(0.98, 0.82, 0.45))
			for d in [Vector2(-0.15, 0.05), Vector2(0.18, -0.05), Vector2(0.02, 0.2)]:
				draw_circle(Vector2(cx, cy) + d * tam, tam * 0.05, Color(0.8, 0.58, 0.22))
		"estrela":
			var pontos := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + TAU * i / 10.0
				var r := tam * 0.48 if i % 2 == 0 else tam * 0.21
				pontos.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pontos, Color(1.0, 0.85, 0.2))


func _desenhar_carro_trafego(c: Dictionary, pr: Dictionary) -> void:
	var percent := fposmod(c.z, SEG) / SEG
	var w: float = pr.w1 + (pr.w2 - pr.w1) * percent
	var dest_w := w * 0.44
	if dest_w < 4.0:
		return
	var cx: float = pr.x1 + (pr.x2 - pr.x1) * percent + c.offset * w
	var base_y: float = pr.y1 + (pr.y2 - pr.y1) * percent
	if base_y - dest_w * 0.55 >= pr.clip:
		return
	var dados := {"cor": c.cor, "estilo": c.estilo, "nome": ""}
	_desenhar_carro(Vector2(cx, base_y), dest_w, dados, 0.0, false, 0.0)


func _desenhar_carro_jogador() -> void:
	var speed_percent := speed / max_speed
	var entrada := _ler_entrada()
	var pos := _pos_carro_jogador()
	pos.y += sin(tempo_total * 28.0) * speed_percent * 2.0
	# Poeira da grama atrás das rodas
	for p in poeira:
		var alfa_p: float = clampf(p.vida / 0.7, 0.0, 1.0) * 0.7
		draw_circle(p.pos, p.raio, Color(0.58, 0.44, 0.26, alfa_p))
	# Brilho da estrela (invencível)
	if invencivel_timer > 0.0:
		var pulso := 0.5 + 0.5 * sin(tempo_total * 10.0)
		_elipse(pos + Vector2(0, -70), 190 + pulso * 20.0, 95 + pulso * 10.0, Color(1.0, 0.9, 0.3, 0.20 + pulso * 0.15))
	# Escudo do pão de queijo
	if escudo:
		draw_arc(pos + Vector2(0, -70), 175.0, 0, TAU, 40, Color(0.5, 0.8, 1.0, 0.65), 5.0)
	var inclinacao := direcao_visual * 0.05
	_desenhar_carro(pos, 300.0, carro_atual(), inclinacao, entrada.frear and speed > 0.0, tempo_total)
	# Faíscas das batidas
	for f in faiscas:
		var cor: Color = f.cor
		cor.a = clampf(f.vida / 0.5, 0.0, 1.0)
		draw_line(f.pos, f.pos - f.vel * 0.055, cor, 4.5)


# ---------------------------------------------------------------- arte do carro (traseira)
func _desenhar_carro_girando(base: Vector2, largura: float, carro: Dictionary) -> void:
	# Turntable: 4 vistas com achatamento horizontal entre elas
	var vista := vista_atual()
	var squash := 0.18 + 0.82 * absf(cos(2.0 * rot_angulo))
	match vista:
		0:
			_desenhar_carro(base, largura, carro, 0.0, false, tempo_total, squash)
		1:
			_desenhar_carro_lateral(base, largura, carro, false, squash)
		2:
			_desenhar_carro_frente(base, largura, carro, squash)
		3:
			_desenhar_carro_lateral(base, largura, carro, true, squash)


func _desenhar_carro(base: Vector2, largura: float, carro: Dictionary, inclinacao: float, freando: bool, tempo_anim: float, squash := 1.0) -> void:
	var w := largura
	var h := largura * 0.52
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	draw_set_transform(base, inclinacao, Vector2(squash, 1.0))
	_elipse(Vector2(0, 2), w * 0.54, h * 0.10, Color(0, 0, 0, 0.35))
	# Rodas
	draw_rect(Rect2(-w / 2.0, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	draw_rect(Rect2(w / 2.0 - w * 0.13, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	# Corpo
	draw_colored_polygon(PackedVector2Array([
		Vector2(-w / 2.0, -h * 0.28), Vector2(-w / 2.0, -h * 0.60),
		Vector2(-w * 0.42, -h * 0.72), Vector2(w * 0.42, -h * 0.72),
		Vector2(w / 2.0, -h * 0.60), Vector2(w / 2.0, -h * 0.28),
	]), cor)
	draw_rect(Rect2(-w / 2.0, -h * 0.34, w, h * 0.10), cor.darkened(0.3))
	if estilo == "uno":
		draw_rect(Rect2(-w / 2.0, -h * 0.52, w, h * 0.07), Color(0.8, 0.18, 0.18))
		# Cabine quadradona de hatch
		draw_rect(Rect2(-w * 0.37, -h * 1.0, w * 0.74, h * 0.30), cor)
		draw_rect(Rect2(-w * 0.31, -h * 0.95, w * 0.62, h * 0.20), Color(0.32, 0.5, 0.66))
		# A ESCADA no teto (balança de leve com o movimento)
		var balanco := sin(tempo_anim * 7.0) * w * 0.008 + inclinacao * w * 0.25
		var ly1 := -h * 1.05
		var ly2 := -h * 1.13
		draw_line(Vector2(-w * 0.34 + balanco, ly1), Vector2(w * 0.34 + balanco, ly1), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		draw_line(Vector2(-w * 0.34 + balanco * 1.4, ly2), Vector2(w * 0.34 + balanco * 1.4, ly2), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		for i in 7:
			var rx := -w * 0.30 + i * w * 0.10 + balanco * 1.2
			draw_line(Vector2(rx, ly2), Vector2(rx, ly1), Color(0.68, 0.68, 0.72), maxf(w * 0.01, 1.2))
	elif estilo == "chevette":
		# Sedã antigo: cabine quadrada, tampa do porta-malas e para-choque cromado
		draw_rect(Rect2(-w * 0.34, -h * 0.98, w * 0.68, h * 0.28), cor)
		draw_rect(Rect2(-w * 0.28, -h * 0.93, w * 0.56, h * 0.18), Color(0.4, 0.55, 0.6))
		draw_rect(Rect2(-w * 0.44, -h * 0.74, w * 0.88, h * 0.045), cor.darkened(0.25))
		draw_rect(Rect2(-w / 2.0, -h * 0.30, w, h * 0.07), Color(0.75, 0.77, 0.8))
	else:
		# Cabine inclinada dos esportivos
		draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.38, -h * 0.70), Vector2(-w * 0.27, -h * 0.99),
			Vector2(w * 0.27, -h * 0.99), Vector2(w * 0.38, -h * 0.70),
		]), cor)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.31, -h * 0.74), Vector2(-w * 0.23, -h * 0.94),
			Vector2(w * 0.23, -h * 0.94), Vector2(w * 0.31, -h * 0.74),
		]), Color(0.32, 0.5, 0.66))
		if estilo in ["supra", "skyline", "ferrari"]:
			# Aerofólio grande
			draw_rect(Rect2(-w * 0.19, -h * 0.86, w * 0.06, h * 0.18), Color(0.15, 0.15, 0.18))
			draw_rect(Rect2(w * 0.13, -h * 0.86, w * 0.06, h * 0.18), Color(0.15, 0.15, 0.18))
			draw_rect(Rect2(-w * 0.45, -h * 1.06, w * 0.90, h * 0.055), Color(0.15, 0.15, 0.18))
	# Lanternas (acendem mais forte freando)
	var cor_luz := Color(1.0, 0.2, 0.15) if freando else Color(0.7, 0.12, 0.12)
	if estilo == "skyline":
		# Lanternas redondas duplas, marca registrada
		for lx in [-0.40, -0.30, 0.30, 0.40]:
			draw_circle(Vector2(w * lx, -h * 0.54), w * 0.038, cor_luz)
			draw_arc(Vector2(w * lx, -h * 0.54), w * 0.038, 0, TAU, 20, cor.darkened(0.4), 2.0)
	else:
		draw_rect(Rect2(-w * 0.46, -h * 0.58, w * 0.17, h * 0.09), cor_luz)
		draw_rect(Rect2(w * 0.29, -h * 0.58, w * 0.17, h * 0.09), cor_luz)
	# Placa e escapamento
	draw_rect(Rect2(-w * 0.11, -h * 0.47, w * 0.22, h * 0.11), Color(0.95, 0.95, 0.97))
	if w > 150.0 and String(carro.get("nome", "")) != "":
		_texto_centro("GLA", 0, -h * 0.385, int(h * 0.09), Color(0.15, 0.2, 0.4))
	draw_circle(Vector2(w * 0.32, -h * 0.16), maxf(w * 0.032, 1.5), Color(0.25, 0.25, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- arte do carro (frente e lateral)
func _desenhar_carro_frente(base: Vector2, largura: float, carro: Dictionary, squash := 1.0) -> void:
	var w := largura
	var h := largura * 0.52
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	draw_set_transform(base, 0.0, Vector2(squash, 1.0))
	_elipse(Vector2(0, 2), w * 0.54, h * 0.10, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(-w / 2.0, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	draw_rect(Rect2(w / 2.0 - w * 0.13, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	var topo := -h * 0.72
	if estilo == "ferrari":
		topo = -h * 0.58 # bem baixa e larga
	draw_colored_polygon(PackedVector2Array([
		Vector2(-w / 2.0, -h * 0.28), Vector2(-w / 2.0, -h * 0.58),
		Vector2(-w * 0.42, topo), Vector2(w * 0.42, topo),
		Vector2(w / 2.0, -h * 0.58), Vector2(w / 2.0, -h * 0.28),
	]), cor)
	draw_rect(Rect2(-w / 2.0, -h * 0.34, w, h * 0.10), cor.darkened(0.3))
	# Cabine / para-brisa
	if estilo == "uno":
		draw_rect(Rect2(-w * 0.37, -h * 1.0, w * 0.74, h * 0.30), cor)
		draw_rect(Rect2(-w * 0.31, -h * 0.95, w * 0.62, h * 0.20), Color(0.32, 0.5, 0.66))
		draw_rect(Rect2(-w / 2.0, -h * 0.52, w, h * 0.07), Color(0.8, 0.18, 0.18))
		# A escada também aparece de frente
		draw_line(Vector2(-w * 0.34, -h * 1.05), Vector2(w * 0.34, -h * 1.05), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		draw_line(Vector2(-w * 0.34, -h * 1.13), Vector2(w * 0.34, -h * 1.13), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		for i in 7:
			var rx := -w * 0.30 + i * w * 0.10
			draw_line(Vector2(rx, -h * 1.13), Vector2(rx, -h * 1.05), Color(0.68, 0.68, 0.72), maxf(w * 0.01, 1.2))
	elif estilo == "chevette":
		draw_rect(Rect2(-w * 0.34, -h * 0.98, w * 0.68, h * 0.28), cor)
		draw_rect(Rect2(-w * 0.28, -h * 0.93, w * 0.56, h * 0.18), Color(0.4, 0.55, 0.6))
		draw_rect(Rect2(-w / 2.0, -h * 0.30, w, h * 0.07), Color(0.75, 0.77, 0.8))
	else:
		var cab_topo := -h * 0.99 if estilo != "ferrari" else -h * 0.82
		draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.38, topo + h * 0.02), Vector2(-w * 0.27, cab_topo),
			Vector2(w * 0.27, cab_topo), Vector2(w * 0.38, topo + h * 0.02),
		]), cor)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.31, topo - h * 0.02), Vector2(-w * 0.23, cab_topo + h * 0.05),
			Vector2(w * 0.23, cab_topo + h * 0.05), Vector2(w * 0.31, topo - h * 0.02),
		]), Color(0.32, 0.5, 0.66))
	# Retrovisores (grudados na carroceria)
	draw_rect(Rect2(-w * 0.535, -h * 0.68, w * 0.06, h * 0.09), cor.darkened(0.2))
	draw_rect(Rect2(w * 0.475, -h * 0.68, w * 0.06, h * 0.09), cor.darkened(0.2))
	# Faróis e grade
	var cor_farol := Color(1.0, 0.95, 0.7)
	if estilo == "chevette":
		for lx in [-0.38, 0.38]:
			draw_circle(Vector2(w * lx, -h * 0.52), w * 0.055, cor_farol)
			draw_arc(Vector2(w * lx, -h * 0.52), w * 0.055, 0, TAU, 24, Color(0.6, 0.62, 0.65), 3.0)
		draw_rect(Rect2(-w * 0.20, -h * 0.57, w * 0.40, h * 0.10), Color(0.2, 0.2, 0.22))
	elif estilo == "ferrari":
		draw_rect(Rect2(-w * 0.44, -h * 0.50, w * 0.16, h * 0.07), cor_farol)
		draw_rect(Rect2(w * 0.28, -h * 0.50, w * 0.16, h * 0.07), cor_farol)
		draw_rect(Rect2(-w * 0.30, -h * 0.40, w * 0.60, h * 0.09), Color(0.12, 0.12, 0.14))
	else:
		draw_rect(Rect2(-w * 0.46, -h * 0.58, w * 0.18, h * 0.09), cor_farol)
		draw_rect(Rect2(w * 0.28, -h * 0.58, w * 0.18, h * 0.09), cor_farol)
		draw_rect(Rect2(-w * 0.16, -h * 0.57, w * 0.32, h * 0.08), Color(0.18, 0.18, 0.2))
	# Placa
	draw_rect(Rect2(-w * 0.11, -h * 0.47, w * 0.22, h * 0.11), Color(0.95, 0.95, 0.97))
	if w > 150.0 and String(carro.get("nome", "")) != "":
		_texto_centro("GLA", 0, -h * 0.385, int(h * 0.09), Color(0.15, 0.2, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _desenhar_carro_lateral(base: Vector2, largura: float, carro: Dictionary, espelhado: bool, squash := 1.0, porta_aberta := 0.0) -> void:
	# Perfil lateral virado para a direita (espelhado vira para a esquerda)
	var l := largura * 1.55
	var h := largura * 0.46
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	draw_set_transform(base, 0.0, Vector2(squash * (-1.0 if espelhado else 1.0), 1.0))
	_elipse(Vector2(0, 2), l * 0.52, h * 0.10, Color(0, 0, 0, 0.35))
	# Rodas (atrás da carroceria vão os arcos escuros)
	for wx in [-l * 0.33, l * 0.33]:
		draw_circle(Vector2(wx, -h * 0.25), h * 0.27, Color(0.08, 0.08, 0.1))
	# Carroceria por estilo (traseira em -l/2, frente em +l/2)
	match estilo:
		"uno":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.98),
				Vector2(-l * 0.06, -h * 0.98), Vector2(l * 0.16, -h * 0.62),
				Vector2(l / 2.0, -h * 0.55), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			draw_rect(Rect2(-l * 0.44, -h * 0.92, l * 0.30, h * 0.24), Color(0.32, 0.5, 0.66))
			draw_rect(Rect2(-l / 2.0, -h * 0.50, l, h * 0.06), Color(0.8, 0.18, 0.18))
			# Escada no teto, de perfil
			draw_line(Vector2(-l * 0.44, -h * 1.03), Vector2(-l * 0.02, -h * 1.03), Color(0.78, 0.78, 0.82), 4.0)
			draw_line(Vector2(-l * 0.44, -h * 1.11), Vector2(-l * 0.02, -h * 1.11), Color(0.78, 0.78, 0.82), 4.0)
			for i in 6:
				var rx := -l * 0.42 + i * l * 0.078
				draw_line(Vector2(rx, -h * 1.11), Vector2(rx, -h * 1.03), Color(0.68, 0.68, 0.72), 3.0)
		"chevette":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.60),
				Vector2(-l * 0.20, -h * 0.62), Vector2(-l * 0.12, -h * 0.94),
				Vector2(l * 0.14, -h * 0.94), Vector2(l * 0.24, -h * 0.62),
				Vector2(l / 2.0, -h * 0.58), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			draw_rect(Rect2(-l * 0.08, -h * 0.88, l * 0.18, h * 0.20), Color(0.4, 0.55, 0.6))
			draw_circle(Vector2(l * 0.475, -h * 0.50), h * 0.075, Color(1.0, 0.95, 0.7)) # farol redondo
			draw_rect(Rect2(l * 0.47, -h * 0.36, l * 0.045, h * 0.08), Color(0.75, 0.77, 0.8))
			draw_rect(Rect2(-l * 0.515, -h * 0.36, l * 0.04, h * 0.08), Color(0.75, 0.77, 0.8))
			draw_rect(Rect2(-l * 0.50, -h * 0.56, l * 0.03, h * 0.08), Color(0.7, 0.12, 0.12))
		"supra":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.66),
				Vector2(-l * 0.28, -h * 0.72), Vector2(-l * 0.18, -h * 0.92),
				Vector2(l * 0.08, -h * 0.92), Vector2(l * 0.30, -h * 0.60),
				Vector2(l / 2.0, -h * 0.50), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			draw_rect(Rect2(-l * 0.14, -h * 0.87, l * 0.20, h * 0.18), Color(0.32, 0.5, 0.66))
			# Aerofólio grande
			draw_rect(Rect2(-l * 0.50, -h * 1.02, l * 0.20, h * 0.05), Color(0.15, 0.15, 0.18))
			draw_rect(Rect2(-l * 0.40, -h * 0.98, l * 0.04, h * 0.30), Color(0.15, 0.15, 0.18))
		"skyline":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.68),
				Vector2(-l * 0.26, -h * 0.70), Vector2(-l * 0.16, -h * 0.94),
				Vector2(l * 0.12, -h * 0.94), Vector2(l * 0.28, -h * 0.64),
				Vector2(l / 2.0, -h * 0.56), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			draw_rect(Rect2(-l * 0.12, -h * 0.89, l * 0.20, h * 0.19), Color(0.32, 0.5, 0.66))
			draw_rect(Rect2(-l * 0.51, -h * 0.92, l * 0.16, h * 0.05), Color(0.15, 0.15, 0.18))
			draw_rect(Rect2(-l * 0.42, -h * 0.88, l * 0.04, h * 0.20), Color(0.15, 0.15, 0.18))
			# Lanternas redondas na traseira
			draw_circle(Vector2(-l * 0.495, -h * 0.56), h * 0.05, Color(0.85, 0.15, 0.12))
			draw_circle(Vector2(-l * 0.495, -h * 0.44), h * 0.05, Color(0.85, 0.15, 0.12))
		"ferrari":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.62),
				Vector2(-l * 0.34, -h * 0.66), Vector2(-l * 0.24, -h * 0.80),
				Vector2(l * 0.04, -h * 0.80), Vector2(l * 0.30, -h * 0.48),
				Vector2(l / 2.0, -h * 0.38), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			draw_rect(Rect2(-l * 0.20, -h * 0.76, l * 0.20, h * 0.14), Color(0.2, 0.3, 0.42))
			draw_rect(Rect2(-l * 0.52, -h * 0.88, l * 0.20, h * 0.05), Color(0.15, 0.15, 0.18))
			draw_rect(Rect2(-l * 0.42, -h * 0.84, l * 0.04, h * 0.20), Color(0.15, 0.15, 0.18))
			draw_rect(Rect2(-l * 0.30, -h * 0.58, l * 0.14, h * 0.16), Color(0.1, 0.1, 0.12)) # entrada de ar
	# Porta do motorista (abre no embarque): da cintura para baixo + moldura do vidro
	var porta_x1 := -l * 0.03
	var porta_x2 := l * 0.13
	var porta_topo := -h * 0.62
	if porta_aberta > 0.03:
		draw_rect(Rect2(porta_x1, porta_topo, porta_x2 - porta_x1, -h * 0.32 - porta_topo), Color(0.08, 0.08, 0.1))
		var recuo := (porta_x2 - porta_x1) * (1.0 - 0.55 * porta_aberta)
		var desce := porta_aberta * h * 0.10
		draw_colored_polygon(PackedVector2Array([
			Vector2(porta_x2, porta_topo), Vector2(porta_x2, -h * 0.32),
			Vector2(porta_x2 - recuo, -h * 0.32 + desce), Vector2(porta_x2 - recuo, porta_topo + desce),
		]), cor.darkened(0.12))
	else:
		draw_rect(Rect2(porta_x1, porta_topo, porta_x2 - porta_x1, -h * 0.32 - porta_topo), cor.darkened(0.18), false, 2.5)
		draw_rect(Rect2(porta_x2 - l * 0.05, -h * 0.62, l * 0.035, h * 0.04), Color(0.15, 0.15, 0.18))
	# Rodas por cima da carroceria
	for wx in [-l * 0.33, l * 0.33]:
		draw_circle(Vector2(wx, -h * 0.25), h * 0.23, Color(0.1, 0.1, 0.12))
		draw_circle(Vector2(wx, -h * 0.25), h * 0.11, Color(0.7, 0.72, 0.76))
		draw_circle(Vector2(wx, -h * 0.25), h * 0.045, Color(0.3, 0.3, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- HUD desenhado
func _desenhar_hud() -> void:
	# Barra de progresso do trajeto
	var bx := 326.0
	var bw := 460.0
	draw_rect(Rect2(bx, 58, bw, 12), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, 58, bw * _progresso(), 12), Color(0.4, 0.9, 0.35))
	draw_circle(Vector2(bx + bw * _progresso(), 64), 7, Color(1.0, 0.9, 0.25))
	_texto_centro("PIF PAF", bx + bw + 34, 70, 15, Color.WHITE)
	if escudo:
		draw_string(fonte, Vector2(24, ALTURA - 24), "ESCUDO ATIVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.85, 1.0))
	# Minimapa do trajeto (percurso aberto: saída -> Pif Paf)
	var caixa := Rect2(880, 58, 256, 164)
	draw_rect(caixa, Color(0, 0, 0, 0.45))
	draw_rect(caixa, Color(1, 1, 1, 0.5), false, 2.0)
	var pontos := PackedVector2Array(minimapa_pontos)
	draw_polyline(pontos, Color(1, 1, 1, 0.85), 5.0)
	draw_polyline(pontos, Color(0.25, 0.25, 0.32), 3.0)
	draw_rect(Rect2(minimapa_pontos[0] - Vector2(4, 4), Vector2(8, 8)), Color(1, 1, 1))
	var fim: Vector2 = minimapa_pontos[minimapa_pontos.size() - 1]
	draw_circle(fim, 5.5, Color(0.9, 0.2, 0.2))
	draw_arc(fim, 5.5, 0, TAU, 20, Color.WHITE, 2.0)
	for c in trafego:
		if c.ativo:
			draw_circle(minimapa_pontos[mini(_find_segment(c.z), minimapa_pontos.size() - 1)], 2.2, Color(0.75, 0.75, 0.8, 0.8))
	var marcador := minimapa_marcador()
	draw_circle(marcador, 6.0, Color(1.0, 0.9, 0.2))
	draw_arc(marcador, 6.0, 0, TAU, 20, Color.WHITE, 2.0)
	_texto_centro("PIF PAF", caixa.get_center().x, caixa.position.y + 16, 14, Color(1, 1, 1, 0.75))
