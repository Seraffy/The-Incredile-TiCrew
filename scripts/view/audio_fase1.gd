class_name AudioFase1
extends Node
## VIEW — áudio da fase 1: tema em loop e efeitos de arquivo
## (pulo, dano, café, vitória, derrota, peido). Arquivo faltando só
## gera aviso; o jogo abre mesmo assim.

var sons: Dictionary = {}


func _musica() -> AudioStreamPlayer:
	# Acesso seguro ao player de música (pode não existir se algo falhar)
	return sons.get("musica") as AudioStreamPlayer


func tocar_musica() -> void:
	var musica := _musica()
	if musica and not musica.playing:
		musica.play()


func parar_musica() -> void:
	var musica := _musica()
	if musica:
		musica.stop()


func montar() -> void:
	var caminho_musica := "res://audio/tema.mp3"

	if ResourceLoader.exists(caminho_musica):
		var tema = load(caminho_musica)

		if tema != null:
			if tema is AudioStreamMP3:
				tema.loop = true

			var musica := AudioStreamPlayer.new()
			musica.stream = tema
			musica.volume_db = -8.0
			add_child(musica)
			sons["musica"] = musica
		else:
			push_warning("Não foi possível carregar a música: " + caminho_musica)
	else:
		push_warning("Arquivo de música não encontrado: " + caminho_musica)

	for nome in ["pulo", "dano", "cafe", "vitoria", "derrota", "peido"]:
		var caminho := "res://audio/%s.wav" % nome

		if not ResourceLoader.exists(caminho):
			continue

		var p := AudioStreamPlayer.new()
		p.stream = load(caminho)
		add_child(p)
		sons[nome] = p


func tocar(nome: String) -> void:
	var p := sons.get(nome) as AudioStreamPlayer
	if p and is_instance_valid(p):
		p.play()
