class_name RegistroSave
extends RefCounted
## MODEL — save do jogo, de verdade.
##
## Onde salva: user://save.cfg — a pasta de dados do jogo que o Godot
## cria fora da pasta do projeto (sobrevive a atualização e export):
##   Windows: %APPDATA%\Godot\app_userdata\The Incridible Ticrew\
##   Linux:   ~/.local/share/godot/app_userdata/The Incridible Ticrew/
##   macOS:   ~/Library/Application Support/Godot/app_userdata/The Incridible Ticrew/
## Formato: ConfigFile (texto simples, dá pra abrir no bloco de notas).
## Nunca carregamos .tres/.res de save: recurso pode embutir script.
##
## O que vai dentro:
##   [meta]      versão do formato + quando salvou
##   [progresso] ponto do jogo (fase1/carro), vidas, cafés, tempos,
##               respawn, posição do Gla e cargas de peido-boost
##   [recorde]   melhor tempo total/fase1/corrida, vitórias
## Configurações (volume etc.) ficam em arquivo próprio
## (configuracoes.gd): apagar o save não apaga as configurações.

const CAMINHO := "user://save.cfg"
const VERSAO_FORMATO := 1


func existe_save() -> bool:
	return FileAccess.file_exists(CAMINHO)


func caminho_absoluto() -> String:
	## Caminho real no disco, pra mostrar ao jogador onde o save mora.
	return ProjectSettings.globalize_path(CAMINHO)


func salvar(progresso: Dictionary) -> bool:
	## Grava o progresso mantendo o recorde que já existia.
	var arquivo := ConfigFile.new()
	arquivo.load(CAMINHO) # se não existir, começa vazio sem erro fatal
	arquivo.set_value("meta", "versao", VERSAO_FORMATO)
	arquivo.set_value("meta", "salvo_em", int(Time.get_unix_time_from_system()))
	for chave in progresso:
		arquivo.set_value("progresso", chave, progresso[chave])
	if arquivo.save(CAMINHO) != OK:
		push_warning("Não foi possível salvar em " + CAMINHO)
		return false
	return true


func carregar() -> Dictionary:
	## Progresso salvo, ou {} se não há save legível.
	if not existe_save():
		return {}
	var arquivo := ConfigFile.new()
	if arquivo.load(CAMINHO) != OK:
		return {}
	var progresso := {}
	for chave in arquivo.get_section_keys("progresso"):
		progresso[chave] = arquivo.get_value("progresso", chave)
	return progresso


func apagar() -> bool:
	## Apaga progresso E recorde (as configurações ficam).
	if not existe_save():
		return false
	return DirAccess.remove_absolute(caminho_absoluto()) == OK


func registrar_resultado(tempo_total: float, tempo_fase1: float,
		tempo_corrida: float, carro_nome: String) -> bool:
	## Fim de jogo: atualiza recorde/vitórias e grava. Retorna true se
	## foi o melhor tempo total até hoje.
	var arquivo := ConfigFile.new()
	arquivo.load(CAMINHO)
	var melhor := float(arquivo.get_value("recorde", "melhor_tempo_total", 0.0))
	var novo_recorde := melhor <= 0.0 or tempo_total < melhor
	if novo_recorde:
		arquivo.set_value("recorde", "melhor_tempo_total", tempo_total)
		arquivo.set_value("recorde", "carro_do_recorde", carro_nome)
	var melhor_fase1 := float(arquivo.get_value("recorde", "melhor_tempo_fase1", 0.0))
	if melhor_fase1 <= 0.0 or tempo_fase1 < melhor_fase1:
		arquivo.set_value("recorde", "melhor_tempo_fase1", tempo_fase1)
	var melhor_corrida := float(arquivo.get_value("recorde", "melhor_tempo_corrida", 0.0))
	if melhor_corrida <= 0.0 or tempo_corrida < melhor_corrida:
		arquivo.set_value("recorde", "melhor_tempo_corrida", tempo_corrida)
	arquivo.set_value("recorde", "vitorias",
		int(arquivo.get_value("recorde", "vitorias", 0)) + 1)
	arquivo.set_value("meta", "versao", VERSAO_FORMATO)
	arquivo.set_value("meta", "salvo_em", int(Time.get_unix_time_from_system()))
	if arquivo.save(CAMINHO) != OK:
		push_warning("Não foi possível salvar o recorde em " + CAMINHO)
	return novo_recorde


func recorde() -> Dictionary:
	if not existe_save():
		return {}
	var arquivo := ConfigFile.new()
	if arquivo.load(CAMINHO) != OK or not arquivo.has_section("recorde"):
		return {}
	var dados := {}
	for chave in arquivo.get_section_keys("recorde"):
		dados[chave] = arquivo.get_value("recorde", chave)
	return dados


func ler_resumo() -> Array[String]:
	## Linhas legíveis pra tela de LOAD/SALVAR. Vazio = nenhum save.
	var progresso := carregar()
	var dados_recorde := recorde()
	if progresso.is_empty() and dados_recorde.is_empty():
		return []
	var linhas: Array[String] = []
	if not progresso.is_empty():
		var ponto := str(progresso.get("ponto", "fase1"))
		linhas.append("Ponto salvo: %s" % (
			"chegou no carro" if ponto == "carro" else "fase 1, a pé"))
		linhas.append("Vidas: %d   Cafés: %d" % [
			int(progresso.get("vidas", 3)), int(progresso.get("cafes", 0))])
		linhas.append("Tempo da fase 1: %s" % FormatacaoTempo.formatar(
			float(progresso.get("tempo", 0.0))))
	if not dados_recorde.is_empty():
		linhas.append("Melhor tempo total: %s (%s)" % [
			FormatacaoTempo.formatar(float(dados_recorde.get("melhor_tempo_total", 0.0))),
			str(dados_recorde.get("carro_do_recorde", "?"))])
		linhas.append("Vitórias: %d" % int(dados_recorde.get("vitorias", 0)))
	return linhas
