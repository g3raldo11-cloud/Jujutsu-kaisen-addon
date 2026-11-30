class_name DayNight
extends Node
## Ciclo de dia e noite (3.9) e clima do Bosque (3.8): 48 min reais por dia
## (2 min por hora do jogo). Dia de luz cinzenta filtrada por nuvens, entardecer
## laranja-avermelhado, noite de lua azulada e escura. Neblina 0,025 de manhã e
## 0,012 à tarde, com transições suaves.


## Retrô: névoa 35% mais fechada (só visual; a furtividade usa a densidade base).
static func fog_mult() -> float:
	return 1.35 if Settings.is_retro() else 1.0


var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var _cloud_offset := Vector2.ZERO

## Quadros-chave: hora -> parâmetros
const KEYS := [
	{"h": 0.0, "sun_c": Color(0.56, 0.66, 0.92), "sun_e": 0.32, "amb": Color(0.26, 0.31, 0.46), "amb_e": 0.32, "zen": Color(0.03, 0.04, 0.08), "hor": Color(0.09, 0.11, 0.17), "fog": Color(0.07, 0.08, 0.12), "fd": 0.02, "moon": 1.0, "sunv": 0.0},
	{"h": 4.5, "sun_c": Color(0.56, 0.66, 0.92), "sun_e": 0.28, "amb": Color(0.26, 0.31, 0.46), "amb_e": 0.3, "zen": Color(0.04, 0.05, 0.09), "hor": Color(0.12, 0.13, 0.2), "fog": Color(0.09, 0.1, 0.14), "fd": 0.022, "moon": 0.8, "sunv": 0.0},
	{"h": 6.0, "sun_c": Color(0.98, 0.64, 0.48), "sun_e": 0.55, "amb": Color(0.45, 0.42, 0.5), "amb_e": 0.32, "zen": Color(0.22, 0.24, 0.32), "hor": Color(0.66, 0.48, 0.42), "fog": Color(0.48, 0.44, 0.46), "fd": 0.026, "moon": 0.0, "sunv": 0.6},
	{"h": 8.0, "sun_c": Color(0.82, 0.83, 0.86), "sun_e": 0.82, "amb": Color(0.48, 0.5, 0.57), "amb_e": 0.3, "zen": Color(0.3, 0.32, 0.37), "hor": Color(0.5, 0.5, 0.53), "fog": Color(0.45, 0.46, 0.5), "fd": 0.025, "moon": 0.0, "sunv": 0.35},
	{"h": 13.0, "sun_c": Color(0.85, 0.85, 0.87), "sun_e": 0.9, "amb": Color(0.48, 0.5, 0.57), "amb_e": 0.32, "zen": Color(0.32, 0.34, 0.39), "hor": Color(0.52, 0.52, 0.55), "fog": Color(0.46, 0.47, 0.51), "fd": 0.012, "moon": 0.0, "sunv": 0.35},
	{"h": 16.0, "sun_c": Color(0.95, 0.78, 0.6), "sun_e": 0.95, "amb": Color(0.52, 0.48, 0.5), "amb_e": 0.34, "zen": Color(0.34, 0.33, 0.4), "hor": Color(0.7, 0.55, 0.45), "fog": Color(0.55, 0.48, 0.46), "fd": 0.013, "moon": 0.0, "sunv": 0.5},
	{"h": 17.5, "sun_c": Color(1.0, 0.52, 0.28), "sun_e": 0.8, "amb": Color(0.5, 0.38, 0.38), "amb_e": 0.3, "zen": Color(0.24, 0.2, 0.3), "hor": Color(0.85, 0.42, 0.24), "fog": Color(0.48, 0.32, 0.28), "fd": 0.014, "moon": 0.0, "sunv": 0.9},
	{"h": 19.0, "sun_c": Color(0.56, 0.66, 0.92), "sun_e": 0.25, "amb": Color(0.28, 0.3, 0.44), "amb_e": 0.3, "zen": Color(0.05, 0.05, 0.1), "hor": Color(0.16, 0.13, 0.2), "fog": Color(0.1, 0.1, 0.14), "fd": 0.018, "moon": 0.7, "sunv": 0.0},
	{"h": 24.0, "sun_c": Color(0.56, 0.66, 0.92), "sun_e": 0.32, "amb": Color(0.26, 0.31, 0.46), "amb_e": 0.32, "zen": Color(0.03, 0.04, 0.08), "hor": Color(0.09, 0.11, 0.17), "fog": Color(0.07, 0.08, 0.12), "fd": 0.02, "moon": 1.0, "sunv": 0.0},
]


func setup(e: Environment, s: DirectionalLight3D, sm: ShaderMaterial) -> void:
	env = e
	sun = s
	sky_mat = sm
	apply(Game.time_of_day())


var _apply_t := 0.0


func _process(delta: float) -> void:
	if Game.pdata == null or get_tree().paused:
		return
	var minutes := float(Settings.get_value("day_length_min", 48.0))
	Game.pdata.time_of_day = fposmod(Game.pdata.time_of_day + delta * 24.0 / (minutes * 60.0), 24.0)
	_cloud_offset += Vector2(delta * 0.004, delta * 0.0015)
	# O céu e o ambiente mudam devagar: atualizar 4 vezes por segundo basta.
	_apply_t -= delta
	if _apply_t <= 0.0:
		_apply_t = 0.25
		apply(Game.pdata.time_of_day)


func _sample(h: float) -> Dictionary:
	for i in range(KEYS.size() - 1):
		var a: Dictionary = KEYS[i]
		var b: Dictionary = KEYS[i + 1]
		if h >= float(a["h"]) and h <= float(b["h"]):
			var t := (h - float(a["h"])) / maxf(float(b["h"]) - float(a["h"]), 0.001)
			t = t * t * (3.0 - 2.0 * t)
			var out := {}
			for k in a.keys():
				if k == "h":
					continue
				var va = a[k]
				var vb = b[k]
				if va is Color:
					out[k] = (va as Color).lerp(vb, t)
				else:
					out[k] = lerpf(float(va), float(vb), t)
			return out
	return KEYS[0]


func apply(h: float) -> void:
	if env == null:
		return
	var p := _sample(h)
	# Sol de dia (6h–18h) e lua à noite, no mesmo DirectionalLight3D.
	var is_day := h >= 5.5 and h < 18.5
	var elev: float
	var azim: float
	if is_day:
		var t := clampf((h - 5.5) / 13.0, 0.0, 1.0)
		elev = 8.0 + 50.0 * sin(t * PI)
		azim = lerpf(-80.0, 80.0, t)
	else:
		var hn := fposmod(h - 18.5, 24.0) / 11.0
		elev = 18.0 + 35.0 * sin(clampf(hn, 0.0, 1.0) * PI)
		azim = lerpf(-70.0, 70.0, hn)
	sun.rotation_degrees = Vector3(-elev, azim + 180.0, 0.0)
	sun.light_color = p["sun_c"]
	# Escurece um pouco na troca sol/lua para esconder o salto de direção.
	var swap := minf(absf(h - 5.5), absf(h - 18.5))
	sun.light_energy = float(p["sun_e"]) * clampf(swap / 0.35, 0.25, 1.0)
	env.ambient_light_color = p["amb"]
	env.ambient_light_energy = float(p["amb_e"])
	env.fog_light_color = p["fog"]
	env.fog_density = float(p["fd"]) * fog_mult()
	if Settings.get_value("volumetric_fog", false):
		env.volumetric_fog_albedo = p["fog"]
	if sky_mat:
		var to_light := sun.global_transform.basis.z
		sky_mat.set_shader_parameter("zenith_color", p["zen"])
		sky_mat.set_shader_parameter("horizon_color", p["hor"])
		sky_mat.set_shader_parameter("ground_color", (p["fog"] as Color).darkened(0.3))
		sky_mat.set_shader_parameter("cloud_color", (p["hor"] as Color).lerp(p["zen"], 0.35).lightened(0.05))
		sky_mat.set_shader_parameter("cloud_shadow", (p["zen"] as Color).lerp(p["hor"], 0.3))
		sky_mat.set_shader_parameter("sun_dir", to_light if is_day else -to_light)
		sky_mat.set_shader_parameter("moon_dir", to_light if not is_day else Vector3(-0.3, 0.6, 0.5))
		sky_mat.set_shader_parameter("sun_color", p["sun_c"])
		sky_mat.set_shader_parameter("sun_visible", float(p["sunv"]))
		sky_mat.set_shader_parameter("moon_visible", float(p["moon"]))
		sky_mat.set_shader_parameter("cloud_offset", _cloud_offset)
