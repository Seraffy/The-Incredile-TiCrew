class_name DesenhoSelecao
extends DesenhoBase
## VIEW — telas antes da corrida: garagem de seleção (turntable),
## transição de saída e embarque do Gla no carro. Só lê o model.

const LARGURA := EstadoCorrida.LARGURA
const ALTURA := EstadoCorrida.ALTURA

var corrida: EstadoCorrida
var dados: DadosCarros
var carros_desenho: DesenhoCarros
var gla_frames: SpriteFrames ## frames do Gla vindos da fase 1 (pode ser nulo)


func desenhar_selecao() -> void:
	# Garagem: parede escura + chão com holofote
	for i in 8:
		var c := Color(0.10, 0.12, 0.20).lerp(Color(0.20, 0.22, 0.32), float(i) / 7.0)
		tela.draw_rect(Rect2(0, i * 60, LARGURA, 60), c)
	tela.draw_rect(Rect2(0, 472, LARGURA, ALTURA - 472), Color(0.14, 0.14, 0.17))
	tela.draw_line(Vector2(0, 472), Vector2(LARGURA, 472), Color(0.4, 0.42, 0.5), 3.0)
	elipse(Vector2(576, 478), 340, 42, Color(1, 1, 1, 0.10))
	texto_centro("ESCOLHA SEU CARRO", 576, 56, 40, Color(1.0, 0.85, 0.25))
	texto_centro("◀ ▶ para trocar  •  ENTER para correr", 576, 86, 19, Color(0.75, 0.78, 0.85))
	var carro := dados.carro(corrida.carro_idx)
	texto_centro(carro.nome, 576, 132, 46, Color.WHITE)
	carros_desenho.desenhar_girando(Vector2(576, 478), 540.0, carro, corrida.rot_angulo, corrida.tempo_total)
	texto_centro("Vel. máxima: %d km/h" % int(carro.vel_exibida), 576, 494, 20, Color(1.0, 0.9, 0.4))
	# Barras de stats
	var nomes := ["Velocidade", "Aceleração", "Curva"]
	for i in 3:
		var y := 506.0 + i * 22.0
		var valor: int = carro.stats[i]
		tela.draw_string(fonte, Vector2(356, y + 15), nomes[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.88, 0.95))
		tela.draw_rect(Rect2(500, y, 300, 15), Color(0.25, 0.27, 0.35))
		var cor := Color(0.35, 0.85, 0.35) if valor >= 8 else (Color(0.95, 0.8, 0.25) if valor >= 6 else Color(0.9, 0.4, 0.3))
		tela.draw_rect(Rect2(500, y, 300.0 * valor / 10.0, 15), cor)
	texto_centro(carro.desc, 576, 586, 20, Color(0.9, 0.92, 0.98))


func desenhar_transicao() -> void:
	# O carro acelera saindo da garagem e a tela escurece
	for i in 8:
		var c := Color(0.10, 0.12, 0.20).lerp(Color(0.20, 0.22, 0.32), float(i) / 7.0)
		tela.draw_rect(Rect2(0, i * 60, LARGURA, 60), c)
	tela.draw_rect(Rect2(0, 472, LARGURA, ALTURA - 472), Color(0.14, 0.14, 0.17))
	tela.draw_line(Vector2(0, 472), Vector2(LARGURA, 472), Color(0.4, 0.42, 0.5), 3.0)
	elipse(Vector2(576, 478), 340, 42, Color(1, 1, 1, 0.10))
	var p := clampf(corrida.transicao_t / 1.2, 0.0, 1.0)
	var carro := dados.carro(corrida.carro_idx)
	var cx := 576.0 + p * p * 820.0
	var tam := lerpf(540.0, 430.0, p)
	# Linhas de velocidade
	if p > 0.25:
		for i in 7:
			var ly := 300.0 + i * 26.0 + sin(corrida.tempo_total * 30.0 + i) * 4.0
			var lx := cx - tam * 0.85 - p * 160.0
			tela.draw_line(Vector2(lx, ly), Vector2(lx + 90.0 + p * 120.0, ly), Color(1, 1, 1, 0.35 * p), 3.0)
	carros_desenho.desenhar_lateral(Vector2(cx, 478), tam, carro, false, 1.0)
	texto_centro(carro.nome + "!", 576, 120, 40, Color(1.0, 0.85, 0.25))
	# Escurece no fim
	var escuro := smoothstep(0.72, 1.0, p)
	if escuro > 0.0:
		tela.draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0, 0, 0, escuro))


func desenhar_embarque() -> void:
	# Vista lateral: Gla caminha até o carro, entra, dá a partida
	var t := corrida.embarque_t
	# Céu da manhã e rua
	for i in 8:
		var c := Color(0.45, 0.68, 0.98).lerp(Color(0.85, 0.92, 1.0), float(i) / 7.0)
		tela.draw_rect(Rect2(0, i * 60, LARGURA, 60), c)
	tela.draw_circle(Vector2(130, 90), 30, Color(1.0, 0.88, 0.35))
	tela.draw_rect(Rect2(0, 480, LARGURA, 168), Color(0.42, 0.42, 0.46)) # rua
	tela.draw_rect(Rect2(0, 470, LARGURA, 12), Color(0.55, 0.55, 0.58)) # calçada
	for i in 12:
		tela.draw_rect(Rect2(i * 110 + 20, 556, 56, 8), Color(0.95, 0.9, 0.5, 0.7))
	texto_centro("Hora de ir pra Pif Paf!", 576, 60, 30, Color(0.12, 0.25, 0.45))
	var carro := dados.carro(corrida.carro_idx)
	var carro_base := Vector2(700, 478)
	var porta := 0.0
	if t >= 1.6 and t < 2.0:
		porta = (t - 1.6) / 0.4
	elif t >= 2.0 and t < 2.3:
		porta = 1.0 - (t - 2.0) / 0.3
	# Baforadas do escapamento na partida
	if t >= 2.3:
		for i in 5:
			var fase := fposmod((t - 2.3) * 1.6 + i * 0.22, 1.1)
			var px := carro_base.x - 415.0 - fase * 60.0
			var py := 462.0 - fase * 26.0
			tela.draw_circle(Vector2(px, py), 8.0 + fase * 22.0, Color(0.75, 0.75, 0.78, 0.5 * (1.0 - fase)))
	var treme := 0.0
	if t >= 3.2:
		treme = sin(corrida.tempo_total * 55.0) * 1.6
	carros_desenho.desenhar_lateral(carro_base + Vector2(0, treme), 520.0, carro, false, 1.0, porta)
	# O Gla caminhando até a porta
	var porta_x := carro_base.x + 40.0
	if t < 2.0:
		var gx := lerpf(170.0, porta_x, clampf(t / 1.6, 0.0, 1.0))
		var entrando := clampf((t - 1.7) / 0.3, 0.0, 1.0)
		var escala_gla := 1.0 - entrando * 0.35
		desenhar_gla(Vector2(gx + entrando * 26.0, 478), escala_gla, t < 1.6)
	texto_centro("[ENTER] pular", 1050, 630, 17, Color(1, 1, 1, 0.75))
	# Clareia a partir do preto da transição
	if t < 0.3:
		tela.draw_rect(Rect2(0, 0, LARGURA, ALTURA), Color(0, 0, 0, 1.0 - t / 0.3))


func desenhar_gla(base: Vector2, escala: float, caminhando: bool) -> void:
	var altura := 152.0 * escala
	var balanco := sin(corrida.tempo_total * 11.0) * 3.0 if caminhando else 0.0
	if gla_frames and gla_frames.has_animation("Gla_Corre"):
		var total := gla_frames.get_frame_count("Gla_Corre")
		var idx := int(corrida.tempo_total * 9.0) % maxi(total, 1) if caminhando else 0
		var tex := gla_frames.get_frame_texture("Gla_Corre", idx)
		if tex:
			var larg := altura * tex.get_width() / maxf(tex.get_height(), 1.0)
			tela.draw_texture_rect(tex, Rect2(base.x - larg / 2.0, base.y - altura + balanco, larg, altura), false)
			return
	# Reserva: Gla desenhado por código (camiseta azul, joinha)
	var pe := sin(corrida.tempo_total * 11.0) * 9.0 * escala if caminhando else 0.0
	tela.draw_circle(base + Vector2(0, -altura * 0.88), altura * 0.13, Color(0.98, 0.76, 0.55)) # cabeça
	tela.draw_rect(Rect2(base.x - altura * 0.16, base.y - altura * 0.78, altura * 0.32, altura * 0.42), Color(0.12, 0.4, 0.85)) # camiseta
	tela.draw_rect(Rect2(base.x - altura * 0.14, base.y - altura * 0.38, altura * 0.11, altura * 0.38 - pe), Color(0.2, 0.3, 0.4))
	tela.draw_rect(Rect2(base.x + altura * 0.03, base.y - altura * 0.38, altura * 0.11, altura * 0.38 + pe), Color(0.2, 0.3, 0.4))
