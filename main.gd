extends Node2D
## FASE 1 — Saindo de casa até o carro.
## O Gla mora longe da Pif Paf: primeiro ele corre a pé até a garagem onde
## está o carro dele; depois começa a FASE 2 (fase2_corrida.gd), uma corrida
## estilo Top Gear até a Pif Paf.
## Monta a fase inteira por código (cenário, obstáculos, inimigos do dia a dia,
## cafés coletáveis, checkpoint e chegada) reaproveitando o player e os sprites
## que já existiam na cena. Pra editar a fase, mexa nas listas abaixo.

const CHAO_Y := 520.0 ## topo do chão
const FIM_X := 5000.0 ## onde fica a garagem com o carro do Gla
const FASE2 := preload("res://fase2_corrida.gd")

var player: CharacterBody2D
var vidas := 3
var cafes := 0
var cafes_total := 0
var tempo := 0.0
var jogando := false
var respawn := Vector2(140, CHAO_Y - 80)

var hud_vidas: Label
var hud_cafes: Label
var hud_boost: Label
var hud_boost_icones: Array[TextureRect] = []
var hud_boost_anterior: int = -1
var hud_tempo: Label
var hud_camada: CanvasLayer
var overlay: PanelContainer
var overlay_texto: Label

# Transição para a fase 2 (corrida)
var fase1_concluida := false
var tempo_fase1 := 0.0
var fase2_ativa := false
var corrida_concluida := false
var fase2_camada: CanvasLayer
var fase2: Node2D

var inimigos: Array = [] ## cada item: {node, tipo, x0, x1, vel, dir, t}
var comecou := false
var sons: Dictionary = {}

# Texturas carregadas com proteção em _ready(): se um arquivo faltar, entra
# uma textura de reserva gerada por código e o jogo abre mesmo assim (antes,
# preload de arquivo ausente quebrava o script inteiro).
var spr_cachorro: Texture2D
var spr_pombo: Texture2D
var spr_cone: Texture2D
var spr_cafe: Texture2D
var capa: Texture2D
var tela_final: Texture2D

const TAMANHO_TELA := Vector2(1152, 648)
var _segundo_exibido := -1


func _ready() -> void:
	add_to_group("jogo")
	player = $Player_tscn
	_carregar_texturas()
	_arrumar_player()
	player.cargas_boost_mudaram.connect(_on_cargas_boost_mudaram)
	_montar_cenario()
	_montar_fase()
	_montar_hud()
	_montar_audio()
	_montar_titulo()


func _process(delta: float) -> void:
	if jogando:
		tempo += delta
		# Só reescreve o texto do relógio quando o segundo muda
		var segundo := int(tempo)
		if segundo != _segundo_exibido:
			_segundo_exibido = segundo
			hud_tempo.text = "Tempo: %s" % _fmt_tempo(tempo)
		_mover_inimigos(delta)
		if player.global_position.y > 820.0:
			_cair_no_buraco()
	if comecou and Input.is_key_pressed(KEY_R):
		get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# ENTER depois de chegar no carro: começa a fase 2 (não recarrega a cena)
	if fase1_concluida and not fase2_ativa and not corrida_concluida \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_iniciar_fase2()
		return
	# Durante a seleção/contagem/corrida, ENTER é da fase 2 (confirmar carro etc.)
	if fase2_ativa and not corrida_concluida:
		return
	if comecou and not jogando and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_R]:
		get_tree().reload_current_scene()


func _musica() -> AudioStreamPlayer:
	# Acesso seguro ao player de música (pode não existir se algo falhar)
	return sons.get("musica") as AudioStreamPlayer


func _comecar() -> void:
	comecou = true
	jogando = true
	player.ativo = true
	if sons.has("musica") and not sons.musica.playing:
		sons.musica.play()


# ---------------------------------------------------------------- texturas
func _carregar_texturas() -> void:
	spr_cachorro = _textura_ou_reserva("res://Arts/sprites/cachorro.png", Color(0.55, 0.38, 0.2), 160, 128)
	spr_pombo = _textura_ou_reserva("res://Arts/sprites/pombo.png", Color(0.5, 0.58, 0.68), 144, 128)
	spr_cone = _textura_ou_reserva("res://Arts/sprites/cone.png", Color(0.95, 0.45, 0.1), 96, 128)
	spr_cafe = _textura_ou_reserva("res://Arts/sprites/cafe.png", Color(0.9, 0.85, 0.8), 96, 112)
	capa = _textura_ou_reserva("res://Arts/WhatsApp Image 2026-01-28 at 17.26.39.jpeg", Color(0.3, 0.45, 0.7), 1073, 1600)
	tela_final = _textura_ou_reserva("res://Arts/WhatsApp Image 2026-01-28 at 17.28.16.jpeg", Color(0.25, 0.3, 0.4), 1073, 1600)


func _textura_ou_reserva(caminho: String, cor: Color, largura: int, altura: int) -> Texture2D:
	if ResourceLoader.exists(caminho):
		var tex := load(caminho) as Texture2D
		if tex:
			return tex
	push_warning("Textura não encontrada, usando reserva: " + caminho)
	# Reserva: retângulo colorido com borda, gerado por código
	var img := Image.create(largura, altura, false, Image.FORMAT_RGBA8)
	img.fill(cor)
	var borda := cor.darkened(0.35)
	var esp := maxi(2, largura / 24)
	img.fill_rect(Rect2i(0, 0, largura, esp), borda)
	img.fill_rect(Rect2i(0, altura - esp, largura, esp), borda)
	img.fill_rect(Rect2i(0, 0, esp, altura), borda)
	img.fill_rect(Rect2i(largura - esp, 0, esp, altura), borda)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- player/câmera
func _arrumar_player() -> void:
	# Posição inicial e câmera (sprite/colisão já vêm certos da cena)
	player.position = respawn
	player.z_index = 5
	var camera := Camera2D.new()
	camera.position = Vector2(0, -120)
	camera.limit_left = 0
	camera.limit_right = int(FIM_X) + 500
	camera.limit_top = -200
	camera.limit_bottom = 700
	camera.position_smoothing_enabled = true
	player.add_child(camera)
	camera.make_current()


# ---------------------------------------------------------------- cenário
func _ret(x: float, y: float, w: float, h: float, cor: Color, pai: Node = self) -> ColorRect:
	var r := ColorRect.new()
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.color = cor
	if pai == self:
		r.z_index = -1 # cenário sempre atrás do player/inimigos
	pai.add_child(r)
	return r


func _texto(txt: String, x: float, y: float, tamanho := 28, cor := Color.WHITE, pai: Node = self) -> Label:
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


func _montar_cenario() -> void:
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
	_ret(20, CHAO_Y - 190, 220, 330, Color(0.96, 0.85, 0.65))
	var telhado := Polygon2D.new()
	telhado.polygon = PackedVector2Array([Vector2(0, CHAO_Y - 190), Vector2(130, CHAO_Y - 280), Vector2(260, CHAO_Y - 190)])
	telhado.color = Color(0.75, 0.3, 0.25)
	telhado.z_index = -1
	add_child(telhado)
	_ret(95, CHAO_Y - 110, 55, 110, Color(0.45, 0.3, 0.18)) # porta
	_ret(35, CHAO_Y - 165, 45, 45, Color(0.65, 0.85, 0.95)) # janela
	_ret(175, CHAO_Y - 165, 45, 45, Color(0.65, 0.85, 0.95))
	_texto("St. Luize", 38, CHAO_Y - 330, 30, Color(0.15, 0.25, 0.45))

	# Prédios de fundo ao longo do caminho
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var x := 420.0
	while x < FIM_X - 300.0:
		var w := rng.randf_range(120, 210)
		var h := rng.randf_range(180, 340)
		_ret(x, CHAO_Y - h, w, h + 140, Color(0.62, 0.68, 0.78, 0.9))
		_ret(x, CHAO_Y - h, w, 10, Color(0.45, 0.5, 0.62))
		var wy := CHAO_Y - h + 25.0
		while wy < CHAO_Y - 45.0:
			var wx := x + 18.0
			while wx < x + w - 35.0:
				_ret(wx, wy, 26, 32, Color(0.95, 0.92, 0.7, 0.9))
				wx += 48.0
			wy += 58.0
		x += w + rng.randf_range(50, 130)

	# Garagem onde fica o carro do Gla (chegada da fase 1)
	_ret(FIM_X, CHAO_Y - 380, 300, 520, Color(0.35, 0.45, 0.65))
	var wy2 := CHAO_Y - 345.0
	while wy2 < CHAO_Y - 60.0:
		var wx2 := FIM_X + 25.0
		while wx2 < FIM_X + 260.0:
			_ret(wx2, wy2, 34, 40, Color(0.9, 0.95, 1.0))
			wx2 += 58.0
		wy2 += 66.0
	_ret(FIM_X + 95, CHAO_Y - 150, 110, 150, Color(0.2, 0.25, 0.4)) # porta da garagem
	_texto("GARAGEM", FIM_X + 62, CHAO_Y - 435, 38, Color(0.1, 0.2, 0.4))
	_desenhar_carro_estacionado(FIM_X + 150)


func _desenhar_carro_estacionado(cx: float) -> void:
	# Carrinho estacionado em frente à garagem (vista lateral, com escada no teto)
	_ret(cx - 95, CHAO_Y - 62, 190, 40, Color(0.92, 0.92, 0.94)) # corpo
	_ret(cx - 95, CHAO_Y - 62, 190, 8, Color(0.8, 0.2, 0.2)) # faixa vermelha
	_ret(cx - 62, CHAO_Y - 96, 110, 36, Color(0.92, 0.92, 0.94)) # cabine
	_ret(cx - 54, CHAO_Y - 90, 44, 24, Color(0.55, 0.75, 0.9)) # vidro traseiro
	_ret(cx - 4, CHAO_Y - 90, 44, 24, Color(0.55, 0.75, 0.9)) # vidro dianteiro
	_ret(cx + 88, CHAO_Y - 48, 10, 12, Color(1.0, 0.9, 0.4)) # farol
	# Escada no teto (o charme do Uno)
	_ret(cx - 70, CHAO_Y - 104, 130, 5, Color(0.75, 0.75, 0.78))
	_ret(cx - 70, CHAO_Y - 112, 130, 5, Color(0.75, 0.75, 0.78))
	for i in 6:
		_ret(cx - 62 + i * 22, CHAO_Y - 112, 5, 13, Color(0.65, 0.65, 0.68))
	# Rodas
	for dx in [-62.0, 62.0]:
		var roda := Polygon2D.new()
		roda.polygon = _circulo(17)
		roda.position = Vector2(cx + dx, CHAO_Y - 20)
		roda.color = Color(0.12, 0.12, 0.14)
		roda.z_index = -1
		add_child(roda)
		var calota := Polygon2D.new()
		calota.polygon = _circulo(8)
		calota.position = Vector2(cx + dx, CHAO_Y - 20)
		calota.color = Color(0.8, 0.8, 0.82)
		calota.z_index = -1
		add_child(calota)


func _circulo(raio: float) -> PackedVector2Array:
	var pontos := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pontos.append(Vector2(cos(a), sin(a)) * raio)
	return pontos


# ---------------------------------------------------------------- fase
func _chao(x: float, largura: float) -> void:
	var corpo := StaticBody2D.new()
	corpo.position = Vector2(x + largura / 2.0, CHAO_Y + 40)
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(largura, 80)
	col.shape = forma
	corpo.add_child(col)
	add_child(corpo)
	_ret(x, CHAO_Y, largura, 22, Color(0.55, 0.55, 0.58)) # calçada
	_ret(x, CHAO_Y + 22, largura, 106, Color(0.32, 0.32, 0.35)) # rua
	var fx := x + 30.0
	while fx < x + largura - 60.0:
		_ret(fx, CHAO_Y + 68, 55, 8, Color(0.95, 0.9, 0.5)) # faixa da rua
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
	area.body_entered.connect(_on_dano.bind(area))
	add_child(area)
	return area


func _poca(x: float) -> void:
	var poca := Polygon2D.new()
	poca.polygon = _circulo(55)
	poca.scale = Vector2(1.3, 0.22)
	poca.position = Vector2(x, CHAO_Y + 6)
	poca.color = Color(0.25, 0.5, 0.9, 0.9)
	add_child(poca)
	_texto("poça!", x - 32, CHAO_Y - 42, 22, Color(0.1, 0.3, 0.7))
	_area_dano(x, CHAO_Y - 6, 120, 26)


func _sprite(tex: Texture2D, altura: float, pai: Node) -> Sprite2D:
	var s := Sprite2D.new()
	if tex == null or tex.get_height() <= 0:
		tex = _textura_ou_reserva("", Color(0.8, 0.3, 0.6), 64, 64)
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var escala := altura / tex.get_height()
	s.scale = Vector2(escala, escala)
	pai.add_child(s)
	return s


func _cone(x: float) -> void:
	# Cone de trânsito: bloqueia a passagem, tem que pular por cima
	var corpo := StaticBody2D.new()
	corpo.position = Vector2(x, CHAO_Y - 30)
	var col := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(44, 60)
	col.shape = forma
	corpo.add_child(col)
	add_child(corpo)
	var spr := _sprite(spr_cone, 84.0, self)
	spr.position = Vector2(x, CHAO_Y - 42)


func _cachorro(x0: float, x1: float) -> void:
	var no := Node2D.new()
	no.position = Vector2(x0, CHAO_Y)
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
	area.body_entered.connect(_on_dano.bind(area))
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
	area.body_entered.connect(_on_dano.bind(area))
	no.add_child(area)
	inimigos.append({"node": no, "tipo": "voo", "x0": x0, "x1": x1, "vel": 130.0, "dir": 1.0, "t": randf() * 6.0, "y": altura})


func _cafe(x: float, y: float) -> void:
	cafes_total += 1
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
	area.body_entered.connect(_on_cafe.bind(no))
	no.add_child(area)
	# Tween ligado ao nó do café: morre junto quando o café é coletado
	var tween := no.create_tween().set_loops()
	tween.tween_property(no, "position:y", y - 10.0, 0.7).set_trans(Tween.TRANS_SINE)
	tween.tween_property(no, "position:y", y, 0.7).set_trans(Tween.TRANS_SINE)


func _montar_fase() -> void:
	# Chão com buracos (gaps) — cair perde vida e volta pro checkpoint
	_chao(-200, 1500) #  -200 .. 1300
	_chao(1450, 1150) # 1450 .. 2600  (buraco 1300-1450)
	_chao(2780, 1220) # 2780 .. 4000  (buraco 2600-2780)
	_chao(4180, 1400) # 4180 .. 5580  (buraco 4000-4180)

	# Plataformas pra atravessar buracos / pegar café alto
	_plataforma(1320, CHAO_Y - 110, 110)
	_plataforma(2630, CHAO_Y - 120, 120)
	_plataforma(4030, CHAO_Y - 110, 120)
	_plataforma(1850, CHAO_Y - 150, 150)
	_plataforma(3250, CHAO_Y - 150, 150)
	_plataforma(4600, CHAO_Y - 150, 150)

	# Perigos do dia a dia
	_poca(760)
	_cone(1020)
	_cachorro(1650, 2050)
	_poca(2280)
	_pombo(2900, 3450, CHAO_Y - 190)
	_cone(3680)
	_poca(3850)
	_cachorro(4320, 4720)
	_pombo(4550, 4950, CHAO_Y - 210)

	# Cafés coletáveis
	for pos in [
		Vector2(560, CHAO_Y - 70), Vector2(1120, CHAO_Y - 90),
		Vector2(1375, CHAO_Y - 175), Vector2(1925, CHAO_Y - 215),
		Vector2(2450, CHAO_Y - 70), Vector2(2690, CHAO_Y - 185),
		Vector2(3325, CHAO_Y - 215), Vector2(4090, CHAO_Y - 175),
		Vector2(4675, CHAO_Y - 215),
	]:
		_cafe(pos.x, pos.y)

	# Checkpoint: ponto de ônibus no meio do caminho
	_ret(2540, CHAO_Y - 150, 10, 150, Color(0.3, 0.3, 0.35))
	_ret(2500, CHAO_Y - 195, 90, 48, Color(0.15, 0.45, 0.75))
	_texto("ÔNIBUS", 2508, CHAO_Y - 188, 24)
	var checkpoint := Area2D.new()
	checkpoint.position = Vector2(2545, CHAO_Y - 60)
	var ccol := CollisionShape2D.new()
	var cforma := RectangleShape2D.new()
	cforma.size = Vector2(90, 160)
	ccol.shape = cforma
	checkpoint.add_child(ccol)
	checkpoint.body_entered.connect(_on_checkpoint)
	add_child(checkpoint)

	# Chegada da fase 1: o carro do Gla na garagem
	var chegada := Area2D.new()
	chegada.position = Vector2(FIM_X + 150, CHAO_Y - 70)
	var gcol := CollisionShape2D.new()
	var gforma := RectangleShape2D.new()
	gforma.size = Vector2(110, 180)
	gcol.shape = gforma
	chegada.add_child(gcol)
	chegada.body_entered.connect(_on_chegada)
	add_child(chegada)
	_texto("MEU CARRO ->", FIM_X - 300, CHAO_Y - 60, 26, Color(0.1, 0.4, 0.2))


func _mover_inimigos(delta: float) -> void:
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


# ---------------------------------------------------------------- eventos
func _on_dano(body: Node2D, area: Area2D) -> void:
	if body != player or not jogando or player.invencivel:
		return
	vidas -= 1
	tocar("dano")
	_atualizar_hud()
	if vidas <= 0:
		_game_over()
	else:
		player.levar_dano(area.global_position.x)


func _cair_no_buraco() -> void:
	if not jogando:
		return
	vidas -= 1
	tocar("dano")
	_atualizar_hud()
	if vidas <= 0:
		_game_over()
		return
	player.global_position = respawn
	player.velocity = Vector2.ZERO
	player.levar_dano(player.global_position.x - 1.0)


func _on_cafe(body: Node2D, no: Node2D) -> void:
	if body != player:
		return
	cafes += 1
	tocar("cafe")
	# Café recarrega 1 carga do peido-boost
	var recarregou: int = player.recarregar_boost(1)
	if recarregou > 0:
		var aviso := _texto("+1 peido-boost!", no.position.x - 70, no.position.y - 70, 24, Color(0.25, 0.55, 0.15))
		var tween := create_tween()
		tween.tween_property(aviso, "position:y", aviso.position.y - 36.0, 0.8)
		tween.parallel().tween_property(aviso, "modulate:a", 0.0, 0.8)
		tween.tween_callback(aviso.queue_free)
	_atualizar_hud()
	no.queue_free()


func _on_cargas_boost_mudaram(_atual: int, _maximo: int) -> void:
	_atualizar_hud()


func _on_checkpoint(body: Node2D) -> void:
	if body == player and respawn.x < 2545.0:
		respawn = Vector2(2545, CHAO_Y - 80)
		_texto("checkpoint! (ponto de ônibus)", 2280, CHAO_Y - 265, 26, Color(0.1, 0.4, 0.2))


func _on_chegada(body: Node2D) -> void:
	if body != player or not jogando:
		return
	jogando = false
	player.ativo = false
	fase1_concluida = true
	tempo_fase1 = tempo
	tocar("vitoria")
	_mostrar_overlay((
		"GLA CHEGOU NO CARRO!\n\n" +
		"Tempo da fase 1: %s\nCafés pegos: %d de %d\nVidas restantes: %d\n\n" +
		"Agora é dirigir até a Pif Paf!\n\n" +
		"[ ENTER para escolher o carro ]") % [_fmt_tempo(tempo_fase1), cafes, cafes_total, vidas]
	)


# ---------------------------------------------------------------- fase 2
func _iniciar_fase2() -> void:
	fase2_ativa = true
	overlay.visible = false
	hud_camada.visible = false
	var musica := _musica()
	if musica:
		musica.stop()
	fase2_camada = CanvasLayer.new()
	fase2_camada.layer = 20
	add_child(fase2_camada)
	fase2 = FASE2.new()
	fase2_camada.add_child(fase2)
	fase2.corrida_terminada.connect(_on_corrida_terminada)
	fase2.iniciar({"tempo_fase1": tempo_fase1, "cafes": cafes, "cafes_total": cafes_total, "vidas": vidas,
		"gla_frames": player.get_node("AnimatedSprite2D").sprite_frames})


func _on_corrida_terminada(resultado: Dictionary) -> void:
	corrida_concluida = true
	fase2_ativa = false
	tocar("vitoria")
	if is_instance_valid(fase2_camada):
		fase2_camada.queue_free()
	hud_camada.visible = true
	for filho in hud_camada.get_children():
		if filho != overlay:
			filho.visible = false
	var tempo_corrida: float = resultado.get("tempo_corrida", 0.0)
	_mostrar_tela_final((
		"GLA CHEGOU NA PIF PAF!\n\n" +
		"Carro: %s\nTempo total: %s\n(a pé: %s + dirigindo: %s)\n" +
		"Cafés pegos: %d de %d\nVidas restantes: %d\n\n" +
		"Agora é trabalhar...\n\n" +
		"[ ENTER ou R\npra jogar de novo ]") % [
			resultado.get("carro_nome", "?"),
			_fmt_tempo(tempo_fase1 + tempo_corrida),
			_fmt_tempo(tempo_fase1), _fmt_tempo(tempo_corrida),
			cafes, cafes_total, vidas,
		]
	)


func _mostrar_tela_final(txt: String) -> void:
	# Tela de fim de jogo: Sad Glaydson no escritório (chegou, agora trabalha)
	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	var fundo := TextureRect.new()
	fundo.texture = tela_final
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo.modulate = Color(0.45, 0.45, 0.5)
	camada.add_child(fundo)
	var arte := TextureRect.new()
	arte.texture = tela_final
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arte.position = Vector2(394, 0)
	arte.size = Vector2(364, 648)
	camada.add_child(arte)
	var texto := Label.new()
	texto.text = txt
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.add_theme_font_size_override("font_size", 27)
	texto.add_theme_color_override("font_color", Color.WHITE)
	texto.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	texto.add_theme_constant_override("shadow_offset_x", 2)
	texto.add_theme_constant_override("shadow_offset_y", 2)
	texto.position = Vector2(786, 110)
	texto.size = Vector2(350, 430)
	camada.add_child(texto)


func _game_over() -> void:
	jogando = false
	player.ativo = false
	tocar("derrota")
	_mostrar_overlay(
		"GLA NÃO CHEGOU HOJE...\n\n" +
		"O dia a dia venceu dessa vez.\n\n[ ENTER ou R pra tentar de novo ]"
	)


# ---------------------------------------------------------------- HUD
func _montar_hud() -> void:
	var camada := CanvasLayer.new()
	hud_camada = camada
	add_child(camada)
	hud_vidas = _texto("", 24, 16, 32, Color(0.75, 0.15, 0.2), camada)
	hud_cafes = _texto("", 24, 56, 32, Color(0.45, 0.28, 0.12), camada)
	hud_boost = _texto("Peido-boost:", 24, 96, 32, Color(0.3, 0.55, 0.2), camada)
	# Ícones de peido: um por carga do boost (aceso = carga disponível)
	var caixa_icones := HBoxContainer.new()
	caixa_icones.position = Vector2(250, 90)
	caixa_icones.add_theme_constant_override("separation", 6)
	camada.add_child(caixa_icones)
	var textura_peido: Texture2D = null
	if ResourceLoader.exists("res://Arts/sprites/peido_icone.png"):
		textura_peido = load("res://Arts/sprites/peido_icone.png")
	if textura_peido:
		for i in player.BOOST_CARGAS_MAX:
			var icone := TextureRect.new()
			icone.texture = textura_peido
			icone.custom_minimum_size = Vector2(46, 46)
			icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icone.pivot_offset = Vector2(23, 23)
			caixa_icones.add_child(icone)
			hud_boost_icones.append(icone)
		_texto("(Shift/F)", 412, 101, 24, Color(0.3, 0.55, 0.2), camada)
	hud_tempo = _texto("", 880, 16, 32, Color(0.15, 0.25, 0.45), camada)
	_texto("Objetivo: chegar no CARRO →", 330, 16, 28, Color(0.15, 0.25, 0.45), camada)
	_texto("Setas/A,D: mover   Espaço/W: pular   Shift/F: peido-boost   café recarrega o boost", 24, 606, 20, Color.WHITE, camada)
	_atualizar_hud()

	overlay = PanelContainer.new()
	overlay.set_anchors_preset(Control.PRESET_CENTER)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.1, 0.18, 0.92)
	estilo.corner_radius_top_left = 18
	estilo.corner_radius_top_right = 18
	estilo.corner_radius_bottom_left = 18
	estilo.corner_radius_bottom_right = 18
	estilo.content_margin_left = 48
	estilo.content_margin_right = 48
	estilo.content_margin_top = 36
	estilo.content_margin_bottom = 36
	overlay.add_theme_stylebox_override("panel", estilo)
	overlay_texto = Label.new()
	overlay_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_texto.add_theme_font_size_override("font_size", 30)
	overlay_texto.add_theme_color_override("font_color", Color.WHITE)
	overlay.add_child(overlay_texto)
	overlay.visible = false
	camada.add_child(overlay)


func _mostrar_overlay(txt: String) -> void:
	overlay_texto.text = txt
	overlay.visible = true
	overlay.reset_size()
	overlay.position = (TAMANHO_TELA - overlay.size) / 2.0


func _atualizar_hud() -> void:
	hud_vidas.text = "Vidas: " + "♥".repeat(maxi(vidas, 0))
	hud_cafes.text = "Cafés: %d/%d" % [cafes, cafes_total]
	if hud_boost:
		var atual: int = player.cargas_boost
		var maximo: int = player.BOOST_CARGAS_MAX
		if hud_boost_icones.size() == maximo:
			hud_boost.text = "Peido-boost:"
			for i in maximo:
				# Ícone aceso = carga disponível; apagado = carga gasta
				hud_boost_icones[i].modulate = Color(1, 1, 1, 1) if i < atual else Color(0.4, 0.4, 0.4, 0.35)
			if hud_boost_anterior >= 0 and atual > hud_boost_anterior:
				# Pulso no ícone recarregado pelo café
				var icone := hud_boost_icones[clampi(atual - 1, 0, maximo - 1)]
				icone.scale = Vector2(1.35, 1.35)
				create_tween().tween_property(icone, "scale", Vector2.ONE, 0.25)
		else:
			hud_boost.text = "Peido-boost: " + "●".repeat(atual) + "○".repeat(maximo - atual) + " (Shift/F)"
		hud_boost_anterior = atual


func _fmt_tempo(segundos: float) -> String:
	var s := int(segundos)
	return "%d:%02d" % [s / 60, s % 60]


# ---------------------------------------------------------------- áudio
func _montar_audio() -> void:
	var caminho_musica := "res://audio/tema.mp3"

	if ResourceLoader.exists(caminho_musica):
		var tema = load(caminho_musica)

		if tema != null:
			if tema is AudioStreamMP3:
				tema.loop = true

			var musica := AudioStreamPlayer.new()
			musica.stream = tema
			musica.volume_db = -8.0
			add_child(musica)
			sons["musica"] = musica
		else:
			push_warning("Não foi possível carregar a música: " + caminho_musica)
	else:
		push_warning("Arquivo de música não encontrado: " + caminho_musica)

	for nome in ["pulo", "dano", "cafe", "vitoria", "derrota", "peido"]:
		var caminho := "res://audio/%s.wav" % nome

		if not ResourceLoader.exists(caminho):
			continue

		var p := AudioStreamPlayer.new()
		p.stream = load(caminho)
		add_child(p)
		sons[nome] = p


func tocar(nome: String) -> void:
	var p := sons.get(nome) as AudioStreamPlayer
	if p and is_instance_valid(p):
		p.play()


# ---------------------------------------------------------------- tela inicial
func _montar_titulo() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 10
	add_child(camada)
	var fundo_capa := TextureRect.new()
	fundo_capa.texture = capa
	fundo_capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo_capa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fundo_capa.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fundo_capa.modulate = Color(0.45, 0.45, 0.5)
	camada.add_child(fundo_capa)
	var capa_rect := TextureRect.new()
	capa_rect.texture = capa
	capa_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	capa_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	capa_rect.position = Vector2(394, 0)
	capa_rect.size = Vector2(364, 648)
	camada.add_child(capa_rect)
	# Missão em duas fases: primeiro o carro, depois a Pif Paf
	var missao := Label.new()
	missao.text = "O Gla mora longe\nda Pif Paf!\n\nFase 1: chegue no carro.\nFase 2: dirija até\na Pif Paf!"
	missao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missao.add_theme_font_size_override("font_size", 28)
	missao.add_theme_color_override("font_color", Color.WHITE)
	missao.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	missao.add_theme_constant_override("shadow_offset_x", 2)
	missao.add_theme_constant_override("shadow_offset_y", 2)
	missao.position = Vector2(796, 120)
	missao.size = Vector2(330, 230)
	camada.add_child(missao)
	var controles := Label.new()
	controles.text = "Setas/A,D: mover\nEspaço/W: pular\nShift/F: peido-boost\ncafé recarrega o boost"
	controles.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controles.add_theme_font_size_override("font_size", 20)
	controles.add_theme_color_override("font_color", Color.WHITE)
	controles.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	controles.add_theme_constant_override("shadow_offset_x", 2)
	controles.add_theme_constant_override("shadow_offset_y", 2)
	controles.position = Vector2(796, 495)
	controles.size = Vector2(330, 120)
	camada.add_child(controles)
	var botao := Button.new()
	botao.text = "▶  INICIAR"
	botao.add_theme_font_size_override("font_size", 44)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.95, 0.65, 0.1)
	estilo.corner_radius_top_left = 16
	estilo.corner_radius_top_right = 16
	estilo.corner_radius_bottom_left = 16
	estilo.corner_radius_bottom_right = 16
	estilo.content_margin_left = 56
	estilo.content_margin_right = 56
	estilo.content_margin_top = 18
	estilo.content_margin_bottom = 18
	botao.add_theme_stylebox_override("normal", estilo)
	var estilo_hover := estilo.duplicate()
	estilo_hover.bg_color = Color(1.0, 0.75, 0.2)
	botao.add_theme_stylebox_override("hover", estilo_hover)
	botao.add_theme_color_override("font_color", Color(0.15, 0.1, 0.0))
	camada.add_child(botao)
	botao.reset_size()
	botao.position = Vector2(961 - botao.size.x / 2.0, 375)
	botao.pressed.connect(func() -> void:
		camada.queue_free()
		_comecar()
	)
	botao.grab_focus()
	if sons.has("musica"):
		sons.musica.play()
