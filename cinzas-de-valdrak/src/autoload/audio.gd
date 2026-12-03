## Áudio (seção 18): efeitos 2D/3D com variação de tom e volume, ambiente em laço
## e música generativa em camadas (exploração, suspeita, combate, chefe).
extends Node

const BUSES := ["Music", "SFX", "Voice", "UI", "Ambience"]
const MAX_VOICES := 48
const UI_SFX := ["ui_hover", "ui_open", "ui_close", "ui_page", "ui_confirm", "ui_error", "ui_legendary", "level_up"]

## Temas por região: escala (semitons), tônica (semitons a partir de C3), andamento e instrumentos por camada.
const THEMES := {
	"menu": {"scale": [0, 2, 3, 5, 7, 8, 10], "root": -3, "bpm": 56, "base": ["cello", "lute"], "tension": ["tremolo"], "combat": ["drum"], "pad": "choir"},
	"brumavale": {"scale": [0, 2, 3, 5, 7, 8, 10], "root": 0, "bpm": 62, "base": ["lute", "cello"], "tension": ["tremolo"], "combat": ["drum"], "pad": "cello"},
	"hanged_woods": {"scale": [0, 2, 3, 5, 7, 8, 10], "root": 2, "bpm": 58, "base": ["flute", "bass"], "tension": ["tremolo"], "combat": ["drum", "drum_hi"], "pad": "bass"},
	"greenmire_marsh": {"scale": [0, 1, 3, 5, 7, 8, 10], "root": -2, "bpm": 50, "base": ["choir", "bass"], "tension": ["tremolo"], "combat": ["drum"], "pad": "choir"},
	"black_iron_mines": {"scale": [0, 1, 3, 5, 6, 8, 10], "root": -4, "bpm": 54, "base": ["metal_perc", "bass"], "tension": ["tremolo"], "combat": ["drum", "metal_perc"], "pad": "bass"},
	"saint_aurelia_ruins": {"scale": [0, 2, 3, 5, 7, 8, 11], "root": 1, "bpm": 52, "base": ["organ", "bell"], "tension": ["tremolo"], "combat": ["drum"], "pad": "organ"},
	"gorthak_fortress": {"scale": [0, 2, 3, 5, 7, 8, 10], "root": -5, "bpm": 66, "base": ["hurdy", "bass"], "tension": ["tremolo"], "combat": ["drum", "drum_hi"], "pad": "bass"},
	"the_rift": {"scale": [0, 1, 4, 5, 6, 8, 11], "root": -1, "bpm": 46, "base": ["choir", "bell"], "tension": ["tremolo"], "combat": ["drum"], "pad": "choir"},
	"boss": {"scale": [0, 1, 3, 5, 7, 8, 10], "root": -3, "bpm": 92, "base": ["cello", "bass"], "tension": ["tremolo"], "combat": ["drum", "drum_hi", "metal_perc"], "pad": "choir"},
	"lantern": {"scale": [0, 2, 4, 5, 7, 9, 11], "root": 0, "bpm": 60, "base": ["lute", "bell"], "tension": [], "combat": [], "pad": "cello"},
}
## Tema principal (seção 18.2): cinco notas tristes, em graus da escala.
const MAIN_MOTIF := [4, 3, 1, 2, 0]

var _cache: Dictionary = {}
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _music_players: Array[AudioStreamPlayer] = []
var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _amb_rain: AudioStreamPlayer
var _theme_id := ""
var _theme: Dictionary = {}
var intensity := 0.0          # 0 exploração, 1 suspeita, 2 combate
var _intensity_shown := 0.0
var boss_layers := 0          # 0 sem chefe, 1..3 fases
var _beat_timer := 0.0
var _beat := 0
var _bar_chord := 0
var _motif_step := -1
var _rng := RandomNumberGenerator.new()
var music_enabled := true


func _init() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")
	var rev_idx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(rev_idx) == 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.35
		rev.wet = 0.08
		AudioServer.add_bus_effect(rev_idx, rev)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool2d.append(p)
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 6.0
		p.max_distance = 60.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool3d.append(p)
	for i in 10:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		add_child(m)
		_music_players.append(m)
	_amb_a = _mk_loop_player()
	_amb_b = _mk_loop_player()
	_amb_rain = _mk_loop_player()
	Settings.apply()


func _mk_loop_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	add_child(p)
	return p


## Nomes de efeito sem arquivo próprio usam um som parecido.
const ALIASES := {
	"blast": "explosion", "block_hit": "hit_shield", "block_raise": "block", "bone_creak": "hit_bone",
	"boss_death": "death", "chain_break": "hit_metal", "charge": "swing_heavy", "climb": "jump",
	"finisher": "hit_flesh", "finisher_windup": "unsheath", "fire_ignite": "fire_cast", "guard_break": "stun",
	"holy_orb": "light_cast", "holy_ray": "light_impact", "knife_throw": "stone_throw", "land_heavy": "ogre_step",
	"missile": "light_cast", "ogre_eat": "eat", "player_death": "death", "player_hurt": "hurt_light",
	"posture_break": "stun", "roar": "ogre_roar", "rock_crumble": "rock_fall", "shadow_absorb": "shadow_impact",
	"shadow_breath": "shadow_cast", "shield_bash": "hit_shield", "smoke_puff": "poison_cloud", "spell_charge": "warn_cast",
	"splash": "step_water", "stomp": "ogre_step", "stone_land": "hit_stone", "throw": "stone_throw",
	"trap_snap": "hit_metal", "ui_move": "ui_hover", "whisper": "cultist_whisper", "zap": "lightning",
	"skeleton_alert": "bone_creak", "skeleton_death": "hit_bone", "knight_alert": "knight_creak", "knight_death": "hit_metal",
}


func stream(name: String, folder: String = "sfx") -> AudioStream:
	var key := folder + "/" + name
	if _cache.has(key):
		return _cache[key]
	var path := "res://assets/%s/%s.wav" % [folder, name]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
	elif FileAccess.file_exists(path):
		s = AudioStreamWAV.load_from_file(path)
	if s == null and folder == "sfx" and ALIASES.has(name) and ALIASES[name] != name:
		s = stream(str(ALIASES[name]), folder)
	_cache[key] = s
	return s


## Toca um efeito. pos == null: 2D. vol_db e pitch recebem variação aleatória (±2 dB, ±5%).
func play(name: String, pos: Variant = null, vol_db: float = 0.0, pitch: float = 1.0, bus: String = "") -> void:
	var s := stream(name)
	if s == null:
		return
	var v := vol_db + _rng.randf_range(-2.0, 2.0)
	var pt := pitch * _rng.randf_range(0.95, 1.05)
	if pos == null or not (pos is Vector3):
		var p := _free2d()
		if p == null:
			return
		p.stream = s
		p.volume_db = v
		p.pitch_scale = pt
		p.bus = bus if bus != "" else ("UI" if name in UI_SFX else "SFX")
		p.play()
	else:
		var p3 := _free3d()
		if p3 == null:
			return
		p3.stream = s
		p3.volume_db = v
		p3.pitch_scale = pt
		p3.bus = bus if bus != "" else "SFX"
		p3.global_position = pos
		p3.play()
		if Settings.gb("audio", "captions") or Settings.gb("accessibility", "sound_indicators"):
			_caption(name, pos)


func ui(name: String) -> void:
	play(name, null, -4.0)


func _free2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	return _pool2d[_rng.randi() % _pool2d.size()]


func _free3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	return _pool3d[_rng.randi() % _pool3d.size()]


const CAPTIONS := {
	"ogre_roar": "Ogro rugindo", "wolf_howl": "Uivo de lobo", "goblin_alert": "Goblin gritando", "warn_unblockable": "Ataque imbloqueável",
	"warn_heavy": "Ataque pesado", "warn_cast": "Conjuração", "explosion": "Explosão", "bell": "Sino", "boss_roar": "Rugido", "spider_click": "Patas de aranha",
	"drowned_gurgle": "Gorgolejo", "cultist_whisper": "Sussurros",
}


func _caption(name: String, pos: Vector3) -> void:
	if not CAPTIONS.has(name):
		return
	var cam := get_viewport().get_camera_3d()
	var side := ""
	if Game.player and is_instance_valid(Game.player):
		var local: Vector3 = Game.player.global_transform.affine_inverse() * pos
		side = " à esquerda" if local.x < -2.0 else (" à direita" if local.x > 2.0 else "")
	elif cam == null:
		return
	Events.subtitle.emit("", "[%s%s]" % [CAPTIONS[name], side], 2.0)


# ------------------------------------------------------------------ ambiente
func set_ambience(name: String, rain: bool = false) -> void:
	_set_loop(_amb_a, name, -6.0)
	_set_loop(_amb_rain, "amb_rain" if rain else "", -8.0)


func set_ambience2(name: String) -> void:
	_set_loop(_amb_b, name, -12.0)


func _set_loop(p: AudioStreamPlayer, name: String, vol: float) -> void:
	if name == "":
		p.stop()
		p.set_meta("loop", "")
		return
	if p.has_meta("loop") and p.get_meta("loop") == name and p.playing:
		return
	var s := stream(name)
	if s is AudioStreamWAV:
		var w: AudioStreamWAV = s
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	p.stream = s
	p.volume_db = vol
	p.set_meta("loop", name)
	p.play()


# ------------------------------------------------------------------ música
func set_theme(id: String) -> void:
	if id == _theme_id:
		return
	_theme_id = id
	_theme = THEMES.get(id, THEMES["brumavale"])
	_beat = 0
	_motif_step = 0


func set_intensity(level: float) -> void:
	intensity = level


func _process(delta: float) -> void:
	if _theme.is_empty() or not music_enabled:
		return
	# crossfade de 1,5 s na entrada do combate e saída em 4 s
	var target := intensity
	var rate := 1.0 / 1.5 if target > _intensity_shown else 1.0 / 4.0
	_intensity_shown = move_toward(_intensity_shown, target, rate * delta * 2.0)
	var bpm: float = float(_theme["bpm"]) * (1.0 + 0.25 * min(_intensity_shown, 2.0) * 0.5)
	_beat_timer -= delta
	if _beat_timer <= 0.0:
		_beat_timer += 60.0 / bpm
		_on_beat()


func _on_beat() -> void:
	var scale: Array = _theme["scale"]
	var root: int = int(_theme["root"])
	var beat_in_bar := _beat % 4
	if beat_in_bar == 0:
		_bar_chord = [0, 5, 3, 4, 0, 3, 5, 4][(_beat / 4) % 8]
		# pedal grave
		_note(str(_theme["pad"]), root + _deg(scale, _bar_chord) - 12, -14.0, 0.0)
	# melodia: motivo principal de vez em quando, senão notas da escala
	var base: Array = _theme["base"]
	if base.size() > 0 and (beat_in_bar == 0 or _rng.randf() < 0.35):
		var deg: int
		if _motif_step >= 0 and _motif_step < MAIN_MOTIF.size():
			deg = MAIN_MOTIF[_motif_step]
			_motif_step += 1
		else:
			deg = _bar_chord + [0, 2, 4, 7, 2][_rng.randi() % 5]
			if _rng.randf() < 0.02:
				_motif_step = 0
		var inst: String = base[_rng.randi() % base.size()]
		_note(inst, root + _deg(scale, deg), -10.0 if boss_layers == 0 else -8.0, 0.0)
	if _intensity_shown > 0.6 and _theme["tension"].size() > 0 and beat_in_bar % 2 == 0:
		_note(str(_theme["tension"][0]), root + _deg(scale, _bar_chord + 2), -18.0 + 4.0 * min(_intensity_shown, 2.0), 0.0)
	if (_intensity_shown > 1.4 or boss_layers >= 1) and _theme["combat"].size() > 0:
		var comb: Array = _theme["combat"]
		_note(str(comb[0]), 0, -9.0, 0.0, 1.0)
		if comb.size() > 1 and (beat_in_bar == 1 or beat_in_bar == 3):
			_note(str(comb[1]), 0, -12.0, 0.0, 1.0)
		if comb.size() > 2 and boss_layers >= 3:
			_note(str(comb[2]), 7, -14.0, 0.0, 1.0)
	if boss_layers >= 2 and beat_in_bar == 0:
		_note("choir", root + _deg(scale, _bar_chord + 4), -14.0, 0.0)
	_beat += 1


func _deg(scale: Array, d: int) -> int:
	var n := scale.size()
	var octave := int(floor(float(d) / n))
	return int(scale[posmod(d, n)]) + 12 * octave


func _note(inst: String, semis: int, vol: float, _delay: float, fixed_pitch: float = 0.0) -> void:
	var s := stream(inst, "music")
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for m in _music_players:
		if not m.playing:
			p = m
			break
	if p == null:
		p = _music_players[_rng.randi() % _music_players.size()]
	p.stream = s
	p.pitch_scale = fixed_pitch if fixed_pitch > 0.0 else pow(2.0, semis / 12.0)
	p.volume_db = vol
	p.play()


func stinger(kind: String) -> void:
	match kind:
		"level_up": play("level_up", null, 0.0, 1.0, "Music")
		"death": play("death", null, 0.0, 1.0, "Music")
		"lantern": play("lantern_rest", null, -2.0, 1.0, "Music")
		"boss_defeated": play("ui_legendary", null, 0.0, 0.8, "Music")
