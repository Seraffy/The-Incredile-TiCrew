extends Node2D
## FASE 1 — Saindo de casa até o carro. (CONTROLLER)
## O Gla mora longe da Pif Paf: primeiro ele corre a pé até a garagem onde
## está o carro dele; depois começa a FASE 2 (fase2_corrida.gd), uma corrida
## estilo Top Gear até a Pif Paf.
##
## Estrutura MVC: este arquivo só orquestra o fluxo e liga as peças.
##   model: scripts/model/estado_fase1.gd (vidas, cafés, tempo, respawn)
##   view:  scripts/view/cenario_fase1.gd (cenário/fase/inimigos),
##          hud_fase1.gd, telas_fase1.gd (título/final),
##          audio_fase1.gd, texturas.gd (carregamento protegido)
## Pra editar a fase (posições de inimigos, cafés...), mexa em
## scripts/view/cenario_fase1.gd, na função montar_fase().

const FASE2 := preload("res://fase2_corrida.gd")

var estado := EstadoFase1.new()
var config := Configuracoes.new()
var registro_save := RegistroSave.new()
var cenario := CenarioFase1.new()
var hud := HudFase1.new()
var telas := TelasFase1.new()
var menu := MenuPrincipal.new()
var transicao := TransicaoPeido.new()
var loading := TelaLoading.new()
var audio := AudioFase1.new()
var _menu_aberto := false

var player: CharacterBody2D
var capa: Texture2D
var capa_fundo: Texture2D
var tela_final: Texture2D
var fase2_camada: CanvasLayer
var fase2: Node2D
var _segundo_exibido := -1

# --- atalhos de leitura/escrita pro model (testes e depuração) ---
var vidas: int:
	get: return estado.vidas
	set(v): estado.vidas = v
var cafes: int:
	get: return estado.cafes
	set(v): estado.cafes = v
var cafes_total: int:
	get: return cenario.total_cafes
var tempo: float:
	get: return estado.tempo
	set(v): estado.tempo = v
var jogando: bool:
	get: return estado.jogando
	set(v): estado.jogando = v
var comecou: bool:
	get: return estado.comecou
var respawn: Vector2:
	get: return estado.respawn
var fase1_concluida: bool:
	get: return estado.fase1_concluida
var tempo_fase1: float:
	get: return estado.tempo_fase1
var fase2_ativa: bool:
	get: return estado.fase2_ativa
var corrida_concluida: bool:
	get: return estado.corrida_concluida
var inimigos: Array:
	get: return cenario.inimigos
var hud_vidas: Label:
	get: return hud.hud_vidas
var hud_tempo: Label:
	get: return hud.hud_tempo
var hud_cafes: Label:
	get: return hud.hud_cafes
var hud_boost: Label:
	get: return hud.hud_boost


func _ready() -> void:
	add_to_group("jogo")
	player = $Player_tscn
	_carregar_texturas()
	_arrumar_player()
	player.cargas_boost_mudaram.connect(_on_cargas_boost_mudaram)
	add_child(cenario)
	cenario.dano_solicitado.connect(_on_dano)
	cenario.cafe_coletado.connect(_on_cafe)
	cenario.checkpoint_atingido.connect(_on_checkpoint)
	cenario.chegada_atingida.connect(_on_chegada)
	cenario.montar_cenario()
	cenario.montar_fase()
	add_child(hud)
	hud.montar(player.BOOST_CARGAS_MAX)
	_atualizar_hud()
	config.carregar()
	config.aplicar()
	add_child(audio)
	audio.montar()
	add_child(telas)
	add_child(menu)
	menu.inicio_pressionado.connect(_inicio_do_menu)
	menu.salvar_pressionado.connect(_salvar_jogo)
	menu.carregar_pressionado.connect(_carregar_jogo)
	menu.reiniciar_fase_pressionado.connect(_reiniciar_fase2)
	menu.apagar_save_pressionado.connect(registro_save.apagar)
	menu.configuracoes_alteradas.connect(config.aplicar)
	# A capa já abre com o menu integrado (INÍCIO/LOAD/CONFIGURAÇÕES/CRÉDITOS;
	# SALVAR só na pausa da fase 1; na fase 2 é REINICIAR A FASE)
	menu.montar(capa_fundo, config, registro_save, "capa")
	var camada_transicao := CanvasLayer.new()
	camada_transicao.layer = 40
	add_child(camada_transicao)
	camada_transicao.add_child(transicao)
	camada_transicao.add_child(loading)
	audio.tocar_musica()


func _abrir_menu() -> void:
	# ESC durante o jogo: pausa e abre capa/menu por cima.
	# Fase 1: SALVAR aqui. Fase 2: sem salvar no meio da corrida —
	# REINICIAR A FASE e LOAD (salvar só antes de dirigir / ao chegar).
	if _menu_aberto or estado.corrida_concluida:
		return
	if estado.fase2_ativa and is_instance_valid(fase2) and fase2.estado == "chegada":
		return # já chegou: deixa a tela final acontecer
	_menu_aberto = true
	estado.jogando = false
	player.ativo = false
	if estado.fase2_ativa:
		fase2.pausar()
		menu.montar(capa_fundo, config, registro_save, "pausa_fase2")
	else:
		menu.montar(capa_fundo, config, registro_save,
			"pausa_fase1" if estado.comecou else "capa")


func _inicio_do_menu() -> void:
	# Menu -> tela de loading -> jogo começa/continua
	menu.esconder()
	_menu_aberto = false
	if estado.fase2_ativa:
		# CONTINUAR na pausa da corrida: retoma na hora, sem loading.
		fase2.retomar()
		return
	await loading.mostrar("Preparando a saída de casa...")
	if not is_inside_tree():
		return
	if estado.fase1_concluida:
		# Voltando do menu já na garagem: overlay de chegada de volta
		_mostrar_chegada()
	else:
		_comecar()


# ---------------------------------------------------------------- save/load
func _salvar_jogo() -> void:
	if estado.fase2_ativa:
		return # regra do Gabriel: não salva no meio da corrida
	registro_save.salvar({
		"ponto": "carro" if estado.fase1_concluida else "fase1",
		"vidas": estado.vidas,
		"cafes": estado.cafes,
		"tempo": estado.tempo,
		"tempo_fase1": estado.tempo_fase1,
		"respawn_x": estado.respawn.x,
		"jogador_x": player.global_position.x,
		"jogador_y": player.global_position.y,
		"cargas_boost": player.cargas_boost,
	})


func _carregar_jogo() -> void:
	var dados := registro_save.carregar()
	if dados.is_empty():
		return
	menu.esconder()
	_menu_aberto = false
	await loading.mostrar("Carregando seu jogo salvo...")
	if not is_inside_tree():
		return
	_encerrar_fase2() # LOAD também vale da pausa da corrida
	hud.visible = true
	hud.overlay.visible = false
	estado.vidas = clampi(int(dados.get("vidas", 3)), 1, 9)
	estado.cafes = int(dados.get("cafes", 0))
	estado.tempo = float(dados.get("tempo", 0.0))
	estado.tempo_fase1 = float(dados.get("tempo_fase1", 0.0))
	estado.respawn = Vector2(float(dados.get("respawn_x", 140.0)),
		EstadoFase1.CHAO_Y - 80)
	player.cargas_boost = clampi(int(dados.get("cargas_boost", 3)),
		0, player.BOOST_CARGAS_MAX)
	_atualizar_hud()
	if str(dados.get("ponto", "fase1")) == "carro":
		estado.comecou = true
		estado.jogando = false
		estado.fase1_concluida = true
		player.global_position = Vector2(EstadoFase1.FIM_X - 160,
			EstadoFase1.CHAO_Y - 80)
		player.velocity = Vector2.ZERO
		player.ativo = false
		_mostrar_chegada()
	else:
		estado.fase1_concluida = false
		player.global_position = Vector2(
			float(dados.get("jogador_x", estado.respawn.x)),
			float(dados.get("jogador_y", estado.respawn.y)))
		player.velocity = Vector2.ZERO
		_comecar()


func _process(delta: float) -> void:
	# Trava o passo: num engasgo (hitch) nada atravessa o jogador
	delta = minf(delta, 1.0 / 30.0)
	if estado.jogando:
		estado.tempo += delta
		# Só reescreve o texto do relógio quando o segundo muda
		var segundo := int(estado.tempo)
		if segundo != _segundo_exibido:
			_segundo_exibido = segundo
			hud.definir_tempo("Tempo: %s" % FormatacaoTempo.formatar(estado.tempo))
		cenario.mover_inimigos(delta)
		if player.global_position.y > 820.0:
			_cair_no_buraco()
	if estado.comecou and Input.is_key_pressed(KEY_R):
		get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# ENTER depois de chegar no carro: começa a fase 2 (não recarrega a cena)
	if estado.fase1_concluida and not estado.fase2_ativa and not estado.corrida_concluida \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_iniciar_fase2()
		return
	# ESC pausa nas duas fases (na fase 2: REINICIAR/LOAD, sem SALVAR)
	if event.keycode == KEY_ESCAPE and estado.comecou and not _menu_aberto:
		_abrir_menu()
		return
	# Durante a seleção/contagem/corrida, ENTER é da fase 2 (confirmar carro etc.)
	if estado.fase2_ativa and not estado.corrida_concluida:
		return
	if estado.comecou and not estado.jogando and not _menu_aberto \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_R]:
		get_tree().reload_current_scene()


func _comecar() -> void:
	estado.comecou = true
	estado.jogando = true
	player.sincronizar_tecla_boost() # Shift já segurado não gasta peido
	player.ativo = true
	audio.tocar_musica()


func tocar(nome: String) -> void:
	# O player e a fase 2 pedem som pelo grupo "jogo"
	audio.tocar(nome)


# ---------------------------------------------------------------- texturas
func _carregar_texturas() -> void:
	cenario.spr_cachorro = Texturas.ou_reserva("res://Arts/sprites/cachorro.png", Color(0.55, 0.38, 0.2), 160, 128)
	cenario.spr_pombo = Texturas.ou_reserva("res://Arts/sprites/pombo.png", Color(0.5, 0.58, 0.68), 144, 128)
	cenario.spr_cone = Texturas.ou_reserva("res://Arts/sprites/cone.png", Color(0.95, 0.45, 0.1), 96, 128)
	cenario.spr_cafe = Texturas.ou_reserva("res://Arts/sprites/cafe.png", Color(0.9, 0.85, 0.8), 96, 112)
	capa = Texturas.ou_reserva("res://Arts/WhatsApp Image 2026-01-28 at 17.26.39.jpeg", Color(0.3, 0.45, 0.7), 1073, 1600)
	# Fundo da capa: praça ao pôr do sol com o Gla encostado no carro
	# vermelho, já fazendo parte do cenário (v7, sem recorte sobreposto).
	capa_fundo = Texturas.ou_reserva("res://Arts/capa_fundo_gla_carro.jpg", Color(0.85, 0.6, 0.35), 1152, 648)
	tela_final = Texturas.ou_reserva("res://Arts/WhatsApp Image 2026-01-28 at 17.28.16.jpeg", Color(0.25, 0.3, 0.4), 1073, 1600)


# ---------------------------------------------------------------- player/câmera
func _arrumar_player() -> void:
	# Posição inicial e câmera (sprite/colisão já vêm certos da cena)
	player.position = estado.respawn
	player.z_index = 5
	var camera := Camera2D.new()
	camera.position = Vector2(0, -120)
	camera.limit_left = 0
	camera.limit_right = int(EstadoFase1.FIM_X) + 500
	camera.limit_top = -200
	camera.limit_bottom = 700
	camera.position_smoothing_enabled = true
	player.add_child(camera)
	camera.make_current()


# ---------------------------------------------------------------- eventos
func _on_dano(body: Node2D, area: Area2D) -> void:
	if body != player or not estado.jogando or player.invencivel:
		return
	var acabou := estado.registrar_dano()
	tocar("dano")
	_atualizar_hud()
	if acabou:
		_game_over()
	else:
		player.levar_dano(area.global_position.x)


func _cair_no_buraco() -> void:
	if not estado.jogando:
		return
	# Invencível (acabou de levar dano) não perde outra vida no buraco:
	# só volta pro respawn, com a proteção renovada
	if player.invencivel:
		player.global_position = estado.respawn
		player.velocity = Vector2.ZERO
		player.levar_dano(player.global_position.x - 1.0, true)
		return
	var acabou := estado.registrar_dano()
	tocar("dano")
	_atualizar_hud()
	if acabou:
		_game_over()
		return
	player.global_position = estado.respawn
	player.velocity = Vector2.ZERO
	player.levar_dano(player.global_position.x - 1.0)


func _on_cafe(body: Node2D, no: Node2D) -> void:
	if body != player:
		return
	estado.cafes += 1
	tocar("cafe")
	# Café recarrega 1 carga do peido-boost
	var recarregou: int = player.recarregar_boost(1)
	if recarregou > 0:
		var aviso := cenario.texto("+1 peido-boost!", no.position.x - 70, no.position.y - 70, 24, Color(0.25, 0.55, 0.15))
		var tween := create_tween()
		tween.tween_property(aviso, "position:y", aviso.position.y - 36.0, 0.8)
		tween.parallel().tween_property(aviso, "modulate:a", 0.0, 0.8)
		tween.tween_callback(aviso.queue_free)
	_atualizar_hud()
	no.queue_free()


func _on_cargas_boost_mudaram(_atual: int, _maximo: int) -> void:
	_atualizar_hud()


func _on_checkpoint(body: Node2D) -> void:
	if body == player and estado.registrar_checkpoint(2545.0):
		cenario.texto("checkpoint! (ponto de ônibus)", 2280, EstadoFase1.CHAO_Y - 265, 26, Color(0.1, 0.4, 0.2))


func _on_chegada(body: Node2D) -> void:
	if body != player or not estado.jogando:
		return
	estado.concluir_fase1()
	player.ativo = false
	tocar("vitoria")
	_mostrar_chegada()


func _mostrar_chegada() -> void:
	hud.mostrar_overlay((
		"GLA CHEGOU NO CARRO!\n\n" +
		"Tempo da fase 1: %s\nCafés pegos: %d de %d\nVidas restantes: %d\n\n" +
		"Agora é dirigir até a Pif Paf!\n\n" +
		"[ ENTER para escolher o carro ]") % [FormatacaoTempo.formatar(estado.tempo_fase1), estado.cafes, cenario.total_cafes, estado.vidas]
	)


func _game_over() -> void:
	estado.jogando = false
	player.ativo = false
	tocar("derrota")
	hud.mostrar_overlay(
		"GLA NÃO CHEGOU HOJE...\n\n" +
		"O dia a dia venceu dessa vez.\n\n[ ENTER ou R pra tentar de novo ]"
	)


func _atualizar_hud() -> void:
	hud.atualizar(estado.vidas, estado.cafes, cenario.total_cafes,
		player.cargas_boost, player.BOOST_CARGAS_MAX)


# ---------------------------------------------------------------- fase 2
func _iniciar_fase2() -> void:
	if estado.fase2_ativa or estado.corrida_concluida:
		return # segunda chamada não cria fase 2 órfã
	estado.fase2_ativa = true
	hud.overlay.visible = false
	hud.visible = false
	audio.parar_musica()
	fase2_camada = CanvasLayer.new()
	fase2_camada.layer = 20
	add_child(fase2_camada)
	fase2 = FASE2.new()
	fase2_camada.add_child(fase2)
	fase2.corrida_terminada.connect(_on_corrida_terminada)
	fase2.iniciar({"tempo_fase1": estado.tempo_fase1, "cafes": estado.cafes,
		"cafes_total": cenario.total_cafes, "vidas": estado.vidas,
		"gla_frames": player.get_node("AnimatedSprite2D").sprite_frames})


func _reiniciar_fase2() -> void:
	# REINICIAR A FASE: mesmo carro, corrida do zero (contagem de novo).
	if not estado.fase2_ativa or not is_instance_valid(fase2):
		return
	menu.esconder()
	_menu_aberto = false
	await loading.mostrar("Reiniciando a corrida...")
	if not is_inside_tree() or not is_instance_valid(fase2):
		return
	fase2.retomar()
	fase2.reiniciar_corrida()


func _encerrar_fase2() -> void:
	# Desmonta a fase 2 (LOAD voltando pra fase 1/carro).
	if is_instance_valid(fase2_camada):
		fase2_camada.queue_free()
	fase2_camada = null
	fase2 = null
	estado.fase2_ativa = false


func _on_corrida_terminada(resultado: Dictionary) -> void:
	# Pós-fase 2: o recorde já é salvo sozinho aqui (registrar_resultado).
	# Quando existir tela pós-corrida, o SALVAR manual entra nela.
	estado.corrida_concluida = true
	var tempo_corrida_rec: float = resultado.get("tempo_corrida", 0.0)
	var novo_recorde := registro_save.registrar_resultado(
		estado.tempo_fase1 + tempo_corrida_rec, estado.tempo_fase1,
		tempo_corrida_rec, str(resultado.get("carro_nome", "?")))
	estado.fase2_ativa = false
	tocar("vitoria")
	if is_instance_valid(fase2_camada):
		fase2_camada.queue_free()
	hud.visible = true
	hud.esconder_itens_exceto_overlay()
	var tempo_corrida: float = resultado.get("tempo_corrida", 0.0)
	telas.mostrar_final(tela_final, (
		"GLA CHEGOU NA PIF PAF!\n\n" +
		"Carro: %s\nTempo total: %s\n(a pé: %s + dirigindo: %s)\n" +
		"Cafés pegos: %d de %d\nVidas restantes: %d\n%s\n" +
		"Agora é trabalhar...\n\n" +
		"[ ENTER ou R\npra jogar de novo ]") % [
			resultado.get("carro_nome", "?"),
			FormatacaoTempo.formatar(estado.tempo_fase1 + tempo_corrida),
			FormatacaoTempo.formatar(estado.tempo_fase1),
			FormatacaoTempo.formatar(tempo_corrida),
			estado.cafes, cenario.total_cafes, estado.vidas,
			"🏆 NOVO RECORDE!" if novo_recorde else "Recorde salvo 💾",
		]
	)
