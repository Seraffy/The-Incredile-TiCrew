class_name DesenhoBase
extends RefCounted
## VIEW — primitivas de desenho compartilhadas da fase 2 (texto centrado,
## elipse, quadrilátero). Desenha sobre o CanvasItem `tela` recebido.
## `deslocamento_base` é a tremida de tela: as vistas do carro restauram
## a transformação para ela (antes restauravam para zero e a tremida
## sumia no meio do frame, depois do primeiro carro do tráfego).

var tela: CanvasItem
var fonte: Font
var deslocamento_base := Vector2.ZERO


func _init(item: CanvasItem, fonte_da_tela: Font) -> void:
	tela = item
	fonte = fonte_da_tela


func restaurar_transformacao() -> void:
	tela.draw_set_transform(deslocamento_base, 0.0, Vector2.ONE)


func texto_centro(txt: String, cx: float, y: float, tamanho: int, cor: Color) -> void:
	var w := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	tela.draw_string(fonte, Vector2(cx - w / 2.0, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho, cor)


func elipse(centro: Vector2, rx: float, ry: float, cor: Color) -> void:
	var pontos := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pontos.append(centro + Vector2(cos(a) * rx, sin(a) * ry))
	tela.draw_colored_polygon(pontos, cor)


func quad(x1: float, y1: float, x2: float, y2: float, x3: float, y3: float, x4: float, y4: float, cor: Color) -> void:
	tela.draw_colored_polygon(PackedVector2Array([Vector2(x1, y1), Vector2(x2, y2), Vector2(x3, y3), Vector2(x4, y4)]), cor)
