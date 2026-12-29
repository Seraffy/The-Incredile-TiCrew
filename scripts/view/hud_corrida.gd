class_name HudCorrida
extends Node
## VIEW — UI da fase 2 feita de nós Control: velocímetro, tempo/km e os
## botões da seleção de carro. Avisa o controller por sinais.

signal carro_anterior
signal carro_proximo
signal confirmar

var lbl_velocidade: Label
var lbl_tempo: Label
var btn_esq: Button
var btn_dir: Button
var btn_correr: Button
var _txt_velocidade := ""
var _txt_tempo := ""


func montar() -> void:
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
	btn_esq.pressed.connect(func() -> void: carro_anterior.emit())
	btn_dir = _botao_selecao("▶", Vector2(1020, 288), Vector2(76, 96))
	btn_dir.pressed.connect(func() -> void: carro_proximo.emit())
	btn_correr = _botao_selecao("CORRER ▶", Vector2(476, 598), Vector2(200, 44))
	btn_correr.pressed.connect(func() -> void: confirmar.emit())


func _botao_selecao(txt: String, pos: Vector2, tam: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE # ENTER confirma; foco no botão trocava o carro junto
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


func atualizar_visibilidade(estado_nome: String) -> void:
	var selecao := estado_nome == "selecao"
	btn_esq.visible = selecao
	btn_dir.visible = selecao
	btn_correr.visible = selecao
	var hud := estado_nome in ["contagem", "corrida", "chegada"]
	lbl_velocidade.visible = hud
	lbl_tempo.visible = hud


func atualizar_labels(corrida: EstadoCorrida, dados: DadosCarros) -> void:
	if corrida.estado == EstadoCorrida.Estado.SELECAO:
		return
	# Só reescreve o texto dos labels quando ele realmente muda
	var kmh := int(corrida.speed / corrida.max_speed * float(dados.carro(corrida.carro_idx).vel_exibida))
	var txt_vel := "%d km/h" % kmh
	if txt_vel != _txt_velocidade:
		_txt_velocidade = txt_vel
		lbl_velocidade.text = txt_vel
	var restante := Pista.DISTANCIA_KM * (1.0 - corrida.pista.progresso(corrida.distancia + corrida.player_z))
	var txt_tempo := "Tempo: %s\nFaltam: %.1f km" % [
		FormatacaoTempo.formatar(corrida.tempo_corrida), restante]
	if txt_tempo != _txt_tempo:
		_txt_tempo = txt_tempo
		lbl_tempo.text = txt_tempo
