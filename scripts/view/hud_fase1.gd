class_name HudFase1
extends CanvasLayer
## VIEW — HUD da fase 1 (vidas, cafés, ícones do peido-boost, relógio,
## objetivo, controles) e o painel de mensagens (overlay).

const TAMANHO_TELA := Vector2(1152, 648)

var hud_vidas: Label
var hud_cafes: Label
var hud_boost: Label
var hud_boost_icones: Array[TextureRect] = []
var hud_boost_anterior: int = -1
var hud_tempo: Label
var overlay: PanelContainer
var overlay_texto: Label


func _criar_texto(txt: String, x: float, y: float, tamanho := 28, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = Vector2(x, y)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	add_child(l)
	return l


func definir_tempo(txt: String) -> void:
	hud_tempo.text = txt


func esconder_itens_exceto_overlay() -> void:
	# Na tela final só o painel continua (atrás da arte do escritório)
	for filho in get_children():
		if filho != overlay:
			filho.visible = false


func montar(boost_max: int) -> void:
	hud_vidas = _criar_texto("", 24, 16, 32, Color(0.75, 0.15, 0.2))
	hud_cafes = _criar_texto("", 24, 56, 32, Color(0.45, 0.28, 0.12))
	hud_boost = _criar_texto("Peido-boost:", 24, 96, 32, Color(0.3, 0.55, 0.2))
	# Ícones de peido: um por carga do boost (aceso = carga disponível)
	var caixa_icones := HBoxContainer.new()
	caixa_icones.position = Vector2(250, 90)
	caixa_icones.add_theme_constant_override("separation", 6)
	add_child(caixa_icones)
	var textura_peido: Texture2D = null
	if ResourceLoader.exists("res://Arts/sprites/peido_icone.png"):
		textura_peido = load("res://Arts/sprites/peido_icone.png")
	if textura_peido:
		for i in boost_max:
			var icone := TextureRect.new()
			icone.texture = textura_peido
			icone.custom_minimum_size = Vector2(46, 46)
			icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icone.pivot_offset = Vector2(23, 23)
			caixa_icones.add_child(icone)
			hud_boost_icones.append(icone)
		_criar_texto("(Shift/F)", 412, 101, 24, Color(0.3, 0.55, 0.2))
	hud_tempo = _criar_texto("", 880, 16, 32, Color(0.15, 0.25, 0.45))
	_criar_texto("Objetivo: chegar no CARRO →", 330, 16, 28, Color(0.15, 0.25, 0.45))
	_criar_texto("Setas/A,D: mover   Espaço/W: pular   Shift/F: peido-boost   café recarrega o boost", 24, 606, 20, Color.WHITE)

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
	add_child(overlay)


func mostrar_overlay(txt: String) -> void:
	overlay_texto.text = txt
	overlay.visible = true
	overlay.reset_size()
	overlay.position = (TAMANHO_TELA - overlay.size) / 2.0


func atualizar(vidas: int, cafes: int, cafes_total: int, boost_atual: int, boost_max: int) -> void:
	hud_vidas.text = "Vidas: " + "♥".repeat(maxi(vidas, 0))
	hud_cafes.text = "Cafés: %d/%d" % [cafes, cafes_total]
	if hud_boost:
		var atual: int = boost_atual
		var maximo: int = boost_max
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
