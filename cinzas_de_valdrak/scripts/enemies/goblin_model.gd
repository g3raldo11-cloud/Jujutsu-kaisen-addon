class_name GoblinModel
extends RefCounted
## Modelo procedural dos goblins (2.10): 1,0–1,3 m, pele verde-acinzentada,
## orelhas longas e caídas, olhos amarelos emissivos, trapos e metal enferrujado.

const SKIN := Color("5E6B4A")
const SKIN_DARK := Color("4C5739")
const RAGS := Color("5B4F3E")
const RAGS_DARK := Color("3E352A")
const RUST := Color("5A5048")
const EYES := Color("F2B544")


## Monta o goblin no rig do inimigo e devolve os nós úteis (mãos, arma, flecha).
static func build(e: Enemy, variant: String) -> Dictionary:
	var rig := e.rig
	var out := {}
	var root := Node3D.new()
	rig.add_child(root)
	rig.add_part("root", root)
	rig.set_base_height(0.0)
	# Pernas
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.1 * side, 0.5, 0.02)
		root.add_child(leg)
		var lk := MeshKit.new()
		lk.limb(Vector3.ZERO, Vector3(0, -0.24, -0.04), 0.065, 0.055, 6, SKIN_DARK)
		lk.limb(Vector3(0, -0.24, -0.04), Vector3(0, -0.46, 0.0), 0.055, 0.05, 6, SKIN)
		lk.box(Transform3D(Basis(), Vector3(0, -0.48, -0.05)), Vector3(0.1, 0.06, 0.18), RAGS_DARK)
		e.add_mesh(leg, lk)
		rig.add_part("leg_l" if side < 0 else "leg_r", leg)
	# Tronco curvado
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.5, 0)
	root.add_child(torso)
	rig.add_part("torso", torso, Vector3(-22, 0, 0))
	var tk := MeshKit.new()
	tk.sphere(Transform3D(Basis.from_scale(Vector3(0.25, 0.28, 0.2)), Vector3(0, 0.24, 0)), 1.0, 6, 9, RAGS)
	tk.sphere(Transform3D(Basis.from_scale(Vector3(0.17, 0.16, 0.1)), Vector3(0, 0.3, -0.1)), 1.0, 5, 8, SKIN)
	tk.box(Transform3D(Basis(), Vector3(0, 0.06, 0)), Vector3(0.44, 0.06, 0.34), Color("3A2818"))
	tk.cylinder(Transform3D(Basis(), Vector3(0, -0.06, 0)), 0.27, 0.22, 0.22, 7, RAGS_DARK)
	tk.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.3)), Vector3(0.12, 0.08, -0.17)), Vector3(0.1, 0.12, 0.04), Color("6B5A44"))
	if variant == "archer":
		# Aljava de casca de árvore nas costas
		tk.cylinder(Transform3D(Basis.from_euler(Vector3(0.3, 0, 0.4)), Vector3(-0.08, 0.3, 0.2)), 0.07, 0.06, 0.42, 6, Color("4A3A2A"))
		for i in range(3):
			tk.limb(Vector3(-0.12 + i * 0.03, 0.5, 0.26), Vector3(-0.2 + i * 0.03, 0.68, 0.32), 0.008, 0.008, 3, Color("7B7A82"))
	e.add_mesh(torso, tk)
	# Cabeça
	var head := Node3D.new()
	head.position = Vector3(0, 0.48, -0.05)
	torso.add_child(head)
	rig.add_part("head", head, Vector3(20, 0, 0))
	var hk := MeshKit.new()
	hk.sphere(Transform3D(Basis.from_scale(Vector3(1.0, 0.92, 1.06)), Vector3(0, 0.1, 0)), 0.17, 7, 10, SKIN)
	hk.cylinder(Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(0, 0.08, -0.19)), 0.045, 0.0, 0.13, 6, SKIN_DARK)
	for side in [-1.0, 1.0]:
		hk.limb(Vector3(0.14 * side, 0.13, 0.0), Vector3(0.42 * side, 0.02, 0.1), 0.065, 0.012, 6, SKIN)
		if hk.low_poly:
			# Retrô: olhos quadrados e acesos, como pixels.
			hk.box(Transform3D(Basis(), Vector3(0.066 * side, 0.135, -0.15)), Vector3(0.05, 0.04, 0.03), EYES, 1.0)
		else:
			hk.sphere(Transform3D(Basis(), Vector3(0.065 * side, 0.135, -0.145)), 0.028, 3, 6, EYES, 1.0)
		hk.box(Transform3D(Basis(), Vector3(0.03 * side, 0.025, -0.16)), Vector3(0.022, 0.03, 0.02), Color("D8D0BC"))
	hk.box(Transform3D(Basis(), Vector3(0, 0.04, -0.155)), Vector3(0.13, 0.016, 0.02), Color("1A1214"))
	if variant == "archer":
		# Capuz de couro e rosto pintado de branco
		hk.sphere(Transform3D(Basis.from_scale(Vector3(1.12, 1.0, 1.12)), Vector3(0, 0.15, 0.04)), 0.18, 6, 9, Color("4A3A2A"))
		for side in [-1.0, 1.0]:
			hk.box(Transform3D(Basis(), Vector3(0.065 * side, 0.135, -0.14)), Vector3(0.07, 0.07, 0.012), Color("E0DCD0"))
	else:
		# Capacete de panela
		hk.cylinder(Transform3D(Basis.from_euler(Vector3(0.15, 0, 0.1)), Vector3(0, 0.25, 0.0)), 0.19, 0.2, 0.08, 9, RUST, 0.0, 0.3)
		hk.box(Transform3D(Basis.from_euler(Vector3(0.15, 0, 0)), Vector3(0, 0.27, 0.3)), Vector3(0.04, 0.025, 0.24), Color("3A2818"))
	e.add_mesh(head, hk)
	e.add_hurtbox(head, "cabeca", _sphere(0.21), Vector3(0, 0.1, 0))
	e.add_hurtbox(root, "corpo", _capsule(0.26, 0.85), Vector3(0, 0.55, 0))
	# Braços longos
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.21 * side, 0.4, 0.0)
		torso.add_child(arm)
		rig.add_part("arm_l" if side < 0 else "arm_r", arm, Vector3(10, 0, -12 * side))
		var ak := MeshKit.new()
		ak.limb(Vector3.ZERO, Vector3(0.02 * side, -0.28, -0.02), 0.055, 0.045, 6, SKIN)
		ak.limb(Vector3(0.02 * side, -0.28, -0.02), Vector3(0.03 * side, -0.52, -0.06), 0.045, 0.04, 6, SKIN)
		ak.sphere(Transform3D(Basis(), Vector3(0.03 * side, -0.56, -0.07)), 0.06, 4, 6, SKIN_DARK)
		e.add_mesh(arm, ak)
		var hand := Node3D.new()
		hand.position = Vector3(0.03 * side, -0.57, -0.07)
		arm.add_child(hand)
		out["hand_l" if side < 0 else "hand_r"] = hand
	var hand_r: Node3D = out["hand_r"]
	var hand_l: Node3D = out["hand_l"]
	if variant == "archer":
		var bk := MeshKit.new()
		var pts: Array = []
		for i in range(7):
			var y := -0.48 + i * 0.16
			pts.append(Vector3(0, y, -0.06 - 0.13 * (1.0 - pow(y / 0.48, 2.0))))
		for i in range(6):
			bk.limb(pts[i], pts[i + 1], 0.016, 0.016, 4, Color("4E3A26"))
		bk.limb(pts[0], pts[6], 0.004, 0.004, 3, Color("C8C0B0"))
		var bow := Node3D.new()
		bow.rotation_degrees = Vector3(90, 0, 0)
		hand_l.add_child(bow)
		e.add_mesh(bow, bk)
		# Flecha encaixada com brilho na ponta (aviso visível de longe)
		var arrow := Node3D.new()
		hand_l.add_child(arrow)
		arrow.rotation_degrees = Vector3(90, 0, 0)
		var ark := MeshKit.new()
		ark.limb(Vector3(0, 0, 0.35), Vector3(0, 0, -0.32), 0.01, 0.01, 4, Color("6B5236"))
		ark.sphere(Transform3D(Basis(), Vector3(0, 0, -0.36)), 0.045, 3, 6, Color("FFD890"), 1.0)
		var arrow_mi := e.add_mesh(arrow, ark)
		arrow_mi.set_instance_shader_parameter("glow_boost", 1.5)
		var glow := OmniLight3D.new()
		glow.light_color = Color("FFD890")
		glow.light_energy = 0.8
		glow.omni_range = 2.2
		glow.position = Vector3(0, 0, -0.36)
		arrow.add_child(glow)
		arrow.visible = false
		out["arrow"] = arrow
	else:
		var kk := MeshKit.new()
		kk.box(Transform3D(Basis(), Vector3(0, 0.0, -0.05)), Vector3(0.032, 0.032, 0.09), Color("3A2818"))
		kk.box(Transform3D(Basis(), Vector3(0, 0.0, -0.2)), Vector3(0.04, 0.008, 0.22), RUST, 0.0, 0.25)
		var knife := Node3D.new()
		hand_r.add_child(knife)
		e.add_mesh(knife, kk)
		out["knife"] = knife
		# Rato (atividade "comer")
		var rk := MeshKit.new()
		rk.sphere(Transform3D(Basis.from_scale(Vector3(0.7, 0.6, 1.3)), Vector3.ZERO), 0.06, 4, 6, Color("4A4850"))
		rk.limb(Vector3(0, 0, 0.07), Vector3(0.03, -0.05, 0.2), 0.008, 0.004, 3, Color("7B6A70"))
		var rat := Node3D.new()
		hand_l.add_child(rat)
		e.add_mesh(rat, rk, false)
		rat.visible = false
		out["rat"] = rat
	return out


static func _sphere(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


static func _capsule(r: float, h: float) -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = r
	c.height = h
	return c
