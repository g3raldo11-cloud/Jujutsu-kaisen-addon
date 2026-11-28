extends Node
## Efeitos sonoros e música (arquivos gerados em ferramentas/sons.py).

var _cache := {}
var _canais: Array[AudioStreamPlayer] = []
var _musica: AudioStreamPlayer
var musica_atual := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_canais.append(p)
	_musica = AudioStreamPlayer.new()
	_musica.volume_db = -9.0
	add_child(_musica)
	_musica.finished.connect(func():
		if musica_atual != "" and Jogo.opcoes.get("musica", true):
			_musica.play())


func _carregar(nome: String) -> AudioStream:
	if not _cache.has(nome):
		var caminho := "res://assets/sons/%s.wav" % nome
		_cache[nome] = load(caminho) if ResourceLoader.exists(caminho) else null
	return _cache[nome]


func tocar(nome: String, volume_db := 0.0, tom := 1.0) -> void:
	if not Jogo.opcoes.get("som", true):
		return
	var st := _carregar(nome)
	if st == null:
		return
	for p in _canais:
		if not p.playing:
			p.stream = st
			p.volume_db = volume_db
			p.pitch_scale = tom
			p.play()
			return
	_canais[0].stream = st
	_canais[0].play()


func musica(nome: String) -> void:
	if musica_atual == nome and _musica.playing:
		return
	musica_atual = nome
	if not Jogo.opcoes.get("musica", true):
		_musica.stop()
		return
	var st := _carregar(nome)
	if st == null:
		return
	_musica.stream = st
	_musica.play()


func parar_musica() -> void:
	musica_atual = ""
	_musica.stop()


func atualizar_musica() -> void:
	if Jogo.opcoes.get("musica", true):
		if musica_atual != "" and not _musica.playing:
			var m := musica_atual
			musica_atual = ""
			musica(m)
	else:
		_musica.stop()
