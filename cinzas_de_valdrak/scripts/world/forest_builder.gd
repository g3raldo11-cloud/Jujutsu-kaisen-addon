class_name ForestBuilder
extends RefCounted
## Monta o cenário do Bosque dos Enforcados com kits procedurais (2.11):
## árvores mortas com galhos em garra e cordas penduradas, a Árvore-Mãe, a torre de
## vigia queimada, a ponte caída, o acampamento do Clã dos Trapos, carroças, a vala
## comum, a cabana do lenhador, pedras, grama e cenas de narrativa ambiental (3.11).

const BARK := Color("201D1B")
const BARK2 := Color("2A2522")
const WOOD := Color("5E4630")
const WOOD_DARK := Color("3E2E20")
const CHAR := Color("1E1A18")
const ROPE := Color("8A7A5C")
const IRON := Color("4A4846")
const HIDE := Color("6A5A44")
const BONE := Color("D8D0BC")
const ASH := Color("5A5856")

var world: Node3D
var terrain: Terrain
var body: StaticBody3D            ## colisões estáticas de todo o cenário
var nav_kit := MeshKit.new()      ## obstáculos para a malha de navegação
var rng := RandomNumberGenerator.new()
var occupied: Array = []          ## [Vector2, raio] áreas sem árvores
var light_zones: Array = []       ## [Vector3, raio]
var campfires: Array = []         ## Vector3
var veg_zones: Array = []         ## [Vector2, raio] grama alta (furtividade)
var point_lights: Array = []


func _init(w: Node3D, t: Terrain) -> void:
	world = w
	terrain = t
	rng.seed = 4242
	body = StaticBody3D.new()
	body.name = "Cenario"
	body.collision_layer = 1
	body.collision_mask = 0
	world.add_child(body)


func ground(x: float, z: float) -> float:
	return terrain.height_at(x, z)


func gpos(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, ground(x, z) + up, z)


func collider_box(xf: Transform3D, size: Vector3, nav := true) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.transform = xf
	body.add_child(cs)
	if nav:
		nav_kit.box(xf, size, Color.WHITE)


func collider_cylinder(pos: Vector3, radius: float, height: float, nav := true) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	cs.shape = c
	cs.position = pos + Vector3.UP * height * 0.5
	body.add_child(cs)
	if nav:
		nav_kit.box(Transform3D(Basis(), pos + Vector3.UP * height * 0.5), Vector3(radius * 1.8, height, radius * 1.8), Color.WHITE)


func add_static(kit: MeshKit, xf: Transform3D = Transform3D.IDENTITY, outlined := false) -> MeshInstance3D:
	var mi := Mat.instance(kit.build(), Mat.prop_outlined() if outlined else Mat.environment(), true)
	mi.transform = xf
	world.add_child(mi)
	return mi


func occupy(x: float, z: float, r: float) -> void:
	occupied.append([Vector2(x, z), r])


func is_free(x: float, z: float, r: float) -> bool:
	var p := Vector2(x, z)
	for o in occupied:
		if p.distance_to(o[0]) < float(o[1]) + r:
			return false
	return true


func add_light(pos: Vector3, color: Color, energy: float, light_range: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = shadow
	l.position = pos
	world.add_child(l)
	point_lights.append(l)
	light_zones.append([pos, light_range * 0.8])
	return l


# ---------------------------------------------------------------- árvores
## Árvore morta com galhos em forma de garra; algumas com cordas e laços pendurados.
static func tree_variant(seed: int, ropes: int) -> MeshKit:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var kit := MeshKit.new()
	var height := r.randf_range(8.0, 12.5)
	var base_r := r.randf_range(0.32, 0.5)
	var lean := Vector3(r.randf_range(-0.5, 0.5), 0, r.randf_range(-0.5, 0.5))
	var pts: Array = [Vector3.ZERO]
	var segs := 4
	for i in range(1, segs + 1):
		var t := float(i) / segs
		pts.append(Vector3(lean.x * t * t + r.randf_range(-0.25, 0.25), height * t, lean.z * t * t + r.randf_range(-0.25, 0.25)))
	for i in range(segs):
		var ra := base_r * (1.0 - float(i) / segs * 0.75)
		var rb := base_r * (1.0 - float(i + 1) / segs * 0.75)
		kit.limb(pts[i] + Vector3.DOWN * (0.6 if i == 0 else 0.0), pts[i + 1], ra, rb, 7, BARK if i % 2 == 0 else BARK2)
	# Raízes
	for i in range(4):
		var a := TAU * i / 4.0 + r.randf() * 0.5
		kit.limb(Vector3(0, 0.6, 0), Vector3(cos(a) * base_r * 2.6, -0.2, sin(a) * base_r * 2.6), base_r * 0.45, 0.05, 5, BARK)
	var branch_ends: Array = []
	var nb := r.randi_range(4, 7)
	for i in range(nb):
		var t := r.randf_range(0.45, 0.92)
		var idx := int(t * segs)
		var start: Vector3 = (pts[idx] as Vector3).lerp(pts[mini(idx + 1, segs)], fmod(t * segs, 1.0))
		var a := r.randf() * TAU
		var dir := Vector3(cos(a), r.randf_range(0.15, 0.7), sin(a)).normalized()
		var length := r.randf_range(2.0, 4.2) * (1.15 - t * 0.5)
		var mid := start + dir * length * 0.55
		var end := start + dir * length + Vector3(0, -r.randf_range(0.0, 0.6), 0)
		var rad := base_r * 0.3 * (1.2 - t * 0.5)
		kit.limb(start, mid, rad, rad * 0.65, 5, BARK)
		kit.limb(mid, end, rad * 0.65, 0.025, 5, BARK2)
		# "Dedos" da garra
		for k in range(r.randi_range(2, 3)):
			var fa := a + r.randf_range(-0.9, 0.9)
			var fdir := Vector3(cos(fa), r.randf_range(-0.3, 0.6), sin(fa)).normalized()
			kit.limb(end, end + fdir * r.randf_range(0.5, 1.2), 0.03, 0.006, 3, BARK)
		branch_ends.append([mid, end])
	for i in range(mini(ropes, branch_ends.size())):
		var be: Array = branch_ends[i]
		var top: Vector3 = (be[0] as Vector3).lerp(be[1], 0.6)
		var length := r.randf_range(1.5, 3.8)
		var bottom := top + Vector3(r.randf_range(-0.1, 0.1), -length, r.randf_range(-0.1, 0.1))
		kit.limb(top, bottom, 0.018, 0.018, 4, ROPE)
		if r.randf() < 0.6:
			kit.torus(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, r.randf())), bottom + Vector3.DOWN * 0.22), 0.2, 0.022, 10, 3, ROPE)
	return kit


func build_trees(start_pos: Vector2) -> void:
	var variants: Array = []
	for v in range(6):
		variants.append(tree_variant(100 + v * 17, 0 if v < 3 else rng.randi_range(1, 3)).build())
	var transforms: Array = []
	for v in range(6):
		transforms.append([])
	var attempts := 0
	var placed: Array = []
	while attempts < 5200:
		attempts += 1
		var x := rng.randf_range(-97.0, 97.0)
		var z := rng.randf_range(-97.0, 97.0)
		var edge := maxf(absf(x), absf(z))
		var spacing := 3.4 if edge > 80.0 else 5.2
		if terrain.road_distance(x, z) < 5.5:
			continue
		if absf(z - terrain.creek_z(x)) < 6.0:
			continue
		if not is_free(x, z, 1.0):
			continue
		if Vector2(x, z).distance_to(start_pos) < 8.0:
			continue
		var ok := true
		for p in placed:
			if (p as Vector2).distance_to(Vector2(x, z)) < spacing:
				ok = false
				break
		if not ok:
			continue
		placed.append(Vector2(x, z))
		var v := rng.randi() % 6
		var s := rng.randf_range(0.8, 1.25)
		var xf := Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s, s)), gpos(x, z, -0.1))
		transforms[v].append(xf)
		collider_cylinder(gpos(x, z, -0.5), 0.45 * s, 6.0)
	for v in range(6):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = variants[v]
		mm.instance_count = transforms[v].size()
		for i in range(transforms[v].size()):
			mm.set_instance_transform(i, transforms[v][i])
			var tone := rng.randf_range(0.85, 1.12)
			mm.set_instance_custom_data(i, Color(tone, tone * rng.randf_range(0.97, 1.03), tone, 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Mat.environment_instanced(0.15)
		world.add_child(mmi)


## Marco visual: a Árvore-Mãe, árvore gigante com 50 forcas (3.6.2).
func build_mother_tree(pos2: Vector2) -> void:
	var base := gpos(pos2.x, pos2.y, -0.3)
	var kit := MeshKit.new()
	var r := RandomNumberGenerator.new()
	r.seed = 50
	var pts: Array = []
	for i in range(7):
		var t := float(i) / 6.0
		pts.append(Vector3(sin(t * 3.0) * 1.2, t * 30.0, cos(t * 2.0) * 0.8 - 0.8))
	for i in range(6):
		kit.limb(pts[i], pts[i + 1], 3.0 * (1.0 - i / 6.0 * 0.7), 3.0 * (1.0 - (i + 1) / 6.0 * 0.7), 10, BARK if i % 2 == 0 else BARK2)
	for i in range(7):
		var a := TAU * i / 7.0
		kit.limb(Vector3(0, 1.5, 0), Vector3(cos(a) * 7.5, -0.6, sin(a) * 7.5), 1.3, 0.2, 6, BARK)
	var rope_count := 0
	for i in range(9):
		var t := r.randf_range(0.35, 0.9)
		var start: Vector3 = (pts[int(t * 6)] as Vector3).lerp(pts[mini(int(t * 6) + 1, 6)], fmod(t * 6.0, 1.0))
		var a := TAU * i / 9.0 + r.randf() * 0.4
		var dir := Vector3(cos(a), r.randf_range(0.05, 0.35), sin(a)).normalized()
		var length := r.randf_range(9.0, 15.0)
		var mid := start + dir * length * 0.5
		var end := start + dir * length + Vector3.DOWN * r.randf_range(0.5, 2.5)
		kit.limb(start, mid, 1.1, 0.7, 7, BARK)
		kit.limb(mid, end, 0.7, 0.08, 6, BARK2)
		for k in range(3):
			var fa := a + r.randf_range(-1.0, 1.0)
			kit.limb(end, end + Vector3(cos(fa), r.randf_range(-0.2, 0.8), sin(fa)) * r.randf_range(1.5, 3.0), 0.12, 0.02, 4, BARK)
		# Forcas penduradas ao longo do galho
		for k in range(6):
			if rope_count >= 50:
				break
			var tt := 0.25 + k * 0.13
			var top: Vector3 = start.lerp(end, tt) + Vector3.DOWN * 0.4
			var len_r := r.randf_range(3.0, 8.0)
			var bottom := top + Vector3.DOWN * len_r
			if bottom.y < 1.5:
				bottom.y = 1.5
			kit.limb(top, bottom, 0.035, 0.035, 4, ROPE)
			kit.torus(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, r.randf())), bottom + Vector3.DOWN * 0.3), 0.28, 0.04, 10, 3, ROPE)
			rope_count += 1
	var mi := Mat.instance(kit.build(), Mat.environment(0.12), true)
	mi.position = base
	world.add_child(mi)
	collider_cylinder(base, 3.0, 20.0)
	occupy(pos2.x, pos2.y, 10.0)


# ---------------------------------------------------------------- pedras e grama
func build_rocks(count: int) -> void:
	var variants: Array = []
	for v in range(4):
		var k := MeshKit.new()
		k.rock(Transform3D(Basis.from_scale(Vector3(1.0, 0.7, 1.1)), Vector3.ZERO), 1.0, 900 + v, Color("4A4850").lerp(Color("3E4A36"), 0.15 * v))
		variants.append(k)
	var transforms: Array = [[], [], [], []]
	var n := 0
	var tries := 0
	while n < count and tries < count * 20:
		tries += 1
		var x := rng.randf_range(-96, 96)
		var z := rng.randf_range(-96, 96)
		if terrain.road_distance(x, z) < 4.0 or not is_free(x, z, 1.5):
			continue
		var s := rng.randf_range(0.4, 1.6)
		if absf(z - terrain.creek_z(x)) < 7.0:
			s *= 0.7
		var v := rng.randi() % 4
		var xf := Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.3, rng.randf() * TAU, rng.randf() * 0.3)).scaled(Vector3(s, s, s)), gpos(x, z, -0.25 * s))
		transforms[v].append(xf)
		if s > 0.7:
			var cs := CollisionShape3D.new()
			var sph := SphereShape3D.new()
			sph.radius = s * 0.8
			cs.shape = sph
			cs.position = xf.origin
			body.add_child(cs)
			nav_kit.box(Transform3D(Basis(), xf.origin), Vector3(s * 1.6, s * 1.4, s * 1.6), Color.WHITE)
		n += 1
	for v in range(4):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = variants[v].build()
		mm.instance_count = transforms[v].size()
		for i in range(transforms[v].size()):
			mm.set_instance_transform(i, transforms[v][i])
			mm.set_instance_custom_data(i, Color(1, 1, 1, 1))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = Mat.environment_instanced(0.2)
		world.add_child(mmi)


## Pedra grande avulsa (paredes de passagens, postos de arqueiros).
func big_rock(x: float, z: float, s: Vector3, seed: int, sink := 0.3) -> void:
	var k := MeshKit.new()
	k.rock(Transform3D(Basis.from_scale(s), Vector3.ZERO), 1.0, seed, Color("4A4850"), 0.2)
	var p := gpos(x, z, -sink * s.y)
	add_static(k, Transform3D(Basis(), p))
	var cs := CollisionShape3D.new()
	var cp := ConvexPolygonShape3D.new()
	cp.points = k.verts
	cs.shape = cp
	cs.position = p
	body.add_child(cs)
	nav_kit.append(k, Transform3D(Basis(), p))
	occupy(x, z, maxf(s.x, s.z) + 0.5)


func build_grass(count: int, tall_patches: Array) -> void:
	var kit := MeshKit.new()
	for b in range(6):
		var a := TAU * b / 6.0 + 0.3
		var lean := Vector3(cos(a), 0, sin(a)) * 0.18
		var root := Vector3(cos(a), 0, sin(a)) * 0.05
		var w := Vector3(-sin(a), 0, cos(a)) * 0.035
		var top := root + lean + Vector3.UP * (0.42 + 0.08 * (b % 3))
		var col := Color("5C5A3A") if b % 2 == 0 else Color("6B6344")
		kit.flat_tri(root - w, root + w, top, Vector3(cos(a), 0.3, sin(a)), col)
		kit.flat_tri(root + w, root - w, top, -Vector3(cos(a), -0.3, sin(a)), col)
	var mesh := kit.build()
	var xfs: Array = []
	var tries := 0
	while xfs.size() < count and tries < count * 6:
		tries += 1
		var x := rng.randf_range(-95, 95)
		var z := rng.randf_range(-95, 95)
		var rd := terrain.road_distance(x, z)
		if rd < 2.2 or absf(z - terrain.creek_z(x)) < 3.0:
			continue
		var s := rng.randf_range(0.7, 1.4)
		xfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s, s, s)), gpos(x, z, -0.02)))
	# Grama alta: reduz a detecção em 60% (4.5)
	for patch in tall_patches:
		var c: Vector2 = patch[0]
		var r: float = patch[1]
		veg_zones.append([c, r])
		for i in range(int(r * r * 2.2)):
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var x := c.x + cos(a) * d
			var z := c.y + sin(a) * d
			var s := rng.randf_range(1.7, 2.3)
			xfs.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(s * 1.2, s, s * 1.2)), gpos(x, z, -0.02)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		var tone := rng.randf_range(0.8, 1.15)
		mm.set_instance_custom_data(i, Color(tone, tone, tone * 0.95, 1))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Mat.environment_instanced(0.0, 0.12)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 70.0
	world.add_child(mmi)


# ---------------------------------------------------------------- estruturas
func plank(kit: MeshKit, a: Vector3, b: Vector3, width: float, thick: float, color: Color) -> void:
	var dir := b - a
	var basis := MeshKit.basis_from_y(dir.normalized())
	kit.box(Transform3D(basis, (a + b) * 0.5), Vector3(width, dir.length(), thick), color)


## Marco visual: torre de vigia queimada, com rampa e plataforma a 6 m.
func build_watchtower(pos2: Vector2) -> void:
	var base := gpos(pos2.x, pos2.y, 0.0)
	var kit := MeshKit.new()
	var h := 6.0
	for c in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		var top_h := h + 2.2 + (0.0 if c.x > 0 else -1.4)
		kit.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.02 * c.x)), Vector3(c.x, top_h * 0.5 - 0.5, c.y)), Vector3(0.32, top_h + 1.0, 0.32), CHAR)
		collider_box(Transform3D(Basis(), base + Vector3(c.x, top_h * 0.5, c.y)), Vector3(0.32, top_h, 0.32))
	kit.box(Transform3D(Basis(), Vector3(0, h, 0)), Vector3(4.2, 0.22, 4.2), WOOD_DARK)
	collider_box(Transform3D(Basis(), base + Vector3(0, h, 0)), Vector3(4.2, 0.22, 4.2), false)
	# Parapeito quebrado
	kit.box(Transform3D(Basis(), Vector3(0, h + 0.6, -2.0)), Vector3(4.0, 0.12, 0.12), CHAR)
	kit.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.4)), Vector3(1.6, h + 0.7, 2.0)), Vector3(1.8, 0.12, 0.12), CHAR)
	kit.box(Transform3D(Basis(), Vector3(-2.0, h + 0.6, 0)), Vector3(0.12, 0.12, 4.0), CHAR)
	for i in range(5):
		kit.box(Transform3D(Basis.from_euler(Vector3(0, 0, -0.05 * i)), Vector3(-0.5 + i * 0.4, h + 2.2 - i * 0.15, -0.6)), Vector3(0.2, 0.12, 3.4), CHAR)
	# Rampa até a plataforma (lado sul)
	var ramp_len := 10.0
	var ramp_angle := asin(h / ramp_len)
	var ramp_center := Vector3(0, h * 0.5, 2.1 + cos(ramp_angle) * ramp_len * 0.5)
	var rb := Basis.from_euler(Vector3(ramp_angle, 0, 0))
	kit.box(Transform3D(rb, ramp_center), Vector3(1.4, 0.16, ramp_len), WOOD)
	for i in range(14):
		var t := (float(i) + 0.5) / 14.0
		kit.box(Transform3D(rb, ramp_center + rb * Vector3(0, 0.1, (t - 0.5) * ramp_len)), Vector3(1.5, 0.06, 0.12), WOOD_DARK)
	collider_box(Transform3D(rb, base + ramp_center), Vector3(1.4, 0.16, ramp_len), false)
	var mi := add_static(kit, Transform3D(Basis(), base))
	mi.name = "TorreQueimada"
	occupy(pos2.x, pos2.y + 4.0, 7.0)
	nav_kit.box(Transform3D(Basis(), base + Vector3(0, 1.0, 0)), Vector3(4.0, 2.0, 4.0), Color.WHITE)


## Marco visual: a Ponte Caída sobre o riacho.
func build_bridge(pos2: Vector2) -> void:
	var cz := terrain.creek_z(pos2.x)
	var kit := MeshKit.new()
	var n_side := Vector3(pos2.x, 0, cz - 6.5)
	var s_side := Vector3(pos2.x, 0, cz + 6.5)
	for side in [n_side, s_side]:
		var g := ground(side.x, side.z)
		kit.box(Transform3D(Basis(), Vector3(side.x - 1.6, g + 0.6, side.z)), Vector3(0.9, 2.4, 1.2), Color("4A4850"))
		kit.box(Transform3D(Basis(), Vector3(side.x + 1.6, g + 0.6, side.z)), Vector3(0.9, 2.4, 1.2), Color("4A4850"))
		collider_box(Transform3D(Basis(), Vector3(side.x - 1.6, g + 0.6, side.z)), Vector3(0.9, 2.4, 1.2))
		collider_box(Transform3D(Basis(), Vector3(side.x + 1.6, g + 0.6, side.z)), Vector3(0.9, 2.4, 1.2))
	# Tabuleiro quebrado caindo dentro do riacho
	var gn := ground(n_side.x, n_side.z) + 1.7
	var gs := ground(s_side.x, s_side.z) + 1.7
	var water := terrain.water_level
	plank(kit, Vector3(pos2.x, gn, n_side.z), Vector3(pos2.x + 0.3, water - 0.1, cz - 1.2), 3.0, 0.18, WOOD)
	plank(kit, Vector3(pos2.x, gs, s_side.z), Vector3(pos2.x - 0.4, gs - 0.5, cz + 3.8), 3.0, 0.18, WOOD)
	plank(kit, Vector3(pos2.x - 0.4, gs - 0.5, cz + 3.8), Vector3(pos2.x - 0.6, water - 0.2, cz + 1.0), 2.6, 0.16, WOOD_DARK)
	for i in range(4):
		plank(kit, Vector3(pos2.x - 1.4 + i * 0.9, water - 0.1, cz + rng.randf_range(-1.0, 1.0)), Vector3(pos2.x - 1.0 + i * 0.9, water + 0.15, cz + rng.randf_range(-2.0, 2.0)), 0.25, 0.08, WOOD_DARK)
	kit.limb(Vector3(pos2.x - 1.6, gn + 0.6, n_side.z), Vector3(pos2.x - 1.2, water, cz - 1.0), 0.03, 0.03, 4, ROPE)
	kit.limb(Vector3(pos2.x + 1.6, gs + 0.6, s_side.z), Vector3(pos2.x + 1.4, gs - 1.4, cz + 2.0), 0.03, 0.03, 4, ROPE)
	add_static(kit)
	occupy(pos2.x, cz, 7.0)


func build_cart(pos2: Vector2, yaw_deg: float, overturned := false, family := false) -> void:
	var kit := MeshKit.new()
	if overturned:
		# Carroça tombada sobre pedras: passagem baixa (precisa agachar).
		kit.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.08)), Vector3(0, 1.45, 0)), Vector3(4.6, 0.16, 2.4), WOOD)
		for i in range(5):
			kit.box(Transform3D(Basis(), Vector3(-2.0 + i * 1.0, 1.35, 0)), Vector3(0.1, 0.12, 2.4), WOOD_DARK)
		kit.box(Transform3D(Basis(), Vector3(0, 1.9, 1.15)), Vector3(4.6, 0.8, 0.12), WOOD)
		kit.cylinder(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(-1.6, 2.5, -0.9)), 0.6, 0.6, 0.1, 10, WOOD_DARK)
		kit.cylinder(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(1.6, 2.4, -0.9)), 0.6, 0.6, 0.1, 10, WOOD_DARK)
	else:
		kit.box(Transform3D(Basis(), Vector3(0, 0.9, 0)), Vector3(3.2, 0.14, 1.6), WOOD)
		kit.box(Transform3D(Basis(), Vector3(0, 1.2, 0.78)), Vector3(3.2, 0.5, 0.08), WOOD)
		kit.box(Transform3D(Basis(), Vector3(0, 1.2, -0.78)), Vector3(3.2, 0.5, 0.08), WOOD)
		kit.box(Transform3D(Basis(), Vector3(-1.58, 1.2, 0)), Vector3(0.08, 0.5, 1.6), WOOD)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var tilt := 0.35 if (sx > 0 and sz > 0) else 0.0
				kit.cylinder(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, tilt)), Vector3(sx * 1.0, 0.55 - tilt * 0.4, sz * 0.9)), 0.55, 0.55, 0.1, 10, WOOD_DARK)
		kit.limb(Vector3(1.6, 0.9, 0.3), Vector3(3.3, 0.2, 0.4), 0.05, 0.05, 4, WOOD_DARK)
		kit.limb(Vector3(1.6, 0.9, -0.3), Vector3(3.3, 0.2, -0.4), 0.05, 0.05, 4, WOOD_DARK)
		if family:
			# Cena: família morta na carroça (só silhuetas cobertas).
			kit.sphere(Transform3D(Basis.from_scale(Vector3(0.9, 0.3, 0.32)), Vector3(-0.4, 1.12, 0.2)), 1.0, 5, 8, Color("5A5452"))
			kit.sphere(Transform3D(Basis.from_scale(Vector3(0.8, 0.28, 0.3)), Vector3(0.5, 1.12, -0.25)), 1.0, 5, 8, Color("4E4A4A"))
			kit.sphere(Transform3D(Basis.from_scale(Vector3(0.45, 0.2, 0.2)), Vector3(0.9, 1.08, 0.35)), 1.0, 5, 8, Color("5E5856"))
			kit.sphere(Transform3D(Basis(), Vector3(1.05, 1.12, 0.38)), 0.09, 4, 6, Color("8E6A5A"))
	var p := gpos(pos2.x, pos2.y)
	var xf := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0)), p)
	add_static(kit, xf, true)
	if overturned:
		collider_box(xf * Transform3D(Basis.from_euler(Vector3(0, 0, 0.08)), Vector3(0, 1.45 + 0.4, 0)), Vector3(4.6, 0.9, 2.4), false)
		collider_box(xf * Transform3D(Basis(), Vector3(0, 1.9, 1.15)), Vector3(4.6, 0.8, 0.2), false)
	else:
		collider_box(xf * Transform3D(Basis(), Vector3(0, 1.0, 0)), Vector3(3.3, 1.0, 1.7))
	occupy(pos2.x, pos2.y, 3.0)


## Vala comum onde o jogador acorda, com corpos cobertos de cinza.
func build_ditch(d: Dictionary, weapon_pos: Vector2) -> void:
	var c: Array = d["pos"]
	var cx := float(c[0])
	var cz := float(c[1])
	var kit := MeshKit.new()
	var r := RandomNumberGenerator.new()
	r.seed = 88
	for i in range(9):
		var x := cx + r.randf_range(-4.5, 4.5)
		var z := cz + r.randf_range(-1.0, 1.0)
		if absf(x - 1.0) < 0.9 and absf(z - cz) < 0.8:
			x += 1.8
		var y := ground(x, z) + 0.12
		var yaw := r.randf() * TAU
		kit.sphere(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3(0.55, 0.2, 0.25)), Vector3(x, y, z)), 1.0, 5, 8, ASH.darkened(r.randf() * 0.2))
		kit.sphere(Transform3D(Basis(), Vector3(x + cos(yaw) * 0.62, y + 0.02, z - sin(yaw) * 0.62)), 0.14, 4, 6, ASH)
	add_static(kit)
	# O corpo com a arma inicial na borda norte
	var wk := MeshKit.new()
	var wx := weapon_pos.x
	var wz := weapon_pos.y
	var wy := ground(wx, wz) + 0.1
	wk.sphere(Transform3D(Basis.from_scale(Vector3(0.6, 0.22, 0.28)), Vector3(wx, wy + 0.08, wz)), 1.0, 5, 8, Color("4A4440"))
	wk.sphere(Transform3D(Basis(), Vector3(wx + 0.68, wy + 0.1, wz)), 0.15, 4, 6, Color("6A5A50"))
	add_static(wk)
	occupy(cx, cz, 7.0)


func build_cabin(pos2: Vector2, yaw_deg: float) -> void:
	var kit := MeshKit.new()
	var w := 4.2
	var l := 5.0
	var h := 2.6
	# Paredes de troncos com uma porta e um buraco
	kit.box(Transform3D(Basis(), Vector3(0, h * 0.5, -l * 0.5)), Vector3(w, h, 0.22), WOOD_DARK)
	kit.box(Transform3D(Basis(), Vector3(-w * 0.5, h * 0.5, 0)), Vector3(0.22, h, l), WOOD_DARK)
	kit.box(Transform3D(Basis(), Vector3(w * 0.5, h * 0.4, -0.8)), Vector3(0.22, h * 0.8, l - 1.6), WOOD_DARK)
	kit.box(Transform3D(Basis(), Vector3(-1.3, h * 0.5, l * 0.5)), Vector3(1.6, h, 0.22), WOOD_DARK)
	kit.box(Transform3D(Basis(), Vector3(1.5, h * 0.5, l * 0.5)), Vector3(1.2, h, 0.22), WOOD_DARK)
	kit.box(Transform3D(Basis(), Vector3(0.2, h - 0.2, l * 0.5)), Vector3(1.0, 0.4, 0.22), WOOD_DARK)
	# Telhado afundado
	kit.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.42)), Vector3(-1.1, h + 0.55, -0.4)), Vector3(2.8, 0.14, l + 0.6), Color("3A3028"))
	kit.box(Transform3D(Basis.from_euler(Vector3(0.25, 0, -0.62)), Vector3(1.0, h + 0.15, -0.9)), Vector3(2.6, 0.14, l - 1.0), Color("3A3028"))
	# Mesa com pratos podres, cadeira caída (a família fugiu no meio do jantar)
	kit.box(Transform3D(Basis(), Vector3(0.6, 0.75, -0.8)), Vector3(1.4, 0.08, 0.9), WOOD)
	for sx in [-0.6, 0.6]:
		for sz in [-0.35, 0.35]:
			kit.box(Transform3D(Basis(), Vector3(0.6 + sx, 0.37, -0.8 + sz)), Vector3(0.08, 0.74, 0.08), WOOD_DARK)
	for i in range(3):
		kit.cylinder(Transform3D(Basis(), Vector3(0.2 + i * 0.4, 0.81, -0.8 + (i - 1) * 0.15)), 0.12, 0.1, 0.03, 8, Color("8A8070"))
		kit.sphere(Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), Vector3(0.2 + i * 0.4, 0.84, -0.8 + (i - 1) * 0.15)), 0.07, 3, 6, Color("3E4A30"))
	kit.box(Transform3D(Basis.from_euler(Vector3(0, 0.4, PI / 2.2)), Vector3(-0.6, 0.25, 0.2)), Vector3(0.45, 0.06, 0.45), WOOD)
	kit.box(Transform3D(Basis(), Vector3(-1.5, 0.35, -2.0)), Vector3(0.9, 0.7, 0.6), Color("5A4632"))
	var xf := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0)), gpos(pos2.x, pos2.y, -0.05))
	add_static(kit, xf, true)
	collider_box(xf * Transform3D(Basis(), Vector3(0, h * 0.5, -l * 0.5)), Vector3(w, h, 0.22))
	collider_box(xf * Transform3D(Basis(), Vector3(-w * 0.5, h * 0.5, 0)), Vector3(0.22, h, l))
	collider_box(xf * Transform3D(Basis(), Vector3(w * 0.5, h * 0.4, -0.8)), Vector3(0.22, h * 0.8, l - 1.6))
	collider_box(xf * Transform3D(Basis(), Vector3(-1.3, h * 0.5, l * 0.5)), Vector3(1.6, h, 0.22))
	collider_box(xf * Transform3D(Basis(), Vector3(1.5, h * 0.5, l * 0.5)), Vector3(1.2, h, 0.22))
	collider_box(xf * Transform3D(Basis(), Vector3(0.6, 0.4, -0.8)), Vector3(1.4, 0.8, 0.9), false)
	occupy(pos2.x, pos2.y, 5.5)


func build_barricade(pos2: Vector2, yaw_deg: float) -> void:
	var kit := MeshKit.new()
	for i in range(6):
		var x := -2.5 + i * 1.0
		var broken := i == 2 or i == 3
		var hgt := 0.6 if broken else 1.6
		kit.box(Transform3D(Basis.from_euler(Vector3(0.3, 0, rng.randf_range(-0.1, 0.1))), Vector3(x, hgt * 0.5, 0)), Vector3(0.2, hgt, 0.2), WOOD_DARK)
	for y in [0.5, 1.1]:
		kit.box(Transform3D(Basis(), Vector3(-1.9, y, 0.15)), Vector3(1.6, 0.12, 0.06), WOOD)
		kit.box(Transform3D(Basis(), Vector3(1.9, y, 0.15)), Vector3(1.6, 0.12, 0.06), WOOD)
	# Marcas de garras de ogro
	for i in range(3):
		kit.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.5)), Vector3(-2.0 + i * 0.18, 0.9, 0.2)), Vector3(0.04, 0.6, 0.02), Color("120E12"))
	plank(kit, Vector3(-0.4, 0.05, 0.6), Vector3(0.6, 0.4, 1.4), 0.3, 0.08, WOOD)
	var xf := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0)), gpos(pos2.x, pos2.y))
	add_static(kit, xf, true)
	collider_box(xf * Transform3D(Basis(), Vector3(-1.9, 0.8, 0)), Vector3(1.8, 1.6, 0.3))
	collider_box(xf * Transform3D(Basis(), Vector3(1.9, 0.8, 0)), Vector3(1.8, 1.6, 0.3))


func build_goblin_doll(pos2: Vector2, yaw_deg: float) -> void:
	var kit := MeshKit.new()
	kit.sphere(Transform3D(Basis.from_scale(Vector3(0.22, 0.18, 0.42)), Vector3(0, 0.18, 0)), 1.0, 5, 8, Color("4E5A3C"))
	kit.sphere(Transform3D(Basis(), Vector3(0, 0.2, -0.48)), 0.15, 5, 8, Color("5E6B4A"))
	kit.limb(Vector3(0.12, 0.26, -0.5), Vector3(0.38, 0.18, -0.4), 0.05, 0.01, 4, Color("5E6B4A"))
	kit.limb(Vector3(-0.12, 0.26, -0.5), Vector3(-0.36, 0.2, -0.36), 0.05, 0.01, 4, Color("5E6B4A"))
	# Boneco de pano abraçado
	kit.sphere(Transform3D(Basis.from_scale(Vector3(0.1, 0.13, 0.08)), Vector3(0.02, 0.3, -0.25)), 1.0, 4, 6, Color("8A6A5A"))
	kit.sphere(Transform3D(Basis(), Vector3(0.02, 0.36, -0.36)), 0.06, 4, 6, Color("C8B8A0"))
	add_static(kit, Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0)), gpos(pos2.x, pos2.y)), true)


# ---------------------------------------------------------------- acampamento
func campfire(pos2: Vector2) -> void:
	var p := gpos(pos2.x, pos2.y)
	var kit := MeshKit.new()
	for i in range(9):
		var a := TAU * i / 9.0
		kit.rock(Transform3D(Basis.from_scale(Vector3(0.25, 0.18, 0.25)), Vector3(cos(a) * 0.75, 0.05, sin(a) * 0.75)), 1.0, 300 + i, Color("3A3836"))
	for i in range(4):
		var a := TAU * i / 4.0 + 0.4
		kit.limb(Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), Vector3(-cos(a) * 0.1, 0.45, -sin(a) * 0.1), 0.07, 0.05, 5, Color("2E241C"))
	kit.sphere(Transform3D(Basis.from_scale(Vector3(1, 0.2, 1)), Vector3(0, 0.02, 0)), 0.45, 4, 8, Color("E07A2E"), 0.8)
	add_static(kit, Transform3D(Basis(), p))
	for i in range(3):
		var f := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9 - i * 0.2, 1.4 - i * 0.25)
		q.center_offset = Vector3(0, q.size.y * 0.5, 0)
		f.mesh = q
		f.material_override = Mat.flame(float(i) * 3.7 + pos2.x)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = p + Vector3(rng.randf_range(-0.15, 0.15), 0.05, rng.randf_range(-0.15, 0.15))
		world.add_child(f)
	var light := add_light(p + Vector3.UP * 1.3, Color("F2B544"), 1.9, 12.0)
	light.set_meta("flicker", 0.05)
	campfires.append(p)
	_embers(p)
	Audio.attach_loop("fire_loop", light, -2.0, 22.0)
	collider_cylinder(p, 0.6, 0.4, true)


func _embers(p: Vector3) -> void:
	var em := GPUParticles3D.new()
	em.amount = 24
	em.lifetime = 2.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.5, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color = Color(1.0, 0.6, 0.2) * 2.5
	em.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := Mat.particle(Color.WHITE, true)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	em.draw_pass_1 = q
	em.position = p + Vector3.UP * 0.4
	em.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 6, 4))
	world.add_child(em)


func tent(pos2: Vector2, yaw_deg: float) -> void:
	var kit := MeshKit.new()
	kit.cylinder(Transform3D(Basis.from_euler(Vector3(0, 0, PI / 2)), Vector3(0, 0.72, 0)), 1.4, 1.4, 3.2, 3, HIDE)
	kit.limb(Vector3(-1.8, 0, 0), Vector3(-1.6, 2.0, 0), 0.05, 0.04, 4, WOOD_DARK)
	kit.limb(Vector3(1.8, 0, 0), Vector3(1.6, 2.0, 0), 0.05, 0.04, 4, WOOD_DARK)
	kit.box(Transform3D(Basis(), Vector3(0.3, 0.9, 0.9)), Vector3(0.6, 0.5, 0.05), Color("4E4234"))
	var xf := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw_deg), 0)), gpos(pos2.x, pos2.y, -0.05))
	add_static(kit, xf, true)
	collider_box(xf * Transform3D(Basis(), Vector3(0, 0.6, 0)), Vector3(3.2, 1.2, 2.0))
	occupy(pos2.x, pos2.y, 2.4)


func build_camp(c: Dictionary) -> void:
	var center: Array = c["centro"]
	campfire(Vector2(float(c["fogueira"][0]), float(c["fogueira"][1])))
	for t in c.get("barracas", []):
		tent(Vector2(float(t[0]), float(t[1])), float(t[2]))
	# Forca com três laços
	var g: Array = c["forca"]
	var gk := MeshKit.new()
	gk.box(Transform3D(Basis(), Vector3(-1.6, 1.9, 0)), Vector3(0.22, 3.8, 0.22), WOOD_DARK)
	gk.box(Transform3D(Basis(), Vector3(1.6, 1.9, 0)), Vector3(0.22, 3.8, 0.22), WOOD_DARK)
	gk.box(Transform3D(Basis(), Vector3(0, 3.7, 0)), Vector3(3.8, 0.22, 0.22), WOOD_DARK)
	for i in range(3):
		var x := -1.0 + i * 1.0
		gk.limb(Vector3(x, 3.6, 0), Vector3(x, 2.2 - i * 0.2, 0), 0.025, 0.025, 4, ROPE)
		gk.torus(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0.2 * i)), Vector3(x, 2.0 - i * 0.2, 0)), 0.2, 0.025, 10, 3, ROPE)
	var gxf := Transform3D(Basis(), gpos(float(g[0]), float(g[1])))
	add_static(gk, gxf, true)
	collider_box(gxf * Transform3D(Basis(), Vector3(-1.6, 1.9, 0)), Vector3(0.22, 3.8, 0.22))
	collider_box(gxf * Transform3D(Basis(), Vector3(1.6, 1.9, 0)), Vector3(0.22, 3.8, 0.22))
	# Gongo de alarme
	var go: Array = c["gongo"]
	var gok := MeshKit.new()
	gok.box(Transform3D(Basis(), Vector3(-0.7, 1.2, 0)), Vector3(0.14, 2.4, 0.14), WOOD_DARK)
	gok.box(Transform3D(Basis(), Vector3(0.7, 1.2, 0)), Vector3(0.14, 2.4, 0.14), WOOD_DARK)
	gok.box(Transform3D(Basis(), Vector3(0, 2.35, 0)), Vector3(1.6, 0.12, 0.12), WOOD_DARK)
	gok.cylinder(Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), Vector3(0, 1.55, 0)), 0.55, 0.55, 0.06, 14, Color("8A6A3A"), 0.0, 0.5)
	gok.limb(Vector3(0, 2.3, 0), Vector3(0, 2.05, 0), 0.02, 0.02, 3, ROPE)
	var goxf := Transform3D(Basis.from_euler(Vector3(0, 0.6, 0)), gpos(float(go[0]), float(go[1])))
	add_static(gok, goxf, true)
	collider_box(goxf * Transform3D(Basis(), Vector3(0, 1.2, 0)), Vector3(1.6, 2.4, 0.2))
	# Plataforma do arqueiro (2,6 m) com rampa
	var pl: Array = c["plataforma_arqueiro"]
	var pk := MeshKit.new()
	var ph := 2.6
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pk.box(Transform3D(Basis(), Vector3(sx * 1.1, ph * 0.5, sz * 1.1)), Vector3(0.2, ph, 0.2), WOOD_DARK)
	pk.box(Transform3D(Basis(), Vector3(0, ph, 0)), Vector3(2.6, 0.16, 2.6), WOOD)
	var ramp_len := 5.2
	var ang := asin(ph / ramp_len)
	var rbasis := Basis.from_euler(Vector3(-ang, 0, 0))
	var rcenter := Vector3(0, ph * 0.5, -1.3 - cos(ang) * ramp_len * 0.5)
	pk.box(Transform3D(rbasis, rcenter), Vector3(1.0, 0.12, ramp_len), WOOD)
	var plxf := Transform3D(Basis(), gpos(float(pl[0]), float(pl[1])))
	add_static(pk, plxf, true)
	collider_box(plxf * Transform3D(Basis(), Vector3(0, ph, 0)), Vector3(2.6, 0.16, 2.6), false)
	collider_box(plxf * Transform3D(rbasis, rcenter), Vector3(1.0, 0.12, ramp_len), false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			collider_box(plxf * Transform3D(Basis(), Vector3(sx * 1.1, ph * 0.5, sz * 1.1)), Vector3(0.2, ph, 0.2))
	occupy(float(pl[0]), float(pl[1]), 3.5)
	# Poste do ogro
	var po: Array = c["poste_ogro"]
	var pok := MeshKit.new()
	pok.cylinder(Transform3D(Basis(), Vector3(0, 2.0, 0)), 0.38, 0.32, 4.2, 9, WOOD_DARK)
	pok.torus(Transform3D(Basis(), Vector3(0, 1.6, 0)), 0.4, 0.05, 12, 4, IRON, 0.0, 0.4)
	pok.torus(Transform3D(Basis(), Vector3(0, 3.2, 0)), 0.36, 0.05, 12, 4, IRON, 0.0, 0.4)
	for i in range(5):
		var a := TAU * i / 5.0
		pok.sphere(Transform3D(Basis(), Vector3(cos(a) * 1.4, 0.08, sin(a) * 1.4)), 0.12, 4, 6, BONE)
	var poxf := Transform3D(Basis(), gpos(float(po[0]), float(po[1])))
	add_static(pok, poxf, true)
	collider_cylinder(poxf.origin, 0.38, 4.2)
	# Paliçada parcial, gaiola pendurada, totem de crânios, caixotes
	var cx := float(center[0])
	var cz := float(center[1])
	var stk := MeshKit.new()
	for i in range(16):
		var a := deg_to_rad(110.0 + i * 9.0)
		var x := cos(a) * 18.5
		var z := sin(a) * 18.5
		var dir := Vector3(cos(a), 0, sin(a))
		var gy := ground(cx + x, cz + z) - ground(cx, cz)
		stk.limb(Vector3(x, gy - 0.3, z), Vector3(x, gy + 2.2, z) + dir * 0.5, 0.16, 0.02, 5, WOOD_DARK)
		collider_cylinder(gpos(cx + x, cz + z, -0.3), 0.16, 2.2)
	add_static(stk, Transform3D(Basis(), Vector3(cx, ground(cx, cz), cz)))
	var ck := MeshKit.new()
	ck.limb(Vector3(0, 0, 0), Vector3(0, 4.2, 0), 0.12, 0.1, 6, WOOD_DARK)
	ck.limb(Vector3(0, 4.0, 0), Vector3(1.8, 4.2, 0), 0.08, 0.06, 5, WOOD_DARK)
	ck.limb(Vector3(1.5, 4.1, 0), Vector3(1.5, 3.3, 0), 0.02, 0.02, 3, IRON)
	for i in range(8):
		var a := TAU * i / 8.0
		ck.limb(Vector3(1.5 + cos(a) * 0.45, 1.9, sin(a) * 0.45), Vector3(1.5 + cos(a) * 0.45, 3.3, sin(a) * 0.45), 0.02, 0.02, 3, IRON)
	ck.torus(Transform3D(Basis(), Vector3(1.5, 3.3, 0)), 0.45, 0.025, 12, 3, IRON)
	ck.torus(Transform3D(Basis(), Vector3(1.5, 1.9, 0)), 0.45, 0.025, 12, 3, IRON)
	ck.sphere(Transform3D(Basis(), Vector3(1.5, 2.1, 0.1)), 0.12, 4, 6, BONE)
	add_static(ck, Transform3D(Basis(), gpos(cx - 9.0, cz + 6.0)), true)
	var tk := MeshKit.new()
	tk.limb(Vector3(0, 0, 0), Vector3(0, 2.4, 0), 0.06, 0.05, 5, WOOD_DARK)
	for i in range(4):
		tk.sphere(Transform3D(Basis.from_scale(Vector3(1, 0.9, 1.1)), Vector3(0, 1.3 + i * 0.3, 0)), 0.13, 5, 7, BONE)
		tk.sphere(Transform3D(Basis(), Vector3(0.05, 1.32 + i * 0.3, -0.11)), 0.03, 3, 4, Color("120E12"))
	add_static(tk, Transform3D(Basis(), gpos(cx + 6.0, cz + 8.0)), true)
	for i in range(5):
		var bk := MeshKit.new()
		if i % 2 == 0:
			bk.box(Transform3D(), Vector3(0.8, 0.7, 0.8), WOOD)
		else:
			bk.cylinder(Transform3D(), 0.38, 0.38, 0.9, 9, WOOD_DARK)
		var x := cx + rng.randf_range(-12, 12)
		var z := cz + rng.randf_range(-12, 12)
		if Vector2(x - cx, z - cz).length() < 4.0:
			continue
		var bxf := Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)), gpos(x, z, 0.38))
		add_static(bk, bxf, true)
		collider_box(bxf, Vector3(0.8, 0.8, 0.8))
	occupy(cx, cz, 6.0)


func build_boundary() -> void:
	for side in range(4):
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(200, 60, 2) if side < 2 else Vector3(2, 60, 200)
		cs.shape = b
		match side:
			0: cs.position = Vector3(0, 10, -99.5)
			1: cs.position = Vector3(0, 10, 99.5)
			2: cs.position = Vector3(-99.5, 10, 0)
			3: cs.position = Vector3(99.5, 10, 0)
		body.add_child(cs)


func build_water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 24)
	pm.subdivide_width = 40
	mi.mesh = pm
	mi.material_override = Mat.water()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.position = Vector3(0, terrain.water_level, 0)
	# Faixa que acompanha o riacho; o terreno mais alto esconde as bordas.
	mi.mesh = _water_strip()


func _water_strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.0
	for i in range(80):
		var x0 := -100.0 + i * 2.5
		var x1 := x0 + 2.5
		var z0a := terrain.creek_z(x0) - 6.5
		var z0b := terrain.creek_z(x0) + 6.5
		var z1a := terrain.creek_z(x1) - 6.5
		var z1b := terrain.creek_z(x1) + 6.5
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(x0, y, z0a))
		st.add_vertex(Vector3(x1, y, z1a))
		st.add_vertex(Vector3(x0, y, z0b))
		st.add_vertex(Vector3(x1, y, z1a))
		st.add_vertex(Vector3(x1, y, z1b))
		st.add_vertex(Vector3(x0, y, z0b))
	return st.commit()
