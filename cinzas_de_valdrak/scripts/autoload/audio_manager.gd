extends Node
## AudioManager + MusicManager (18).
## - Sons curtos com variação de tom (±5%) e volume (±2 dB), limite de 48 vozes.
## - Áudio 3D com atenuação por distância.
## - Música em camadas (exploração, tensão, combate) com crossfade de 1,5 s.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const MAX_VOICES := 48
const POOL_2D := 16
const POOL_3D := 32

var sounds: Dictionary = {}       ## nome -> Array[AudioStream] (variações _1, _2 ...)
var music: Dictionary = {}        ## nome -> AudioStream
var _pool_2d: Array = []
var _pool_3d: Array = []
var _music_layers: Dictionary = {}  ## "explore"/"tension"/"combat" -> AudioStreamPlayer
var _music_targets: Dictionary = {}
var _theme_player: AudioStreamPlayer
var _theme_target := 0.0
var _music_state := "silent"
var _combat_end_timer := 0.0
var _lowpass_target := 20500.0
var _lowpass_now := 20500.0
var _sfx_lowpass: AudioEffectLowPassFilter
var _amb_lowpass: AudioEffectLowPassFilter
var _music_drums_boost := 0.0
var _retro := false
var _retro_fx_lp: int = -1
var _retro_fx_crush: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_load_dir(SFX_DIR, true)
	_load_dir(MUSIC_DIR, false)
	for i in range(POOL_2D):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool_2d.append(p)
	for i in range(POOL_3D):
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.max_polyphony = 1
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 6.0
		p3.max_distance = 60.0
		add_child(p3)
		_pool_3d.append(p3)
	for layer in ["explore", "tension", "combat"]:
		var mp := AudioStreamPlayer.new()
		mp.bus = "Music"
		mp.volume_db = -80.0
		add_child(mp)
		_music_layers[layer] = mp
		_music_targets[layer] = 0.0
	_theme_player = AudioStreamPlayer.new()
	_theme_player.bus = "Music"
	_theme_player.volume_db = -80.0
	add_child(_theme_player)
	Settings.apply()


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX", "Ambience", "Voice", "UI"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	# Abafamento usado pela Fúria de Sangue (6.7.5) e pela morte.
	_sfx_lowpass = AudioEffectLowPassFilter.new()
	_sfx_lowpass.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), _sfx_lowpass)
	_amb_lowpass = AudioEffectLowPassFilter.new()
	_amb_lowpass.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), _amb_lowpass)
	# Reverberação leve de floresta aberta (18.4).
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.35
	rev.damping = 0.6
	rev.wet = 0.12
	rev.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), rev)
	# Estilo retrô: som com cara de 8/16 bits (menos agudos e menos bits).
	var master := AudioServer.get_bus_index("Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 6500.0
	AudioServer.add_bus_effect(master, lp)
	_retro_fx_lp = AudioServer.get_bus_effect_count(master) - 1
	var crush := AudioEffectDistortion.new()
	crush.mode = AudioEffectDistortion.MODE_LOFI
	crush.drive = 0.5
	crush.keep_hf_hz = 20000.0
	crush.pre_gain = 0.0
	crush.post_gain = 0.0
	AudioServer.add_bus_effect(master, crush)
	_retro_fx_crush = AudioServer.get_bus_effect_count(master) - 1
	AudioServer.set_bus_effect_enabled(master, _retro_fx_lp, false)
	AudioServer.set_bus_effect_enabled(master, _retro_fx_crush, false)
	var lim := AudioEffectLimiter.new()
	AudioServer.add_bus_effect(master, lim)


func _load_dir(dir_path: String, is_sfx: bool) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var seen := {}
	for file in dir.get_files():
		var f := file
		if f.ends_with(".import"):
			f = f.trim_suffix(".import")
		if not (f.ends_with(".ogg") or f.ends_with(".wav")):
			continue
		if seen.has(f):
			continue
		seen[f] = true
		var stream = load(dir_path + f)
		if stream == null:
			continue
		var base := f.get_basename()
		if is_sfx:
			if base.ends_with("_loop") and "loop" in stream:
				stream.loop = true
			# "hit_flesh_2" -> grupo "hit_flesh"
			var group := base
			var parts := base.rsplit("_", true, 1)
			if parts.size() == 2 and parts[1].is_valid_int():
				group = parts[0]
			if not sounds.has(group):
				sounds[group] = []
			sounds[group].append(stream)
			if group != base:
				sounds[base] = [stream]
		else:
			if "loop" in stream:
				stream.loop = not base.contains("death")
			music[base] = stream


func has_sound(name: String) -> bool:
	return sounds.has(name)


func _pick(name: String) -> AudioStream:
	var list: Array = sounds.get(name, [])
	if list.is_empty():
		return null
	return list[randi() % list.size()]


func _free_player(pool: Array) -> Node:
	for p in pool:
		if not p.playing:
			return p
	return pool[0]  # rouba a voz mais antiga


func _active_voices() -> int:
	var n := 0
	for p in _pool_2d:
		if p.playing:
			n += 1
	for p in _pool_3d:
		if p.playing:
			n += 1
	return n


## Som sem posição (interface, sons do próprio jogador).
func play(name: String, volume_db: float = 0.0, pitch_var: float = 0.05, bus: String = "SFX", priority: bool = false) -> void:
	var s := _pick(name)
	if s == null:
		return
	if not priority and _active_voices() >= MAX_VOICES:
		return
	var p: AudioStreamPlayer = _free_player(_pool_2d)
	p.stream = s
	p.bus = bus
	p.volume_db = volume_db + randf_range(-2.0, 2.0) * (1.0 if pitch_var > 0.0 else 0.0)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Som posicional no mundo.
func play_3d(name: String, pos: Vector3, volume_db: float = 0.0, max_dist: float = 50.0, pitch_var: float = 0.05, unit_size: float = 6.0, bus: String = "SFX") -> void:
	var s := _pick(name)
	if s == null:
		return
	if _active_voices() >= MAX_VOICES:
		return
	var p: AudioStreamPlayer3D = _free_player(_pool_3d)
	p.stream = s
	p.bus = bus
	p.global_position = pos
	p.max_distance = max_dist
	p.unit_size = unit_size
	p.volume_db = volume_db + randf_range(-2.0, 2.0)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Cria um emissor 3D preso a um nó (loops de fogueira, respiração do ogro...).
func attach_loop(name: String, parent: Node3D, volume_db: float = 0.0, max_dist: float = 25.0, bus: String = "Ambience") -> AudioStreamPlayer3D:
	var s := _pick(name)
	if s == null or parent == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = bus
	p.volume_db = volume_db
	p.max_distance = max_dist
	p.unit_size = 5.0
	p.autoplay = true
	parent.add_child(p)
	return p


func play_loop_2d(name: String, volume_db: float = 0.0, bus: String = "Ambience") -> AudioStreamPlayer:
	var s := _pick(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = bus
	p.volume_db = volume_db
	add_child(p)
	p.play()
	return p


## Direção relativa ao jogador, para legendas de sons importantes (18.4).
func direction_word(pos: Vector3) -> String:
	if Game.player == null:
		return tr("DIR_FRONT")
	var cam: Camera3D = Game.player.get_camera()
	if cam == null:
		return tr("DIR_FRONT")
	var local := cam.global_transform.affine_inverse() * pos
	if local.z > absf(local.x):
		return tr("DIR_BEHIND")
	if absf(local.x) < absf(local.z) * 0.5:
		return tr("DIR_FRONT")
	return tr("DIR_RIGHT") if local.x > 0 else tr("DIR_LEFT")


func subtitle(key: String, pos: Vector3) -> void:
	if Settings.get_value("subtitles", false):
		Events.subtitle.emit(tr(key) % direction_word(pos))


## Liga/desliga o som retrô e troca as músicas pelas versões em chip (*_retro).
func set_retro(on: bool) -> void:
	var master := AudioServer.get_bus_index("Master")
	if _retro_fx_lp >= 0:
		AudioServer.set_bus_effect_enabled(master, _retro_fx_lp, on)
		AudioServer.set_bus_effect_enabled(master, _retro_fx_crush, on)
	if on == _retro:
		return
	_retro = on
	# Reinicia a música atual com a versão certa.
	var st := _music_state
	for layer in _music_layers.keys():
		_music_layers[layer].stop()
	if _theme_player:
		_theme_player.stop()
	_music_state = ""
	if st != "":
		set_music_state(st)


func _mname(base: String) -> String:
	if _retro and music.has(base + "_retro"):
		return base + "_retro"
	return base


# ------------------------------------------------------------ música dinâmica
func set_music_state(state: String) -> void:
	if state == _music_state:
		return
	_music_state = state
	match state:
		"menu":
			_play_theme("music_menu")
			_set_layers(0, 0, 0)
		"lantern":
			_play_theme("music_lantern")
			_set_layers(0.35, 0, 0)
		"explore":
			_stop_theme()
			_ensure_layers()
			_set_layers(1.0, 0.0, 0.0)
		"tension":
			_stop_theme()
			_ensure_layers()
			_set_layers(1.0, 0.8, 0.0)
		"combat":
			_stop_theme()
			_ensure_layers()
			_set_layers(1.0, 0.6, 1.0)
		"death", "silent":
			_stop_theme()
			_set_layers(0, 0, 0)


func music_state() -> String:
	return _music_state


func _ensure_layers() -> void:
	var names := {"explore": "music_forest_explore", "tension": "music_forest_tension", "combat": "music_forest_combat"}
	var any_playing := false
	for layer in _music_layers.keys():
		if _music_layers[layer].playing:
			any_playing = true
	if any_playing:
		return
	for layer in _music_layers.keys():
		var p: AudioStreamPlayer = _music_layers[layer]
		p.stream = music.get(_mname(names[layer]), null)
		if p.stream:
			p.volume_db = -80.0
			p.play()


func _set_layers(explore: float, tension: float, combat: float) -> void:
	_music_targets["explore"] = explore
	_music_targets["tension"] = tension
	_music_targets["combat"] = combat


func _play_theme(name: String) -> void:
	var s: AudioStream = music.get(_mname(name), null)
	if s == null:
		return
	if _theme_player.stream != s or not _theme_player.playing:
		_theme_player.stream = s
		_theme_player.volume_db = -40.0
		_theme_player.play()
	_theme_target = 1.0


func _stop_theme() -> void:
	_theme_target = 0.0


func one_shot_music(name: String, volume_db: float = -4.0) -> void:
	var s: AudioStream = music.get(_mname(name), null)
	if s == null:
		s = _pick(name)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Music"
	p.volume_db = volume_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## Fúria de Sangue: abafa o ambiente e destaca os tambores.
func set_muffled(on: bool) -> void:
	_lowpass_target = 900.0 if on else 20500.0
	_music_drums_boost = 1.0 if on else 0.0


func _process(delta: float) -> void:
	# Crossfade das camadas (1,5 s) e da faixa-tema.
	var rate := delta / 1.5
	for layer in _music_layers.keys():
		var p: AudioStreamPlayer = _music_layers[layer]
		var target: float = _music_targets[layer]
		if layer == "combat":
			target = maxf(target, _music_drums_boost)
		var cur := db_to_linear(p.volume_db) if p.volume_db > -79.0 else 0.0
		cur = move_toward(cur, target, rate if layer != "combat" or target > cur else delta / 4.0)
		p.volume_db = linear_to_db(maxf(cur, 0.0001)) if cur > 0.0005 else -80.0
	var tcur := db_to_linear(_theme_player.volume_db) if _theme_player.volume_db > -79.0 else 0.0
	tcur = move_toward(tcur, _theme_target, delta / 2.0)
	_theme_player.volume_db = linear_to_db(maxf(tcur, 0.0001)) if tcur > 0.0005 else -80.0
	if tcur <= 0.0005 and _theme_target == 0.0 and _theme_player.playing:
		_theme_player.stop()
	_lowpass_now = lerpf(_lowpass_now, _lowpass_target, clampf(delta * 3.0, 0.0, 1.0))
	if _sfx_lowpass:
		_sfx_lowpass.cutoff_hz = _lowpass_now
		_amb_lowpass.cutoff_hz = _lowpass_now
