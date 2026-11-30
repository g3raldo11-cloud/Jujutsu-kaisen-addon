class_name Terrain
extends RefCounted
## Terreno da área de teste (200 × 200 m, estilo Bosque dos Enforcados):
## relevo suave, colinas nas bordas, Estrada do Rei achatada e um pouco mais clara,
## riacho com margens, vala comum e clareiras. Gera malha, colisão e consulta de altura.

const SIZE := 200.0
const RES := 201            ## vértices por lado (1 m de espaçamento)
const HALF := 100.0

var heights := PackedFloat32Array()
var road: Array = []        ## Vector2
var clearings: Array = []   ## [Vector2 centro, raio]
var creek: Dictionary = {}
var ditch: Dictionary = {}
var mound := Vector2(-34, -76)
var water_level := -2.0
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _n3 := FastNoiseLite.new()


func generate(data: Dictionary) -> void:
	_n1.seed = 1717
	_n1.frequency = 0.012
	_n1.fractal_octaves = 3
	_n2.seed = 2929
	_n2.frequency = 0.06
	_n3.seed = 3131
	_n3.frequency = 0.03
	for p in data.get("estrada", []):
		road.append(Vector2(float(p[0]), float(p[1])))
	for c in data.get("clareiras", []):
		clearings.append([Vector2(float(c["pos"][0]), float(c["pos"][1])), float(c["raio"])])
	creek = data.get("riacho", {})
	ditch = data.get("vala_comum", {})
	var m: Array = data.get("marcos", {}).get("arvore_mae", [-34, -76])
	mound = Vector2(float(m[0]), float(m[1]))
	heights.resize(RES * RES)
	for j in range(RES):
		for i in range(RES):
			heights[j * RES + i] = _height_fn(float(i) - HALF, float(j) - HALF)
	water_level = -float(creek.get("profundidade", 2.6)) + 0.45


func creek_z(x: float) -> float:
	return float(creek.get("z_base", 0.0)) + float(creek.get("amplitude", 4.0)) * sin(x / float(creek.get("comprimento_onda", 25.0)))


func road_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for i in range(road.size() - 1):
		var a: Vector2 = road[i]
		var b: Vector2 = road[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best


func _low(x: float, z: float) -> float:
	return _n1.get_noise_2d(x, z) * 3.0


func _height_fn(x: float, z: float) -> float:
	var low := _low(x, z)
	var h := low + _n2.get_noise_2d(x, z) * 0.55
	# Colinas nas bordas (limite natural da área)
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(76.0, 98.0, edge) * (14.0 + _n3.get_noise_2d(x * 2.0, z * 2.0) * 5.0)
	# Estrada do Rei achatada
	var rd := road_distance(x, z)
	h = lerpf(h, low * 0.8, (1.0 - smoothstep(2.5, 6.0, rd)) * 0.85)
	# Clareiras
	for c in clearings:
		var center: Vector2 = c[0]
		var r: float = c[1]
		var d := Vector2(x, z).distance_to(center)
		h = lerpf(h, _low(center.x, center.y) * 0.8, (1.0 - smoothstep(r * 0.55, r, d)) * 0.9)
	# Monte da Árvore-Mãe
	h += (1.0 - smoothstep(0.0, 20.0, Vector2(x, z).distance_to(mound))) * 1.6
	# Riacho com margens suaves
	var depth := float(creek.get("profundidade", 2.6))
	var half_w := float(creek.get("largura", 9.0)) * 0.5
	var dz := absf(z - creek_z(x))
	var carve := 1.0 - smoothstep(half_w * 0.55, half_w + 4.0, dz)
	h = lerpf(h, -depth + _n2.get_noise_2d(x * 3.0, z * 3.0) * 0.2, carve)
	# Vala comum (paredes íngremes: precisa subir pela borda)
	if not ditch.is_empty():
		var c2: Array = ditch["pos"]
		var hl := float(ditch["comprimento"]) * 0.5
		var hw := float(ditch["largura"]) * 0.5
		var lx := absf(x - float(c2[0]))
		var lz := absf(z - float(c2[1]))
		var inside := (1.0 - smoothstep(hl - 0.6, hl + 0.4, lx)) * (1.0 - smoothstep(hw - 0.5, hw + 0.45, lz))
		h -= float(ditch["profundidade"]) * inside
	return h


func height_at(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, SIZE - 0.001)
	var fz := clampf(z + HALF, 0.0, SIZE - 0.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var h00 := heights[j * RES + i]
	var h10 := heights[j * RES + i + 1]
	var h01 := heights[(j + 1) * RES + i]
	var h11 := heights[(j + 1) * RES + i + 1]
	# Mesma triangulação da malha/colisão.
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - 0.5, z)
	var hr := height_at(x + 0.5, z)
	var hd := height_at(x, z - 0.5)
	var hu := height_at(x, z + 0.5)
	return Vector3(hl - hr, 1.0, hd - hu).normalized()


func _color_at(x: float, z: float, h: float) -> Color:
	var moss := Color("3E4A36")
	var mud := Color("4B3A2C")
	var n := _n2.get_noise_2d(x * 0.7, z * 0.7) * 0.5 + 0.5
	var c := moss.lerp(mud, smoothstep(0.35, 0.75, n))
	var ash := _n3.get_noise_2d(x * 1.3 + 50.0, z * 1.3) * 0.5 + 0.5
	c = c.lerp(Color("4A4850"), smoothstep(0.7, 0.8, ash) * 0.6)
	var rd := road_distance(x, z)
	c = c.lerp(Color("625040"), 1.0 - smoothstep(1.8, 3.4, rd))
	if rd < 1.6:
		c = c.lerp(Color("54443A"), (1.0 - smoothstep(0.2, 0.5, absf(rd - 1.0))) * 0.5)
	for cl in clearings:
		var d := Vector2(x, z).distance_to(cl[0])
		c = c.lerp(Color("4E3F31"), (1.0 - smoothstep(float(cl[1]) * 0.3, float(cl[1]) * 0.8, d)) * 0.6)
	var depth := float(creek.get("profundidade", 2.6))
	if h < -depth * 0.45:
		c = c.lerp(Color("2E2A26"), clampf((-h - depth * 0.45) / (depth * 0.4), 0.0, 1.0))
	if not ditch.is_empty():
		var c2: Array = ditch["pos"]
		if absf(x - float(c2[0])) < float(ditch["comprimento"]) * 0.5 + 1.5 and absf(z - float(c2[1])) < float(ditch["largura"]) * 0.5 + 1.5:
			c = c.lerp(Color("3A3836"), 0.7)
	var edge := maxf(absf(x), absf(z))
	c = c.darkened(smoothstep(80.0, 98.0, edge) * 0.25)
	return c


## Malha do terreno com cor por vértice e normais suaves.
func build_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(RES * RES)
	norms.resize(RES * RES)
	cols.resize(RES * RES)
	for j in range(RES):
		for i in range(RES):
			var k := j * RES + i
			var x := float(i) - HALF
			var z := float(j) - HALF
			var h := heights[k]
			verts[k] = Vector3(x, h, z)
			var hl := heights[j * RES + maxi(i - 1, 0)]
			var hr := heights[j * RES + mini(i + 1, RES - 1)]
			var hd := heights[maxi(j - 1, 0) * RES + i]
			var hu := heights[mini(j + 1, RES - 1) * RES + i]
			norms[k] = Vector3(hl - hr, 2.0, hd - hu).normalized()
			cols[k] = _color_at(x, z, h).srgb_to_linear()
	idx.resize((RES - 1) * (RES - 1) * 6)
	var n := 0
	for j in range(RES - 1):
		for i in range(RES - 1):
			var a := j * RES + i
			var b := a + 1
			var c := a + RES
			var d := c + 1
			# Ordem horária vista de cima (frente no Godot), mesma divisão do HeightMapShape3D.
			idx[n] = a
			idx[n + 1] = b
			idx[n + 2] = c
			idx[n + 3] = b
			idx[n + 4] = d
			idx[n + 5] = c
			n += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Triângulos do terreno (na ordem do Godot) para a malha de navegação.
func nav_faces() -> PackedVector3Array:
	var faces := PackedVector3Array()
	faces.resize((RES - 1) * (RES - 1) * 6)
	var n := 0
	for j in range(RES - 1):
		for i in range(RES - 1):
			var x := float(i) - HALF
			var z := float(j) - HALF
			var a := Vector3(x, heights[j * RES + i], z)
			var b := Vector3(x + 1.0, heights[j * RES + i + 1], z)
			var c := Vector3(x, heights[(j + 1) * RES + i], z + 1.0)
			var d := Vector3(x + 1.0, heights[(j + 1) * RES + i + 1], z + 1.0)
			faces[n] = a
			faces[n + 1] = b
			faces[n + 2] = c
			faces[n + 3] = b
			faces[n + 4] = d
			faces[n + 5] = c
			n += 6
	return faces


func build_shape() -> HeightMapShape3D:
	var s := HeightMapShape3D.new()
	s.map_width = RES
	s.map_depth = RES
	s.map_data = heights
	return s
