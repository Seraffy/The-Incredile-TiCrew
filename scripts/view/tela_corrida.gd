class_name TelaCorrida
extends Node2D
## VIEW — desenho da fase 2 inteiro: seleção (garagem), transição,
## embarque do Gla, pista pseudo-3D, tráfego, pickups, buracos e HUD
## desenhado (barra, minimapa). Só lê o model (EstadoCorrida/Pista/
## DadosCarros); quem manda redesenhar é o controller (fase2_corrida.gd).

const LARGURA := EstadoCorrida.LARGURA
const ALTURA := EstadoCorrida.ALTURA

var corrida: EstadoCorrida
var pista: Pista
var dados: DadosCarros
var gla_frames: SpriteFrames: ## frames do Gla vindos da fase 1 (pode ser nulo)
	set(v):
		gla_frames = v
		if selecao_desenho:
			selecao_desenho.gla_frames = v
var entrada: Dictionary = {} ## entrada do frame (ex.: luz de freio)
var proj: Dictionary = {} ## projeção do frame atual: índice -> dados de tela

var _base: DesenhoBase
var carros_desenho: DesenhoCarros
var selecao_desenho: DesenhoSelecao


func configurar(estado_da_corrida: EstadoCorrida, pista_da_corrida: Pista, dados_dos_carros: DadosCarros) -> void:
	corrida = estado_da_corrida
	pista = pista_da_corrida
	dados = dados_dos_carros
	var fonte := ThemeDB.fallback_font
	_base = DesenhoBase.new(self, fonte)
	carros_desenho = DesenhoCarros.new(self, fonte)
	selecao_desenho = DesenhoSelecao.new(self, fonte)
	selecao_desenho.corrida = corrida
	selecao_desenho.dados = dados
	selecao_desenho.carros_desenho = carros_desenho


func _draw() -> void:
	if corrida == null:
		return
	match corrida.estado:
		EstadoCorrida.Estado.SELECAO:
			selecao_desenho.desenhar_selecao()
		EstadoCorrida.Estado.TRANSICAO:
			selecao_desenho.desenhar_transicao()
		EstadoCorrida.Estado.EMBARQUE:
			selecao_desenho.desenhar_embarque()
		_:
			_desenhar_corrida()


func _project(world_y: float, world_z: float, camera_x: float, camera_y: float, camera_z: float) -> Dictionary:
	var cz := world_z - camera_z
	var escala := corrida.camera_depth / maxf(cz, 1.0)
	return {
		"scale": escala, "cam_z": cz,
		"x": LARGURA / 2.0 + escala * (0.0 - camera_x) * LARGURA / 2.0,
		"y": ALTURA / 2.0 - escala * (world_y - camera_y) * ALTURA / 2.0,
		"w": escala * Pista.ROAD_W * LARGURA / 2.0,
	}


func _desenhar_corrida() -> void:
	# Tremida de tela nas batidas
	var shake := Vector2.ZERO
	if corrida.tremida > 0.0:
		shake = Vector2(sin(corrida.tempo_total * 95.0) * 7.0, cos(corrida.tempo_total * 115.0) * 5.0) * minf(corrida.tremida * 3.0, 1.0)
	_base.deslocamento_base = shake
	carros_desenho.deslocamento_base = shake
	draw_set_transform(shake, 0.0, Vector2.ONE)
	# Fundo completo: nada da fase 1 pode vazar pelos buracos da projeção
	draw_rect(Rect2(-60, -60, LARGURA + 120, ALTURA + 120), Color(0.34, 0.62, 0.29))
	_desenhar_ceu()
	_desenhar_predio_pifpaf()
	_desenhar_pista()
	_desenhar_carro_jogador()
	_base.deslocamento_base = Vector2.ZERO
	carros_desenho.deslocamento_base = Vector2.ZERO
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_desenhar_hud()
	# Contagem regressiva
	if corrida.estado == EstadoCorrida.Estado.CONTAGEM:
		var txt := "VAI!" if corrida.contagem_num == 0 else str(maxi(corrida.contagem_num, 1))
		_base.texto_centro(txt, 578, 342, 120, Color(0, 0, 0, 0.55))
		_base.texto_centro(txt, 576, 340, 120, Color(1.0, 0.9, 0.25))
	# Banner de chegada
	if corrida.banner_timer > 0.0 and corrida.banner_texto != "":
		_base.texto_centro(corrida.banner_texto, 578, 202, 54, Color(0, 0, 0, 0.55))
		_base.texto_centro(corrida.banner_texto, 576, 200, 54, Color(1.0, 0.9, 0.25))
	# Textos flutuantes (poderes, quase, batida)
	var ty := 300.0
	for t in corrida.textos_flutuantes:
		var alfa: float = clampf(t.vida / 1.4, 0.0, 1.0)
		var cor: Color = t.cor
		cor.a = alfa
		_base.texto_centro(t.texto, 576, ty - (1.4 - t.vida) * 30.0, 34, cor)
		ty += 40.0


func _desenhar_ceu() -> void:
	for i in 8:
		var c := Color(0.32, 0.58, 0.94).lerp(Color(0.74, 0.87, 1.0), float(i) / 7.0)
		draw_rect(Rect2(0, i * 42, LARGURA, 42), c)
	draw_circle(Vector2(818, 112), 36, Color(1.0, 0.9, 0.45, 0.35))
	draw_circle(Vector2(818, 112), 26, Color(1.0, 0.87, 0.3))
	# Montanhas e colinas em parallax
	_camada_montanhas(corrida.sky_offset, 332.0, Color(0.45, 0.56, 0.72), 90.0)
	_camada_montanhas(corrida.hill_offset, 342.0, Color(0.34, 0.58, 0.34), 46.0)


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
	var prog := pista.progresso(corrida.distancia + corrida.player_z)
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
	_base.texto_centro("PIF PAF", 576, base - h - 2.0, int(16 + 22 * s), Color.WHITE)


func _desenhar_pista() -> void:
	var pos := corrida.distancia ## trajeto linear: a câmera anda sem wrap
	var base := pista.find_segment(pos)
	var base_percent := fposmod(pos, Pista.SEG) / Pista.SEG
	var seg_jogador := pista.find_segment(corrida.distancia + corrida.player_z)
	var player_percent := fposmod(corrida.distancia + corrida.player_z, Pista.SEG) / Pista.SEG
	var player_y: float = pista.seg_y1[seg_jogador] + (pista.seg_y2[seg_jogador] - pista.seg_y1[seg_jogador]) * player_percent
	var maxy := ALTURA
	var x := 0.0
	var dx := -float(pista.seg_curve[base]) * base_percent
	proj.clear()
	for n in Pista.DRAW_DIST:
		var idx := base + n
		if idx >= pista.total_segmentos:
			break
		var p1 := _project(pista.seg_y1[idx], idx * Pista.SEG, corrida.player_x * Pista.ROAD_W - x, player_y + Pista.CAM_H, pos)
		var p2 := _project(pista.seg_y2[idx], (idx + 1) * Pista.SEG, corrida.player_x * Pista.ROAD_W - x - dx, player_y + Pista.CAM_H, pos)
		x += dx
		dx += float(pista.seg_curve[idx])
		var ok: bool = not (p1.cam_z <= corrida.camera_depth or p2.y >= p1.y or p2.y >= maxy)
		proj[idx] = {
			"x1": p1.x, "y1": p1.y, "w1": p1.w, "x2": p2.x, "y2": p2.y, "w2": p2.w,
			"scale": p1.scale, "clip": maxy, "ok": ok,
		}
		if ok:
			_desenhar_segmento(idx, p1, p2)
			maxy = p1.y
	# Sprites do fundo para a frente
	var carros_por_seg := {}
	for c in corrida.trafego:
		if not c.ativo:
			continue
		var s := pista.find_segment(c.z)
		if not carros_por_seg.has(s):
			carros_por_seg[s] = []
		carros_por_seg[s].append(c)
	for n in range(Pista.DRAW_DIST - 1, -1, -1):
		var idx := base + n
		if idx >= pista.total_segmentos:
			continue
		var pr: Dictionary = proj.get(idx, {})
		if pr.is_empty() or not pr.ok:
			continue
		for spr in pista.seg_sprites[idx]:
			_desenhar_sprite_beira(spr, pr)
		if idx == 0 or idx == pista.finish_seg:
			_desenhar_portico(pr)
		if pista.buracos_por_seg.has(idx):
			_desenhar_buraco(pista.buracos_por_seg[idx], pr)
		for p in pista.pickups:
			if p.seg == idx and not p.coletado:
				_desenhar_pickup(p, pr)
		if carros_por_seg.has(idx):
			for c in carros_por_seg[idx]:
				_desenhar_carro_trafego(c, pr)
		# Névoa de distância sobre a faixa do segmento
		var alfa := pow(float(n) / Pista.DRAW_DIST, 2.0) * 0.35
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
	_base.elipse(Vector2((cx1 + cx2) / 2.0, (y_topo + y_base) / 2.0), hw1 * 0.52, maxf(altura * 0.3, 1.2), Color(0.05, 0.05, 0.07))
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
	var alt := (idx / Pista.RUMBLE) % 2 == 0
	var grama := Color(0.36, 0.66, 0.30) if alt else Color(0.31, 0.59, 0.27)
	var zebra := Color(0.92, 0.92, 0.92) if alt else Color(0.82, 0.16, 0.16)
	var asfalto := Color(0.43, 0.43, 0.46) if alt else Color(0.39, 0.39, 0.42)
	draw_rect(Rect2(0, p2.y, LARGURA, p1.y - p2.y), grama)
	var r1: float = p1.w / 6.0
	var r2: float = p2.w / 6.0
	_base.quad(p1.x - p1.w - r1, p1.y, p1.x + p1.w + r1, p1.y, p2.x + p2.w + r2, p2.y, p2.x - p2.w - r2, p2.y, zebra)
	_base.quad(p1.x - p1.w, p1.y, p1.x + p1.w, p1.y, p2.x + p2.w, p2.y, p2.x - p2.w, p2.y, asfalto)
	if idx == pista.finish_seg:
		# Linha de chegada quadriculada atravessando a pista
		var cols := 10
		for c in cols:
			var fx1: float = p1.x - p1.w + 2.0 * p1.w * c / cols
			var fx1b: float = p1.x - p1.w + 2.0 * p1.w * (c + 1) / cols
			var fx2: float = p2.x - p2.w + 2.0 * p2.w * c / cols
			var fx2b: float = p2.x - p2.w + 2.0 * p2.w * (c + 1) / cols
			_base.quad(fx1, p1.y, fx1b, p1.y, fx2b, p2.y, fx2, p2.y, Color(0.95, 0.95, 0.95) if c % 2 == 0 else Color(0.08, 0.08, 0.08))
	if alt and p1.w > 12.0:
		# Faixas que separam as 3 pistas
		var f1: float = p1.w / 40.0
		var f2: float = p2.w / 40.0
		for lado in [-1.0, 1.0]:
			var fx1: float = p1.x + lado * p1.w / 3.0
			var fx2: float = p2.x + lado * p2.w / 3.0
			_base.quad(fx1 - f1, p1.y, fx1 + f1, p1.y, fx2 + f2, p2.y, fx2 - f2, p2.y, Color(0.95, 0.95, 0.95))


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
				_base.texto_centro(spr.texto, dest_x, base_y - dest_h * 0.7 - bh * 0.32, int(clampf(bh * 0.42, 9, 26)), Color.WHITE)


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
		_base.texto_centro("PIF PAF", (xl + xr) / 2.0, topo + bh * 0.78, int(clampf(bh * 0.62, 10, 44)), Color.WHITE)


func _desenhar_pickup(p: Dictionary, pr: Dictionary) -> void:
	var cx: float = pr.x1 + float(p.offset) * pr.w1
	var tam: float = pr.w1 * 0.36
	if tam < 5.0:
		return
	var flutua := sin(corrida.tempo_total * 3.0 + p.seg) * tam * 0.12
	var cy: float = pr.y1 - tam * 0.9 + flutua
	if cy - tam >= pr.clip:
		return
	# Brilho pulsante atrás do ícone
	var pulso := 0.5 + 0.5 * sin(corrida.tempo_total * 5.0 + p.seg)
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
	var percent := fposmod(c.z, Pista.SEG) / Pista.SEG
	var w: float = pr.w1 + (pr.w2 - pr.w1) * percent
	var dest_w := w * 0.44
	if dest_w < 4.0:
		return
	var cx: float = pr.x1 + (pr.x2 - pr.x1) * percent + c.offset * w
	var base_y: float = pr.y1 + (pr.y2 - pr.y1) * percent
	if base_y - dest_w * 0.55 >= pr.clip:
		return
	var dados := {"cor": c.cor, "estilo": c.estilo, "nome": ""}
	carros_desenho.desenhar_traseira(Vector2(cx, base_y), dest_w, dados, 0.0, false, 0.0)


func _desenhar_carro_jogador() -> void:
	var speed_percent := corrida.speed / corrida.max_speed
	var pos := corrida.pos_carro_jogador()
	pos.y += sin(corrida.tempo_total * 28.0) * speed_percent * 2.0
	# Poeira da grama atrás das rodas
	for p in corrida.poeira:
		var alfa_p: float = clampf(p.vida / 0.7, 0.0, 1.0) * 0.7
		draw_circle(p.pos, p.raio, Color(0.58, 0.44, 0.26, alfa_p))
	# Brilho da estrela (invencível)
	if corrida.invencivel_timer > 0.0:
		var pulso := 0.5 + 0.5 * sin(corrida.tempo_total * 10.0)
		_base.elipse(pos + Vector2(0, -70), 190 + pulso * 20.0, 95 + pulso * 10.0, Color(1.0, 0.9, 0.3, 0.20 + pulso * 0.15))
	# Escudo do pão de queijo
	if corrida.escudo:
		draw_arc(pos + Vector2(0, -70), 175.0, 0, TAU, 40, Color(0.5, 0.8, 1.0, 0.65), 5.0)
	var inclinacao := corrida.direcao_visual * 0.05
	carros_desenho.desenhar_traseira(pos, 300.0, dados.carro(corrida.carro_idx), inclinacao, entrada.frear and corrida.speed > 0.0, corrida.tempo_total)
	# Faíscas das batidas
	for f in corrida.faiscas:
		var cor: Color = f.cor
		cor.a = clampf(f.vida / 0.5, 0.0, 1.0)
		draw_line(f.pos, f.pos - f.vel * 0.055, cor, 4.5)


func _desenhar_hud() -> void:
	# Barra de progresso do trajeto
	var bx := 326.0
	var bw := 460.0
	draw_rect(Rect2(bx, 58, bw, 12), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, 58, bw * pista.progresso(corrida.distancia + corrida.player_z), 12), Color(0.4, 0.9, 0.35))
	draw_circle(Vector2(bx + bw * pista.progresso(corrida.distancia + corrida.player_z), 64), 7, Color(1.0, 0.9, 0.25))
	_base.texto_centro("PIF PAF", bx + bw + 34, 70, 15, Color.WHITE)
	if corrida.escudo:
		draw_string(_base.fonte, Vector2(24, ALTURA - 24), "ESCUDO ATIVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.85, 1.0))
	# Minimapa do trajeto (percurso aberto: saída -> Pif Paf)
	var caixa := Rect2(880, 58, 256, 164)
	draw_rect(caixa, Color(0, 0, 0, 0.45))
	draw_rect(caixa, Color(1, 1, 1, 0.5), false, 2.0)
	var pontos := PackedVector2Array(pista.minimapa_pontos)
	draw_polyline(pontos, Color(1, 1, 1, 0.85), 5.0)
	draw_polyline(pontos, Color(0.25, 0.25, 0.32), 3.0)
	draw_rect(Rect2(pista.minimapa_pontos[0] - Vector2(4, 4), Vector2(8, 8)), Color(1, 1, 1))
	var fim: Vector2 = pista.minimapa_pontos[pista.minimapa_pontos.size() - 1]
	draw_circle(fim, 5.5, Color(0.9, 0.2, 0.2))
	draw_arc(fim, 5.5, 0, TAU, 20, Color.WHITE, 2.0)
	for c in corrida.trafego:
		if c.ativo:
			draw_circle(pista.minimapa_pontos[mini(pista.find_segment(c.z), pista.minimapa_pontos.size() - 1)], 2.2, Color(0.75, 0.75, 0.8, 0.8))
	var marcador := pista.minimapa_marcador(pista.find_segment(corrida.distancia + corrida.player_z))
	draw_circle(marcador, 6.0, Color(1.0, 0.9, 0.2))
	draw_arc(marcador, 6.0, 0, TAU, 20, Color.WHITE, 2.0)
	_base.texto_centro("PIF PAF", caixa.get_center().x, caixa.position.y + 16, 14, Color(1, 1, 1, 0.75))
