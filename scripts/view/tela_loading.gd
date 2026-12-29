class_name TelaLoading
extends Control
## VIEW — tela de loading entre o menu e o jogo (INÍCIO e LOAD).
## A cena já está carregada; o loading aqui é a transição honesta de
## "preparando a fase" com barra de progresso e dica, no espírito do
## jogo. Quem chama é o controller: await loading.mostrar("...").

const DURACAO := 1.1 ## segundos da barra de 0 a 100%

var _barra: ProgressBar
var _rotulo: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var fundo := ColorRect.new()
	fundo.color = Color(0.03, 0.06, 0.13)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	_rotulo = Label.new()
	_rotulo.text = "Carregando..."
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.add_theme_font_size_override("font_size", 40)
	_rotulo.add_theme_color_override("font_color", Color(1.0, 0.72, 0.08))
	_rotulo.position = Vector2(276, 250)
	_rotulo.size = Vector2(600, 56)
	add_child(_rotulo)
	_barra = ProgressBar.new()
	_barra.min_value = 0
	_barra.max_value = 100
	_barra.value = 0
	_barra.show_percentage = false
	_barra.position = Vector2(326, 330)
	_barra.size = Vector2(500, 26)
	var fundo_barra := StyleBoxFlat.new()
	fundo_barra.bg_color = Color(1, 1, 1, 0.14)
	fundo_barra.set_corner_radius_all(13)
	_barra.add_theme_stylebox_override("background", fundo_barra)
	var preenchimento := StyleBoxFlat.new()
	preenchimento.bg_color = Color(0.45, 0.85, 0.3)
	preenchimento.set_corner_radius_all(13)
	_barra.add_theme_stylebox_override("fill", preenchimento)
	add_child(_barra)
	var dica := Label.new()
	dica.text = "Dica: café recarrega o peido-boost ☕💨"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_font_size_override("font_size", 20)
	dica.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	dica.position = Vector2(276, 380)
	dica.size = Vector2(600, 32)
	add_child(dica)


func mostrar(texto: String) -> void:
	_rotulo.text = texto
	_barra.value = 0
	visible = true
	var tween := create_tween()
	tween.tween_property(_barra, "value", 100.0, DURACAO) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	if is_inside_tree():
		visible = false
