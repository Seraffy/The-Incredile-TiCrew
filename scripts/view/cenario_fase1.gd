class_name CenarioFase1
extends Node2D
## VIEW — cenário e montagem da fase 1: céu, casa, prédios, garagem,
## chão com buracos, plataformas, poças, cones, cachorros, pombos,
## cafés, checkpoint e chegada. Avisa o controller (main.gd) por sinais;
## quem conta vidas/cafés é o model (EstadoFase1).

signal dano_solicitado(body: Node2D, area: Area2D)
signal cafe_coletado(body: Node2D, no: Node2D)
signal checkpoint_atingido(body: Node2D)
signal chegada_atingida(body: Node2D)

var inimigos: Array = [] ## cada item: {node, tipo, x0, x1, vel, dir, t}
var total_cafes := 0

# Texturas (o controller carrega com Texturas.ou_reserva e entrega aqui)
var spr_cachorro: Texture2D
var spr_pombo: Texture2D
var spr_cone: Texture2D
var spr_cafe: Texture2D


func _ret(x: float, y: float, w: float, h: float, cor: Color, pai: Node = null) -> ColorRect:
	if pai == null:
		pai = self
	var r := ColorRect.new()
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.color = cor
	if pai == self:
		r.z_index = -1 # cenário sempre atrás do player/inimigos
	pai.add_child(r)
	return r


func texto(txt: String, x: float, y: float, tamanho := 28, cor := Color.WHITE, pai: Node = null) -> Label:
	if pai == null:
		pai = self
	var l := Label.new()
	l.text = txt
	l.position = Vector2(x, y)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	pai.add_child(l)
	return l


func montar_cenario() -> void:
	# Céu (fica atrás de tudo, acompanha a câmera via CanvasLayer)
	var fundo := CanvasLayer.new()
	fundo.layer = -2
	add_child(fundo)
	_ret(0, 0, 1152, 648, Color(0.55, 0.78, 0.95), fundo)
	_ret(0, 430, 1152, 218, Color(0.75, 0.85, 0.95), fundo)
	# Sol e nuvens
	var sol := Polygon2D.new()
	sol.polygon = _circulo(46)
	sol.position = Vector2(1010, 95)
	sol.color = Color(1.0, 0.85, 0.3)
	fundo.add_child(sol)
	for pos in [Vector2(180, 80), Vector2(520, 55), Vector2(800, 120)]:
		for dx in [-45.0, 0.0, 45.0]:
			var nuvem := Polygon2D.new()
			nuvem.polygon = _circulo(34)
			nuvem.position = pos + Vector2(dx, 0)
			nuvem.color = Color(1, 1, 1, 0.9)
			fundo.add_child(nuvem)

	# Casa do Gla (início)
	_ret(20, EstadoFase1.CHAO_Y - 190, 220, 330, Color(0.96, 0.85, 0.65))
	var telhado := Polygon2D.new()
	telhado.polygon = PackedVector2Array([Vector2(0, EstadoFase1.CHAO_Y - 190), Vector2(130, EstadoFase1.CHAO_Y - 280), Vector2(260, EstadoFase1.CHAO_Y - 190)])
	telhado.color = Color(0.75, 0.3, 0.25)
	telhado.z_index = -1
	add_child(telhado)
	_ret(95, EstadoFase1.CHAO_Y - 110, 55, 110, Color(0.45, 0.3, 0.18)) # porta
	_ret(35, EstadoFase1.CHAO_Y - 165, 45, 45, Color(0.65, 0.85, 0.95)) # janela
	_ret(175, EstadoFase1.CHAO_Y - 165, 45, 45, Color(0.65, 0.85, 0.95))
	texto("St. Luize", 38, EstadoFase1.CHAO_Y - 330, 30, Color(0.15, 0.25, 0.45))

	# Prédios de fundo ao longo do caminho
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var x := 420.0
	while x < EstadoFase1.FIM_X - 300.0:
		var w := rng.randf_range(120, 210)
		var h := rng.randf_range(180, 340)
		_ret(x, EstadoFase1.CHAO_Y - h, w, h + 140, Color(0.62, 0.68, 0.78, 0.9))
		_ret(x, EstadoFase1.CHAO_Y - h, w, 10, Color(0.45, 0.5, 0.62))
		var wy := EstadoFase1.CHAO_Y - h + 25.0
		while wy < EstadoFase1.CHAO_Y - 45.0:
			var wx := x + 18.0
			while wx < x + w - 35.0:
				_ret(wx, wy, 26, 32, Color(0.95, 0.92, 0.7, 0.9))
				wx += 48.0
			wy += 58.0
		x += w + rng.randf_range(50, 130)

	# Garagem onde fica o carro do Gla (chegada da fase 1)
	_ret(EstadoFase1.FIM_X, EstadoFase1.CHAO_Y - 380, 300, 520, Color(0.35, 0.45, 0.65))
	var wy2 := EstadoFase1.CHAO_Y - 345.0
	while wy2 < EstadoFase1.CHAO_Y - 60.0:
		var wx2 := EstadoFase1.FIM_X + 25.0
		while wx2 < EstadoFase1.FIM_X + 260.0:
			_ret(wx2, wy2, 34, 40, Color(0.9, 0.95, 1.0))
			wx2 += 58.0
		wy2 += 66.0
	_ret(EstadoFase1.FIM_X + 95, EstadoFase1.CHAO_Y - 150, 110, 150, Color(0.2, 0.25, 0.4)) # porta da garagem
	texto("GARAGEM", EstadoFase1.FIM_X + 62, EstadoFase1.CHAO_Y - 435, 38, Color(0.1, 0.2, 0.4))
	_desenhar_carro_estacionado(EstadoFase1.FIM_X + 150)


func _desenhar_carro_estacionado(cx: float) -> void:
	# Carrinho estacionado em frente à garagem (vista lateral, com escada no teto)
	_ret(cx - 95, EstadoFase1.CHAO_Y - 62, 190, 40, Color(0.92, 0.92, 0.94)) # corpo
	_ret(cx - 95, EstadoFase1.CHAO_Y - 62, 190, 8, Color(0.8, 0.2, 0.2)) # faixa vermelha
	_ret(cx - 62, EstadoFase1.CHAO_Y - 96, 110, 36, Color(0.92, 0.92, 0.94)) # cabine
	_ret(cx - 54, EstadoFase1.CHAO_Y - 90, 44, 24, Color(0.55, 0.75, 0.9)) # vidro traseiro
	_ret(cx - 4, EstadoFase1.CHAO_Y - 90, 44, 24, Color(0.55, 0.75, 0.9)) # vidro dianteiro
	_ret(cx + 88, EstadoFase1.CHAO_Y - 48, 10, 12, Color(1.0, 0.9, 0.4)) # farol
	# Escada no teto (o charme do Uno)
	_ret(cx - 70, EstadoFase1.CHAO_Y - 104, 130, 5, Color(0.75, 0.75, 0.78))
	_ret(cx - 70, EstadoFase1.CHAO_Y - 112, 130, 5, Color(0.75, 0.75, 0.78))
	for i in 6:
		_ret(cx - 62 + i * 22, EstadoFase1.CHAO_Y - 112, 5, 13, Color(0.65, 0.65, 0.68))
	# Rodas
	for dx in [-62.0, 62.0]:
		var roda := Polygon2D.new()
		roda.polygon = _circulo(17)
		roda.position = Vector2(cx + dx, EstadoFase1.CHAO_Y - 20)
		roda.color = Color(0.12, 0.12, 0.14)
		roda.z_index = -1
		add_child(roda)
		var calota := Polygon2D.new()
		calota.polygon = _circulo(8)
		calota.position = Vector2(cx + dx, EstadoFase1.CHAO_Y - 20)
		calota.color = Color(0.8, 0.8, 0.82)
		calota.z_index = -1
		add_child(calota)


func _circulo(raio: float) -> PackedVector2Array:
	var pontos := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pontos.append(Vector2(cos(a), sin(a)) * raio)
	return pontos


func _chao(x: float, largura: float) -> void:
	var corpo := StaticBody2D.new()
	corpo.position = Vector2(x + largura / 2.0, EstadoFase1.CHAO_Y + 40)
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(largura, 80)
	col.shape = forma
	corpo.add_child(col)
	add_child(corpo)
	_ret(x, EstadoFase1.CHAO_Y, largura, 22, Color(0.55, 0.55, 0.58)) # calçada
	_ret(x, EstadoFase1.CHAO_Y + 22, largura, 106, Color(0.32, 0.32, 0.35)) # rua
	var fx := x + 30.0
	while fx < x + largura - 60.0:
		_ret(fx, EstadoFase1.CHAO_Y + 68, 55, 8, Color(0.95, 0.9, 0.5)) # faixa da rua
		fx += 120.0


func _plataforma(x: float, y: float, largura: float) -> void:
	var corpo := StaticBody2D.new()
	corpo.position = Vector2(x + largura / 2.0, y + 10)
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(largura, 20)
	col.shape = forma
	corpo.add_child(col)
	add_child(corpo)
	_ret(x, y, largura, 20, Color(0.6, 0.42, 0.28))
	_ret(x, y, largura, 6, Color(0.45, 0.75, 0.4))


func _area_dano(x: float, y: float, w: float, h: float) -> Area2D:
	var area := Area2D.new()
	area.position = Vector2(x, y)
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(w, h)
	col.shape = forma
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void: dano_solicitado.emit(body, area))
	add_child(area)
	return area


func _poca(x: float) -> void:
	var poca := Polygon2D.new()
	poca.polygon = _circulo(55)
	poca.scale = Vector2(1.3, 0.22)
	poca.position = Vector2(x, EstadoFase1.CHAO_Y + 6)
	poca.color = Color(0.25, 0.5, 0.9, 0.9)
	add_child(poca)
	texto("poça!", x - 32, EstadoFase1.CHAO_Y - 42, 22, Color(0.1, 0.3, 0.7))
	_area_dano(x, EstadoFase1.CHAO_Y - 6, 120, 26)


func _sprite(tex: Texture2D, altura: float, pai: Node) -> Sprite2D:
	var s := Sprite2D.new()
	if tex == null or tex.get_height() <= 0:
		tex = Texturas.ou_reserva("", Color(0.8, 0.3, 0.6), 64, 64)
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var escala := altura / tex.get_height()
	s.scale = Vector2(escala, escala)
	pai.add_child(s)
	return s


func _cone(x: float) -> void:
	# Cone de trânsito: bloqueia a passagem, tem que pular por cima
	var corpo := StaticBody2D.new()
	corpo.position = Vector2(x, EstadoFase1.CHAO_Y - 30)
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(44, 60)
	col.shape = forma
	corpo.add_child(col)
	add_child(corpo)
	var spr := _sprite(spr_cone, 84.0, self)
	spr.position = Vector2(x, EstadoFase1.CHAO_Y - 42)


func _cachorro(x0: float, x1: float) -> void:
	var no := Node2D.new()
	no.position = Vector2(x0, EstadoFase1.CHAO_Y)
	add_child(no)
	var spr := _sprite(spr_cachorro, 88.0, no)
	spr.position = Vector2(0, -44)
	var area := Area2D.new()
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(96, 70)
	col.shape = forma
	col.position = Vector2(0, -38)
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void: dano_solicitado.emit(body, area))
	no.add_child(area)
	inimigos.append({"node": no, "tipo": "patrulha", "x0": x0, "x1": x1, "vel": 95.0, "dir": 1.0, "t": 0.0})


func _pombo(x0: float, x1: float, altura: float) -> void:
	var no := Node2D.new()
	no.position = Vector2(x0, altura)
	add_child(no)
	_sprite(spr_pombo, 92.0, no)
	var area := Area2D.new()
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = 38.0
	col.shape = forma
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void: dano_solicitado.emit(body, area))
	no.add_child(area)
	inimigos.append({"node": no, "tipo": "voo", "x0": x0, "x1": x1, "vel": 130.0, "dir": 1.0, "t": randf() * 6.0, "y": altura})


func _cafe(x: float, y: float) -> void:
	total_cafes += 1
	var no := Node2D.new()
	no.position = Vector2(x, y)
	add_child(no)
	_sprite(spr_cafe, 56.0, no)
	var area := Area2D.new()
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = 36.0
	col.shape = forma
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void: cafe_coletado.emit(body, no))
	no.add_child(area)
	# Tween ligado ao nó do café: morre junto quando o café é coletado
	var tween := no.create_tween().set_loops()
	tween.tween_property(no, "position:y", y - 10.0, 0.7).set_trans(Tween.TRANS_SINE)
	tween.tween_property(no, "position:y", y, 0.7).set_trans(Tween.TRANS_SINE)


func montar_fase() -> void:
	# Chão com buracos (gaps) — cair perde vida e volta pro checkpoint
	_chao(-200, 1500) #  -200 .. 1300
	_chao(1450, 1150) # 1450 .. 2600  (buraco 1300-1450)
	_chao(2780, 1220) # 2780 .. 4000  (buraco 2600-2780)
	_chao(4180, 1400) # 4180 .. 5580  (buraco 4000-4180)

	# Plataformas pra atravessar buracos / pegar café alto
	_plataforma(1320, EstadoFase1.CHAO_Y - 110, 110)
	_plataforma(2630, EstadoFase1.CHAO_Y - 120, 120)
	_plataforma(4030, EstadoFase1.CHAO_Y - 110, 120)
	_plataforma(1850, EstadoFase1.CHAO_Y - 150, 150)
	_plataforma(3250, EstadoFase1.CHAO_Y - 150, 150)
	_plataforma(4600, EstadoFase1.CHAO_Y - 150, 150)

	# Perigos do dia a dia
	_poca(760)
	_cone(1020)
	_cachorro(1650, 2050)
	_poca(2280)
	_pombo(2900, 3450, EstadoFase1.CHAO_Y - 190)
	_cone(3680)
	_poca(3850)
	_cachorro(4320, 4720)
	_pombo(4550, 4950, EstadoFase1.CHAO_Y - 210)

	# Cafés coletáveis
	for pos in [
		Vector2(560, EstadoFase1.CHAO_Y - 70), Vector2(1120, EstadoFase1.CHAO_Y - 90),
		Vector2(1375, EstadoFase1.CHAO_Y - 175), Vector2(1925, EstadoFase1.CHAO_Y - 215),
		Vector2(2450, EstadoFase1.CHAO_Y - 70), Vector2(2690, EstadoFase1.CHAO_Y - 185),
		Vector2(3325, EstadoFase1.CHAO_Y - 215), Vector2(4090, EstadoFase1.CHAO_Y - 175),
		Vector2(4675, EstadoFase1.CHAO_Y - 215),
	]:
		_cafe(pos.x, pos.y)

	# Checkpoint: ponto de ônibus no meio do caminho
	_ret(2540, EstadoFase1.CHAO_Y - 150, 10, 150, Color(0.3, 0.3, 0.35))
	_ret(2500, EstadoFase1.CHAO_Y - 195, 90, 48, Color(0.15, 0.45, 0.75))
	texto("ÔNIBUS", 2508, EstadoFase1.CHAO_Y - 188, 24)
	var checkpoint := Area2D.new()
	checkpoint.position = Vector2(2545, EstadoFase1.CHAO_Y - 60)
	var ccol := CollisionShape2D.new()
	var cforma := RectangleShape2D.new()
	cforma.size = Vector2(90, 160)
	ccol.shape = cforma
	checkpoint.add_child(ccol)
	checkpoint.body_entered.connect(func(body: Node2D) -> void: checkpoint_atingido.emit(body))
	add_child(checkpoint)

	# Chegada da fase 1: o carro do Gla na garagem
	var chegada := Area2D.new()
	chegada.position = Vector2(EstadoFase1.FIM_X + 150, EstadoFase1.CHAO_Y - 70)
	var gcol := CollisionShape2D.new()
	var gforma := RectangleShape2D.new()
	gforma.size = Vector2(110, 180)
	gcol.shape = gforma
	chegada.add_child(gcol)
	chegada.body_entered.connect(func(body: Node2D) -> void: chegada_atingida.emit(body))
	add_child(chegada)
	texto("MEU CARRO ->", EstadoFase1.FIM_X - 300, EstadoFase1.CHAO_Y - 60, 26, Color(0.1, 0.4, 0.2))


func mover_inimigos(delta: float) -> void:
	for e in inimigos:
		var no: Node2D = e.node
		no.position.x += e.vel * e.dir * delta
		if no.position.x > e.x1:
			e.dir = -1.0
		elif no.position.x < e.x0:
			e.dir = 1.0
		no.scale.x = e.dir
		if e.tipo == "voo":
			e.t += delta * 3.2
			no.position.y = e.y + sin(e.t) * 42.0
