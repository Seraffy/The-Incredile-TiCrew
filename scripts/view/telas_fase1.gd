class_name TelasFase1
extends Node
## VIEW — tela final (Sad Glaydson no escritório: chegou, agora trabalha).
## A capa/menu mora em menu_principal.gd.


func mostrar_final(tela_final: Texture2D, txt: String) -> void:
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


