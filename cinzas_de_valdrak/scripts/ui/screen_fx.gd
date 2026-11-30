class_name ScreenFX
extends CanvasLayer
## Efeitos de tela (2.7): vinheta, granulação, vida baixa (vinheta vermelha 0,45 e
## dessaturação de 30%), aberração em golpes pesados, Fúria de Sangue, flash do
## aparar, bordas vermelhas do Último Fôlego, fade preto e câmera de morte.

var rect: ColorRect
var mat: ShaderMaterial
var _flash := 0.0
var _flash_dur := 0.1
var _flash_color := Color.WHITE
var _aberration := 0.0
var _red_edges := 0.0
var _time := 0.0
var _death_t := 0.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/screen_fx.gdshader")
	rect.material = mat
	add_child(rect)
	Events.screen_flash.connect(_on_flash)
	Events.damage_taken.connect(_on_damage)


func _on_flash(color: Color, duration: float) -> void:
	_flash_color = color
	_flash = 1.0
	_flash_dur = maxf(duration, 0.02)
	if color.r > 0.5 and color.g < 0.2:
		_red_edges = 1.5


func _on_damage(info: DamageInfo) -> void:
	if info.is_heavy and not Settings.get_value("reduce_fx", false):
		_aberration = 0.3


func _process(delta: float) -> void:
	_time += delta
	var p: Player = Game.player
	var reduce: bool = Settings.get_value("reduce_fx", false)
	var vig := 0.25
	var vig_col := Color(0, 0, 0)
	var desat := 0.0
	var fury := 0.0
	var pulse := 0.0
	var darken := 0.0
	var blur := 0.0
	if p and Game.state != Game.State.MENU:
		var low := p.hp < p.max_hp() * 0.25 and not p.dead
		if low:
			var beat := 0.5 + 0.5 * sin(_time * TAU * 1.2)
			vig = 0.45 + beat * 0.05
			vig_col = Color(0.3, 0.0, 0.0)
			desat = 0.3
		if p.has_buff("blood_fury") and not reduce:
			fury = 1.0
			pulse = 0.5 + 0.5 * sin(_time * TAU * 1.6)
		if p.dead:
			_death_t += delta
			var k := clampf(_death_t / 2.0, 0.0, 1.0)
			darken = k * 0.7
			blur = k * 2.5
			desat = maxf(desat, k * 0.6)
		else:
			_death_t = 0.0
	_flash = move_toward(_flash, 0.0, delta / _flash_dur)
	_aberration = move_toward(_aberration, 0.0, delta / 0.2 * 0.3)
	_red_edges = move_toward(_red_edges, 0.0, delta)
	mat.set_shader_parameter("vignette", vig)
	mat.set_shader_parameter("vignette_color", vig_col)
	mat.set_shader_parameter("desaturate", desat)
	mat.set_shader_parameter("fury", fury)
	mat.set_shader_parameter("pulse", pulse)
	var retro := Settings.is_retro()
	mat.set_shader_parameter("retro_lines", float(Settings.get_value("retro_lines", 240)) if retro else 0.0)
	mat.set_shader_parameter("scanlines", 0.2 if retro and Settings.get_value("crt", true) else 0.0)
	mat.set_shader_parameter("grain", (0.08 if Settings.get_value("film_grain", true) else 0.0) * (0.6 if retro else 1.0))
	mat.set_shader_parameter("aberration", _aberration)
	mat.set_shader_parameter("flash", _flash)
	mat.set_shader_parameter("flash_color", _flash_color)
	mat.set_shader_parameter("red_edges", clampf(_red_edges, 0.0, 1.0) * (0.0 if reduce else 1.0))
	mat.set_shader_parameter("darken", darken)
	mat.set_shader_parameter("blur", blur)
	mat.set_shader_parameter("time_seed", fmod(_time * 37.0, 100.0))
