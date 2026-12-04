## Terreno da região (3.x): mapa de alturas 129 × 129 com 2 m entre vértices (256 m de lado),
## estradas achatadas, rios escavados, platôs de vilas e arenas, ilhas da Fenda (buracos).
## Malha em blocos de 16 × 16 células com colisão por bloco e materiais por peso de vértice.
class_name Terrain
extends Node3D

const N := 129
const CELL := 2.0
const HALF := 128.0
const CHUNK := 16

var region: Dictionary
var h := PackedFloat32Array()
var mat_w: Array = []            # pesos [chão A, chão B, rocha, estrada] por vértice (Color)
var holes := PackedByteArray()   # 1 = sem chão (Fenda)
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var water_level := -100.0
var roads: Array = []            # polilinhas em Vector2
var flat_spots: Array = []       # [Vector2 centro, raio, altura]
var river: Array = []
var river_w := 0.0
var river_d := 0.0
var lava: Array = []
var lava_w := 0.0
var islands: Array = []
var material: ShaderMaterial
var cave := false


func build(r: Dictionary) -> void:
	region = r
	var ter: Dictionary = r.get("terrain", {})
	cave = ter.get("cave", false)
	noise.seed = int(r.get("seed", 1))
	noise.frequency = float(ter.get("freq", 0.015))
	noise.fractal_octaves = 4
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.seed = int(r.get("seed", 1)) + 99
	noise2.frequency = 0.05
	water_level = float(ter.get("water_level", -100.0))
	for road in r.get("roads", []):
		var pts: Array = []
		for p in road:
			pts.append(Vector2(float(p[0]), float(p[1])))
		roads.append(pts)
	if ter.has("river"):
		for p in ter["river"]["points"]:
			river.append(Vector2(float(p[0]), float(p[1])))
		river_w = float(ter["river"].get("width", 8))
		river_d = float(ter["river"].get("depth", 3))
	if ter.has("lava"):
		for p in ter["lava"]["points"]:
			lava.append(Vector2(float(p[0]), float(p[1])))
		lava_w = float(ter["lava"].get("width", 5))
	for isl in r.get("islands", []):
		islands.append([Vector2(float(isl["pos"][0]), float(isl["pos"][1])), float(isl["r"])])
	_collect_flat_spots(r)
	_generate_heights(ter)
	_build_meshes()


## Só as alturas (sem malhas): usado pelo mapa para desenhar regiões que não estão carregadas.
func build_heights(r: Dictionary) -> void:
	region = r
	var ter: Dictionary = r.get("terrain", {})
	cave = ter.get("cave", false)
	noise.seed = int(r.get("seed", 1))
	noise.frequency = float(ter.get("freq", 0.015))
	noise.fractal_octaves = 4
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.seed = int(r.get("seed", 1)) + 99
	noise2.frequency = 0.05
	water_level = float(ter.get("water_level", -100.0))
	for road in r.get("roads", []):
		var pts: Array = []
		for p in road:
			pts.append(Vector2(float(p[0]), float(p[1])))
		roads.append(pts)
	if ter.has("river"):
		for p in ter["river"]["points"]:
			river.append(Vector2(float(p[0]), float(p[1])))
		river_w = float(ter["river"].get("width", 8))
		river_d = float(ter["river"].get("depth", 3))
	if ter.has("lava"):
		for p in ter["lava"]["points"]:
			lava.append(Vector2(float(p[0]), float(p[1])))
		lava_w = float(ter["lava"].get("width", 5))
	for isl in r.get("islands", []):
		islands.append([Vector2(float(isl["pos"][0]), float(isl["pos"][1])), float(isl["r"])])
	_collect_flat_spots(r)
	_generate_heights(ter)


func _collect_flat_spots(r: Dictionary) -> void:
	if r.has("safe_zone"):
		var sz: Dictionary = r["safe_zone"]
		flat_spots.append([Vector2(float(sz["center"][0]), float(sz["center"][1])), float(sz["r"]) + 6.0])
	if r.has("boss"):
		var b: Dictionary = r["boss"]
		flat_spots.append([Vector2(float(b["arena"][0]), float(b["arena"][1])), float(b["r"]) + 2.0])
	for l in r.get("lanterns", []):
		flat_spots.append([Vector2(float(l["pos"][0]), float(l["pos"][1])), 5.0])
	for a in r.get("areas", []):
		if str(a.get("kind", "")) in ["sunken_village", "slave_yard", "cemetery", "rag_camp", "camp", "arena", "mill"]:
			flat_spots.append([Vector2(float(a["pos"][0]), float(a["pos"][1])), float(a.get("r", 10)) * 0.6])
	if r.has("field_bench"):
		flat_spots.append([Vector2(float(r["field_bench"][0]), float(r["field_bench"][1])), 4.0])


static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t: float = clamp((p - a).dot(ab) / max(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func poly_dist(p: Vector2, pts: Array) -> float:
	var d := 1e9
	for i in range(pts.size() - 1):
		d = min(d, seg_dist(p, pts[i], pts[i + 1]))
	return d


func road_dist(p: Vector2) -> float:
	var d := 1e9
	for r in roads:
		d = min(d, poly_dist(p, r))
	return d


func _raw_height(p: Vector2, ter: Dictionary) -> float:
	var amp := float(ter.get("amp", 4.0))
	var v := noise.get_noise_2d(p.x, p.y) * amp + noise2.get_noise_2d(p.x, p.y) * amp * 0.12
	var edge: float = max(absf(p.x), absf(p.y))
	if edge > HALF - 14.0 and not cave:
		v += (edge - (HALF - 14.0)) * 0.55
	if ter.get("marsh", false):
		v = v * 0.6 + 0.2
	return v


func _generate_heights(ter: Dictionary) -> void:
	h.resize(N * N)
	holes.resize(N * N)
	holes.fill(0)
	mat_w.resize(N * N)
	for z in range(N):
		for x in range(N):
			var p := Vector2(x * CELL - HALF, z * CELL - HALF)
			var y := _raw_height(p, ter)
			var w := Color(1, 0, 0, 0)
			var n2 := noise2.get_noise_2d(p.x * 1.7, p.y * 1.7)
			if n2 > 0.15:
				w = Color(0.4, 0.6, 0, 0)
			elif n2 < -0.35:
				w = Color(0.3, 0.2, 0.5, 0)
			# platôs
			for fs in flat_spots:
				var d: float = p.distance_to(fs[0])
				var rr: float = fs[1]
				if d < rr + 8.0:
					var target := _raw_height(fs[0], ter) * 0.5
					var k: float = clamp((rr + 8.0 - d) / 8.0, 0.0, 1.0)
					y = lerp(y, target, k)
			# estradas
			var rd := road_dist(p)
			if rd < 6.0:
				var k2: float = clamp((6.0 - rd) / 3.0, 0.0, 1.0)
				y = lerp(y, y * 0.6, k2 * 0.6)
				if rd < 2.6:
					w = Color(0, 0.15, 0, 0.85)
				elif rd < 4.0:
					w = Color(0.3, 0.3, 0, 0.4)
			# rio
			if river.size() > 1:
				var dr := poly_dist(p, river)
				if dr < river_w:
					var k3: float = 1.0 - dr / river_w
					y = lerp(y, water_level - river_d, clamp(k3 * 1.5, 0.0, 1.0))
					w = Color(0, 0.5, 0.5, 0) if k3 > 0.3 else w
			if lava.size() > 1:
				var dl := poly_dist(p, lava)
				if dl < lava_w:
					y -= (1.0 - dl / lava_w) * 2.5
			# ilhas da Fenda
			if islands.size() > 0:
				var inside := false
				var best := 1e9
				for isl in islands:
					var di: float = p.distance_to(isl[0]) - float(isl[1])
					best = min(best, di)
				if road_dist(p) < 3.0:
					best = min(best, -1.0)
				inside = best < 0.0
				if not inside:
					holes[z * N + x] = 1
					y -= 30.0
				elif best > -4.0:
					y -= (best + 4.0) * 0.4
			h[z * N + x] = y
			mat_w[z * N + x] = w
	# rocha em encostas íngremes
	for z in range(1, N - 1):
		for x in range(1, N - 1):
			var dx := h[z * N + x + 1] - h[z * N + x - 1]
			var dz := h[(z + 1) * N + x] - h[(z - 1) * N + x]
			var slope := sqrt(dx * dx + dz * dz) / (2.0 * CELL)
			if slope > 0.7:
				mat_w[z * N + x] = Color(0, 0.1, 0.9, 0)


func height_at(x: float, z: float) -> float:
	var fx: float = clamp((x + HALF) / CELL, 0.0, N - 1.001)
	var fz: float = clamp((z + HALF) / CELL, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := h[iz * N + ix]
	var b := h[iz * N + ix + 1]
	var c := h[(iz + 1) * N + ix]
	var d := h[(iz + 1) * N + ix + 1]
	if tx + tz <= 1.0:
		return a + (b - a) * tx + (c - a) * tz
	return d + (c - d) * (1.0 - tx) + (b - d) * (1.0 - tz)


func is_hole(x: float, z: float) -> bool:
	if islands.is_empty():
		return false
	var ix := int(round((x + HALF) / CELL))
	var iz := int(round((z + HALF) / CELL))
	if ix < 0 or iz < 0 or ix >= N or iz >= N:
		return true
	return holes[iz * N + ix] == 1


func normal_at(x: float, z: float) -> Vector3:
	var e := 1.0
	var hx := height_at(x + e, z) - height_at(x - e, z)
	var hz := height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()


func _build_meshes() -> void:
	material = ShaderMaterial.new()
	material.shader = Shaders.shader("terrain")
	material.set_shader_parameter("atlas", Tex.terrain_atlas(region))
	material.set_shader_parameter("atlas_tiles", 4.0)
	material.set_shader_parameter("mats", Vector4(0, 1, 4, 3))
	material.set_shader_parameter("tex_scale", 0.5)
	var chunks := (N - 1) / CHUNK
	for cz in range(chunks):
		for cx in range(chunks):
			_build_chunk(cx, cz)


func _build_chunk(cx: int, cz: int) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	var x0 := cx * CHUNK
	var z0 := cz * CHUNK
	var vmap := {}
	for z in range(z0, z0 + CHUNK + 1):
		for x in range(x0, x0 + CHUNK + 1):
			var i := z * N + x
			vmap[Vector2i(x, z)] = verts.size()
			var px := x * CELL - HALF
			var pz := z * CELL - HALF
			verts.append(Vector3(px, h[i], pz))
			norms.append(normal_at(px, pz))
			cols.append(mat_w[i])
			var shade := 1.0
			var nn := normal_at(px, pz)
			shade = 0.75 + 0.25 * nn.y
			if cave:
				shade *= 0.85
			uv2.append(Vector2(0, shade))
	for z in range(z0, z0 + CHUNK):
		for x in range(x0, x0 + CHUNK):
			if holes.size() > 0 and (holes[z * N + x] + holes[z * N + x + 1] + holes[(z + 1) * N + x] + holes[(z + 1) * N + x + 1]) >= 2:
				continue
			var a: int = vmap[Vector2i(x, z)]
			var b: int = vmap[Vector2i(x + 1, z)]
			var c: int = vmap[Vector2i(x, z + 1)]
			var d: int = vmap[Vector2i(x + 1, z + 1)]
			idx.append_array([a, b, c, b, d, c])
			faces.append_array([verts[a], verts[b], verts[c], verts[b], verts[d], verts[c]])
	if idx.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.set_meta("surface", "terrain")
	add_child(body)
	if cave:
		var roof := MeshInstance3D.new()
		roof.mesh = mesh
		roof.material_override = material
		roof.position.y = float(region.get("env", {}).get("ceiling", 11))
		roof.scale.y = -0.4
		add_child(roof)


## Material do chão sob um ponto (para som de passos e esconderijo).
func surface_at(x: float, z: float) -> String:
	var ix := int(round((x + HALF) / CELL))
	var iz := int(round((z + HALF) / CELL))
	if ix < 0 or iz < 0 or ix >= N or iz >= N:
		return "dirt"
	var w: Color = mat_w[iz * N + ix]
	if height_at(x, z) < water_level + 0.05:
		return "water"
	if region.get("terrain", {}).get("snow", false):
		return "snow"
	if w.a > 0.5:
		return "stone" if region.get("terrain", {}).get("ruins", 0.0) > 0.0 else "dirt"
	if w.b > 0.5:
		return "stone"
	if cave:
		return "stone"
	return "dirt"


func in_lava(x: float, z: float) -> bool:
	return lava.size() > 1 and poly_dist(Vector2(x, z), lava) < lava_w * 0.6


func grass_density_at(x: float, z: float) -> float:
	var ix := int(round((x + HALF) / CELL))
	var iz := int(round((z + HALF) / CELL))
	if ix < 0 or iz < 0 or ix >= N or iz >= N:
		return 0.0
	var w: Color = mat_w[iz * N + ix]
	return w.r
