class_name DadosCarros
extends RefCounted
## MODEL — catálogo dos carros selecionáveis da fase 2 (dados puros,
## sem nós de tela). Atributos distintos de propósito; pra balancear,
## mexa nos números daqui.

var carros: Array = [
	{"nome": "Uno com Escada", "estilo": "uno", "cor": Color(0.94, 0.94, 0.96),
		"vel": 0.90, "acel": 1.25, "aderencia": 0.85, "vel_exibida": 185,
		"stats": [7, 10, 8],
		"desc": "O carro mais rápido do Brasil. A escada é aerodinâmica (confia)."},
	{"nome": "Chevette Antigo", "estilo": "chevette", "cor": Color(0.55, 0.62, 0.35),
		"vel": 0.72, "acel": 0.85, "aderencia": 0.55, "vel_exibida": 140,
		"stats": [5, 7, 4],
		"desc": "Clássico raiz: devagar, mas chega com estilo e cheiro de gasolina."},
	{"nome": "Supra Turbo", "estilo": "supra", "cor": Color(0.95, 0.5, 0.12),
		"vel": 1.00, "acel": 1.05, "aderencia": 0.80, "vel_exibida": 250,
		"stats": [8, 8, 7],
		"desc": "Clássico dos anos 90, equilíbrio perfeito."},
	{"nome": "Skyline GT-R", "estilo": "skyline", "cor": Color(0.15, 0.35, 0.85),
		"vel": 1.05, "acel": 1.00, "aderencia": 1.00, "vel_exibida": 290,
		"stats": [9, 8, 10],
		"desc": "Gruda nas curvas como se tivesse cola."},
	{"nome": "Ferrari F40", "estilo": "ferrari", "cor": Color(0.85, 0.08, 0.08),
		"vel": 1.15, "acel": 1.10, "aderencia": 0.60, "vel_exibida": 324,
		"stats": [10, 9, 5],
		"desc": "Um foguete com rodas. Segura firme!"},
]

func quantidade() -> int:
	return carros.size()


func carro(indice: int) -> Dictionary:
	return carros[clampi(indice, 0, carros.size() - 1)]
