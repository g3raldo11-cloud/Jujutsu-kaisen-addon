extends Node
## Audio: música com crossfade, efeitos e "blips" de voz com tom diferente por personagem.
## Arquivo de áudio que não existe vira silêncio + aviso no console (bíblia 8).

var musica_atual := ""
var _musicas: Array[AudioStreamPlayer] = []
var _ativa := 0
var _efeitos: Array[AudioStreamPlayer] = []
var _voz: AudioStreamPlayer
var _blip: AudioStreamWAV
var _avisados: Dictionary = {}


func _ready() -> void:
	for bus in ["Musica", "Efeitos", "Voz"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musica"
		add_child(p)
		_musicas.append(p)
	for i in 4:
		var e := AudioStreamPlayer.new()
		e.bus = "Efeitos"
		add_child(e)
		_efeitos.append(e)
	_voz = AudioStreamPlayer.new()
	_voz.bus = "Voz"
	add_child(_voz)
	_blip = _gerar_blip()
	aplicar_volumes()


func aplicar_volumes() -> void:
	for par in [["Musica", "vol_musica"], ["Efeitos", "vol_efeitos"], ["Voz", "vol_voz"]]:
		var v := float(SaveSystem.opcao(par[1])) / 100.0
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(par[0]), linear_to_db(maxf(v, 0.0001)))


func _carregar(caminho: String) -> AudioStream:
	if ResourceLoader.exists(caminho):
		return load(caminho)
	if not _avisados.has(caminho):
		_avisados[caminho] = true
		push_warning("Áudio não encontrado (fica em silêncio): %s" % caminho)
	return null


func tocar_musica(nome: String, fade := 1.0) -> void:
	if nome == musica_atual:
		return
	musica_atual = nome
	var antiga := _musicas[_ativa]
	var stream: AudioStream = null
	if nome != "" and nome != "parar":
		stream = _carregar("res://assets/musica/%s.ogg" % nome)
	if antiga.playing:
		var tw := create_tween()
		tw.tween_property(antiga, "volume_db", -40.0, fade)
		tw.tween_callback(antiga.stop)
	if stream == null:
		return
	_ativa = 1 - _ativa
	var nova := _musicas[_ativa]
	nova.stream = stream
	nova.volume_db = -40.0
	nova.play()
	create_tween().tween_property(nova, "volume_db", 0.0, fade)


func tocar_sfx(nome: String) -> void:
	var stream := _carregar("res://assets/sfx/%s.ogg" % nome)
	if stream == null:
		return
	for e in _efeitos:
		if not e.playing:
			e.stream = stream
			e.play()
			return
	_efeitos[0].stream = stream
	_efeitos[0].play()


func blip(personagem: String) -> void:
	_voz.stream = _blip
	_voz.pitch_scale = Elenco.tom(personagem) * randf_range(0.96, 1.04)
	_voz.play()


## Onda quadrada curtinha (sem arquivo): o blip de "voz" das falas.
func _gerar_blip() -> AudioStreamWAV:
	var taxa := 22050
	var n := int(taxa * 0.04)
	var dados := PackedByteArray()
	dados.resize(n * 2)
	for i in n:
		var t := float(i) / taxa
		var env := 1.0 - float(i) / n
		var v := (1.0 if fmod(t * 440.0, 1.0) < 0.5 else -1.0) * 0.16 * env
		dados.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = taxa
	w.stereo = false
	w.data = dados
	return w
