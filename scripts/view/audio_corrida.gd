class_name AudioCorrida
extends Node
## VIEW — áudio da fase 2, 100% sintetizado por código (motor em loop,
## bipes da contagem, batida, buraco, powerup, arranque). O model pede
## pelo nome (sinal EstadoCorrida.som); o controller liga os dois.

var motor_player: AudioStreamPlayer
var sfx_players: Array = []
var sfx_idx := 0
var som_bipe: AudioStreamWAV
var som_bipe_final: AudioStreamWAV
var som_batida: AudioStreamWAV
var som_powerup: AudioStreamWAV
var som_escudo_quebra: AudioStreamWAV
var som_arranque: AudioStreamWAV
var som_buraco: AudioStreamWAV


func tocar(nome: String) -> void:
	match nome:
		"bipe":
			_tocar_stream(som_bipe)
		"bipe_final":
			_tocar_stream(som_bipe_final)
		"batida":
			_tocar_stream(som_batida)
		"powerup":
			_tocar_stream(som_powerup)
		"escudo_quebra":
			_tocar_stream(som_escudo_quebra)
		"arranque":
			_tocar_stream(som_arranque)
		"buraco":
			_tocar_stream(som_buraco)


func motor_tocar() -> void:
	if motor_player and not motor_player.playing:
		motor_player.play()


func motor_parar() -> void:
	if motor_player:
		motor_player.stop()


func motor_tocando() -> bool:
	return motor_player != null and motor_player.playing


func motor_pitch(valor: float) -> void:
	if motor_player:
		motor_player.pitch_scale = valor


func _wav(dados: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	w.stereo = false
	w.data = dados
	return w


func _empacotar(amostras: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(amostras.size() * 2)
	for i in amostras.size():
		var v := int(clampf(amostras[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	return bytes


func _gerar_senoidal(freq: float, dur: float, vol := 0.5) -> AudioStreamWAV:
	var n := int(22050 * dur)
	var amostras: Array = []
	for i in n:
		var t := float(i) / 22050.0
		var env := 1.0 - float(i) / n * 0.4
		amostras.append(sin(TAU * freq * t) * vol * env)
	return _wav(_empacotar(amostras))


func _gerar_motor() -> AudioStreamWAV:
	# Dente-de-serra 55Hz + harmônicos, em loop de 0,5s
	var n := int(22050 * 0.5)
	var amostras: Array = []
	for i in n:
		var t := float(i) / 22050.0
		var serra := fposmod(55.0 * t, 1.0) * 2.0 - 1.0
		var serra2 := fposmod(110.0 * t, 1.0) * 2.0 - 1.0
		amostras.append((serra * 0.45 + serra2 * 0.2 + sin(TAU * 165.0 * t) * 0.12) * 0.7)
	var w := _wav(_empacotar(amostras))
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


func _gerar_arranque() -> AudioStreamWAV:
	# Arranque: motor de partida girando (~0,7s) e o motor pegando
	var n := int(22050 * 1.1)
	var amostras: Array = []
	for i in n:
		var t := float(i) / 22050.0
		var v := 0.0
		if t < 0.7:
			# "nhe-nhe-nhe": dente-de-serra grave pulsando ~11x/s
			var pulso := 0.55 + 0.45 * sin(TAU * 11.0 * t)
			v = (fposmod(48.0 * t, 1.0) * 2.0 - 1.0) * 0.5 * pulso
		else:
			# Motor pega e sobe de giro
			var f := lerpf(55.0, 95.0, (t - 0.7) / 0.4)
			v = ((fposmod(f * t, 1.0) * 2.0 - 1.0) * 0.45 + sin(TAU * f * 3.0 * t) * 0.12) * 0.8
		amostras.append(v)
	return _wav(_empacotar(amostras))


func _gerar_batida() -> AudioStreamWAV:
	# Ruído curto com decaimento (som de colisão)
	var n := int(22050 * 0.3)
	var amostras: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var anterior := 0.0
	for i in n:
		var env := exp(-float(i) / n * 5.0)
		var ruido := rng.randf_range(-1.0, 1.0)
		anterior = anterior * 0.6 + ruido * 0.4 # suaviza (passa-baixa simples)
		amostras.append(anterior * env * 0.9)
	return _wav(_empacotar(amostras))


func _gerar_buraco() -> AudioStreamWAV:
	# Pancada seca de buraco: baque grave curto + clique (diferente da batida)
	var n := int(22050 * 0.22)
	var amostras: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in n:
		var t := float(i) / 22050.0
		var env := exp(-t * 26.0)
		var baque := sin(TAU * 62.0 * t) * env
		var clique := rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.5
		amostras.append((baque * 0.85 + clique) * 0.9)
	return _wav(_empacotar(amostras))


func _gerar_arpejo(notas: Array) -> AudioStreamWAV:
	var amostras: Array = []
	for freq in notas:
		var n := int(22050 * 0.09)
		for i in n:
			var t := float(i) / 22050.0
			var env := 1.0 - float(i) / n * 0.5
			amostras.append(sin(TAU * freq * t) * 0.45 * env)
	return _wav(_empacotar(amostras))


func _ready() -> void:
	som_bipe = _gerar_senoidal(440.0, 0.12)
	som_bipe_final = _gerar_senoidal(880.0, 0.25)
	som_batida = _gerar_batida()
	som_powerup = _gerar_arpejo([523.25, 659.25, 783.99])
	som_escudo_quebra = _gerar_arpejo([783.99, 659.25, 523.25])
	som_arranque = _gerar_arranque()
	som_buraco = _gerar_buraco()
	motor_player = AudioStreamPlayer.new()
	motor_player.stream = _gerar_motor()
	motor_player.volume_db = -14.0
	add_child(motor_player)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		sfx_players.append(p)


func _tocar_stream(stream: AudioStreamWAV) -> void:
	if sfx_players.is_empty() or stream == null:
		return
	var p: AudioStreamPlayer = sfx_players[sfx_idx % sfx_players.size()]
	sfx_idx += 1
	p.stream = stream
	p.play()
