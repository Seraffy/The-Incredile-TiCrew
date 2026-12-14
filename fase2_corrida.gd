extends Node2D
## FASE 2 — Corrida estilo Top Gear até a Pif Paf.
## Circuito pseudo-3D de segmentos (algoritmo clássico tipo Lou's Pseudo 3D
## Racer): 2 voltas, tráfego, peido nitro, poderes na pista (café turbo,
## pão de queijo escudo, estrela), minimapa e seleção de carros (com Uno de
## escada, claro). Tudo desenhado e sonorizado por código, sem arquivos novos.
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
const TOTAL_VOLTAS := 2
const DISTANCIA_KM := 18.0 ## distância fictícia mostrada no HUD

var camera_depth := 0.0
var player_z := 0.0

# --- carros selecionáveis ---
var carros: Array = [
	{"nome": "Uno com Escada", "estilo": "uno", "cor": Color(0.94, 0.94, 0.96),
		"vel": 0.90, "acel": 1.35, "aderencia": 1.05, "vel_exibida": 185,
		"stats": [6, 10, 8],
		"desc": "O carro mais rápido do Brasil. A escada é aerodinâmica (confia)."},
	{"nome": "Supra Turbo", "estilo": "supra", "cor": Color(0.95, 0.5, 0.12),
		"vel": 1.00, "acel": 1.00, "aderencia": 1.00, "vel_exibida": 250,
		"stats": [8, 8, 8],
		"desc": "Clássico dos anos 90, equilíbrio perfeito."},
	{"nome": "Skyline GT-R", "estilo": "skyline", "cor": Color(0.15, 0.35, 0.85),
		"vel": 1.06, "acel": 1.00, "aderencia": 1.15, "vel_exibida": 315,
		"stats": [9, 8, 10],
		"desc": "Gruda nas curvas como se tivesse cola."},
	{"nome": "Porsche 911", "estilo": "porsche", "cor": Color(0.98, 0.8, 0.1),
		"vel": 1.05, "acel": 1.10, "aderencia": 0.85, "vel_exibida": 308,
		"stats": [9, 9, 6],
		"desc": "Velocidade alemã, traseira animada."},
	{"nome": "Ferrari F40", "estilo": "ferrari", "cor": Color(0.85, 0.08, 0.08),
		"vel": 1.10, "acel": 1.15, "aderencia": 0.75, "vel_exibida": 324,
		"stats": [10, 9, 5],
		"desc": "Um foguete com rodas. Segura firme!"},
]
var carro_idx := 0

# --- pista ---
var seg_curve: Array = []
var seg_y1: Array = []
var seg_y2: Array = []
var seg_sprites: Array = []
var total_segmentos := 0
var track_length := 0.0
var proj: Dictionary = {} ## projeção do frame atual: índice -> dados de tela

# --- estado da corrida ---
var estado := "selecao" ## selecao | contagem | corrida | chegada
var distancia := 0.0 ## distância da câmera (sem wrap)
var player_x := 0.0 ## -1..1 dentro da pista (fora até ±2.6)
var speed := 0.0
var max_speed := 12000.0
var nitro := 50.0
var nitro_ativo := false
var escudo := false
var invencivel_timer := 0.0
var tempo_corrida := 0.0
var tempo_volta := 0.0
var melhor_volta := -1.0
var voltas_completas := 0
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
var nuvens_peido: Array = []

var trafego: Array = []
var pickups: Array = []
var minimapa_pontos: Array = []

var entrada_forcada := {} ## para o teste automatizado
var _teclas_antes := {}

# --- UI e áudio ---
var fonte: Font
var lbl_velocidade: Label
var lbl_tempo: Label
var lbl_volta: Label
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


func _ready() -> void:
	camera_depth = 1.0 / tan(deg_to_rad(FOV / 2.0))
	player_z = CAM_H * camera_depth
	fonte = ThemeDB.fallback_font
	_montar_pista()
	_montar_trafego()
	_montar_pickups()
	_montar_minimapa()
	_montar_audio()
	_montar_ui()


func iniciar(_dados: Dictionary) -> void:
	# Reinicia tudo e abre na seleção de carro (Uno por padrão)
	carro_idx = 0
	distancia = 0.0
	player_x = 0.0
	speed = 0.0
	nitro = 50.0
	nitro_ativo = false
	escudo = false
	invencivel_timer = 0.0
	tempo_corrida = 0.0
	tempo_volta = 0.0
	melhor_volta = -1.0
	voltas_completas = 0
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
	nuvens_peido.clear()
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
			"nitro": bool(entrada_forcada.get("nitro", false)),
		}
	return {
		"esquerda": Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A),
		"direita": Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D),
		"acelerar": Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W),
		"frear": Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S),
		"nitro": Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_F),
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


func confirmar_selecao() -> void:
	if estado != "selecao":
		return
	max_speed = 12000.0 * float(carro_atual().vel)
	estado = "contagem"
	contagem_t = 0.0
	contagem_num = 4
	_atualizar_visibilidade_ui()
	queue_redraw()


func pular_contagem() -> void:
	# Usado pelo teste automatizado (e não atrapalha o jogo normal)
	if estado == "contagem":
		_comecar_corrida()


func _comecar_corrida() -> void:
	estado = "corrida"
	tempo_corrida = 0.0
	tempo_volta = 0.0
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
		var textos := ["PIF PAF →", "18 km", "Curva!", "Café →", "PIF PAF →"]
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
	# Circuito fechado (~670 segmentos); as alturas somam zero para o loop fechar
	_add_road(25, 25, 25, 0.0, 0.0)    # reta da largada
	_add_road(20, 20, 20, 2.0, 10.0)   # curva fácil à direita, subindo
	_add_road(15, 15, 15, 0.0, -5.0)   # reta com tráfego
	_add_road(20, 20, 20, -3.0, 15.0)  # curva média à esquerda, subindo
	_add_road(12, 12, 12, 4.0, 0.0)    # S: direita
	_add_road(12, 12, 12, -4.0, -10.0) # S: esquerda descendo
	_add_road(25, 25, 25, 0.0, 0.0)    # reta longa
	_add_road(20, 20, 20, 5.0, -20.0)  # curva forte à direita, descendo
	_add_road(15, 15, 15, -2.0, 10.0)  # esquerda leve subindo
	_add_road(20, 20, 20, 0.0, 0.0)    # reta
	_add_road(15, 15, 15, -5.0, -15.0) # curva forte à esquerda
	_add_road(15, 15, 15, 2.0, 20.0)   # direita subindo de volta
	_add_road(10, 10, 10, 0.0, -5.0)   # reta final até o pórtico
	total_segmentos = seg_curve.size()
	track_length = total_segmentos * SEG


func _montar_trafego() -> void:
	trafego.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cores := [
		Color(0.75, 0.75, 0.8), Color(0.2, 0.5, 0.9), Color(0.9, 0.3, 0.25),
		Color(0.25, 0.7, 0.35), Color(0.95, 0.6, 0.15), Color(0.55, 0.3, 0.75),
		Color(0.3, 0.3, 0.35), Color(0.9, 0.85, 0.3),
	]
	var estilos := ["supra", "skyline", "porsche", "ferrari"]
	for i in 26:
		var seg := 60 + i * 24
		if seg >= total_segmentos:
			break
		var vel := 12000.0 * rng.randf_range(0.35, 0.55)
		trafego.append({
			"z": seg * SEG, "offset": rng.randf_range(-0.8, 0.8),
			"alvo_offset": 0.0, "speed": vel, "base_speed": vel,
			"cor": cores[i % cores.size()], "estilo": estilos[i % estilos.size()],
			"troca_cooldown": 0.0, "dz_anterior": 99999.0,
		})
		trafego[trafego.size() - 1].alvo_offset = trafego[trafego.size() - 1].offset


func _montar_pickups() -> void:
	pickups.clear()
	# (fração da pista, tipo, offset) — alguns fora da linha ideal, pra premiar risco
	var lista := [
		[0.06, "cafe", 0.0], [0.14, "pao", -0.7], [0.23, "estrela", 0.7],
		[0.33, "cafe", -0.4], [0.42, "pao", 0.5], [0.52, "cafe", 0.75],
		[0.61, "estrela", -0.75], [0.71, "cafe", 0.2], [0.80, "pao", -0.5],
		[0.90, "estrela", 0.0], [0.96, "cafe", -0.7],
	]
	for item in lista:
		pickups.append({
			"seg": int(float(item[0]) * total_segmentos),
			"tipo": item[1], "offset": float(item[2]), "coletado": false,
		})


func _montar_minimapa() -> void:
	# Integra as curvas dos segmentos para gerar o contorno 2D do circuito.
	# Uma correção distribuída fecha o loop (giro total = 360°).
	if total_segmentos <= 0:
		return
	var k := 0.011
	var giro_total := 0.0
	for c in seg_curve:
		giro_total += c * k
	var correcao := (TAU - giro_total) / total_segmentos
	var pontos: Array = []
	var rumo := 0.0
	var pos := Vector2.ZERO
	for i in total_segmentos:
		rumo += seg_curve[i] * k + correcao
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
	var escala := minf((caixa.size.x - 20.0) / tamanho.x, (caixa.size.y - 20.0) / tamanho.y)
	var centro_caixa := caixa.get_center()
	var centro_pontos := (min_p + max_p) / 2.0
	minimapa_pontos.clear()
	for p in pontos:
		minimapa_pontos.append(centro_caixa + (p - centro_pontos) * escala)


func minimapa_marcador() -> Vector2:
	return minimapa_pontos[_segmento_jogador() % minimapa_pontos.size()]


# ---------------------------------------------------------------- helpers
func _find_segment(z: float) -> int:
	return wrapi(int(floor(z / SEG)), 0, total_segmentos)


func _segmento_jogador() -> int:
	return _find_segment(distancia + player_z)


func _wrap_z(z: float) -> float:
	return fposmod(z, track_length)


func _diff_z(a: float, b: float) -> float:
	# Diferença com wrap: positiva se `a` está à frente de `b`
	var d := fposmod(a - b, track_length)
	if d > track_length / 2.0:
		d -= track_length
	return d


func _player_z_mod() -> float:
	return _wrap_z(distancia + player_z)


func _progresso() -> float:
	return clampf((distancia + player_z) / (TOTAL_VOLTAS * track_length), 0.0, 1.0)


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
			if _tecla_apertou(KEY_LEFT) or _tecla_apertou(KEY_A):
				mudar_carro(-1)
			elif _tecla_apertou(KEY_RIGHT) or _tecla_apertou(KEY_D):
				mudar_carro(1)
			elif _tecla_apertou(KEY_ENTER) or _tecla_apertou(KEY_KP_ENTER):
				confirmar_selecao()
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
	tempo_volta += delta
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
	var dx := delta * 2.0 * speed_percent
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

	# Peido nitro: Shift/F com medidor -> velocidade-alvo maior e aceleração dobrada
	var quer_nitro: bool = entrada.nitro and nitro > 0.0 and speed > 0.0
	if quer_nitro and not nitro_ativo:
		get_tree().call_group("jogo", "tocar", "peido")
	nitro_ativo = quer_nitro
	if nitro_ativo:
		nitro = maxf(nitro - 28.0 * delta, 0.0)
		_soltar_nuvem_peido()

	# Aceleração / freio / fora da pista
	var limite := max_speed
	if nitro_ativo:
		limite = max_speed * 1.35
	if invencivel_timer > 0.0:
		limite *= 1.10
	var accel := max_speed / 5.0 * float(carro.acel)
	if nitro_ativo:
		accel *= 2.2
	if entrada.acelerar:
		speed += accel * delta
	elif entrada.frear:
		speed -= max_speed * delta
	else:
		speed -= max_speed / 5.0 * delta
	if absf(player_x) > 1.0:
		speed -= max_speed * 0.6 * delta
		speed = minf(speed, max_speed / 4.0 if not nitro_ativo else max_speed * 0.4)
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
	_checar_voltas()

	if motor_player:
		motor_player.pitch_scale = 0.6 + 1.7 * (speed / max_speed) + (0.3 if nitro_ativo else 0.0)


func _checar_voltas() -> void:
	var completas := int((distancia + player_z) / track_length)
	if completas <= voltas_completas:
		return
	voltas_completas = completas
	if melhor_volta < 0.0 or tempo_volta < melhor_volta:
		melhor_volta = tempo_volta
	tempo_volta = 0.0
	for p in pickups:
		p.coletado = false # poderes voltam a cada volta
	if voltas_completas >= TOTAL_VOLTAS:
		estado = "chegada"
		chegada_timer = 1.2
		banner_texto = "CHEGOU NA PIF PAF!"
		banner_timer = 1.2
		_tocar_sfx(som_bipe_final)
	elif voltas_completas == TOTAL_VOLTAS - 1:
		banner_texto = "ÚLTIMA VOLTA!"
		banner_timer = 2.0
		_tocar_sfx(som_bipe_final)


# ---------------------------------------------------------------- tráfego
func _carro_a_frente(carro: Dictionary) -> Dictionary:
	var melhor := {}
	var melhor_dz := 1400.0
	for outro in trafego:
		if outro == carro:
			continue
		var dz := _diff_z(outro.z, carro.z)
		if dz > 0.0 and dz < melhor_dz and absf(outro.offset - carro.offset) < 0.6:
			melhor = outro
			melhor_dz = dz
	return melhor


func _faixa_livre(carro: Dictionary, novo_offset: float) -> bool:
	for outro in trafego:
		if outro == carro:
			continue
		if absf(_diff_z(outro.z, carro.z)) < 900.0 and absf(outro.offset - novo_offset) < 0.6:
			return false
	return true


func _atualizar_trafego(delta: float) -> void:
	for carro in trafego:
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
		carro.z = _wrap_z(carro.z + carro.speed * delta)
	# Empurrões laterais e trava anti-sobreposição entre carros do tráfego
	for i in trafego.size():
		for j in range(i + 1, trafego.size()):
			var a: Dictionary = trafego[i]
			var b: Dictionary = trafego[j]
			var dz := _diff_z(a.z, b.z)
			var doff: float = a.offset - b.offset
			if absf(dz) < 320.0 and absf(doff) < 0.5:
				var dir := 1.0 if doff >= 0.0 else -1.0
				a.offset = clampf(a.offset + dir * 0.3 * delta, -0.9, 0.9)
				b.offset = clampf(b.offset - dir * 0.3 * delta, -0.9, 0.9)
				a.alvo_offset = a.offset
				b.alvo_offset = b.offset
			if absf(dz) < 280.0 and absf(doff) < 0.6:
				# Quem está atrás nunca invade o da frente
				if dz > 0.0:
					b.speed = minf(b.speed, a.speed)
					b.z = _wrap_z(a.z - 280.0)
				else:
					a.speed = minf(a.speed, b.speed)
					a.z = _wrap_z(b.z - 280.0)


func _checar_colisoes() -> void:
	var pz := _player_z_mod()
	for carro in trafego:
		var dz := _diff_z(carro.z, pz)
		var dist_lat := absf(player_x - carro.offset)
		# Ultrapassagem raspando: passou do carro coladinho -> bônus de nitro
		if carro.dz_anterior > 0.0 and dz <= 0.0 and dist_lat >= 0.55 and dist_lat < 0.95 \
				and speed > carro.speed and invencivel_timer <= 0.0:
			nitro = minf(nitro + 18.0, 100.0)
			_texto_flutuante("QUASE! +nitro", Color(0.6, 0.95, 0.4))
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
			nitro = maxf(nitro - 10.0, 0.0)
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
		var dseg := absi(wrapi(p.seg - seg, -total_segmentos / 2, total_segmentos / 2))
		if dseg <= 1 and absf(player_x - p.offset) < 0.5:
			p.coletado = true
			_tocar_sfx(som_powerup)
			match p.tipo:
				"cafe":
					nitro = 100.0
					_texto_flutuante("NITRO CHEIO!", Color(0.6, 0.95, 0.4))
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


func _soltar_nuvem_peido() -> void:
	var base := _pos_carro_jogador() + Vector2(96, -26) # escapamento
	nuvens_peido.append({"pos": base, "raio": 10.0, "vida": 0.55})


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
	for i in range(nuvens_peido.size() - 1, -1, -1):
		var n: Dictionary = nuvens_peido[i]
		n.vida -= delta
		n.raio += 90.0 * delta
		n.pos += Vector2(0, 60) * delta
		if n.vida <= 0.0:
			nuvens_peido.remove_at(i)
	for i in range(textos_flutuantes.size() - 1, -1, -1):
		textos_flutuantes[i].vida -= delta
		if textos_flutuantes[i].vida <= 0.0:
			textos_flutuantes.remove_at(i)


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
	lbl_volta = Label.new()
	lbl_volta.position = Vector2(376, 6)
	lbl_volta.size = Vector2(400, 48)
	lbl_volta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_volta.add_theme_font_size_override("font_size", 38)
	lbl_volta.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
	lbl_volta.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	lbl_volta.add_theme_constant_override("shadow_offset_x", 2)
	lbl_volta.add_theme_constant_override("shadow_offset_y", 2)
	add_child(lbl_volta)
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
	lbl_velocidade.visible = not selecao
	lbl_tempo.visible = not selecao
	lbl_volta.visible = not selecao


var _txt_velocidade := ""
var _txt_tempo := ""
var _txt_volta := ""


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
	var txt_tempo := "Tempo: %s\nVolta: %s  Melhor: %s\nFaltam: %.1f km" % [
		_fmt_tempo(tempo_corrida), _fmt_tempo(tempo_volta), _fmt_tempo(melhor_volta), restante]
	if txt_tempo != _txt_tempo:
		_txt_tempo = txt_tempo
		lbl_tempo.text = txt_tempo
	var txt_volta := "VOLTA %d/%d" % [mini(voltas_completas + 1, TOTAL_VOLTAS), TOTAL_VOLTAS]
	if txt_volta != _txt_volta:
		_txt_volta = txt_volta
		lbl_volta.text = txt_volta


# ---------------------------------------------------------------- desenho
func _draw() -> void:
	if estado == "selecao":
		_desenhar_selecao()
	else:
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
	_desenhar_carro(Vector2(576, 478), 540.0, carro, 0.0, false, tempo_total)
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
	# Banners (última volta / chegada)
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
	# Na reta final da volta 2, o prédio da Pif Paf cresce no horizonte
	var prog := _progresso()
	if prog < 0.78:
		return
	var s := (prog - 0.78) / 0.22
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
	var pos := _wrap_z(distancia) ## câmera usa a posição com wrap (volta 2 inclusa)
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
		var idx := wrapi(base + n, 0, total_segmentos)
		var looped := idx < base
		var z_extra := track_length if looped else 0.0
		var p1 := _project(seg_y1[idx], idx * SEG + z_extra, player_x * ROAD_W - x, player_y + CAM_H, pos)
		var p2 := _project(seg_y2[idx], (idx + 1) * SEG + z_extra, player_x * ROAD_W - x - dx, player_y + CAM_H, pos)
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
		var s := _find_segment(c.z)
		if not carros_por_seg.has(s):
			carros_por_seg[s] = []
		carros_por_seg[s].append(c)
	for n in range(DRAW_DIST - 1, -1, -1):
		var idx := wrapi(base + n, 0, total_segmentos)
		var pr: Dictionary = proj.get(idx, {})
		if pr.is_empty() or not pr.ok:
			continue
		for spr in seg_sprites[idx]:
			_desenhar_sprite_beira(spr, pr)
		if idx == 0:
			_desenhar_portico(pr)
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
		"cafe":
			# Xícara de café
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - tam * 0.32, cy - tam * 0.2), Vector2(cx + tam * 0.32, cy - tam * 0.2),
				Vector2(cx + tam * 0.24, cy + tam * 0.3), Vector2(cx - tam * 0.24, cy + tam * 0.3),
			]), Color(0.96, 0.96, 0.98))
			_elipse(Vector2(cx, cy - tam * 0.2), tam * 0.32, tam * 0.09, Color(0.35, 0.2, 0.1))
			draw_arc(Vector2(cx + tam * 0.38, cy + tam * 0.05), tam * 0.14, -PI / 2.0, PI / 2.0, 12, Color(0.96, 0.96, 0.98), maxf(tam * 0.06, 1.5))
			draw_line(Vector2(cx - tam * 0.4, cy + tam * 0.38), Vector2(cx + tam * 0.4, cy + tam * 0.38), Color(0.85, 0.85, 0.9), maxf(tam * 0.05, 1.5))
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
	# Nuvens de peido do nitro atrás do carro
	for n in nuvens_peido:
		var alfa: float = clampf(n.vida / 0.55, 0.0, 1.0) * 0.55
		draw_circle(n.pos, n.raio, Color(0.55, 0.85, 0.35, alfa))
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
func _desenhar_carro(base: Vector2, largura: float, carro: Dictionary, inclinacao: float, freando: bool, tempo_anim: float) -> void:
	var w := largura
	var h := largura * 0.52
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	draw_set_transform(base, inclinacao, Vector2.ONE)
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
		elif estilo == "porsche":
			draw_rect(Rect2(-w * 0.42, -h * 0.76, w * 0.84, h * 0.06), cor.darkened(0.15))
	# Lanternas (acendem mais forte freando)
	var cor_luz := Color(1.0, 0.2, 0.15) if freando else Color(0.7, 0.12, 0.12)
	draw_rect(Rect2(-w * 0.46, -h * 0.58, w * 0.17, h * 0.09), cor_luz)
	draw_rect(Rect2(w * 0.29, -h * 0.58, w * 0.17, h * 0.09), cor_luz)
	if estilo in ["skyline", "porsche"]:
		draw_rect(Rect2(-w * 0.29, -h * 0.56, w * 0.58, h * 0.05), cor_luz)
	# Placa e escapamento
	draw_rect(Rect2(-w * 0.11, -h * 0.47, w * 0.22, h * 0.11), Color(0.95, 0.95, 0.97))
	if w > 150.0 and String(carro.get("nome", "")) != "":
		_texto_centro("GLA", 0, -h * 0.385, int(h * 0.09), Color(0.15, 0.2, 0.4))
	draw_circle(Vector2(w * 0.32, -h * 0.16), maxf(w * 0.032, 1.5), Color(0.25, 0.25, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- HUD desenhado
func _desenhar_hud() -> void:
	# Barra de progresso geral (2 voltas)
	var bx := 326.0
	var bw := 460.0
	draw_rect(Rect2(bx, 58, bw, 12), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, 58, bw * _progresso(), 12), Color(0.4, 0.9, 0.35))
	draw_rect(Rect2(bx + bw / 2.0 - 1, 56, 2, 16), Color(1, 1, 1, 0.8))
	draw_circle(Vector2(bx + bw * _progresso(), 64), 7, Color(1.0, 0.9, 0.25))
	_texto_centro("PIF PAF", bx + bw + 34, 70, 15, Color.WHITE)
	# Medidor de peido nitro
	var nx := 24.0
	var ny := ALTURA - 58.0
	draw_string(fonte, Vector2(nx, ny - 8), "PEIDO NITRO (Shift)", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.7, 1.0, 0.5))
	draw_rect(Rect2(nx, ny, 300, 20), Color(0, 0, 0, 0.55))
	var cor_nitro := Color(0.55, 0.9, 0.3) if not nitro_ativo else Color(0.85, 1.0, 0.4)
	draw_rect(Rect2(nx + 2, ny + 2, 296.0 * nitro / 100.0, 16), cor_nitro)
	if escudo:
		draw_string(fonte, Vector2(nx + 316, ny + 16), "ESCUDO ATIVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.85, 1.0))
	# Minimapa
	var caixa := Rect2(880, 58, 256, 164)
	draw_rect(caixa, Color(0, 0, 0, 0.45))
	draw_rect(caixa, Color(1, 1, 1, 0.5), false, 2.0)
	var pontos := PackedVector2Array(minimapa_pontos)
	draw_polyline(pontos, Color(1, 1, 1, 0.85), 5.0)
	draw_polyline(pontos, Color(0.25, 0.25, 0.32), 3.0)
	draw_rect(Rect2(minimapa_pontos[0] - Vector2(4, 4), Vector2(8, 8)), Color(1, 1, 1))
	for c in trafego:
		draw_circle(minimapa_pontos[_find_segment(c.z)], 2.2, Color(0.75, 0.75, 0.8, 0.8))
	var marcador := minimapa_marcador()
	draw_circle(marcador, 6.0, Color(1.0, 0.9, 0.2))
	draw_arc(marcador, 6.0, 0, TAU, 20, Color.WHITE, 2.0)
	_texto_centro("PIF PAF", caixa.get_center().x, caixa.position.y + 16, 14, Color(1, 1, 1, 0.75))
