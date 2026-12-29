class_name Configuracoes
extends RefCounted
## MODEL — configurações do jogador (volume, mudo, tela cheia),
## persistidas em user://configuracoes.cfg via ConfigFile.
## Sem nós de tela: quem mostra é a view do menu, quem aplica no
## sistema (áudio/janela) é o aplicar() daqui.

const CAMINHO := "user://configuracoes.cfg"
const SECAO := "geral"

var volume := 80 ## 0 a 100
var mudo := false
var tela_cheia := false


func carregar() -> void:
	var arquivo := ConfigFile.new()
	if arquivo.load(CAMINHO) != OK:
		return # primeira vez: fica nos padrões
	volume = clampi(int(arquivo.get_value(SECAO, "volume", volume)), 0, 100)
	mudo = bool(arquivo.get_value(SECAO, "mudo", mudo))
	tela_cheia = bool(arquivo.get_value(SECAO, "tela_cheia", tela_cheia))


func salvar() -> void:
	var arquivo := ConfigFile.new()
	arquivo.set_value(SECAO, "volume", volume)
	arquivo.set_value(SECAO, "mudo", mudo)
	arquivo.set_value(SECAO, "tela_cheia", tela_cheia)
	if arquivo.save(CAMINHO) != OK:
		push_warning("Não foi possível salvar as configurações em " + CAMINHO)


func aplicar() -> void:
	# Áudio: barramento Master (volume em dB, não fração)
	var barramento := AudioServer.get_bus_index("Master")
	if barramento >= 0:
		AudioServer.set_bus_mute(barramento, mudo or volume <= 0)
		AudioServer.set_bus_volume_db(barramento, linear_to_db(maxf(volume, 1) / 100.0))
	# Janela: tela cheia ou janela (em headless não faz nada, sem erro)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if tela_cheia
			else DisplayServer.WINDOW_MODE_WINDOWED)
