## Construtor de modelos voxel com malha gulosa (greedy meshing). Cada voxel tem uma cor;
## faces vizinhas de mesma cor viram um único retângulo. Resultado: ArrayMesh com cor de vértice.
class_name Vox
extends RefCounted

const SHADE := [0.84, 0.84, 1.0, 0.7, 0.92, 0.92]  # -x +x | +y -y | -z +z (luz ambiente "assada")

var cells: Dictionary = {}       # Vector3i -> índice de cor
var palette: Array[Color] = []
var _pal: Dictionary = {}
var vs := 0.0625                 # tamanho do voxel em metros
var seed_val := 0


func _init(voxel_size: float = 0.0625, s: int = 0) -> void:
	vs = voxel_size
	seed_val = s


func ci(c: Color) -> int:
	var k := c.to_rgba32()
	if not _pal.has(k):
		_pal[k] = palette.size()
		palette.append(c)
	return _pal[k]


func hash3(x: int, y: int, z: int) -> float:
	var h := (x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ (seed_val * 2654435761)
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xFFFF) / 65535.0


## Variação de cor em poucos níveis (mantém a fusão de faces eficiente).
func vary(c: Color, x: int, y: int, z: int, amount: float) -> Color:
	if amount <= 0.0:
		return c
	var h := hash3(x, y, z)
	if h < 0.2:
		return c.darkened(amount)
	if h > 0.85:
		return c.lightened(amount * 0.6)
	return c


func put(x: int, y: int, z: int, c: Color) -> void:
	cells[Vector3i(x, y, z)] = ci(c)


func erase(x: int, y: int, z: int) -> void:
	cells.erase(Vector3i(x, y, z))


func has(x: int, y: int, z: int) -> bool:
	return cells.has(Vector3i(x, y, z))


func box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int, c: Color, noise: float = 0.0) -> void:
	for x in range(min(x0, x1), max(x0, x1) + 1):
		for y in range(min(y0, y1), max(y0, y1) + 1):
			for z in range(min(z0, z1), max(z0, z1) + 1):
				put(x, y, z, vary(c, x, y, z, noise))


func clear_box(x0: int, y0: int, z0: int, x1: int, y1: int, z1: int) -> void:
	for x in range(min(x0, x1), max(x0, x1) + 1):
		for y in range(min(y0, y1), max(y0, y1) + 1):
			for z in range(min(z0, z1), max(z0, z1) + 1):
				erase(x, y, z)


func ellipsoid(cx: float, cy: float, cz: float, rx: float, ry: float, rz: float, c: Color, noise: float = 0.0) -> void:
	for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
		for y in range(int(floor(cy - ry)), int(ceil(cy + ry)) + 1):
			for z in range(int(floor(cz - rz)), int(ceil(cz + rz)) + 1):
				var d := pow((x - cx) / max(rx, 0.01), 2) + pow((y - cy) / max(ry, 0.01), 2) + pow((z - cz) / max(rz, 0.01), 2)
				if d <= 1.0:
					put(x, y, z, vary(c, x, y, z, noise))


func cyl_y(cx: float, cz: float, r: float, y0: int, y1: int, c: Color, noise: float = 0.0, r_top: float = -1.0) -> void:
	if r_top < 0.0:
		r_top = r
	for y in range(y0, y1 + 1):
		var t := 0.0 if y1 == y0 else float(y - y0) / float(y1 - y0)
		var rr: float = lerp(r, r_top, t)
		for x in range(int(floor(cx - rr)), int(ceil(cx + rr)) + 1):
			for z in range(int(floor(cz - rr)), int(ceil(cz + rr)) + 1):
				if pow(x - cx, 2) + pow(z - cz, 2) <= rr * rr + 0.25:
					put(x, y, z, vary(c, x, y, z, noise))


## Linha grossa entre dois pontos (galhos, cordas, lanças).
func line(a: Vector3, b: Vector3, r: float, c: Color, noise: float = 0.0) -> void:
	var steps := int(ceil(a.distance_to(b) * 2.0)) + 1
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		if r <= 0.6:
			put(int(round(p.x)), int(round(p.y)), int(round(p.z)), vary(c, int(p.x), int(p.y), int(p.z), noise))
		else:
			ellipsoid(p.x, p.y, p.z, r, r, r, c, noise)


func mirror_x(axis: float) -> void:
	var add := {}
	for k in cells.keys():
		var nx := int(round(2.0 * axis - k.x))
		var nk := Vector3i(nx, k.y, k.z)
		if not cells.has(nk):
			add[nk] = cells[k]
	for k in add.keys():
		cells[k] = add[k]


func bounds() -> AABB:
	if cells.is_empty():
		return AABB()
	var mn := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var mx := Vector3i(-(1 << 20), -(1 << 20), -(1 << 20))
	for k in cells.keys():
		mn = Vector3i(min(mn.x, k.x), min(mn.y, k.y), min(mn.z, k.z))
		mx = Vector3i(max(mx.x, k.x), max(mx.y, k.y), max(mx.z, k.z))
	return AABB(Vector3(mn), Vector3(mx - mn))


## Gera a malha. "origin" é o ponto (em voxels) que fica no (0,0,0) do modelo.
func build(origin: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if cells.is_empty():
		return mesh
	var bb := bounds()
	var mn := Vector3i(bb.position)
	var size := Vector3i(bb.size) + Vector3i.ONE
	var grid := PackedInt32Array()
	grid.resize(size.x * size.y * size.z)
	grid.fill(-1)
	for k in cells.keys():
		var l: Vector3i = k - mn
		grid[l.x + size.x * (l.y + size.y * l.z)] = cells[k]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var dims := [size.x, size.y, size.z]
	for d in range(3):
		var u := (d + 1) % 3
		var v := (d + 2) % 3
		var du: int = dims[u]
		var dv: int = dims[v]
		var mask := PackedInt32Array()
		mask.resize(du * dv)
		var x := [0, 0, 0]
		var q := [0, 0, 0]
		q[d] = 1
		x[d] = -1
		while x[d] < dims[d]:
			var n := 0
			for j in range(dv):
				x[v] = j
				for i in range(du):
					x[u] = i
					var a := -1
					var b := -1
					if x[d] >= 0:
						a = grid[x[0] + size.x * (x[1] + size.y * x[2])]
					if x[d] < dims[d] - 1:
						b = grid[(x[0] + q[0]) + size.x * ((x[1] + q[1]) + size.y * (x[2] + q[2]))]
					if a >= 0 and b < 0:
						mask[n] = a + 1
					elif b >= 0 and a < 0:
						mask[n] = -(b + 1)
					else:
						mask[n] = 0
					n += 1
			x[d] += 1
			n = 0
			for j in range(dv):
				var i := 0
				while i < du:
					var c := mask[n]
					if c == 0:
						i += 1
						n += 1
						continue
					var w := 1
					while i + w < du and mask[n + w] == c:
						w += 1
					var h := 1
					var done := false
					while j + h < dv:
						for k in range(w):
							if mask[n + k + h * du] != c:
								done = true
								break
						if done:
							break
						h += 1
					var pos := [0, 0, 0]
					pos[d] = x[d]
					pos[u] = i
					pos[v] = j
					var duv := [0, 0, 0]
					duv[u] = w
					var dvv := [0, 0, 0]
					dvv[v] = h
					var p0 := Vector3(pos[0], pos[1], pos[2])
					var e1 := Vector3(duv[0], duv[1], duv[2])
					var e2 := Vector3(dvv[0], dvv[1], dvv[2])
					var nrm := Vector3.ZERO
					nrm[d] = 1.0 if c > 0 else -1.0
					var col: Color = palette[abs(c) - 1]
					var sh: float = SHADE[d * 2 + (1 if c > 0 else 0)] if d != 1 else (1.0 if c > 0 else 0.7)
					col = Color(col.r * sh, col.g * sh, col.b * sh, col.a)
					_quad(verts, norms, cols, idx, p0, p0 + e1, p0 + e1 + e2, p0 + e2, nrm, col, mn, origin)
					for l in range(h):
						for k in range(w):
							mask[n + k + l * du] = 0
					i += w
					n += w
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _quad(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, mn: Vector3i, origin: Vector3) -> void:
	var off := Vector3(mn) - origin
	var base := verts.size()
	for p in [a, b, c, d]:
		verts.append((p + off) * vs)
		norms.append(n)
		cols.append(col)
	var cr := (b - a).cross(c - a)
	if cr.dot(n) > 0.0:
		idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	else:
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
