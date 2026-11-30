class_name EnemyRig
extends Node3D
## Esqueleto procedural de um inimigo: pivôs com rotação de repouso, ciclo de
## caminhada e poses de ataque com velocidade de transição ajustável.

var parts: Dictionary = {}        ## nome -> Node3D
var rest: Dictionary = {}         ## nome -> Vector3 (graus)
var pose_target: Dictionary = {}  ## nome -> Vector3 (graus), sobrepõe o repouso
var current: Dictionary = {}
var pose_rate := 12.0
var walk_phase := 0.0
var walk_amp := 30.0
var arm_amp := 22.0
var stride_speed := 1.6           ## ciclos por metro
var bob_height := 0.04
var body_y := 0.0
var lie := 0.0                    ## 0 em pé, 1 caído (morte/derrubada)
var lie_side := 1.0
var tremble := 0.0
var _time := 0.0
var _base_y := 0.0


func add_part(name: String, node: Node3D, rest_deg: Vector3 = Vector3.ZERO) -> void:
	parts[name] = node
	rest[name] = rest_deg
	current[name] = rest_deg
	node.rotation_degrees = rest_deg


func set_pose(pose: Dictionary, rate: float = 12.0) -> void:
	pose_target = pose.duplicate()
	pose_rate = rate


func clear_pose(rate: float = 8.0) -> void:
	pose_target = {}
	pose_rate = rate


func update_rig(delta: float, move_speed: float) -> void:
	_time += delta
	walk_phase += move_speed * stride_speed * delta
	var s := sin(walk_phase * TAU)
	var walk_k := clampf(move_speed / 2.5, 0.0, 1.0)
	for name in parts.keys():
		var target: Vector3 = rest[name]
		if pose_target.has(name):
			target = pose_target[name]
		else:
			match name:
				"leg_l":
					target += Vector3(s * walk_amp * walk_k, 0, 0)
				"leg_r":
					target += Vector3(-s * walk_amp * walk_k, 0, 0)
				"arm_l":
					target += Vector3(-s * arm_amp * walk_k, 0, 0)
				"arm_r":
					target += Vector3(s * arm_amp * walk_k, 0, 0)
		if tremble > 0.0:
			target += Vector3(sin(_time * 41.0), sin(_time * 37.0), 0) * tremble
		var cur: Vector3 = current[name]
		cur = cur.lerp(target, clampf(delta * pose_rate, 0.0, 1.0))
		current[name] = cur
		parts[name].rotation_degrees = cur
	body_y = absf(s) * bob_height * walk_k
	if parts.has("root"):
		var r: Node3D = parts["root"]
		r.position.y = _base_y + body_y
		r.rotation_degrees.z = current["root"].z + lie * 85.0 * lie_side
		r.position.y -= lie * _base_y * 0.6


func set_base_height(y: float) -> void:
	_base_y = y
	if parts.has("root"):
		parts["root"].position.y = y
