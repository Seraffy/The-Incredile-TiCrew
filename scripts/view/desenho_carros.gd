class_name DesenhoCarros
extends DesenhoBase
## VIEW — arte dos carros da fase 2 desenhada por código, nas 3 vistas
## (traseira, frente e lateral, com a escada do Uno em todas).

func desenhar_girando(base: Vector2, largura: float, carro: Dictionary, rot_angulo: float, tempo_anim: float) -> void:
	# Turntable: 4 vistas com achatamento horizontal entre elas
	var vista := int(round(rot_angulo / (PI / 2.0))) % 4
	var squash := 0.18 + 0.82 * absf(cos(2.0 * rot_angulo))
	match vista:
		0:
			desenhar_traseira(base, largura, carro, 0.0, false, tempo_anim, squash)
		1:
			desenhar_lateral(base, largura, carro, false, squash)
		2:
			desenhar_frente(base, largura, carro, squash)
		3:
			desenhar_lateral(base, largura, carro, true, squash)


func desenhar_traseira(base: Vector2, largura: float, carro: Dictionary, inclinacao: float, freando: bool, tempo_anim: float, squash := 1.0) -> void:
	var w := largura
	var h := largura * 0.52
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	tela.draw_set_transform(base, inclinacao, Vector2(squash, 1.0))
	elipse(Vector2(0, 2), w * 0.54, h * 0.10, Color(0, 0, 0, 0.35))
	# Rodas
	tela.draw_rect(Rect2(-w / 2.0, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	tela.draw_rect(Rect2(w / 2.0 - w * 0.13, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	# Corpo
	tela.draw_colored_polygon(PackedVector2Array([
		Vector2(-w / 2.0, -h * 0.28), Vector2(-w / 2.0, -h * 0.60),
		Vector2(-w * 0.42, -h * 0.72), Vector2(w * 0.42, -h * 0.72),
		Vector2(w / 2.0, -h * 0.60), Vector2(w / 2.0, -h * 0.28),
	]), cor)
	tela.draw_rect(Rect2(-w / 2.0, -h * 0.34, w, h * 0.10), cor.darkened(0.3))
	if estilo == "uno":
		tela.draw_rect(Rect2(-w / 2.0, -h * 0.52, w, h * 0.07), Color(0.8, 0.18, 0.18))
		# Cabine quadradona de hatch
		tela.draw_rect(Rect2(-w * 0.37, -h * 1.0, w * 0.74, h * 0.30), cor)
		tela.draw_rect(Rect2(-w * 0.31, -h * 0.95, w * 0.62, h * 0.20), Color(0.32, 0.5, 0.66))
		# A ESCADA no teto (balança de leve com o movimento)
		var balanco := sin(tempo_anim * 7.0) * w * 0.008 + inclinacao * w * 0.25
		var ly1 := -h * 1.05
		var ly2 := -h * 1.13
		tela.draw_line(Vector2(-w * 0.34 + balanco, ly1), Vector2(w * 0.34 + balanco, ly1), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		tela.draw_line(Vector2(-w * 0.34 + balanco * 1.4, ly2), Vector2(w * 0.34 + balanco * 1.4, ly2), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		for i in 7:
			var rx := -w * 0.30 + i * w * 0.10 + balanco * 1.2
			tela.draw_line(Vector2(rx, ly2), Vector2(rx, ly1), Color(0.68, 0.68, 0.72), maxf(w * 0.01, 1.2))
	elif estilo == "chevette":
		# Sedã antigo: cabine quadrada, tampa do porta-malas e para-choque cromado
		tela.draw_rect(Rect2(-w * 0.34, -h * 0.98, w * 0.68, h * 0.28), cor)
		tela.draw_rect(Rect2(-w * 0.28, -h * 0.93, w * 0.56, h * 0.18), Color(0.4, 0.55, 0.6))
		tela.draw_rect(Rect2(-w * 0.44, -h * 0.74, w * 0.88, h * 0.045), cor.darkened(0.25))
		tela.draw_rect(Rect2(-w / 2.0, -h * 0.30, w, h * 0.07), Color(0.75, 0.77, 0.8))
	else:
		# Cabine inclinada dos esportivos
		tela.draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.38, -h * 0.70), Vector2(-w * 0.27, -h * 0.99),
			Vector2(w * 0.27, -h * 0.99), Vector2(w * 0.38, -h * 0.70),
		]), cor)
		tela.draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.31, -h * 0.74), Vector2(-w * 0.23, -h * 0.94),
			Vector2(w * 0.23, -h * 0.94), Vector2(w * 0.31, -h * 0.74),
		]), Color(0.32, 0.5, 0.66))
		if estilo in ["supra", "skyline", "ferrari"]:
			# Aerofólio grande
			tela.draw_rect(Rect2(-w * 0.19, -h * 0.86, w * 0.06, h * 0.18), Color(0.15, 0.15, 0.18))
			tela.draw_rect(Rect2(w * 0.13, -h * 0.86, w * 0.06, h * 0.18), Color(0.15, 0.15, 0.18))
			tela.draw_rect(Rect2(-w * 0.45, -h * 1.06, w * 0.90, h * 0.055), Color(0.15, 0.15, 0.18))
	# Lanternas (acendem mais forte freando)
	var cor_luz := Color(1.0, 0.2, 0.15) if freando else Color(0.7, 0.12, 0.12)
	if estilo == "skyline":
		# Lanternas redondas duplas, marca registrada
		for lx in [-0.40, -0.30, 0.30, 0.40]:
			tela.draw_circle(Vector2(w * lx, -h * 0.54), w * 0.038, cor_luz)
			tela.draw_arc(Vector2(w * lx, -h * 0.54), w * 0.038, 0, TAU, 20, cor.darkened(0.4), 2.0)
	else:
		tela.draw_rect(Rect2(-w * 0.46, -h * 0.58, w * 0.17, h * 0.09), cor_luz)
		tela.draw_rect(Rect2(w * 0.29, -h * 0.58, w * 0.17, h * 0.09), cor_luz)
	# Placa e escapamento
	tela.draw_rect(Rect2(-w * 0.11, -h * 0.47, w * 0.22, h * 0.11), Color(0.95, 0.95, 0.97))
	if w > 150.0 and String(carro.get("nome", "")) != "":
		texto_centro("GLA", 0, -h * 0.385, int(h * 0.09), Color(0.15, 0.2, 0.4))
	tela.draw_circle(Vector2(w * 0.32, -h * 0.16), maxf(w * 0.032, 1.5), Color(0.25, 0.25, 0.28))
	restaurar_transformacao()


func desenhar_frente(base: Vector2, largura: float, carro: Dictionary, squash := 1.0) -> void:
	var w := largura
	var h := largura * 0.52
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	tela.draw_set_transform(base, 0.0, Vector2(squash, 1.0))
	elipse(Vector2(0, 2), w * 0.54, h * 0.10, Color(0, 0, 0, 0.35))
	tela.draw_rect(Rect2(-w / 2.0, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	tela.draw_rect(Rect2(w / 2.0 - w * 0.13, -h * 0.34, w * 0.13, h * 0.34), Color(0.1, 0.1, 0.12))
	var topo := -h * 0.72
	if estilo == "ferrari":
		topo = -h * 0.58 # bem baixa e larga
	tela.draw_colored_polygon(PackedVector2Array([
		Vector2(-w / 2.0, -h * 0.28), Vector2(-w / 2.0, -h * 0.58),
		Vector2(-w * 0.42, topo), Vector2(w * 0.42, topo),
		Vector2(w / 2.0, -h * 0.58), Vector2(w / 2.0, -h * 0.28),
	]), cor)
	tela.draw_rect(Rect2(-w / 2.0, -h * 0.34, w, h * 0.10), cor.darkened(0.3))
	# Cabine / para-brisa
	if estilo == "uno":
		tela.draw_rect(Rect2(-w * 0.37, -h * 1.0, w * 0.74, h * 0.30), cor)
		tela.draw_rect(Rect2(-w * 0.31, -h * 0.95, w * 0.62, h * 0.20), Color(0.32, 0.5, 0.66))
		tela.draw_rect(Rect2(-w / 2.0, -h * 0.52, w, h * 0.07), Color(0.8, 0.18, 0.18))
		# A escada também aparece de frente
		tela.draw_line(Vector2(-w * 0.34, -h * 1.05), Vector2(w * 0.34, -h * 1.05), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		tela.draw_line(Vector2(-w * 0.34, -h * 1.13), Vector2(w * 0.34, -h * 1.13), Color(0.78, 0.78, 0.82), maxf(w * 0.012, 1.5))
		for i in 7:
			var rx := -w * 0.30 + i * w * 0.10
			tela.draw_line(Vector2(rx, -h * 1.13), Vector2(rx, -h * 1.05), Color(0.68, 0.68, 0.72), maxf(w * 0.01, 1.2))
	elif estilo == "chevette":
		tela.draw_rect(Rect2(-w * 0.34, -h * 0.98, w * 0.68, h * 0.28), cor)
		tela.draw_rect(Rect2(-w * 0.28, -h * 0.93, w * 0.56, h * 0.18), Color(0.4, 0.55, 0.6))
		tela.draw_rect(Rect2(-w / 2.0, -h * 0.30, w, h * 0.07), Color(0.75, 0.77, 0.8))
	else:
		var cab_topo := -h * 0.99 if estilo != "ferrari" else -h * 0.82
		tela.draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.38, topo + h * 0.02), Vector2(-w * 0.27, cab_topo),
			Vector2(w * 0.27, cab_topo), Vector2(w * 0.38, topo + h * 0.02),
		]), cor)
		tela.draw_colored_polygon(PackedVector2Array([
			Vector2(-w * 0.31, topo - h * 0.02), Vector2(-w * 0.23, cab_topo + h * 0.05),
			Vector2(w * 0.23, cab_topo + h * 0.05), Vector2(w * 0.31, topo - h * 0.02),
		]), Color(0.32, 0.5, 0.66))
	# Retrovisores (grudados na carroceria)
	tela.draw_rect(Rect2(-w * 0.535, -h * 0.68, w * 0.06, h * 0.09), cor.darkened(0.2))
	tela.draw_rect(Rect2(w * 0.475, -h * 0.68, w * 0.06, h * 0.09), cor.darkened(0.2))
	# Faróis e grade
	var cor_farol := Color(1.0, 0.95, 0.7)
	if estilo == "chevette":
		for lx in [-0.38, 0.38]:
			tela.draw_circle(Vector2(w * lx, -h * 0.52), w * 0.055, cor_farol)
			tela.draw_arc(Vector2(w * lx, -h * 0.52), w * 0.055, 0, TAU, 24, Color(0.6, 0.62, 0.65), 3.0)
		tela.draw_rect(Rect2(-w * 0.20, -h * 0.57, w * 0.40, h * 0.10), Color(0.2, 0.2, 0.22))
	elif estilo == "ferrari":
		tela.draw_rect(Rect2(-w * 0.44, -h * 0.50, w * 0.16, h * 0.07), cor_farol)
		tela.draw_rect(Rect2(w * 0.28, -h * 0.50, w * 0.16, h * 0.07), cor_farol)
		tela.draw_rect(Rect2(-w * 0.30, -h * 0.40, w * 0.60, h * 0.09), Color(0.12, 0.12, 0.14))
	else:
		tela.draw_rect(Rect2(-w * 0.46, -h * 0.58, w * 0.18, h * 0.09), cor_farol)
		tela.draw_rect(Rect2(w * 0.28, -h * 0.58, w * 0.18, h * 0.09), cor_farol)
		tela.draw_rect(Rect2(-w * 0.16, -h * 0.57, w * 0.32, h * 0.08), Color(0.18, 0.18, 0.2))
	# Placa
	tela.draw_rect(Rect2(-w * 0.11, -h * 0.47, w * 0.22, h * 0.11), Color(0.95, 0.95, 0.97))
	if w > 150.0 and String(carro.get("nome", "")) != "":
		texto_centro("GLA", 0, -h * 0.385, int(h * 0.09), Color(0.15, 0.2, 0.4))
	restaurar_transformacao()


func desenhar_lateral(base: Vector2, largura: float, carro: Dictionary, espelhado: bool, squash := 1.0, porta_aberta := 0.0) -> void:
	# Perfil lateral virado para a direita (espelhado vira para a esquerda)
	var l := largura * 1.55
	var h := largura * 0.46
	var cor: Color = carro.cor
	var estilo: String = carro.estilo
	tela.draw_set_transform(base, 0.0, Vector2(squash * (-1.0 if espelhado else 1.0), 1.0))
	elipse(Vector2(0, 2), l * 0.52, h * 0.10, Color(0, 0, 0, 0.35))
	# Rodas (atrás da carroceria vão os arcos escuros)
	for wx in [-l * 0.33, l * 0.33]:
		tela.draw_circle(Vector2(wx, -h * 0.25), h * 0.27, Color(0.08, 0.08, 0.1))
	# Carroceria por estilo (traseira em -l/2, frente em +l/2)
	match estilo:
		"uno":
			tela.draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.98),
				Vector2(-l * 0.06, -h * 0.98), Vector2(l * 0.16, -h * 0.62),
				Vector2(l / 2.0, -h * 0.55), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			tela.draw_rect(Rect2(-l * 0.44, -h * 0.92, l * 0.30, h * 0.24), Color(0.32, 0.5, 0.66))
			tela.draw_rect(Rect2(-l / 2.0, -h * 0.50, l, h * 0.06), Color(0.8, 0.18, 0.18))
			# Escada no teto, de perfil
			tela.draw_line(Vector2(-l * 0.44, -h * 1.03), Vector2(-l * 0.02, -h * 1.03), Color(0.78, 0.78, 0.82), 4.0)
			tela.draw_line(Vector2(-l * 0.44, -h * 1.11), Vector2(-l * 0.02, -h * 1.11), Color(0.78, 0.78, 0.82), 4.0)
			for i in 6:
				var rx := -l * 0.42 + i * l * 0.078
				tela.draw_line(Vector2(rx, -h * 1.11), Vector2(rx, -h * 1.03), Color(0.68, 0.68, 0.72), 3.0)
		"chevette":
			tela.draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.60),
				Vector2(-l * 0.20, -h * 0.62), Vector2(-l * 0.12, -h * 0.94),
				Vector2(l * 0.14, -h * 0.94), Vector2(l * 0.24, -h * 0.62),
				Vector2(l / 2.0, -h * 0.58), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			tela.draw_rect(Rect2(-l * 0.08, -h * 0.88, l * 0.18, h * 0.20), Color(0.4, 0.55, 0.6))
			tela.draw_circle(Vector2(l * 0.475, -h * 0.50), h * 0.075, Color(1.0, 0.95, 0.7)) # farol redondo
			tela.draw_rect(Rect2(l * 0.47, -h * 0.36, l * 0.045, h * 0.08), Color(0.75, 0.77, 0.8))
			tela.draw_rect(Rect2(-l * 0.515, -h * 0.36, l * 0.04, h * 0.08), Color(0.75, 0.77, 0.8))
			tela.draw_rect(Rect2(-l * 0.50, -h * 0.56, l * 0.03, h * 0.08), Color(0.7, 0.12, 0.12))
		"supra":
			tela.draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.66),
				Vector2(-l * 0.28, -h * 0.72), Vector2(-l * 0.18, -h * 0.92),
				Vector2(l * 0.08, -h * 0.92), Vector2(l * 0.30, -h * 0.60),
				Vector2(l / 2.0, -h * 0.50), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			tela.draw_rect(Rect2(-l * 0.14, -h * 0.87, l * 0.20, h * 0.18), Color(0.32, 0.5, 0.66))
			# Aerofólio grande
			tela.draw_rect(Rect2(-l * 0.50, -h * 1.02, l * 0.20, h * 0.05), Color(0.15, 0.15, 0.18))
			tela.draw_rect(Rect2(-l * 0.40, -h * 0.98, l * 0.04, h * 0.30), Color(0.15, 0.15, 0.18))
		"skyline":
			tela.draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.68),
				Vector2(-l * 0.26, -h * 0.70), Vector2(-l * 0.16, -h * 0.94),
				Vector2(l * 0.12, -h * 0.94), Vector2(l * 0.28, -h * 0.64),
				Vector2(l / 2.0, -h * 0.56), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			tela.draw_rect(Rect2(-l * 0.12, -h * 0.89, l * 0.20, h * 0.19), Color(0.32, 0.5, 0.66))
			tela.draw_rect(Rect2(-l * 0.51, -h * 0.92, l * 0.16, h * 0.05), Color(0.15, 0.15, 0.18))
			tela.draw_rect(Rect2(-l * 0.42, -h * 0.88, l * 0.04, h * 0.20), Color(0.15, 0.15, 0.18))
			# Lanternas redondas na traseira
			tela.draw_circle(Vector2(-l * 0.495, -h * 0.56), h * 0.05, Color(0.85, 0.15, 0.12))
			tela.draw_circle(Vector2(-l * 0.495, -h * 0.44), h * 0.05, Color(0.85, 0.15, 0.12))
		"ferrari":
			tela.draw_colored_polygon(PackedVector2Array([
				Vector2(-l / 2.0, -h * 0.30), Vector2(-l / 2.0, -h * 0.62),
				Vector2(-l * 0.34, -h * 0.66), Vector2(-l * 0.24, -h * 0.80),
				Vector2(l * 0.04, -h * 0.80), Vector2(l * 0.30, -h * 0.48),
				Vector2(l / 2.0, -h * 0.38), Vector2(l / 2.0, -h * 0.30),
			]), cor)
			tela.draw_rect(Rect2(-l * 0.20, -h * 0.76, l * 0.20, h * 0.14), Color(0.2, 0.3, 0.42))
			tela.draw_rect(Rect2(-l * 0.52, -h * 0.88, l * 0.20, h * 0.05), Color(0.15, 0.15, 0.18))
			tela.draw_rect(Rect2(-l * 0.42, -h * 0.84, l * 0.04, h * 0.20), Color(0.15, 0.15, 0.18))
			tela.draw_rect(Rect2(-l * 0.30, -h * 0.58, l * 0.14, h * 0.16), Color(0.1, 0.1, 0.12)) # entrada de ar
	# Porta do motorista (abre no embarque): da cintura para baixo + moldura do vidro
	var porta_x1 := -l * 0.03
	var porta_x2 := l * 0.13
	var porta_topo := -h * 0.62
	if porta_aberta > 0.03:
		tela.draw_rect(Rect2(porta_x1, porta_topo, porta_x2 - porta_x1, -h * 0.32 - porta_topo), Color(0.08, 0.08, 0.1))
		var recuo := (porta_x2 - porta_x1) * (1.0 - 0.55 * porta_aberta)
		var desce := porta_aberta * h * 0.10
		tela.draw_colored_polygon(PackedVector2Array([
			Vector2(porta_x2, porta_topo), Vector2(porta_x2, -h * 0.32),
			Vector2(porta_x2 - recuo, -h * 0.32 + desce), Vector2(porta_x2 - recuo, porta_topo + desce),
		]), cor.darkened(0.12))
	else:
		tela.draw_rect(Rect2(porta_x1, porta_topo, porta_x2 - porta_x1, -h * 0.32 - porta_topo), cor.darkened(0.18), false, 2.5)
		tela.draw_rect(Rect2(porta_x2 - l * 0.05, -h * 0.62, l * 0.035, h * 0.04), Color(0.15, 0.15, 0.18))
	# Rodas por cima da carroceria
	for wx in [-l * 0.33, l * 0.33]:
		tela.draw_circle(Vector2(wx, -h * 0.25), h * 0.23, Color(0.1, 0.1, 0.12))
		tela.draw_circle(Vector2(wx, -h * 0.25), h * 0.11, Color(0.7, 0.72, 0.76))
		tela.draw_circle(Vector2(wx, -h * 0.25), h * 0.045, Color(0.3, 0.3, 0.34))
	restaurar_transformacao()
