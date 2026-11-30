class_name MeshKit
extends RefCounted
## Construtor de malhas procedurais (low poly) para personagens, armas e cenário.
## Junta várias primitivas numa única ArrayMesh com:
##   COLOR.rgb = cor da parte, COLOR.a = emissão
##   CUSTOM0.xyz = normal suavizada por parte (para o contorno sem falhas nos cantos)
##   CUSTOM0.w = tamanho do brilho especular
## A orientação dos triângulos é corrigida automaticamente pela normal desejada.

## Godot usa ordem horária para faces da frente.
const GODOT_CLOCKWISE := true

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var specs := PackedFloat32Array()
var parts := PackedInt32Array()
var _part := 0
## Estilo retrô: primitivas redondas com menos lados (visual facetado de console
## dos anos 90). Lido na criação; os modelos são montados ao carregar o mundo.
var low_poly: bool = Settings.is_retro()


## Número de lados de uma primitiva redonda (reduzido no estilo retrô).
func seg(n: int, lo := 4) -> int:
	if not low_poly or n <= lo:
		return n
	return maxi(lo, int(round(float(n) * 0.55)))


func new_part() -> void:
	_part += 1


func is_empty() -> bool:
	return verts.is_empty()


# ---------------------------------------------------------------- baixo nível
func _push(p: Vector3, n: Vector3, color: Color, emit: float, spec: float) -> void:
	verts.append(p)
	normals.append(n)
	# As cores da paleta são sRGB; o shader trabalha em linear.
	var lin := color.srgb_to_linear()
	colors.append(Color(lin.r, lin.g, lin.b, emit))
	specs.append(spec)
	parts.append(_part)


## Triângulo com normais por vértice. Corrige a ordem para a face apontar para fora.
func tri(p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, color: Color, emit := 0.0, spec := 0.0) -> void:
	var f := (p1 - p0).cross(p2 - p0)
	if f.length_squared() < 1e-14:
		return
	if f.dot(n0 + n1 + n2) < 0.0:
		var tp := p1
		p1 = p2
		p2 = tp
		var tn := n1
		n1 = n2
		n2 = tn
	# Agora p0,p1,p2 estão em ordem anti-horária vistos de fora.
	if GODOT_CLOCKWISE:
		_push(p0, n0, color, emit, spec)
		_push(p2, n2, color, emit, spec)
		_push(p1, n1, color, emit, spec)
	else:
		_push(p0, n0, color, emit, spec)
		_push(p1, n1, color, emit, spec)
		_push(p2, n2, color, emit, spec)


## Triângulo com normal plana; `outward` indica para onde a face deve apontar.
func flat_tri(p0: Vector3, p1: Vector3, p2: Vector3, outward: Vector3, color: Color, emit := 0.0, spec := 0.0) -> void:
	var f := (p1 - p0).cross(p2 - p0)
	if f.length_squared() < 1e-14:
		return
	var n := f.normalized()
	if n.dot(outward) < 0.0:
		n = -n
	tri(p0, p1, p2, n, n, n, color, emit, spec)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, color: Color, emit := 0.0, spec := 0.0) -> void:
	tri(a, b, c, na, nb, nc, color, emit, spec)
	tri(a, c, d, na, nc, nd, color, emit, spec)


func flat_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, color: Color, emit := 0.0, spec := 0.0) -> void:
	flat_tri(a, b, c, outward, color, emit, spec)
	flat_tri(a, c, d, outward, color, emit, spec)


static func _nxf(xf: Transform3D) -> Basis:
	return xf.basis.inverse().transposed()


# ---------------------------------------------------------------- primitivas
## Caixa centrada na origem local.
func box(xf: Transform3D, size: Vector3, color: Color, emit := 0.0, spec := 0.0) -> void:
	new_part()
	var h := size * 0.5
	var nb := _nxf(xf)
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
		[Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP],
		[Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := n * h
		var hu := u * h
		var hv := v * h
		var a := xf * (c - hu - hv)
		var b := xf * (c + hu - hv)
		var cc := xf * (c + hu + hv)
		var d := xf * (c - hu + hv)
		var wn := (nb * n).normalized()
		quad(a, b, cc, d, wn, wn, wn, wn, color, emit, spec)


## Cilindro (ou cone/tronco) ao longo do eixo Y local, centrado na origem.
func cylinder(xf: Transform3D, r_bottom: float, r_top: float, height: float, segments: int, color: Color, emit := 0.0, spec := 0.0, caps := true) -> void:
	new_part()
	segments = seg(segments)
	var nb := _nxf(xf)
	var hh := height * 0.5
	var slope := (r_bottom - r_top) / maxf(height, 0.0001)
	var ring_b: Array = []
	var ring_t: Array = []
	var ring_n: Array = []
	for i in range(segments + 1):
		var a := TAU * float(i) / float(segments)
		var cs := cos(a)
		var sn := sin(a)
		ring_b.append(xf * Vector3(cs * r_bottom, -hh, sn * r_bottom))
		ring_t.append(xf * Vector3(cs * r_top, hh, sn * r_top))
		ring_n.append((nb * Vector3(cs, slope, sn)).normalized())
	for i in range(segments):
		var n0: Vector3 = ring_n[i]
		var n1: Vector3 = ring_n[i + 1]
		if r_top <= 0.0001:
			tri(ring_b[i], ring_t[i], ring_b[i + 1], n0, (n0 + n1).normalized(), n1, color, emit, spec)
		elif r_bottom <= 0.0001:
			tri(ring_b[i], ring_t[i], ring_t[i + 1], (n0 + n1).normalized(), n0, n1, color, emit, spec)
		else:
			quad(ring_b[i], ring_t[i], ring_t[i + 1], ring_b[i + 1], n0, n0, n1, n1, color, emit, spec)
	if caps:
		var up := (nb * Vector3.UP).normalized()
		var top_c := xf * Vector3(0, hh, 0)
		var bot_c := xf * Vector3(0, -hh, 0)
		for i in range(segments):
			if r_top > 0.0001:
				tri(top_c, ring_t[i + 1], ring_t[i], up, up, up, color, emit, spec)
			if r_bottom > 0.0001:
				tri(bot_c, ring_b[i], ring_b[i + 1], -up, -up, -up, color, emit, spec)


## Esfera UV (use a escala do transform para elipsoides).
func sphere(xf: Transform3D, radius: float, rings: int, segments: int, color: Color, emit := 0.0, spec := 0.0) -> void:
	new_part()
	rings = seg(rings, 3)
	segments = seg(segments, 4)
	var nb := _nxf(xf)
	var pts: Array = []
	var nrm: Array = []
	for j in range(rings + 1):
		var phi := PI * float(j) / float(rings)
		var row_p: Array = []
		var row_n: Array = []
		for i in range(segments + 1):
			var th := TAU * float(i) / float(segments)
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			row_p.append(xf * (dir * radius))
			row_n.append((nb * dir).normalized())
		pts.append(row_p)
		nrm.append(row_n)
	for j in range(rings):
		for i in range(segments):
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i + 1]
			var d: Vector3 = pts[j + 1][i]
			if j == 0:
				tri(a, c, d, nrm[j][i], nrm[j + 1][i + 1], nrm[j + 1][i], color, emit, spec)
			elif j == rings - 1:
				tri(a, b, d, nrm[j][i], nrm[j][i + 1], nrm[j + 1][i], color, emit, spec)
			else:
				quad(a, b, c, d, nrm[j][i], nrm[j][i + 1], nrm[j + 1][i + 1], nrm[j + 1][i], color, emit, spec)


## Toro ao redor do eixo Y local (laços de forca, argolas de corrente).
func torus(xf: Transform3D, major: float, minor: float, seg_major: int, seg_minor: int, color: Color, emit := 0.0, spec := 0.0) -> void:
	new_part()
	seg_major = seg(seg_major, 5)
	seg_minor = seg(seg_minor, 3)
	var nb := _nxf(xf)
	var pts: Array = []
	var nrm: Array = []
	for i in range(seg_major + 1):
		var th := TAU * float(i) / float(seg_major)
		var row_p: Array = []
		var row_n: Array = []
		for j in range(seg_minor + 1):
			var ph := TAU * float(j) / float(seg_minor)
			var n := Vector3(cos(ph) * cos(th), sin(ph), cos(ph) * sin(th))
			var p := Vector3((major + minor * cos(ph)) * cos(th), minor * sin(ph), (major + minor * cos(ph)) * sin(th))
			row_p.append(xf * p)
			row_n.append((nb * n).normalized())
		pts.append(row_p)
		nrm.append(row_n)
	for i in range(seg_major):
		for j in range(seg_minor):
			quad(pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1], nrm[i][j], nrm[i + 1][j], nrm[i + 1][j + 1], nrm[i][j + 1], color, emit, spec)


## Membro/haste entre dois pontos (cilindro orientado).
func limb(a: Vector3, b: Vector3, r_a: float, r_b: float, segments: int, color: Color, emit := 0.0, spec := 0.0, caps := true) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.0001:
		return
	cylinder(Transform3D(basis_from_y(dir / length), (a + b) * 0.5), r_a, r_b, length, segments, color, emit, spec, caps)


## Pedra facetada: esfera de poucos anéis com deslocamento aleatório e normais planas.
func rock(xf: Transform3D, radius: float, seed: int, color: Color, roughness := 0.28) -> void:
	new_part()
	var rng := RandomNumberGenerator.new()
	var rings := 4 if low_poly else 5
	var segments := 5 if low_poly else 7
	var pts: Array = []
	for j in range(rings + 1):
		var phi := PI * float(j) / float(rings)
		var row: Array = []
		for i in range(segments + 1):
			var th := TAU * float(i % segments) / float(segments)
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			rng.seed = hash(Vector3i(j, i % segments, seed)) if j > 0 and j < rings else hash(Vector2i(j, seed))
			var r := radius * (1.0 + rng.randf_range(-roughness, roughness))
			row.append(xf * (dir * r))
		pts.append(row)
	var center := xf * Vector3.ZERO
	for j in range(rings):
		for i in range(segments):
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i + 1]
			var d: Vector3 = pts[j + 1][i]
			var mid := (a + b + c + d) * 0.25 - center
			if j == 0:
				flat_tri(a, c, d, mid, color)
			elif j == rings - 1:
				flat_tri(a, b, d, mid, color)
			else:
				flat_tri(a, b, c, mid, color)
				flat_tri(a, c, d, mid, color)


## Base ortonormal cujo eixo Y aponta para `y`.
static func basis_from_y(y: Vector3) -> Basis:
	var yy := y.normalized()
	var ref := Vector3.FORWARD if absf(yy.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(yy).normalized()
	var z := x.cross(yy).normalized()
	return Basis(x, yy, z)


# ---------------------------------------------------------------- resultado
## Monta a ArrayMesh com normais suavizadas por parte em CUSTOM0.
func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var smooth := {}
	for i in range(verts.size()):
		var key := _key(i)
		if smooth.has(key):
			smooth[key] += normals[i]
		else:
			smooth[key] = normals[i]
	var custom := PackedFloat32Array()
	custom.resize(verts.size() * 4)
	for i in range(verts.size()):
		var sn: Vector3 = smooth[_key(i)]
		sn = sn.normalized() if sn.length_squared() > 1e-10 else normals[i]
		custom[i * 4] = sn.x
		custom[i * 4 + 1] = sn.y
		custom[i * 4 + 2] = sn.z
		custom[i * 4 + 3] = specs[i]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


func _key(i: int) -> Vector4i:
	var p := verts[i]
	return Vector4i(roundi(p.x * 2000.0), roundi(p.y * 2000.0), roundi(p.z * 2000.0), parts[i])


## Triângulos (em sequência) para colisão ou navegação.
func faces() -> PackedVector3Array:
	return verts.duplicate()


## Junta outro MeshKit (já em coordenadas finais) a este.
func append(other: MeshKit, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var nb := _nxf(xf)
	var offset := _part + 1
	for i in range(other.verts.size()):
		verts.append(xf * other.verts[i])
		normals.append((nb * other.normals[i]).normalized())
		colors.append(other.colors[i])
		specs.append(other.specs[i])
		parts.append(other.parts[i] + offset)
	_part = offset + (other._part if other.parts.size() > 0 else 0)


func aabb() -> AABB:
	if verts.is_empty():
		return AABB()
	var box_aabb := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		box_aabb = box_aabb.expand(v)
	return box_aabb
