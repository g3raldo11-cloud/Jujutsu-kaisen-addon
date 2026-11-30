class_name Viewmodel
extends Node
## Braços e armas em primeira pessoa (2.9): renderizados num SubViewport com mundo
## próprio e câmera de FOV fixo 60°, para nunca atravessar paredes.
## As luzes do mundo (sol/lua, luz pontual mais forte por perto e a tocha) são
## copiadas para este mundo a cada quadro. A animação é procedural, por poses.

const FOV := 60.0

var viewport: SubViewport
var display: TextureRect
var layer: CanvasLayer
var cam: Camera3D
var key_light: DirectionalLight3D
var fill_light: OmniLight3D
var torch_light: OmniLight3D
var env: Environment
var root: Node3D            ## recebe balanço (bob) e atraso de giro (sway)
var r_hand: Node3D
var l_hand: Node3D
var sword: Node3D
var shield: Node3D
var torch: Node3D
var flask: Node3D
var sword_base: Node3D
var sword_tip: Node3D
var trail: WeaponTrail
var veins: Array = []
var flame_mi: MeshInstance3D
var _ember_mi: MeshInstance3D

# Estado de pose (posição e rotação em graus, por mão)
var _r_pos := Vector3.ZERO
var _r_rot := Vector3.ZERO
var _l_pos := Vector3.ZERO
var _l_rot := Vector3.ZERO
var _tracks: Array = []      ## fila de poses: {name, dur, trans, ease, hands}
var _cur: Dictionary = {}
var _cur_t := 0.0
var _from := {}
var _idle_pose := "idle"
var _sway := Vector2.ZERO
var _sway_target := Vector2.ZERO
var _tremble := 0.0
var _recoil := 0.0
var _time := 0.0
var _whirl := false
var _whirl_phase := 0.0
var _offhand_mode := "shield"   ## "shield", "torch", "none"
var has_weapon := true

## Biblioteca de poses (espaço da câmera do viewmodel; -Z para frente).
## "r"/"l": [posição, rotação em graus (X, Y, Z)].
const POSES := {
	"hidden": {"r": [Vector3(0.45, -0.9, -0.4), Vector3(-10, 0, -10)], "l": [Vector3(-0.45, -0.95, -0.4), Vector3(0, 20, 0)]},
	"idle": {"r": [Vector3(0.34, -0.38, -0.60), Vector3(-34, -4, 16)], "l": [Vector3(-0.46, -0.50, -0.58), Vector3(-8, 52, 8)]},
	"idle_torch": {"r": [Vector3(0.34, -0.38, -0.60), Vector3(-34, -4, 16)], "l": [Vector3(-0.34, -0.42, -0.54), Vector3(-10, 0, -6)]},
	"run": {"r": [Vector3(0.36, -0.44, -0.54), Vector3(-60, 0, 28)], "l": [Vector3(-0.48, -0.56, -0.52), Vector3(0, 58, 12)]},
	"light1_wind": {"r": [Vector3(0.46, -0.06, -0.42), Vector3(25, -10, -40)]},
	"light1_end": {"r": [Vector3(-0.28, -0.44, -0.62), Vector3(-105, 0, 62)]},
	"light2_wind": {"r": [Vector3(-0.22, -0.05, -0.46), Vector3(25, 10, 42)]},
	"light2_end": {"r": [Vector3(0.48, -0.46, -0.60), Vector3(-105, 0, -62)]},
	"light3_wind": {"r": [Vector3(0.30, -0.26, -0.22), Vector3(-86, 0, 4)]},
	"light3_end": {"r": [Vector3(0.10, -0.20, -0.98), Vector3(-90, 0, 0)]},
	"heavy_charge": {"r": [Vector3(0.18, 0.10, -0.28), Vector3(62, 0, -8)], "l": [Vector3(-0.42, -0.50, -0.45), Vector3(10, 40, 10)]},
	"heavy_end": {"r": [Vector3(0.04, -0.60, -0.72), Vector3(-150, 0, 0)]},
	"recoil": {"r": [Vector3(0.40, -0.18, -0.40), Vector3(10, 0, -20)]},
	"block": {"r": [Vector3(0.42, -0.48, -0.38), Vector3(-20, 0, -38)], "l": [Vector3(-0.04, -0.20, -0.40), Vector3(0, 0, 0)]},
	"block_hit": {"l": [Vector3(-0.04, -0.17, -0.31), Vector3(8, 0, 0)]},
	"parry": {"l": [Vector3(0.10, -0.12, -0.50), Vector3(0, -38, 18)]},
	"guard_break": {"l": [Vector3(-0.62, -0.62, -0.32), Vector3(30, 60, 40)], "r": [Vector3(0.45, -0.55, -0.35), Vector3(-10, 0, -30)]},
	"bash": {"l": [Vector3(0.00, -0.20, -0.74), Vector3(0, 0, 0)]},
	"charge": {"l": [Vector3(0.00, -0.24, -0.44), Vector3(0, 0, 0)], "r": [Vector3(0.42, -0.52, -0.34), Vector3(-15, 0, -40)]},
	"warcry_open": {"l": [Vector3(-0.62, -0.26, -0.50), Vector3(0, 30, 22)], "r": [Vector3(0.62, -0.20, -0.50), Vector3(-30, 0, -50)]},
	"warcry_hit": {"l": [Vector3(-0.10, -0.26, -0.48), Vector3(0, 10, 0)], "r": [Vector3(0.02, -0.18, -0.52), Vector3(-40, 0, 60)]},
	"seismic_up": {"r": [Vector3(0.00, 0.18, -0.36), Vector3(72, 0, 0)], "l": [Vector3(-0.16, 0.02, -0.36), Vector3(40, 20, 0)]},
	"seismic_down": {"r": [Vector3(0.00, -0.95, -0.62), Vector3(-165, 0, 0)], "l": [Vector3(-0.20, -0.85, -0.50), Vector3(-30, 20, 0)]},
	"whirl_right": {"r": [Vector3(0.70, -0.32, -0.62), Vector3(-90, 0, -92)], "l": [Vector3(-0.42, -0.50, -0.40), Vector3(0, 50, 10)]},
	"whirl_left": {"r": [Vector3(-0.70, -0.32, -0.62), Vector3(-90, 0, 92)]},
	"climb_up": {"r": [Vector3(0.28, 0.06, -0.52), Vector3(-80, 0, 0)], "l": [Vector3(-0.28, 0.06, -0.52), Vector3(-80, 0, 0)]},
	"climb_push": {"r": [Vector3(0.30, -0.50, -0.45), Vector3(-80, 0, 0)], "l": [Vector3(-0.30, -0.50, -0.45), Vector3(-80, 0, 0)]},
	"inspect": {"r": [Vector3(0.08, -0.14, -0.48), Vector3(-15, 70, 10)], "l": [Vector3(-0.45, -0.70, -0.45), Vector3(0, 30, 0)]},
	"drink_low": {"l": [Vector3(-0.40, -0.85, -0.35), Vector3(0, 40, 0)]},
	"drink_up": {"l": [Vector3(-0.06, -0.14, -0.26), Vector3(-60, 0, 30)]},
	"reach": {"l": [Vector3(-0.12, -0.22, -0.62), Vector3(-80, 0, 0)], "r": [Vector3(0.40, -0.55, -0.40), Vector3(-20, 0, -30)]},
	"finisher_up": {"r": [Vector3(0.10, 0.05, -0.40), Vector3(-160, 0, 0)]},
	"finisher_down": {"r": [Vector3(0.05, -0.55, -0.75), Vector3(-178, 0, 0)]},
	"throw_back": {"l": [Vector3(-0.20, -0.05, -0.20), Vector3(40, 0, 0)]},
	"throw_fwd": {"l": [Vector3(-0.10, -0.25, -0.85), Vector3(-60, 0, 0)]},
	"knocked": {"r": [Vector3(0.55, -0.85, -0.35), Vector3(-30, 0, -40)], "l": [Vector3(-0.55, -0.85, -0.35), Vector3(-30, 0, 40)]},
}


func _ready() -> void:
	_build_viewport()
	_build_model()
	set_pose_immediate("hidden")
	get_tree().root.size_changed.connect(_on_resize)
	Settings.changed.connect(_on_resize)
	_on_resize()


func _build_viewport() -> void:
	layer = CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	display = TextureRect.new()
	display.texture = viewport.get_texture()
	display.set_anchors_preset(Control.PRESET_FULL_RECT)
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(display)
	cam = Camera3D.new()
	# FOV vertical de 60°: braços e armas com tamanho estável em qualquer proporção de tela.
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = FOV
	cam.near = 0.02
	cam.far = 10.0
	viewport.add_child(cam)
	env = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.47, 0.55)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)
	key_light = DirectionalLight3D.new()
	key_light.shadow_enabled = false
	viewport.add_child(key_light)
	fill_light = OmniLight3D.new()
	fill_light.light_energy = 0.0
	fill_light.shadow_enabled = false
	viewport.add_child(fill_light)
	root = Node3D.new()
	viewport.add_child(root)


func _on_resize() -> void:
	if viewport == null:
		return
	var s := get_tree().root.size
	# No estilo retrô os braços também são desenhados em meia resolução.
	var div := 2 if Settings.is_retro() else 1
	viewport.size = Vector2i(maxi(s.x / div, 64), maxi(s.y / div, 64))
	viewport.msaa_3d = Viewport.MSAA_DISABLED if Settings.is_retro() else Viewport.MSAA_2X


# ---------------------------------------------------------------- modelo
func _build_model() -> void:
	var mat := Mat.viewmodel()
	r_hand = Node3D.new()
	l_hand = Node3D.new()
	root.add_child(r_hand)
	root.add_child(l_hand)
	var leather := Color("5A4030")
	var glove := Color("3B2A20")
	var strap := Color("2A1E17")
	# Braço direito (luva e manga de couro)
	var rk := MeshKit.new()
	rk.box(Transform3D(Basis(), Vector3(0, 0, 0.01)), Vector3(0.085, 0.105, 0.11), glove)
	rk.limb(Vector3(0.0, -0.02, 0.05), Vector3(0.06, -0.12, 0.46), 0.045, 0.058, 8, leather)
	rk.limb(Vector3(0.012, -0.04, 0.12), Vector3(0.02, -0.05, 0.16), 0.05, 0.05, 8, strap)
	rk.limb(Vector3(0.03, -0.07, 0.26), Vector3(0.036, -0.08, 0.3), 0.054, 0.054, 8, strap)
	r_hand.add_child(Mat.instance(rk.build(), mat, false))
	# Braço esquerdo
	var lk := MeshKit.new()
	lk.box(Transform3D(Basis(), Vector3(0, 0, 0.01)), Vector3(0.085, 0.105, 0.11), glove)
	lk.limb(Vector3(0.0, -0.02, 0.05), Vector3(-0.06, -0.12, 0.46), 0.045, 0.058, 8, leather)
	lk.limb(Vector3(-0.012, -0.04, 0.12), Vector3(-0.02, -0.05, 0.16), 0.05, 0.05, 8, strap)
	l_hand.add_child(Mat.instance(lk.build(), mat, false))
	# Veias da Fúria de Sangue (ocultas até a habilidade)
	for hand in [r_hand, l_hand]:
		var side := 1.0 if hand == r_hand else -1.0
		var vk := MeshKit.new()
		vk.limb(Vector3(0.0, 0.03, 0.06), Vector3(0.05 * side, -0.07, 0.42), 0.006, 0.006, 4, Color("FF2A1A"), 1.0)
		vk.limb(Vector3(0.02 * side, 0.0, 0.1), Vector3(0.08 * side, -0.1, 0.36), 0.005, 0.005, 4, Color("FF2A1A"), 1.0)
		var vmi := Mat.instance(vk.build(), mat, false)
		vmi.visible = false
		hand.add_child(vmi)
		veins.append(vmi)
	# Espada Enferrujada
	sword = Node3D.new()
	r_hand.add_child(sword)
	var sk := MeshKit.new()
	var rust := Color("6B5A50")
	var steel := Color("6E6C68")
	sk.cylinder(Transform3D(Basis(), Vector3(0, 0, 0)), 0.019, 0.019, 0.15, 8, Color("3A2818"))
	sk.sphere(Transform3D(Basis(), Vector3(0, -0.095, 0)), 0.03, 4, 8, Color("4E4A46"), 0.0, 0.3)
	sk.box(Transform3D(Basis(), Vector3(0, 0.09, 0)), Vector3(0.17, 0.03, 0.04), Color("4E4A46"), 0.0, 0.3)
	sk.box(Transform3D(Basis(), Vector3(0, 0.46, 0)), Vector3(0.052, 0.70, 0.012), steel, 0.0, 0.22)
	sk.box(Transform3D(Basis(), Vector3(0.0, 0.46, 0.0)), Vector3(0.016, 0.66, 0.018), Color("6E6C68"), 0.0, 0.2)
	sk.box(Transform3D(Basis(), Vector3(0.012, 0.30, 0.0)), Vector3(0.03, 0.09, 0.016), rust)
	sk.box(Transform3D(Basis(), Vector3(-0.015, 0.58, 0.0)), Vector3(0.026, 0.07, 0.016), rust)
	sk.flat_tri(Vector3(-0.029, 0.81, 0.0), Vector3(0.029, 0.81, 0.0), Vector3(0.0, 0.92, 0.0), Vector3.BACK, steel, 0.0, 0.35)
	sk.flat_tri(Vector3(-0.029, 0.81, 0.0), Vector3(0.029, 0.81, 0.0), Vector3(0.0, 0.92, 0.0), Vector3.FORWARD, steel, 0.0, 0.35)
	sword.add_child(Mat.instance(sk.build(), mat, false))
	sword_base = Node3D.new()
	sword_base.position = Vector3(0, 0.16, 0)
	sword.add_child(sword_base)
	sword_tip = Node3D.new()
	sword_tip.position = Vector3(0, 0.9, 0)
	sword.add_child(sword_tip)
	# Escudo de Tábuas: uma porta com a marca da fechadura.
	shield = Node3D.new()
	shield.position = Vector3(0.0, 0.06, -0.07)
	l_hand.add_child(shield)
	var shk := MeshKit.new()
	var woods := [Color("6B4A2E"), Color("5E412A"), Color("704E31"), Color("5A3F28"), Color("67472D")]
	for i in range(5):
		var x := -0.22 + i * 0.11
		var h := 0.64 - absf(float(i) - 2.0) * 0.02
		shk.box(Transform3D(Basis(), Vector3(x, 0.0, 0.0)), Vector3(0.105, h, 0.032), woods[i])
	shk.box(Transform3D(Basis(), Vector3(0, 0.18, 0.03)), Vector3(0.52, 0.06, 0.028), Color("4A3322"))
	shk.box(Transform3D(Basis(), Vector3(0, -0.18, 0.03)), Vector3(0.52, 0.06, 0.028), Color("4A3322"))
	shk.box(Transform3D(Basis(), Vector3(0.13, -0.02, -0.02)), Vector3(0.09, 0.13, 0.01), Color("3E3C3A"), 0.0, 0.3)
	shk.box(Transform3D(Basis(), Vector3(0.13, -0.03, -0.026)), Vector3(0.016, 0.04, 0.006), Color("0E0B0B"))
	shk.sphere(Transform3D(Basis(), Vector3(0.13, 0.0, -0.026)), 0.012, 3, 6, Color("0E0B0B"))
	for p in [Vector3(-0.2, 0.25, -0.02), Vector3(0.2, 0.25, -0.02), Vector3(-0.2, -0.25, -0.02), Vector3(0.2, -0.25, -0.02)]:
		shk.sphere(Transform3D(Basis(), p), 0.012, 3, 6, Color("3E3C3A"), 0.0, 0.4)
	shield.add_child(Mat.instance(shk.build(), mat, false))
	# Tocha (substitui o escudo quando acesa)
	torch = Node3D.new()
	l_hand.add_child(torch)
	var tk := MeshKit.new()
	tk.cylinder(Transform3D(Basis(), Vector3(0, 0.12, 0)), 0.022, 0.026, 0.5, 6, Color("4A3322"))
	tk.cylinder(Transform3D(Basis(), Vector3(0, 0.38, 0)), 0.045, 0.04, 0.1, 6, Color("2A221C"))
	torch.add_child(Mat.instance(tk.build(), mat, false))
	flame_mi = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.17)
	q.center_offset = Vector3(0, 0.085, 0)
	flame_mi.mesh = q
	var tfm := Mat.flame(1.7)
	tfm.set_shader_parameter("intensity", 1.25)
	flame_mi.material_override = tfm
	flame_mi.position = Vector3(0, 0.42, 0)
	flame_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch.add_child(flame_mi)
	torch_light = OmniLight3D.new()
	torch_light.light_color = Mat.TORCH
	torch_light.light_energy = 1.6
	torch_light.omni_range = 2.5
	torch_light.position = Vector3(0, 0.55, 0)
	torch.add_child(torch_light)
	torch.visible = false
	# Frasco (aparece ao beber)
	flask = Node3D.new()
	l_hand.add_child(flask)
	var fk := MeshKit.new()
	fk.cylinder(Transform3D(Basis(), Vector3(0, 0.05, 0)), 0.04, 0.04, 0.09, 8, Color("7FA8A0"), 0.25, 0.4)
	fk.sphere(Transform3D(Basis(), Vector3(0, 0.0, 0)), 0.05, 5, 8, Color("C2A040"), 0.5, 0.4)
	fk.cylinder(Transform3D(Basis(), Vector3(0, 0.12, 0)), 0.016, 0.016, 0.05, 6, Color("4A3322"))
	flask.add_child(Mat.instance(fk.build(), mat, false))
	flask.visible = false
	# Brasa na mão ao acender Lanternas
	var ek := MeshKit.new()
	ek.sphere(Transform3D(Basis(), Vector3.ZERO), 0.03, 4, 6, Mat.EMBER, 1.0)
	_ember_mi = Mat.instance(ek.build(), mat, false)
	_ember_mi.position = Vector3(0, 0.07, -0.05)
	_ember_mi.visible = false
	l_hand.add_child(_ember_mi)
	trail = WeaponTrail.new()
	trail.setup(sword_base, sword_tip)
	viewport.add_child(trail)


# ---------------------------------------------------------------- poses
func set_pose_immediate(name: String) -> void:
	var p: Dictionary = POSES.get(name, POSES["idle"])
	if p.has("r"):
		_r_pos = p["r"][0]
		_r_rot = p["r"][1]
	if p.has("l"):
		_l_pos = p["l"][0]
		_l_rot = p["l"][1]
	_tracks.clear()
	_cur = {}
	_apply()


## Enfileira uma pose. hands: "rl" (ambas), "r" ou "l". Limpa a fila se `clear`.
func pose(name: String, duration: float, clear := true, trans := Tween.TRANS_CUBIC, ease := Tween.EASE_OUT) -> void:
	if clear:
		_tracks.clear()
		_cur = {}
	_tracks.append({"name": name, "dur": maxf(duration, 0.001), "trans": trans, "ease": ease})


func set_idle_pose(name: String) -> void:
	_idle_pose = name


func is_busy() -> bool:
	return not _cur.is_empty() or not _tracks.is_empty()


func _start_next() -> void:
	if _tracks.is_empty():
		_cur = {}
		return
	_cur = _tracks.pop_front()
	_cur_t = 0.0
	_from = {"rp": _r_pos, "rr": _r_rot, "lp": _l_pos, "lr": _l_rot}


func _offhand_idle() -> String:
	if _offhand_mode == "torch":
		return "idle_torch"
	return _idle_pose


func _process(delta: float) -> void:
	_time += delta
	if _cur.is_empty() and not _tracks.is_empty():
		_start_next()
	if not _cur.is_empty():
		_cur_t += delta
		var k := clampf(_cur_t / float(_cur["dur"]), 0.0, 1.0)
		var e: float = Tween.interpolate_value(0.0, 1.0, k, 1.0, _cur["trans"], _cur["ease"])
		var target: Dictionary = POSES.get(_cur["name"], {})
		if target.has("r"):
			_r_pos = _from["rp"].lerp(target["r"][0], e)
			_r_rot = _from["rr"].lerp(target["r"][1], e)
		if target.has("l"):
			_l_pos = _from["lp"].lerp(target["l"][0], e)
			_l_rot = _from["lr"].lerp(target["l"][1], e)
		if k >= 1.0:
			_start_next()
	elif _whirl:
		# Redemoinho: a espada passa da direita para a esquerda repetidamente (4 golpes/s).
		_whirl_phase += delta * 4.0
		var t := fmod(_whirl_phase, 1.0)
		var a: Dictionary = POSES["whirl_right"]
		var b: Dictionary = POSES["whirl_left"]
		_r_pos = a["r"][0].lerp(b["r"][0], t)
		_r_rot = a["r"][1].lerp(b["r"][1], t)
		_l_pos = _l_pos.lerp(a["l"][0], clampf(delta * 10.0, 0, 1))
		_l_rot = _l_rot.lerp(a["l"][1], clampf(delta * 10.0, 0, 1))
	else:
		# Volta suavemente à pose de descanso.
		var idle: Dictionary = POSES.get(_offhand_idle() if has_weapon else "hidden", POSES["idle"])
		var s := clampf(delta * 9.0, 0.0, 1.0)
		_r_pos = _r_pos.lerp(idle["r"][0], s)
		_r_rot = _r_rot.lerp(idle["r"][1], s)
		_l_pos = _l_pos.lerp(idle["l"][0], s)
		_l_rot = _l_rot.lerp(idle["l"][1], s)
	_sway = _sway.lerp(_sway_target, clampf(delta / 0.08, 0.0, 1.0))
	_sway_target = _sway_target.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))
	_recoil = move_toward(_recoil, 0.0, delta * 4.0)
	_apply()
	_sync_lights()


func _apply() -> void:
	var trem := Vector3.ZERO
	if _tremble > 0.0:
		trem = Vector3(sin(_time * 53.0), sin(_time * 47.0 + 1.3), 0.0) * 0.004 * _tremble
	r_hand.position = _r_pos + trem + Vector3(0, 0, _recoil * 0.06)
	r_hand.rotation_degrees = _r_rot
	l_hand.position = _l_pos - trem + Vector3(0, 0, _recoil * 0.08)
	l_hand.rotation_degrees = _l_rot
	root.rotation_degrees = Vector3(clampf(_sway.y, -3.0, 3.0), clampf(_sway.x, -3.0, 3.0), 0.0)


# ---------------------------------------------------------------- controles externos
## Atraso de giro (weapon sway): até 3° em cada eixo.
func add_look_delta(d: Vector2) -> void:
	_sway_target += Vector2(-d.x, -d.y) * 0.05
	_sway_target = _sway_target.clamp(Vector2(-3, -3), Vector2(3, 3))


func set_bob(offset: Vector3) -> void:
	root.position = offset


func set_recoil(amount: float) -> void:
	_recoil = maxf(_recoil, amount)


func set_tremble(amount: float) -> void:
	_tremble = amount


func set_veins(on: bool, pulse: float = 0.0) -> void:
	for v in veins:
		v.visible = on
		v.set_instance_shader_parameter("glow_boost", pulse)


func set_whirl(on: bool) -> void:
	_whirl = on
	trail.active = on
	if on:
		_whirl_phase = 0.0
		_tracks.clear()
		_cur = {}


func set_offhand(mode: String) -> void:
	_offhand_mode = mode
	shield.visible = mode == "shield"
	torch.visible = mode == "torch"


func show_flask(on: bool) -> void:
	flask.visible = on
	shield.visible = (not on) and _offhand_mode == "shield"
	torch.visible = (not on) and _offhand_mode == "torch"


func show_ember(on: bool) -> void:
	_ember_mi.visible = on


func set_weapon_visible(on: bool) -> void:
	has_weapon = on
	sword.visible = on
	shield.visible = on and _offhand_mode == "shield"


## Copia o sol/lua, o ambiente e a luz pontual mais forte por perto para o mundo do viewmodel.
func _sync_lights() -> void:
	var w = Game.world
	var player = Game.player
	if w == null or player == null:
		return
	var main_cam: Camera3D = player.get_camera()
	if main_cam == null:
		return
	var inv := main_cam.global_transform.affine_inverse()
	var sun: DirectionalLight3D = w.get("sun")
	if sun:
		key_light.transform = Transform3D(inv.basis * sun.global_transform.basis, Vector3.ZERO)
		key_light.light_color = sun.light_color
		key_light.light_energy = sun.light_energy * (1.0 if sun.visible else 0.0)
	var wenv: Environment = w.get("environment")
	if wenv:
		env.ambient_light_color = wenv.ambient_light_color
		env.ambient_light_energy = wenv.ambient_light_energy
	var best: Light3D = null
	var best_score := 0.0
	if w.has_method("nearby_lights"):
		for l in w.nearby_lights(main_cam.global_position, 16.0):
			var d := main_cam.global_position.distance_to(l.global_position)
			var r: float = l.omni_range if l is OmniLight3D else 8.0
			if d > r:
				continue
			var score: float = l.light_energy * (1.0 - d / r)
			if score > best_score:
				best_score = score
				best = l
	if best:
		fill_light.position = inv * best.global_position
		fill_light.light_color = best.light_color
		fill_light.light_energy = best.light_energy
		fill_light.omni_range = (best as OmniLight3D).omni_range if best is OmniLight3D else 8.0
	else:
		fill_light.light_energy = 0.0
	torch_light.light_energy = 1.4 + sin(_time * 25.0) * 0.05 + sin(_time * 4.0 * TAU) * 0.04
