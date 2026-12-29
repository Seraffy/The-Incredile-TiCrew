class_name EstadoFase1
extends RefCounted
## MODEL — estado e regras da fase 1 (a pé até o carro) e do fluxo geral
## do jogo. Sem nós de tela: quem desenha é a view, quem orquestra é o
## main.gd.

const CHAO_Y := 520.0 ## topo do chão
const FIM_X := 5000.0 ## onde fica a garagem com o carro do Gla

var vidas := 3
var cafes := 0
var tempo := 0.0
var comecou := false
var jogando := false
var respawn := Vector2(140, CHAO_Y - 80)

# Transição para a fase 2 (corrida)
var fase1_concluida := false
var tempo_fase1 := 0.0
var fase2_ativa := false
var corrida_concluida := false


func registrar_dano() -> bool:
	## Tira 1 vida. Retorna true se acabou o jogo.
	vidas -= 1
	return vidas <= 0


func registrar_checkpoint(x: float) -> bool:
	## Move o respawn pro ponto de ônibus. Retorna true se mudou agora.
	if respawn.x >= x:
		return false
	respawn = Vector2(x, CHAO_Y - 80)
	return true


func concluir_fase1() -> void:
	jogando = false
	fase1_concluida = true
	tempo_fase1 = tempo
