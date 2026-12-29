class_name EstadoCorrida
extends RefCounted
## MODEL — estado e simulação da corrida (fase 2): posição/velocidade do
## jogador, tráfego, colisões, pickups, buracos, partículas e textos
## flutuantes. Não desenha nem toca som: pede pelo sinal `som` e quem
## executa é a view (scripts/view/audio_corrida.gd), ligada pelo controller.

signal som(nome: String) ## efeito sintetizado da corrida ("batida", "powerup"...)
signal som_jogo(nome: String) ## som de arquivo da fase 1 (grupo "jogo")

enum Estado { SELECAO, TRANSICAO, EMBARQUE, CONTAGEM, CORRIDA, CHEGADA }

const LARGURA := 1152.0
const ALTURA := 648.0

var pista: Pista
var camera_depth := 0.0
var player_z := 0.0

var estado: Estado = Estado.SELECAO
var carro_idx := 0
var rot_angulo := 0.0 ## rotação do carro na seleção (turntable)
var transicao_t := 0.0
var embarque_t := 0.0
var embarque_arranque_tocado := false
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

var contagem_t := 0.0
var contagem_num := 4
var banner_texto := ""
var banner_timer := 0.0
var chegada_timer := 0.0
var sinal_emitido := false
var textos_flutuantes: Array = []
var faiscas: Array = []
var trafego: Array = []


func _init(pista_da_corrida: Pista) -> void:
	pista = pista_da_corrida
	camera_depth = 1.0 / tan(deg_to_rad(Pista.FOV / 2.0))
	player_z = Pista.CAM_H * camera_depth


func estado_nome() -> String:
	# Nome em texto do estado (compatibilidade com testes e depuração)
	return ["selecao", "transicao", "embarque", "contagem", "corrida", "chegada"][estado]


func reiniciar() -> void:
	# Reinicia tudo e abre na seleção de carro (Uno por padrão)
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
	pista.reiniciar_coletaveis()
	trafego = pista.montar_trafego()
	estado = Estado.SELECAO


func comecar_corrida() -> void:
	estado = Estado.CORRIDA
	tempo_corrida = 0.0
	_pz_anterior = distancia + player_z


func vista_atual() -> int:
	# 0 = traseira, 1 = lateral, 2 = frente, 3 = lateral espelhada
	return int(round(rot_angulo / (PI / 2.0))) % 4


func texto_flutuante(txt: String, cor: Color) -> void:
	# Mesmo texto repetido só renova o tempo (nada de pilha de "QUASE!")
	for t in textos_flutuantes:
		if t.texto == txt:
			t.vida = 1.4
			return
	textos_flutuantes.append({"texto": txt, "vida": 1.4, "cor": cor})


func atualizar_corrida(delta: float, entrada: Dictionary, carro: Dictionary) -> void:
	tempo_corrida += delta
	if invencivel_timer > 0.0:
		invencivel_timer -= delta
	if colisao_cooldown > 0.0:
		colisao_cooldown -= delta
	if banner_timer > 0.0:
		banner_timer -= delta

	var speed_percent := speed / max_speed
	var seg_jogador := pista.find_segment(distancia + player_z)
	var curva := float(pista.seg_curve[seg_jogador])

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
		texto_flutuante("GRAMA!", Color(0.62, 0.92, 0.4))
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
	sky_offset = fposmod(sky_offset + 0.001 * curva * desloc / Pista.SEG, 1.0)
	hill_offset = fposmod(hill_offset + 0.002 * curva * desloc / Pista.SEG, 1.0)

	atualizar_trafego(delta)
	_checar_colisoes()
	_checar_pickups()
	_checar_buracos()
	_checar_chegada()



func _checar_chegada() -> void:
	# Trajeto único: chegou ao fim, acabou (sem voltas)
	if distancia + player_z >= pista.finish_z:
		estado = Estado.CHEGADA
		chegada_timer = 1.2
		banner_texto = "CHEGOU NA PIF PAF!"
		banner_timer = 1.2
		som.emit("bipe_final")


func _checar_buracos() -> void:
	var pz := distancia + player_z
	for b in pista.buracos:
		if b.acertado:
			continue
		var centro_z: float = b.seg * Pista.SEG + Pista.SEG * 0.5
		if _pz_anterior < centro_z and pz >= centro_z:
			b.acertado = true # um acerto por buraco (o trajeto não se repete)
			if invencivel_timer > 0.0:
				continue # estrela: passa voando, sem efeito
			if absf(player_x - float(b.offset)) >= float(b.largura) + Pista.BURACO_TOLERANCIA_CARRO:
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
			som.emit("buraco")
			texto_flutuante("BURACO!", Color(1.0, 0.62, 0.25))
	_pz_anterior = pz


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
		if cand > pista.finish_z - 3000.0:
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


func atualizar_trafego(delta: float) -> void:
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
		if carro.z > pista.finish_z + 1000.0 or carro.z < pz - 25000.0:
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
			texto_flutuante("QUASE!", Color(0.6, 0.95, 0.4))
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
			som.emit("escudo_quebra")
			_soltar_faiscas(Color(0.5, 0.8, 1.0), 18)
			texto_flutuante("ESCUDO QUEBROU!", Color(0.6, 0.85, 1.0))
			carro.alvo_offset = clampf(carro.offset - dir * 0.5, -0.85, 0.85)
			empurrao = dir * 0.5
		else:
			# Batida: perde velocidade proporcional à diferença, empurra pro lado
			var diff: float = speed - float(carro.speed)
			speed = carro.speed + diff * 0.25
			empurrao = dir * 1.7
			tremida = 0.35
			_soltar_faiscas(Color(1.0, 0.85, 0.3), 26)
			som.emit("batida")
			som_jogo.emit("dano")
			texto_flutuante("BATEU!", Color(1.0, 0.45, 0.35))


func _checar_pickups() -> void:
	var seg := pista.find_segment(distancia + player_z)
	for p in pista.pickups:
		if p.coletado:
			continue
		var dseg := absi(p.seg - seg)
		if dseg <= 1 and absf(player_x - p.offset) < 0.5:
			p.coletado = true
			som.emit("powerup")
			match p.tipo:
				"pao":
					escudo = true
					texto_flutuante("ESCUDO!", Color(0.6, 0.85, 1.0))
				"estrela":
					invencivel_timer = 5.0
					texto_flutuante("INVENCÍVEL!", Color(1.0, 0.9, 0.3))


func pos_carro_jogador() -> Vector2:
	return Vector2(LARGURA / 2.0, ALTURA - 26.0)


func _soltar_faiscas(cor: Color, qtd: int) -> void:
	var base := pos_carro_jogador() + Vector2(0, -70)
	for i in qtd:
		faiscas.append({
			"pos": base + Vector2(_rng_faiscas.randf_range(-90, 90), _rng_faiscas.randf_range(-30, 30)),
			"vel": Vector2(_rng_faiscas.randf_range(-260, 260), _rng_faiscas.randf_range(-320, 60)),
			"vida": _rng_faiscas.randf_range(0.3, 0.7), "cor": cor,
		})


func _soltar_poeira() -> void:
	# Poeira marrom atrás das rodas ao andar na grama
	var base := pos_carro_jogador()
	for lado in [-120.0, 120.0]:
		poeira.append({
			"pos": base + Vector2(lado + _rng_faiscas.randf_range(-14, 14), -6),
			"vel": Vector2(_rng_faiscas.randf_range(-30, 30), _rng_faiscas.randf_range(30, 90)),
			"raio": _rng_faiscas.randf_range(7, 13), "vida": 0.7,
		})


func atualizar_particulas(delta: float) -> void:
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
