## Dia e noite (3.8) e clima (3.9): sol e lua, cores do céu e da neblina por fase em 8 passos,
## chuva, neve, cinzas, esporos, folhas e poeira, relâmpagos e vento.
class_name SkySystem
extends Node3D

var env_data: Dictionary
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var env: Environment
var view: PixelView
var indoor := false
var weather := "clear"
var _weather_timer := 0.0
var _ambient_fx: CPUParticles3D
var _weather_fx: CPUParticles3D
var _lightning_t := 0.0
var _thunder_delay := -1.0
var _next_lightning := 8.0
var _cam: Node3D
var _last_step := -1
var overcast := 0.0
var macula_storm := false


func setup(region: Dictionary, pv: PixelView) -> void:
	env_data = region.get("env", {})
	view = pv
	indoor = region.get("indoor", false)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = Settings.gb("graphics", "shadows") and not indoor
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_bias = 0.08
	sun.light_cull_mask = 0xFFFFF
	add_child(sun)
	world_env = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world_env.environment = env
	add_child(world_env)
	weather = str(Game.w().get("weather", "clear"))
	if not _weather_allowed(weather):
		weather = _roll_weather()
	_build_ambient_particles(str(env_data.get("particles", "")))
	_apply_weather_fx()
	RenderingServer.global_shader_parameter_set("g_wind", 0.8 if env_data.get("wind", false) else 0.3)
	update(0.0, true)


func attach_camera(cam: Node3D) -> void:
	_cam = cam


func _weather_allowed(w: String) -> bool:
	return env_data.get("weather", {}).has(w)


func _roll_weather() -> String:
	var ws: Dictionary = env_data.get("weather", {"clear": 1.0})
	var total := 0.0
	for k in ws.keys():
		total += float(ws[k])
	var x := randf() * total
	for k in ws.keys():
		x -= float(ws[k])
		if x <= 0.0:
			return k
	return "clear"


func set_weather(w: String) -> void:
	weather = w
	Game.w()["weather"] = w
	_apply_weather_fx()
	Events.weather_changed.emit(w)


func _particles(amount: int, life: float, mesh: Mesh, color: Color, vel: Vector3, spread: Vector3, extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = max(8, int(amount * clamp(Settings.gf("graphics", "particles"), 0.1, 2.0)))
	p.lifetime = life
	p.mesh = mesh
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = vel.normalized() if vel.length() > 0.0 else Vector3.DOWN
	p.spread = 15.0
	p.initial_velocity_min = vel.length() * 0.8
	p.initial_velocity_max = vel.length() * 1.2
	p.gravity = Vector3.ZERO
	p.color = color
	var m := Shaders.glow_mat(color)
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if spread.length() > 0.0:
		p.tangential_accel_min = -spread.x
		p.tangential_accel_max = spread.x
	add_child(p)
	return p


func _quad(w: float, h: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	return q


func _build_ambient_particles(kind: String) -> void:
	match kind:
		"ash_light":
			_ambient_fx = _particles(70, 8.0, _quad(0.05, 0.05), Color(0.6, 0.58, 0.56), Vector3(0.3, -0.4, 0.1), Vector3(0.3, 0, 0), Vector3(16, 8, 16))
		"ash_heavy":
			_ambient_fx = _particles(180, 8.0, _quad(0.06, 0.06), Color(0.55, 0.5, 0.48), Vector3(0.4, -0.5, 0.2), Vector3(0.4, 0, 0), Vector3(16, 8, 16))
		"leaves":
			_ambient_fx = _particles(50, 9.0, _quad(0.12, 0.08), Color(0.42, 0.32, 0.2), Vector3(0.8, -0.6, 0.3), Vector3(1, 0, 0), Vector3(18, 9, 18))
		"spores":
			_ambient_fx = _particles(90, 10.0, _quad(0.05, 0.05), Color(0.55, 0.75, 0.45), Vector3(0.1, 0.15, 0.1), Vector3(0.3, 0, 0), Vector3(14, 5, 14))
		"dust":
			_ambient_fx = _particles(70, 10.0, _quad(0.04, 0.04), Color(0.45, 0.42, 0.4), Vector3(0.05, -0.05, 0.05), Vector3(0.2, 0, 0), Vector3(12, 5, 12))
		"snow":
			_ambient_fx = _particles(60, 8.0, _quad(0.06, 0.06), Color(0.92, 0.94, 0.98), Vector3(0.3, -1.0, 0.1), Vector3(0.4, 0, 0), Vector3(16, 8, 16))
		"rift":
			_ambient_fx = _particles(140, 7.0, _quad(0.07, 0.07), Color(0.76, 0.19, 0.48), Vector3(0.0, 0.6, 0.0), Vector3(0.5, 0, 0), Vector3(16, 6, 16))


func _apply_weather_fx() -> void:
	if _weather_fx:
		_weather_fx.queue_free()
		_weather_fx = null
	var rain := weather in ["rain", "storm"]
	match weather:
		"rain", "storm":
			_weather_fx = _particles(700, 1.0, _quad(0.025, 0.55), Color(0.62, 0.66, 0.74), Vector3(0.6, -16.0, 0.3), Vector3.ZERO, Vector3(18, 9, 18))
		"snow":
			_weather_fx = _particles(450, 6.0, _quad(0.07, 0.07), Color(0.94, 0.96, 1.0), Vector3(0.6, -1.6, 0.2), Vector3(0.6, 0, 0), Vector3(18, 9, 18))
		"ash":
			_weather_fx = _particles(300, 7.0, _quad(0.06, 0.06), Color(0.5, 0.48, 0.47), Vector3(0.5, -0.7, 0.2), Vector3(0.5, 0, 0), Vector3(18, 9, 18))
	overcast = 0.0
	if weather in ["cloudy", "fog", "snow", "ash"]:
		overcast = 0.5
	if rain:
		overcast = 0.75
	Audio.set_ambience(_ambience_name(), rain and not indoor)
	RenderingServer.global_shader_parameter_set("g_wind", (0.8 if env_data.get("wind", false) else 0.3) + (0.4 if rain else 0.0))


func _ambience_name() -> String:
	match str(env_data.get("ambience", "")):
		"village":
			return "amb_village"
		"forest_wind", "wind":
			return "amb_wind"
		"wind_strong":
			return "amb_wind_strong"
		"marsh":
			return "amb_marsh"
		"cave":
			return "amb_cave"
		"rift_whispers":
			return "amb_rift"
		"bells":
			return "amb_wind"
	return "amb_wind"


func is_wet() -> bool:
	return weather in ["rain", "storm"] and not indoor


func _process(delta: float) -> void:
	if _cam and is_instance_valid(_cam):
		var cp := _cam.global_position
		if _ambient_fx:
			_ambient_fx.global_position = cp + Vector3(0, 3, 0)
		if _weather_fx:
			_weather_fx.global_position = cp + Vector3(0, 8, 0)
	if not Game.playing:
		return
	_weather_timer += delta
	if _weather_timer > 240.0:
		_weather_timer = 0.0
		if randf() < 0.5:
			set_weather(_roll_weather())
	if weather in ["rain", "storm"] and not indoor:
		_next_lightning -= delta
		if _next_lightning <= 0.0:
			_next_lightning = randf_range(14.0, 40.0)
			if randf() < (0.6 if weather == "storm" else 0.25):
				_lightning_t = 0.18
				_thunder_delay = randf_range(0.5, 2.5)
	if _lightning_t > 0.0:
		_lightning_t -= delta
		view.set_atmosphere({"lightning": 0.35 if _lightning_t > 0.09 else 0.12})
		if _lightning_t <= 0.0:
			view.set_atmosphere({"lightning": 0.0})
	if _thunder_delay > 0.0:
		_thunder_delay -= delta
		if _thunder_delay <= 0.0:
			Audio.play("thunder", null, -4.0)
	update(delta)


## Recalcula cores; só muda quando a hora cruza um dos 8 passos da paleta (transições em degraus).
func update(_delta: float, force: bool = false) -> void:
	var t := Game.time_of_day()
	var step := int(t * 4.0)
	if step == _last_step and not force:
		return
	_last_step = step
	var top := Color(str(env_data.get("sky_top", "#3A3F4E")))
	var hor := Color(str(env_data.get("sky_horizon", "#7B7A82")))
	var fogc := Color(str(env_data.get("fog_color", "#8A8A92")))
	var amb := Color(str(env_data.get("ambient", "#5A5A66")))
	var sunc := Color(str(env_data.get("sun", "#E8D8C0")))
	var sun_e := float(env_data.get("sun_energy", 0.9))
	var dens := float(env_data.get("fog_density", 0.015))
	var night := 0.0
	var dusk := 0.0
	var ph := Game.phase()
	if env_data.get("permanent_dusk", false):
		ph = "dusk"
	if not indoor:
		match ph:
			"dawn":
				var k: float = clamp((t - 5.0) / 2.0, 0.0, 1.0)
				night = 1.0 - k
				dusk = 0.6
			"dusk":
				var k2: float = clamp((t - 16.0) / 2.0, 0.0, 1.0) if not env_data.get("permanent_dusk", false) else 0.5
				dusk = 0.5 + k2 * 0.5
				night = k2 * 0.25
			"night":
				night = 1.0
		night = floor(night * 8.0) / 8.0
		dusk = floor(dusk * 8.0) / 8.0
		var warm := Color(0.95, 0.55, 0.35)
		top = top.lerp(Color(0.18, 0.12, 0.2), dusk * 0.4)
		hor = hor.lerp(warm, dusk * 0.45)
		sunc = sunc.lerp(warm, dusk * 0.6)
		top = top.lerp(Color(0.03, 0.035, 0.07), night)
		hor = hor.lerp(Color(0.08, 0.09, 0.14), night)
		fogc = fogc.lerp(Color(0.07, 0.08, 0.12), night * 0.9).lerp(warm.darkened(0.3), dusk * 0.2)
		amb = amb.lerp(Color(0.12, 0.14, 0.24), night * 0.85)
		sun_e = lerp(sun_e, 0.22, night)
		sunc = sunc.lerp(Color(0.55, 0.62, 0.85), night)
		var grey := Color(0.45, 0.46, 0.5)
		top = top.lerp(grey.darkened(0.3 + night * 0.6), overcast * 0.6)
		hor = hor.lerp(grey.darkened(night * 0.7), overcast * 0.4)
		sun_e *= 1.0 - overcast * 0.45
		dens *= 1.0 + overcast * 0.8 + (1.5 if weather == "fog" else 0.0)
	else:
		sun_e = 0.0
	# sol / lua
	var day_t := (t - 6.0) / 12.0
	var ang := day_t * PI
	var sun_dir := Vector3(cos(ang), max(sin(ang), 0.05), 0.35).normalized()
	if night >= 0.5:
		sun_dir = Vector3(-cos(ang), max(-sin(ang), 0.2), -0.3).normalized()
	sun.light_color = sunc
	sun.light_energy = sun_e
	sun.visible = sun_e > 0.01
	sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP if absf(sun_dir.y) < 0.99 else Vector3.FORWARD)
	env.background_color = hor
	env.ambient_light_color = amb
	env.ambient_light_energy = 1.0
	RenderingServer.global_shader_parameter_set("g_time_of_day", t / 24.0)
	if view:
		view.set_atmosphere({
			"sky_top": top, "sky_horizon": hor, "fog_color": fogc, "fog_density": dens,
			"sun_dir": sun_dir if night < 0.5 else -sun_dir, "sun_color": sunc, "night": night,
			"sun_visible": (1.0 - overcast * 0.8) * (1.0 - night), "indoor": 1.0 if indoor else 0.0,
			"ambient": amb, "fog_start": 4.0 if indoor else 8.0,
		})
