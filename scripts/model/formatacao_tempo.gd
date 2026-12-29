class_name FormatacaoTempo
extends RefCounted
## Formatação de tempo mm:ss compartilhada pelas duas fases
## (antes duplicada em main.gd e fase2_corrida.gd).

static func formatar(segundos: float) -> String:
	if segundos < 0.0:
		return "--:--"
	var s := int(segundos)
	return "%d:%02d" % [s / 60, s % 60]
