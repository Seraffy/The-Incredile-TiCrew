class_name MenuPrincipal
extends Node
## VIEW — capa + menu principal integrados numa tela só.
##
## Composição (princípios de capas/menus indie: hierarquia clara, uma
## ação primária em destaque, contraste forte, respiro, foco visível):
## fundo de praça ao pôr do sol (Arts/capa_fundo_gla_carro.jpg) com
## o Gla já na arte, encostado no carro vermelho à direita, véu
## escuro em degrade do lado do texto, título
## empilhado nas cores da capa oficial (azul/amarelo) e coluna de
## botões à esquerda. Quem decide o que cada opção faz é o controller
## (main.gd); aqui só se desenha e se emite sinal.

signal inicio_pressionado
signal salvar_pressionado
signal carregar_pressionado
signal reiniciar_fase_pressionado
signal apagar_save_pressionado
signal configuracoes_alteradas

const AZUL_TITULO := Color(0.15, 0.65, 1.0)
const AMARELO_TITULO := Color(1.0, 0.72, 0.08)
const VERDE_PEIDO := Color(0.45, 0.85, 0.3)
const FUNDO_BOTAO := Color(0.05, 0.1, 0.2, 0.82)
const FUNDO_CARTAO := Color(0.04, 0.08, 0.16, 0.94)

var _config: Configuracoes
var _save: RegistroSave
var _em_jogo := false
var _modo := "capa" ## capa | pausa_fase1 | pausa_fase2
var _camada: CanvasLayer
var _coluna_menu: Control
var _paineis: Dictionary = {} ## nome -> Control
var _botoes_menu: Array[Button] = []
var _rotulo_volume: Label
var _aviso: Label
var _chip_recorde: Label


func montar(fundo: Texture2D, config: Configuracoes,
		save: RegistroSave, modo: String) -> void:
	_config = config
	_save = save
	_modo = modo
	_em_jogo = modo != "capa"
	if is_instance_valid(_camada):
		_camada.queue_free()
	_paineis.clear()
	_botoes_menu.clear()
	_camada = CanvasLayer.new()
	_camada.layer = 30 # acima da fase 2 (20), abaixo do loading (40)
	add_child(_camada)

	_montar_fundo(fundo)
	_montar_titulo()
	_coluna_menu = _montar_coluna_menu()
	_camada.add_child(_coluna_menu)
	# SALVAR só na pausa da fase 1: na capa não há jogo pra salvar e
	# na corrida (fase 2) não se salva no meio — lá é REINICIAR A FASE.
	var nomes_paineis := ["load", "creditos", "config"]
	if _modo == "pausa_fase1":
		nomes_paineis.insert(1, "salvar")
	for nome in nomes_paineis:
		_paineis[nome] = _montar_painel(nome)
		_camada.add_child(_paineis[nome])
	_montar_rodape()
	_montar_aviso()
	atualizar()
	mostrar_painel("menu")
	_animar_entrada()


func atualizar() -> void:
	## Recorde no canto + resumos de LOAD/SALVAR frescos.
	var dados := _save.recorde()
	if is_instance_valid(_chip_recorde):
		if dados.is_empty():
			_chip_recorde.visible = false
		else:
			_chip_recorde.visible = true
			_chip_recorde.text = "🏆 recorde: %s" % FormatacaoTempo.formatar(
				float(dados.get("melhor_tempo_total", 0.0)))
	for nome in ["load", "salvar"]:
		if _paineis.has(nome):
			var antigo := _paineis[nome] as Control
			var visivel := antigo.visible
			var novo := _montar_painel(nome)
			_camada.add_child(novo)
			_paineis[nome] = novo
			novo.visible = visivel
			antigo.queue_free()


func mostrar_painel(nome: String) -> void:
	_coluna_menu.visible = nome == "menu"
	for chave in _paineis:
		(_paineis[chave] as Control).visible = chave == nome
	var alvo: Control = _coluna_menu if nome == "menu" else _paineis[nome]
	var botoes := _botoes_de(alvo)
	for botao in botoes:
		if not botao.disabled:
			botao.grab_focus()
			break


func mostrar_aviso(texto: String) -> void:
	if not is_instance_valid(_aviso):
		return
	_aviso.text = texto
	_aviso.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.2)
	tween.tween_property(_aviso, "modulate:a", 0.0, 0.6)


func esconder() -> void:
	if is_instance_valid(_camada):
		_camada.queue_free()


func aberto() -> bool:
	return is_instance_valid(_camada)


func _unhandled_input(event: InputEvent) -> void:
	if not aberto():
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_ESCAPE and not _coluna_menu.visible:
		mostrar_painel("menu")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- fundo/título
func _montar_fundo(fundo: Texture2D) -> void:
	var arte := TextureRect.new()
	arte.texture = fundo
	arte.set_anchors_preset(Control.PRESET_FULL_RECT)
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_camada.add_child(arte)
	# Véu em degrade: escuro onde mora o texto, some sobre a arte
	var degrade := Gradient.new()
	degrade.set_color(0, Color(0.02, 0.05, 0.12, 0.92))
	degrade.set_color(1, Color(0.02, 0.05, 0.12, 0.0))
	var textura_degrade := GradientTexture2D.new()
	textura_degrade.gradient = degrade
	textura_degrade.width = 820
	textura_degrade.height = 648
	textura_degrade.fill_from = Vector2.ZERO
	textura_degrade.fill_to = Vector2.RIGHT
	var veu := TextureRect.new()
	veu.texture = textura_degrade
	veu.position = Vector2.ZERO
	veu.size = Vector2(820, 648)
	veu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada.add_child(veu)
	# Faixa inferior pra leitura do rodapé
	var faixa := ColorRect.new()
	faixa.color = Color(0.02, 0.05, 0.12, 0.55)
	faixa.position = Vector2(0, 600)
	faixa.size = Vector2(1152, 48)
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada.add_child(faixa)


func _montar_titulo() -> void:
	var the := _rotulo("THE", 30, Vector2(58, 30), Vector2(200, 40),
		HORIZONTAL_ALIGNMENT_LEFT)
	the.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_camada.add_child(the)
	var linha1 := _rotulo("INCRIDIBLE", 74, Vector2(52, 58), Vector2(640, 88),
		HORIZONTAL_ALIGNMENT_LEFT)
	linha1.add_theme_color_override("font_color", AZUL_TITULO)
	linha1.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.2))
	linha1.add_theme_constant_override("outline_size", 14)
	_camada.add_child(linha1)
	var linha2 := _rotulo("TI CREW", 88, Vector2(52, 132), Vector2(640, 104),
		HORIZONTAL_ALIGNMENT_LEFT)
	linha2.add_theme_color_override("font_color", AMARELO_TITULO)
	linha2.add_theme_color_override("font_outline_color", Color(0.16, 0.07, 0.0))
	linha2.add_theme_constant_override("outline_size", 16)
	_camada.add_child(linha2)
	# Etiqueta verde com a frase que vende o jogo
	var etiqueta := PanelContainer.new()
	etiqueta.position = Vector2(58, 242)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.1, 0.42, 0.12, 0.92)
	estilo.set_corner_radius_all(14)
	estilo.content_margin_left = 16
	estilo.content_margin_right = 16
	estilo.content_margin_top = 5
	estilo.content_margin_bottom = 7
	etiqueta.add_theme_stylebox_override("panel", estilo)
	var frase := _rotulo("A Rotina de um CLT médio", 23, Vector2.ZERO,
		Vector2(390, 34), HORIZONTAL_ALIGNMENT_LEFT)
	frase.add_theme_color_override("font_color", Color(0.92, 1.0, 0.9))
	etiqueta.add_child(frase)
	_camada.add_child(etiqueta)
	_chip_recorde = _rotulo("", 20, Vector2(782, 18), Vector2(340, 32),
		HORIZONTAL_ALIGNMENT_RIGHT)
	_chip_recorde.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	_camada.add_child(_chip_recorde)


func _montar_rodape() -> void:
	var controles := _rotulo(
		"Setas/A,D mover · Espaço/W pular · Shift/F peido-boost · café recarrega · ESC menu",
		17, Vector2(40, 610), Vector2(900, 28), HORIZONTAL_ALIGNMENT_LEFT)
	controles.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_camada.add_child(controles)
	var versao := _rotulo("v0.2 · Godot", 15, Vector2(1012, 612),
		Vector2(110, 24), HORIZONTAL_ALIGNMENT_RIGHT)
	versao.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_camada.add_child(versao)


func _montar_aviso() -> void:
	_aviso = _rotulo("", 24, Vector2(326, 556), Vector2(500, 36))
	_aviso.add_theme_color_override("font_color", Color(0.75, 1.0, 0.65))
	_aviso.modulate.a = 0.0
	_camada.add_child(_aviso)


func _animar_entrada() -> void:
	for i in _botoes_menu.size():
		var botao := _botoes_menu[i]
		var destino := botao.position.x
		botao.position.x = destino - 46.0
		botao.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_interval(0.07 * float(i))
		tween.tween_property(botao, "position:x", destino, 0.32) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(botao, "modulate:a", 1.0, 0.32)


# ---------------------------------------------------------------- menu/painéis
func _montar_coluna_menu() -> Control:
	var coluna := Control.new()
	coluna.set_anchors_preset(Control.PRESET_FULL_RECT)
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var opcoes: Array = [
		["▶  " + ("CONTINUAR" if _em_jogo else "INÍCIO"),
			func() -> void: inicio_pressionado.emit()],
	]
	if _modo == "pausa_fase2":
		# Na corrida não salva no meio: reinicia a fase ou carrega o save.
		opcoes.append(["🔁  REINICIAR A FASE",
			func() -> void: reiniciar_fase_pressionado.emit()])
	opcoes.append(["💾  LOAD", func() -> void: mostrar_painel("load")])
	if _modo == "pausa_fase1":
		# Salvar só a pé (fase 1 / antes de dirigir).
		opcoes.append(["📀  SALVAR", func() -> void: mostrar_painel("salvar")])
	opcoes.append_array([
		["⚙  CONFIGURAÇÕES", func() -> void: mostrar_painel("config")],
		["⭐  CRÉDITOS", func() -> void: mostrar_painel("creditos")],
	])
	var muitas := opcoes.size() >= 5
	var y := 292.0 if muitas else 334.0
	var altura := 48.0 if muitas else 54.0
	var passo := 56.0 if muitas else 64.0
	for i in opcoes.size():
		var botao := _botao(opcoes[i][0], Vector2(56, y), Vector2(392, altura),
			27 if muitas else 29, i == 0)
		botao.pressed.connect(opcoes[i][1])
		coluna.add_child(botao)
		_botoes_menu.append(botao)
		y += passo
	if _modo == "pausa_fase2":
		var nota := _rotulo("Na corrida não dá pra salvar: salve antes de dirigir ou ao chegar na Pif Paf.",
			16, Vector2(56, y + 2.0), Vector2(560, 26), HORIZONTAL_ALIGNMENT_LEFT)
		nota.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		coluna.add_child(nota)
	_ligar_vizinhos(_botoes_menu)
	return coluna


func _montar_painel(nome: String) -> Control:
	var painel := Control.new()
	painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cartao := PanelContainer.new()
	cartao.position = Vector2(96, 282)
	cartao.size = Vector2(560, 312)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = FUNDO_CARTAO
	estilo.set_corner_radius_all(20)
	estilo.border_color = Color(1.0, 0.72, 0.08, 0.65)
	estilo.set_border_width_all(2)
	estilo.content_margin_left = 30
	estilo.content_margin_right = 30
	estilo.content_margin_top = 20
	estilo.content_margin_bottom = 20
	cartao.add_theme_stylebox_override("panel", estilo)
	painel.add_child(cartao)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	cartao.add_child(caixa)
	match nome:
		"load":
			_conteudo_load(caixa)
		"salvar":
			_conteudo_salvar(caixa)
		"creditos":
			_conteudo_creditos(caixa)
		"config":
			_conteudo_config(caixa)
	painel.visible = false
	return painel


func _titulo_painel(caixa: VBoxContainer, texto: String) -> void:
	var titulo := _rotulo(texto, 34, Vector2.ZERO, Vector2(500, 44),
		HORIZONTAL_ALIGNMENT_LEFT)
	titulo.add_theme_color_override("font_color", AMARELO_TITULO)
	caixa.add_child(titulo)


func _texto_painel(caixa: VBoxContainer, texto: String, tamanho := 21) -> void:
	var rotulo := _rotulo(texto, tamanho, Vector2.ZERO, Vector2(500, 0),
		HORIZONTAL_ALIGNMENT_LEFT)
	rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caixa.add_child(rotulo)


func _conteudo_load(caixa: VBoxContainer) -> void:
	_titulo_painel(caixa, "💾 LOAD")
	var resumo := _save.ler_resumo()
	var tem_progresso := not _save.carregar().is_empty()
	if resumo.is_empty():
		_texto_painel(caixa,
			"Nenhum jogo salvo ainda.\nO Gla ainda não deixou registro por aqui...\nJogue um pouco e use SALVAR (ESC durante o jogo).")
	else:
		_texto_painel(caixa, "\n".join(resumo))
	var carregar := _botao("▶  CARREGAR JOGO", Vector2.ZERO, Vector2(500, 52), 26, true)
	carregar.disabled = not tem_progresso
	carregar.pressed.connect(func() -> void: carregar_pressionado.emit())
	caixa.add_child(carregar)
	if _save.existe_save():
		var apagar := _botao("🗑  APAGAR SAVE", Vector2.ZERO, Vector2(500, 46), 22)
		apagar.pressed.connect(func() -> void:
			apagar_save_pressionado.emit()
			atualizar()
			mostrar_painel("load")
			mostrar_aviso("Save apagado."))
		caixa.add_child(apagar)
	caixa.add_child(_botao_voltar())


func _conteudo_salvar(caixa: VBoxContainer) -> void:
	_titulo_painel(caixa, "📀 SALVAR")
	_texto_painel(caixa,
		"Salva o ponto atual: fase, vidas, cafés, tempo e cargas de peido-boost. " +
		"O recorde fica guardado junto, sem apagar.")
	var resumo := _save.ler_resumo()
	if not resumo.is_empty():
		_texto_painel(caixa, "Save atual:\n" + "\n".join(resumo), 19)
	var salvar := _botao("📀  SALVAR AGORA", Vector2.ZERO, Vector2(500, 52), 26, true)
	salvar.pressed.connect(func() -> void:
		salvar_pressionado.emit()
		atualizar()
		mostrar_painel("salvar")
		mostrar_aviso("Jogo salvo! 💾"))
	caixa.add_child(salvar)
	_texto_painel(caixa, "Arquivo: %s" % _save.caminho_absoluto(), 14)
	caixa.add_child(_botao_voltar())


func _conteudo_creditos(caixa: VBoxContainer) -> void:
	_titulo_painel(caixa, "⭐ CRÉDITOS")
	_texto_painel(caixa,
		"Criação e direção\nGabriel Santos Serafim (Seraffy)\n\n" +
		"Contribuições: kaiokash\nAssistência de programação: Muso\n\n" +
		"Feito com Godot Engine (grátis e open source).\n" +
		"Nenhum café foi desperdiçado na produção deste jogo. ☕")
	caixa.add_child(_botao_voltar())


func _conteudo_config(caixa: VBoxContainer) -> void:
	_titulo_painel(caixa, "⚙ CONFIGURAÇÕES")
	_rotulo_volume = _rotulo("", 22, Vector2.ZERO, Vector2(500, 32),
		HORIZONTAL_ALIGNMENT_LEFT)
	caixa.add_child(_rotulo_volume)
	_atualizar_rotulo_volume()
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = _config.volume
	slider.custom_minimum_size = Vector2(500, 30)
	slider.value_changed.connect(func(valor: float) -> void:
		_config.volume = int(valor)
		_atualizar_rotulo_volume()
		_config.salvar()
		configuracoes_alteradas.emit())
	caixa.add_child(slider)
	var mudo := _caixa("Mudo", _config.mudo)
	mudo.toggled.connect(func(ligado: bool) -> void:
		_config.mudo = ligado
		_config.salvar()
		configuracoes_alteradas.emit())
	caixa.add_child(mudo)
	var tela_cheia := _caixa("Tela cheia", _config.tela_cheia)
	tela_cheia.toggled.connect(func(ligado: bool) -> void:
		_config.tela_cheia = ligado
		_config.salvar()
		configuracoes_alteradas.emit())
	caixa.add_child(tela_cheia)
	_texto_painel(caixa, "Remapear teclas e gamepad: em breve", 17)
	caixa.add_child(_botao_voltar())


# ---------------------------------------------------------------- peças
func _rotulo(texto: String, tamanho: int, posicao: Vector2, dimensao: Vector2,
		alinhamento := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = alinhamento
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", Color.WHITE)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	rotulo.add_theme_constant_override("shadow_offset_x", 2)
	rotulo.add_theme_constant_override("shadow_offset_y", 2)
	rotulo.position = posicao
	rotulo.size = dimensao
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rotulo


func _botao(texto: String, posicao: Vector2, dimensao: Vector2, fonte: int,
		primario := false) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.alignment = HORIZONTAL_ALIGNMENT_LEFT
	botao.position = posicao
	botao.size = dimensao
	botao.custom_minimum_size = dimensao
	botao.add_theme_font_size_override("font_size", fonte)
	botao.add_theme_color_override("font_color", Color.WHITE)
	botao.add_theme_color_override("font_focus_color", Color(0.16, 0.1, 0.0))
	botao.add_theme_color_override("font_hover_color", Color(0.16, 0.1, 0.0))
	botao.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	for nome_estilo in ["normal", "hover", "focus", "pressed", "disabled"]:
		var estilo := StyleBoxFlat.new()
		match nome_estilo:
			"hover", "focus":
				estilo.bg_color = AMARELO_TITULO
			"pressed":
				estilo.bg_color = Color(0.85, 0.55, 0.05)
			"disabled":
				estilo.bg_color = Color(0.05, 0.1, 0.2, 0.45)
			_:
				estilo.bg_color = Color(0.75, 0.42, 0.04, 0.92) if primario \
					else FUNDO_BOTAO
		estilo.set_corner_radius_all(14)
		# Barra de destaque à esquerda: acende no foco
		estilo.border_color = VERDE_PEIDO if nome_estilo in ["hover", "focus"] \
			else Color(1, 1, 1, 0.14)
		estilo.border_width_left = 7
		estilo.border_width_top = 1
		estilo.border_width_right = 1
		estilo.border_width_bottom = 1
		estilo.content_margin_left = 22
		estilo.content_margin_right = 16
		botao.add_theme_stylebox_override(nome_estilo, estilo)
	# Mouse e teclado falando a mesma língua: passar o mouse foca o botão
	botao.mouse_entered.connect(func() -> void:
		if not botao.disabled:
			botao.grab_focus())
	return botao


func _botao_voltar() -> Button:
	var botao := _botao("◀  VOLTAR", Vector2.ZERO, Vector2(500, 46), 22)
	botao.pressed.connect(func() -> void: mostrar_painel("menu"))
	return botao


func _caixa(texto: String, ligado: bool) -> CheckBox:
	var caixa := CheckBox.new()
	caixa.text = texto
	caixa.button_pressed = ligado
	caixa.custom_minimum_size = Vector2(500, 36)
	caixa.add_theme_font_size_override("font_size", 23)
	caixa.add_theme_color_override("font_color", Color.WHITE)
	caixa.add_theme_color_override("font_focus_color", AMARELO_TITULO)
	caixa.add_theme_color_override("font_hover_color", AMARELO_TITULO)
	caixa.mouse_entered.connect(caixa.grab_focus)
	return caixa


func _atualizar_rotulo_volume() -> void:
	if is_instance_valid(_rotulo_volume):
		_rotulo_volume.text = "Volume: %d%%" % _config.volume


func _botoes_de(raiz: Control) -> Array[Button]:
	var encontrados: Array[Button] = []
	for filho in raiz.get_children():
		if filho is Button:
			encontrados.append(filho)
		elif filho is Control:
			encontrados.append_array(_botoes_de(filho))
	return encontrados


func _ligar_vizinhos(botoes: Array[Button]) -> void:
	# Setas cima/baixo circulam entre as opções do menu
	for i in botoes.size():
		var anterior := botoes[(i - 1 + botoes.size()) % botoes.size()]
		var proximo := botoes[(i + 1) % botoes.size()]
		botoes[i].focus_neighbor_top = botoes[i].get_path_to(anterior)
		botoes[i].focus_neighbor_bottom = botoes[i].get_path_to(proximo)
