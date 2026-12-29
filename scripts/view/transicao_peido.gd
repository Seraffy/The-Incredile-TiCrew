class_name TransicaoPeido
extends Control
## VIEW — transição entre telas no espírito do jogo: uma nuvem verde
## de peido cresce da tela inteira, cobre tudo, e depois dissipa.
## Uso: await transicao.cobrir() -> troca a tela -> transicao.descobrir()

const DURACAO := 0.55 ## segundos pra cobrir (e o mesmo pra descobrir)

var _progresso := 0.0 ## 0 = tela livre, 1 = nuvem cobrindo tudo
var _tween: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func cobrir() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP # bloqueia clique no meio da transição
	await _animar(1.0)


func descobrir() -> void:
	await _animar(0.0)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _animar(destino: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_definir_progresso, _progresso, destino, DURACAO) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await _tween.finished


func _definir_progresso(valor: float) -> void:
	_progresso = valor
	queue_redraw()


func _draw() -> void:
	if _progresso <= 0.0:
		return
	var tamanho := get_rect().size
	# Fundo verde-escuro que fecha junto com a nuvem
	draw_rect(Rect2(Vector2.ZERO, tamanho),
		Color(0.08, 0.22, 0.1, _progresso))
	# Bolhas da nuvem crescendo de pontos fixos espalhados pela tela
	var centros: Array[Vector2] = [
		Vector2(0.5, 0.55), Vector2(0.2, 0.35), Vector2(0.8, 0.3),
		Vector2(0.35, 0.8), Vector2(0.68, 0.78), Vector2(0.08, 0.75),
		Vector2(0.92, 0.68), Vector2(0.5, 0.12),
	]
	var raio_max := tamanho.length() * 0.42
	for i in centros.size():
		var atraso := float(i) * 0.05
		var fracao := clampf((_progresso - atraso) / (1.0 - atraso), 0.0, 1.0)
		if fracao <= 0.0:
			continue
		var centro := Vector2(centros[i].x * tamanho.x, centros[i].y * tamanho.y)
		var raio := raio_max * fracao
		draw_circle(centro, raio, Color(0.35, 0.75, 0.3, 0.55 * _progresso))
		draw_circle(centro + Vector2(-raio * 0.25, -raio * 0.2), raio * 0.62,
			Color(0.55, 0.9, 0.45, 0.5 * _progresso))
