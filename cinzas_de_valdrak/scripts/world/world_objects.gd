class_name WorldObjects
extends RefCounted
## Objetos menores do mundo: Eco de Brasa (5.10), notas legíveis (3.11) e o corpo
## com a arma inicial (Apêndice B, passo 5).


## Eco de Brasa: chama dourada no chão com o XP perdido na morte.
static func make_echo(pos: Vector3, xp: int) -> Node3D:
	var root := Node3D.new()
	root.name = "EcoDeBrasa"
	root.set_meta("xp", xp)
	var kit := MeshKit.new()
	kit.sphere(Transform3D(Basis.from_scale(Vector3(1, 0.25, 1)), Vector3(0, 0.03, 0)), 0.5, 4, 10, Color("F2B544"), 0.6)
	root.add_child(Mat.instance(kit.build(), Mat.environment(0.0), false))
	for i in range(2):
		var f := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55 - i * 0.15, 1.0 - i * 0.25)
		q.center_offset = Vector3(0, q.size.y * 0.5, 0)
		f.mesh = q
		var m := Mat.flame(7.0 + i)
		m.set_shader_parameter("color_core", Color("FFF0C0"))
		m.set_shader_parameter("color_mid", Color("F2B544"))
		m.set_shader_parameter("color_outer", Color("D4A23A"))
		f.material_override = m
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color("F2C060")
	l.light_energy = 1.2
	l.omni_range = 5.0
	l.position = Vector3(0, 0.6, 0)
	root.add_child(l)
	root.position = pos
	return root


## Nota/diário (30 a 120 palavras) legível com [E]. +15 XP na primeira leitura.
static func make_note(note: Dictionary, ground_y: float) -> Node3D:
	var root := Node3D.new()
	var kit := MeshKit.new()
	kit.limb(Vector3(0, -0.2, 0), Vector3(0, 1.0, 0), 0.03, 0.025, 4, Color("3E2E20"))
	kit.box(Transform3D(Basis.from_euler(Vector3(-0.15, 0, 0.05)), Vector3(0, 0.95, -0.04)), Vector3(0.24, 0.3, 0.01), Color("D8C8A0"), 0.15)
	kit.box(Transform3D(Basis.from_euler(Vector3(-0.15, 0, 0.05)), Vector3(0.0, 1.0, -0.047)), Vector3(0.16, 0.012, 0.004), Color("4A3A2A"))
	kit.box(Transform3D(Basis.from_euler(Vector3(-0.15, 0, 0.05)), Vector3(0.0, 0.95, -0.047)), Vector3(0.18, 0.012, 0.004), Color("4A3A2A"))
	root.add_child(Mat.instance(kit.build(), Mat.prop_outlined(), true))
	var it := Interactable.new("ACT_READ", 0.5)
	it.position = Vector3(0, 0.95, 0)
	it.radius = 2.4
	var id := String(note["id"])
	it.callback = func(_p):
		Events.open_screen.emit("note:" + id)
	root.add_child(it)
	var p: Array = note["pos"]
	root.position = Vector3(float(p[0]), ground_y, float(p[1]))
	return root
