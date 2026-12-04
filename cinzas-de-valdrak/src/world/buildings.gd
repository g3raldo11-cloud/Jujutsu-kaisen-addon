## Construções simples de caixas texturizadas: casas com telhado de duas águas, tendas, paliçada,
## muralhas, pontes, ruínas e pilares. Cada uma com colisão.
class_name Buildings
extends RefCounted


static func _box(parent: Node3D, size: Vector3, pos: Vector3, tex: Texture2D, tint: Color = Color.WHITE, collide: bool = true, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var uvs := Vector2(max(size.x, size.z) / 2.0, size.y / 2.0)
	mi.material_override = Shaders.world_mat(tint, tex, 0.0, uvs)
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


static func _vcolor_box(size: Vector3, c: Color) -> ArrayMesh:
	var bm := BoxMesh.new()
	bm.size = size
	var arr := bm.get_mesh_arrays()
	var cols := PackedColorArray()
	cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(c)
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Casa: paredes, telhado de duas águas (prisma), porta escura e janela acesa à noite.
static func house(parent: Node3D, pos: Vector3, size: Vector2, rot: float, wall: String = "logs", roof: String = "thatch", height: float = 3.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	parent.add_child(root)
	_box(root, Vector3(size.x, height, size.y), Vector3(0, height * 0.5 - 0.3, 0), Tex.surface(wall))
	var pm := PrismMesh.new()
	pm.size = Vector3(size.x + 0.8, 1.8, size.y + 0.8)
	var rm := MeshInstance3D.new()
	rm.mesh = pm
	rm.material_override = Shaders.world_mat(Color.WHITE, Tex.surface(roof), 0.0, Vector2(size.y / 2.0, 1.0))
	rm.position = Vector3(0, height - 0.3 + 0.9, 0)
	rm.rotation.y = PI * 0.5
	root.add_child(rm)
	var door := MeshInstance3D.new()
	door.mesh = _vcolor_box(Vector3(1.1, 2.0, 0.1), Color("#1E1610"))
	door.material_override = Shaders.world_mat()
	door.position = Vector3(0, 0.7, -size.y * 0.5 - 0.05)
	root.add_child(door)
	var win := MeshInstance3D.new()
	win.mesh = _vcolor_box(Vector3(0.7, 0.6, 0.1), Color("#E8B060"))
	win.material_override = Shaders.glow_mat(Color("#C89040"))
	win.position = Vector3(size.x * 0.28, 1.6, -size.y * 0.5 - 0.05)
	root.add_child(win)
	return root


## Estrutura aberta (forja, mercado): quatro postes e telhado.
static func shelter(parent: Node3D, pos: Vector3, size: Vector2, rot: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	parent.add_child(root)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(root, Vector3(0.3, 3.0, 0.3), Vector3(sx * (size.x * 0.5 - 0.2), 1.2, sz * (size.y * 0.5 - 0.2)), Tex.surface("logs"))
	var pm := PrismMesh.new()
	pm.size = Vector3(size.x + 0.6, 1.4, size.y + 0.6)
	var rm := MeshInstance3D.new()
	rm.mesh = pm
	rm.material_override = Shaders.world_mat(Color.WHITE, Tex.surface("planks", Color("#4B3A2C")), 0.0, Vector2(size.y / 2.0, 1.0))
	rm.position = Vector3(0, 3.4, 0)
	rm.rotation.y = PI * 0.5
	root.add_child(rm)
	return root


static func tent(parent: Node3D, pos: Vector3, rot: float, variant: int = 0) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.prop_mesh("tent", variant)
	mi.material_override = Shaders.world_mat()
	mi.position = pos
	mi.rotation.y = rot
	mi.scale = Vector3.ONE * 1.6
	parent.add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.6, 1.4, 1.8)
	cs.shape = sh
	cs.position.y = 0.6
	sb.add_child(cs)
	mi.add_child(sb)
	return mi


## Paliçada circular com aberturas nos portões.
static func palisade(parent: Node3D, terrain: Terrain, center: Vector2, r: float, gates: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var xs: Array[Transform3D] = []
	var n := int(TAU * r / 0.32)
	for i in range(n):
		var a := TAU * i / n
		var p := center + Vector2(cos(a), sin(a)) * r
		var skip := false
		for g in gates:
			if p.distance_to(Vector2(float(g[0]), float(g[1]))) < 3.2:
				skip = true
		if skip:
			continue
		var y := terrain.height_at(p.x, p.y) - 0.4
		var t := Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(1, 1.0 + (i % 3) * 0.06, 1)), Vector3(p.x, y, p.y))
		xs.append(t)
	mm.mesh = Models.prop_mesh("palisade_log")
	mm.instance_count = xs.size()
	for i in range(xs.size()):
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Shaders.world_mat()
	parent.add_child(mmi)
	# colisão em segmentos
	var segs := int(TAU * r / 2.5)
	for i in range(segs):
		var a := TAU * (i + 0.5) / segs
		var p := center + Vector2(cos(a), sin(a)) * r
		var skip := false
		for g in gates:
			if p.distance_to(Vector2(float(g[0]), float(g[1]))) < 3.0:
				skip = true
		if skip:
			continue
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.6, 4.0, 2.7)
		cs.shape = sh
		sb.add_child(cs)
		sb.position = Vector3(p.x, terrain.height_at(p.x, p.y) + 1.8, p.y)
		sb.rotation.y = -a
		parent.add_child(sb)


## Portão de madeira que abre quando a flag é verdadeira.
static func gate(parent: Node3D, pos: Vector3, rot: float, width: float = 5.0, height: float = 3.6) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	parent.add_child(root)
	var door := _box(root, Vector3(width, height, 0.3), Vector3(0, height * 0.5, 0), Tex.surface("planks", Color("#4B3A2C")))
	door.name = "Door"
	return root


static func set_gate_open(g: Node3D, open: bool) -> void:
	var door := g.get_node_or_null("Door") as MeshInstance3D
	if door == null:
		return
	door.visible = not open
	for c in door.get_children():
		if c is StaticBody3D:
			for s in c.get_children():
				if s is CollisionShape3D:
					s.disabled = open


static func wall(parent: Node3D, terrain: Terrain, a: Vector2, b: Vector2, height: float, gate_at: Variant = null) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	var len := a.distance_to(b)
	var dir := (b - a).normalized()
	var steps := int(len / 6.0)
	for i in range(steps):
		var p := a + dir * (i + 0.5) * (len / steps)
		if gate_at != null and p.distance_to(gate_at) < 5.0:
			continue
		# na encosta o trecho desce até o ponto mais baixo do chão sob ele (sem frestas por baixo)
		var seg := len / steps
		var y := terrain.height_at(p.x, p.y)
		var ya := terrain.height_at(p.x - dir.x * seg * 0.5, p.y - dir.y * seg * 0.5)
		var yb := terrain.height_at(p.x + dir.x * seg * 0.5, p.y + dir.y * seg * 0.5)
		var lo := minf(y, minf(ya, yb)) - 1.0
		var top := maxf(y, maxf(ya, yb)) + height - 1.0
		_box(root, Vector3(seg + 0.1, top - lo, 2.5), Vector3(p.x, (lo + top) * 0.5, p.y), Tex.surface("brick", Color("#6A6A70")), Color.WHITE, true, -atan2(dir.y, dir.x))
		if i % 2 == 0:
			_box(root, Vector3(1.2, 1.0, 2.7), Vector3(p.x, top + 0.5, p.y), Tex.surface("brick", Color("#5A5A60")), Color.WHITE, false, -atan2(dir.y, dir.x))
	return root


static func bridge(parent: Node3D, terrain: Terrain, pos: Vector2, rot: float, length: float, broken: bool) -> Node3D:
	var root := Node3D.new()
	var y: float = max(terrain.height_at(pos.x, pos.y), terrain.water_level) + 0.9
	root.position = Vector3(pos.x, y, pos.y)
	root.rotation.y = rot
	parent.add_child(root)
	var n := int(length / 0.5)
	for i in range(n):
		if broken and i > n * 0.35 and i < n * 0.7:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = Models.prop_mesh("bridge_plank")
		mi.material_override = Shaders.world_mat()
		mi.position = Vector3(0, 0, -length * 0.5 + i * 0.5)
		mi.scale = Vector3(1.4, 1, 1)
		root.add_child(mi)
	var segs := [[-length * 0.5, -length * 0.5 + length * 0.35], [-length * 0.5 + length * 0.7, length * 0.5]] if broken else [[-length * 0.5, length * 0.5]]
	for sgm in segs:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		var l: float = float(sgm[1]) - float(sgm[0])
		sh.size = Vector3(3.0, 0.3, l)
		cs.shape = sh
		cs.position = Vector3(0, -0.1, (float(sgm[0]) + float(sgm[1])) * 0.5)
		sb.add_child(cs)
		root.add_child(sb)
	for side in [-1.4, 1.4]:
		_box(root, Vector3(0.15, 0.9, length), Vector3(side, 0.45, 0), Tex.surface("logs"), Color.WHITE, false)
	return root


static func ruin(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var tex := Tex.surface("brick", Color("#6A6670"))
	var k := rng.randi_range(0, 2)
	match k:
		0:
			var h := rng.randf_range(1.5, 5.0)
			_box(parent, Vector3(rng.randf_range(3, 7), h, 0.8), pos + Vector3(0, h * 0.5 - 0.3, 0), tex, Color.WHITE, true, rng.randf() * TAU)
		1:
			var h2 := rng.randf_range(2.0, 6.0)
			_box(parent, Vector3(0.9, h2, 0.9), pos + Vector3(0, h2 * 0.5 - 0.3, 0), tex)
		_:
			_box(parent, Vector3(1.2, 0.6, 2.2), pos + Vector3(0, 0.2, 0), tex, Color(0.9, 0.9, 0.9), true, rng.randf() * TAU)


static func static_prop(parent: Node3D, mesh_name: String, pos: Vector3, rot: float = 0.0, scale_v: float = 1.0, collide_r: float = 0.0, collide_h: float = 1.0, variant: int = 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.prop_mesh(mesh_name, variant)
	mi.material_override = Shaders.world_mat()
	mi.position = pos
	mi.rotation.y = rot
	mi.scale = Vector3.ONE * scale_v
	parent.add_child(mi)
	if collide_r > 0.0:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = collide_r / scale_v
		sh.height = collide_h / scale_v
		cs.shape = sh
		cs.position.y = collide_h * 0.5 / scale_v
		sb.add_child(cs)
		mi.add_child(sb)
	return mi
