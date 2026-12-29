class_name Pista
extends RefCounted
## MODEL — trajeto pseudo-3D da fase 2: segmentos, buracos, pickups,
## minimapa e posicionamento inicial do tráfego. Dados e regras puras,
## sem desenhar nada (quem desenha é scripts/view/tela_corrida.gd).

const SEG := 200.0 ## comprimento de cada segmento
const RUMBLE := 3 ## segmentos por troca de cor da zebra
const ROAD_W := 2100.0 ## meia-largura da pista
const CAM_H := 1050.0
const FOV := 100.0
const DRAW_DIST := 180 ## segmentos desenhados à frente
const DISTANCIA_KM := 26.0 ## distância fictícia mostrada no HUD
const BURACO_MEIA_LARGURA := 0.26 ## meia-largura do buraco (unidades de offset)
const BURACO_TOLERANCIA_CARRO := 0.16 ## meia-largura efetiva do carro no acerto

var seg_curve: Array = []
var seg_y1: Array = []
var seg_y2: Array = []
var seg_sprites: Array = []
var total_segmentos := 0 ## inclui os segmentos retos depois da chegada
var finish_seg := 0 ## segmento da linha de chegada
var finish_z := 0.0 ## z da chegada (fim do trajeto)
var buracos: Array = []
var buracos_por_seg := {}
var pickups: Array = []
var minimapa_pontos: Array = []


func _init() -> void:
	_montar_pista()
	_montar_buracos()
	_montar_pickups()
	_montar_minimapa()


func reiniciar_coletaveis() -> void:
	# Nova corrida: buracos e pickups voltam a valer
	for b in buracos:
		b.acertado = false
	for p in pickups:
		p.coletado = false


func find_segment(z: float) -> int:
	return clampi(int(floor(z / SEG)), 0, total_segmentos - 1)


func progresso(z_jogador: float) -> float:
	return clampf(z_jogador / finish_z, 0.0, 1.0)


func minimapa_marcador(segmento_jogador: int) -> Vector2:
	return minimapa_pontos[mini(segmento_jogador, minimapa_pontos.size() - 1)]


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


func montar_trafego() -> Array:
	var trafego: Array = []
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
	return trafego
