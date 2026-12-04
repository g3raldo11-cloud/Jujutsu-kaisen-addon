## Esqueleto procedural de personagem: partes voxel articuladas animadas por código a 12 quadros/s
## (17.6: animação em passos, sem interpolação suave). Poses: idle, walk, run, windup, strike,
## cast, block, hit, stagger, kneel, death, sit, fly.
class_name Rig
extends Node3D

const FPS := 12.0

var desc: Dictionary
var data: Dictionary
var nodes: Dictionary = {}       # nome -> Node3D (junta)
var meshes: Array[MeshInstance3D] = []
var mat: ShaderMaterial
var state := "idle"
var state_t := 0.0
var speed := 0.0                 # velocidade de deslocamento (m/s) para o ciclo de passos
var _acc := 0.0
var _phase := 0.0
var flash_t := 0.0
var shell: Array[MeshInstance3D] = []
var weapon_node: Node3D
var offhand_node: Node3D
var height := 1.75
var aim_pitch := 0.0
var dead_fall := 0.0
var time_scale := 1.0            # câmera lenta do mundo (Olho de Falcão)


func setup(d: Dictionary, cast_shadow: bool = true) -> void:
	desc = d
	data = Models.character(d)
	height = float(data.get("height", 1.75))
	mat = Shaders.actor_mat()
	match str(data["kind"]):
		"biped":
			_build_biped(data, self, cast_shadow)
		"quad":
			_build_quad(data, cast_shadow)
		"spider":
			_build_spider(data, cast_shadow)
	if desc.get("ghost", false):
		mat.set_shader_parameter("tint", Color(0.7, 0.9, 1.0, 1.0))
		mat.set_shader_parameter("emission", Color(0.25, 0.45, 0.6, 1.0))
		mat.set_shader_parameter("fade", 0.6)


func _mi(mesh: Mesh, parent: Node3D, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	meshes.append(mi)
	return mi


func _joint(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	parent.add_child(n)
	nodes[name] = n
	return n


func _build_biped(d: Dictionary, root: Node3D, cs: bool, prefix: String = "") -> void:
	var j: Dictionary = d["joints"]
	var p: Dictionary = d["parts"]
	var hips := _joint(prefix + "hips", root, Vector3(0, j["torso"].y, 0))
	var torso := _joint(prefix + "torso", hips, Vector3.ZERO)
	_mi(p["torso"], torso, cs)
	var head := _joint(prefix + "head", torso, j["head"])
	_mi(p["head"], head, cs)
	for side in ["l", "r"]:
		var arm := _joint(prefix + "arm_" + side, torso, Vector3(j["arm_" + side].x, j["arm_" + side].y, 0))
		_mi(p["arm_" + side], arm, cs)
		var hand := _joint(prefix + "hand_" + side, arm, j["hand"])
		if side == "r" and p.has("weapon"):
			var wn := Node3D.new()
			wn.rotation_degrees = Vector3(-80, 0, 0)
			hand.add_child(wn)
			_mi(p["weapon"], wn, cs)
			if prefix == "":
				weapon_node = wn
		if side == "l" and p.has("offhand"):
			var on := Node3D.new()
			on.rotation_degrees = Vector3(-10, 0, 0) if str(d.get("body", "")) != "goblin" else Vector3(0, 0, 0)
			on.position = Vector3(-0.06, 0, -0.05)
			hand.add_child(on)
			_mi(p["offhand"], on, cs)
			if prefix == "":
				offhand_node = on
	for side in ["l", "r"]:
		var leg := _joint(prefix + "leg_" + side, hips, Vector3(j["leg_" + side].x, 0, 0))
		_mi(p["leg_" + side], leg, cs)


func _build_quad(d: Dictionary, cs: bool) -> void:
	var j: Dictionary = d["joints"]
	var p: Dictionary = d["parts"]
	var torso := _joint("torso", self, j["torso"])
	_mi(p["torso"], torso, cs)
	var head := _joint("head", torso, j["head"])
	_mi(p["head"], head, cs)
	var tail := _joint("tail", torso, j["tail"])
	tail.rotation_degrees.x = 25
	_mi(p["tail"], tail, cs)
	for n in ["leg_fl", "leg_fr", "leg_bl", "leg_br"]:
		var leg := _joint(n, torso, j[n])
		_mi(p["leg_fl"], leg, cs)
	if d.has("rider"):
		var seat := _joint("seat", torso, Vector3(0, 6.5 * float(d["vs"]), 0.5 * float(d["vs"])))
		var rider := Node3D.new()
		rider.position = Vector3(0, -float(d["rider"]["joints"]["torso"].y) * 0.55, 0)
		seat.add_child(rider)
		_build_biped(d["rider"], rider, cs, "r_")
		nodes["r_leg_l"].rotation_degrees = Vector3(-70, 0, -25)
		nodes["r_leg_r"].rotation_degrees = Vector3(-70, 0, 25)
		if nodes["r_arm_r"].get_child_count() > 0:
			pass


func _build_spider(d: Dictionary, cs: bool) -> void:
	var j: Dictionary = d["joints"]
	var p: Dictionary = d["parts"]
	var torso := _joint("torso", self, j["torso"])
	_mi(p["torso"], torso, cs)
	for i in range(4):
		for side in ["l", "r"]:
			var n := "leg_%s%d" % [side, i]
			var leg := _joint(n, torso, j[n] - Vector3(0, j["torso"].y, 0))
			leg.rotation_degrees.y = (180.0 if side == "l" else 0.0) + (-35.0 + i * 23.0) * (1.0 if side == "r" else -1.0)
			_mi(p["leg"], leg, cs)


## Contorno colorido (elite, Maculado, alvo travado). Cor transparente remove.
func set_outline(c: Color) -> void:
	for s in shell:
		s.queue_free()
	shell.clear()
	if c.a <= 0.0:
		return
	var sm := Shaders.shell_mat(c, 0.025 * max(1.0, height / 1.8))
	for m in meshes:
		var s := MeshInstance3D.new()
		s.mesh = m.mesh
		s.material_override = sm
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(s)
		shell.append(s)


func flash(c: Color = Color.WHITE, t: float = 0.12) -> void:
	flash_t = t
	mat.set_shader_parameter("flash_color", c)
	mat.set_shader_parameter("flash", 0.85)


func set_fade(f: float) -> void:
	mat.set_shader_parameter("fade", f)


func set_emission(c: Color) -> void:
	mat.set_shader_parameter("emission", c)


func play(s: String) -> void:
	if s != state:
		state = s
		state_t = 0.0


func _process(delta: float) -> void:
	delta *= time_scale
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			mat.set_shader_parameter("flash", 0.0)
	state_t += delta
	_phase += delta * max(speed, 0.0) * 1.6
	_acc += delta
	if _acc < 1.0 / FPS:
		return
	_acc = 0.0
	match str(data.get("kind", "")):
		"biped":
			_pose_biped("")
			if data.has("rider"):
				pass
		"quad":
			_pose_quad()
		"spider":
			_pose_spider()


func _n(name: String) -> Node3D:
	return nodes.get(name, null)


func _setr(name: String, rot: Vector3) -> void:
	var n := _n(name)
	if n:
		n.rotation_degrees = rot


func _pose_biped(p: String) -> void:
	var t := state_t
	var sw := sin(_phase * 2.2)
	var big := 1.0 if speed > 4.0 else 0.6
	var arm_l := Vector3.ZERO
	var arm_r := Vector3.ZERO
	var leg_l := Vector3.ZERO
	var leg_r := Vector3.ZERO
	var torso := Vector3.ZERO
	var head := Vector3(aim_pitch * 0.5, 0, 0)
	var hips_y := 0.0
	match state:
		"idle":
			var b := sin(t * 2.0) * 2.0
			torso = Vector3(b * 0.5, 0, 0)
			arm_l = Vector3(0, 0, -6 - b)
			arm_r = Vector3(-10, 0, 6 + b)
		"walk", "run":
			leg_l = Vector3(sw * 35 * big, 0, 0)
			leg_r = Vector3(-sw * 35 * big, 0, 0)
			arm_l = Vector3(-sw * 30 * big, 0, -6)
			arm_r = Vector3(sw * 30 * big - 10, 0, 6)
			torso = Vector3(-8 * big if state == "run" else -3, 0, 0)
		"windup":
			arm_r = Vector3(-150, 0, 25)
			torso = Vector3(0, -25, 0)
			arm_l = Vector3(-30, 0, -15)
			leg_l = Vector3(-15, 0, 0)
			leg_r = Vector3(10, 0, 0)
		"strike":
			arm_r = Vector3(-40 + min(t * 400, 60), 0, -10)
			torso = Vector3(15, 20, 0)
			arm_l = Vector3(10, 0, -10)
			leg_l = Vector3(-25, 0, 0)
			leg_r = Vector3(15, 0, 0)
		"windup_heavy":
			arm_r = Vector3(-170, 0, 5)
			arm_l = Vector3(-170, 0, -5)
			torso = Vector3(-15, 0, 0)
		"strike_heavy":
			arm_r = Vector3(-10, 0, 5)
			arm_l = Vector3(-10, 0, -5)
			torso = Vector3(30, 0, 0)
			leg_l = Vector3(-30, 0, 0)
		"throw", "aim":
			arm_r = Vector3(-90 + aim_pitch, 0, 0)
			arm_l = Vector3(-90 + aim_pitch, 0, 25)
			torso = Vector3(0, -15, 0)
		"cast":
			arm_r = Vector3(-110, 0, 20)
			arm_l = Vector3(-110, 0, -20)
			head = Vector3(-15, 0, 0)
		"block":
			arm_l = Vector3(-80, 30, -10)
			arm_r = Vector3(-30, 0, 10)
			torso = Vector3(10, 0, 0)
		"hit":
			torso = Vector3(-20, 0, 8)
			head = Vector3(-20, 0, 0)
			arm_l = Vector3(20, 0, -20)
			arm_r = Vector3(20, 0, 20)
		"stagger", "kneel":
			torso = Vector3(35, 0, 0)
			head = Vector3(25, 0, 0)
			leg_l = Vector3(-70, 0, 0)
			leg_r = Vector3(60, 0, 0)
			hips_y = -0.25 * height / 1.75
			arm_l = Vector3(-40, 0, -10)
			arm_r = Vector3(-40, 0, 10)
		"stun", "frozen":
			torso = Vector3(10, 0, 0)
			head = Vector3(20, 0, 10)
			arm_l = Vector3(0, 0, -25)
			arm_r = Vector3(0, 0, 25)
		"death":
			var f: float = clamp(t * 2.5, 0.0, 1.0)
			torso = Vector3(-90 * f, 0, 0)
			hips_y = -0.4 * height / 1.75 * f
			arm_l = Vector3(-60 * f, 0, -40 * f)
			arm_r = Vector3(-60 * f, 0, 40 * f)
			leg_l = Vector3(-20 * f, 0, 0)
			leg_r = Vector3(-10 * f, 0, 0)
		"sit":
			leg_l = Vector3(-90, 0, -5)
			leg_r = Vector3(-90, 0, 5)
			hips_y = -0.4 * height / 1.75
		"talk":
			var b2 := sin(t * 5.0) * 10.0
			arm_r = Vector3(-40 + b2, 0, 10)
			head = Vector3(sin(t * 3.0) * 5, sin(t * 2.0) * 8, 0)
		"laugh":
			torso = Vector3(-10 + sin(t * 18.0) * 6, 0, 0)
			head = Vector3(-25, 0, 0)
		"leap":
			leg_l = Vector3(-60, 0, 0)
			leg_r = Vector3(20, 0, 0)
			arm_r = Vector3(-140, 0, 10)
			arm_l = Vector3(-120, 0, -10)
	_setr(p + "arm_l", arm_l)
	_setr(p + "arm_r", arm_r)
	_setr(p + "leg_l", leg_l)
	_setr(p + "leg_r", leg_r)
	_setr(p + "torso", torso)
	_setr(p + "head", head)
	var hips := _n(p + "hips")
	if hips:
		var base_y: float = data["joints"]["torso"].y if p == "" else data["rider"]["joints"]["torso"].y
		var bob := absf(sin(_phase * 2.2)) * 0.03 * height if state in ["walk", "run"] else 0.0
		hips.position.y = base_y + hips_y + bob
	if state == "death" and str(data.get("kind")) == "biped":
		rotation_degrees.x = 0.0
	if data.has("rider") and p == "":
		_pose_biped("r_")


func _pose_quad() -> void:
	var sw := sin(_phase * 2.6)
	var t := state_t
	var torso := Vector3.ZERO
	var head := Vector3.ZERO
	var legs := {"leg_fl": Vector3.ZERO, "leg_fr": Vector3.ZERO, "leg_bl": Vector3.ZERO, "leg_br": Vector3.ZERO}
	match state:
		"walk", "run":
			var a := 40.0 if state == "run" else 25.0
			legs["leg_fl"] = Vector3(sw * a, 0, 0)
			legs["leg_br"] = Vector3(sw * a, 0, 0)
			legs["leg_fr"] = Vector3(-sw * a, 0, 0)
			legs["leg_bl"] = Vector3(-sw * a, 0, 0)
			head = Vector3(sin(_phase * 5.2) * 4, 0, 0)
		"windup":
			torso = Vector3(-10, 0, 0)
			head = Vector3(-25, 0, 0)
			legs["leg_bl"] = Vector3(30, 0, 0)
			legs["leg_br"] = Vector3(30, 0, 0)
		"strike", "leap":
			torso = Vector3(10, 0, 0)
			head = Vector3(20, 0, 0)
			legs["leg_fl"] = Vector3(-50, 0, 0)
			legs["leg_fr"] = Vector3(-50, 0, 0)
		"hit", "stagger", "stun":
			torso = Vector3(0, 0, 15)
			head = Vector3(-15, 0, 0)
		"death":
			var f: float = clamp(t * 2.5, 0.0, 1.0)
			torso = Vector3(0, 0, 80 * f)
		"idle":
			head = Vector3(sin(t * 1.5) * 4, sin(t * 0.7) * 10, 0)
		"howl":
			head = Vector3(-50, 0, 0)
			torso = Vector3(-15, 0, 0)
	_setr("torso", torso)
	_setr("head", head)
	for k in legs.keys():
		_setr(k, legs[k])
	if data.has("rider"):
		_pose_biped("r_")


func _pose_spider() -> void:
	var t := state_t
	var torso := _n("torso")
	for i in range(4):
		for side in ["l", "r"]:
			var n := _n("leg_%s%d" % [side, i])
			if n == null:
				continue
			var base_y := (180.0 if side == "l" else 0.0) + (-35.0 + i * 23.0) * (1.0 if side == "r" else -1.0)
			var lift := 0.0
			if state in ["walk", "run"]:
				lift = sin(_phase * 4.0 + i * 1.6 + (PI if side == "l" else 0.0)) * 18.0
			elif state == "death":
				lift = 50.0 * clamp(t * 2.0, 0.0, 1.0)
			elif state in ["windup", "strike"] and i == 0:
				lift = -40.0 if state == "windup" else 20.0
			n.rotation_degrees = Vector3(0, base_y, lift)
	if torso:
		torso.rotation_degrees = Vector3(-10 if state == "windup" else (10 if state == "strike" else 0), 0, 0)
		if state == "death":
			torso.rotation_degrees.z = 180.0 * clamp(t * 1.5, 0.0, 1.0)
