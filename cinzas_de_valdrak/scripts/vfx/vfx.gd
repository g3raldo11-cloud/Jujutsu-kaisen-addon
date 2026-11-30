class_name VFX
extends RefCounted
## Efeitos visuais (2.12): formas sólidas com bordas duras, poucas partículas e muito impacto.
## Funções estáticas que criam o efeito no mundo atual e o removem sozinhas.

static var _mesh_cache: Dictionary = {}


static func _parent() -> Node:
	if Game.world and is_instance_valid(Game.world):
		return Game.world
	return Engine.get_main_loop().current_scene


static func _box_mesh(size: float) -> BoxMesh:
	var key := "box_%s" % size
	if not _mesh_cache.has(key):
		var b := BoxMesh.new()
		b.size = Vector3.ONE * size
		_mesh_cache[key] = b
	return _mesh_cache[key]


static func _sphere_mesh(r: float, rings := 4, segs := 6) -> Mesh:
	if Settings.is_retro():
		# Retrô: respingos e faíscas viram cubinhos; esferas grandes ficam facetadas.
		if r < 0.3:
			return _box_mesh(r * 1.6)
		rings = maxi(3, int(rings * 0.5))
		segs = maxi(5, int(segs * 0.5))
	var key := "sph_%s_%s_%s" % [r, rings, segs]
	if not _mesh_cache.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.rings = rings
		s.radial_segments = segs
		_mesh_cache[key] = s
	return _mesh_cache[key]


static func _burst(pos: Vector3, mesh: Mesh, color: Color, amount: int, speed: Vector2, lifetime: float, gravity: float, spread: float, dir: Vector3, additive := false, scale_range := Vector2(0.8, 1.2)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.explosiveness = 1.0
	p.mesh = mesh
	p.material_override = Mat.particle(color, additive)
	p.direction = dir if dir.length_squared() > 0.001 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.scale_amount_min = scale_range.x
	p.scale_amount_max = scale_range.y
	p.color = color
	p.local_coords = false
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.7, 0.8))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	_parent().add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(lifetime + 0.3, false).timeout.connect(p.queue_free)
	return p


## Faíscas em metal (bloqueio, ricochete, aparar).
static func sparks(pos: Vector3, normal: Vector3 = Vector3.UP, amount := 14, color := Color(1.0, 0.85, 0.5)) -> void:
	_burst(pos, _box_mesh(0.035), color * 2.2, amount, Vector2(3.0, 7.0), 0.35, 9.0, 60.0, normal, true)


## Sangue em manchas de cor sólida, sem líquido realista (goblins: verde-escuro).
static func blood(pos: Vector3, dir: Vector3, color: Color, amount := 9) -> void:
	_burst(pos, _sphere_mesh(0.045, 3, 5), color, amount, Vector2(2.0, 4.5), 0.5, 12.0, 35.0, (dir + Vector3.UP * 0.4).normalized(), false, Vector2(0.6, 1.4))
	# Mancha no chão que some devagar.
	var ground_y := Game.terrain_height(pos.x, pos.z)
	if pos.y - ground_y < 2.5:
		var decal := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = randf_range(0.18, 0.32)
		cyl.bottom_radius = cyl.top_radius
		cyl.height = 0.01
		cyl.radial_segments = 7
		cyl.rings = 1
		decal.mesh = cyl
		var m := Mat.fx(color)
		decal.material_override = m
		decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parent().add_child(decal)
		decal.global_position = Vector3(pos.x + dir.x * 0.4, ground_y + 0.03, pos.z + dir.z * 0.4)
		decal.scale = Vector3(1.0, 1.0, randf_range(0.6, 1.0))
		decal.rotation.y = randf() * TAU
		var tw := decal.create_tween()
		tw.tween_interval(8.0)
		tw.tween_property(decal, "scale", Vector3(0.01, 1.0, 0.01), 1.5)
		tw.tween_callback(decal.queue_free)


## Poeira cinza (investida, passos de ogro, queda).
static func dust(pos: Vector3, amount := 8, color := Color("7B7A82"), size := 0.25) -> void:
	_burst(pos, _sphere_mesh(size, 3, 6), Color(color, 0.75), amount, Vector2(0.6, 2.2), 0.7, -0.6, 80.0, Vector3.UP, false, Vector2(0.7, 1.6))


## Anel de onda de choque que se expande e some.
static func ring(pos: Vector3, radius: float, color: Color, duration := 0.45, thickness := 0.12) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.0 - thickness
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	mi.mesh = t
	var m := Mat.fx(Color(color.r, color.g, color.b, 0.9), true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent().add_child(mi)
	mi.global_position = pos + Vector3.UP * 0.08
	mi.scale = Vector3(0.2, 0.4, 0.2)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.4, radius), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## Esfera translúcida que se expande (Grito de Guerra: onda vermelha).
static func wave(pos: Vector3, radius: float, color: Color, duration := 0.6) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _sphere_mesh(1.0, 10, 18)
	var m := Mat.fx(Color(color.r, color.g, color.b, 0.35), true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent().add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


## Rachaduras em estrela no chão + pedras saltando (Golpe Sísmico).
static func cracks(pos: Vector3, radius: float, duration := 3.0) -> void:
	var kit := MeshKit.new()
	var dark := Color("1A1416")
	var glow := Color("E07A2E")
	var n := 9
	for i in range(n):
		var a := TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		var length := radius * randf_range(0.55, 1.0)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var w := 0.16
		var p0 := side * w
		var p1 := -side * w
		var p2 := dir * length
		kit.flat_tri(p0, p1, p2, Vector3.UP, dark)
		kit.flat_tri(p0 * 0.35, p1 * 0.35, dir * length * 0.6, Vector3.UP, glow, 1.0)
	var mi := Mat.instance(kit.build(), Mat.environment(0.0), false)
	_parent().add_child(mi)
	mi.global_position = Vector3(pos.x, Game.terrain_height(pos.x, pos.z) + 0.04, pos.z)
	var tw := mi.create_tween()
	tw.tween_interval(duration)
	tw.tween_property(mi, "scale", Vector3(0.01, 1, 0.01), 0.5)
	tw.tween_callback(mi.queue_free)
	_burst(pos + Vector3.UP * 0.2, _box_mesh(0.12), Color("4A4850"), 14, Vector2(3.0, 6.5), 0.8, 18.0, 70.0, Vector3.UP, false, Vector2(0.6, 1.5))
	ring(pos, radius, Color("E07A2E"), 0.5, 0.18)
	dust(pos, 12, Color("7B7A82"), 0.4)


## Coluna de brasas douradas e pulso de luz (subida de nível).
static func ember_column(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 60
	p.lifetime = 1.8
	p.explosiveness = 0.6
	p.mesh = _box_mesh(0.05)
	p.material_override = Mat.particle(Color(1.0, 0.75, 0.3) * 2.5, true)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_radius = 0.9
	p.emission_ring_inner_radius = 0.6
	p.emission_ring_height = 0.2
	p.emission_ring_axis = Vector3.UP
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, 0.6, 0)
	p.local_coords = false
	_parent().add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(2.4, false).timeout.connect(p.queue_free)
	light_flash(pos + Vector3.UP * 1.2, Color("F2D08A"), 3.0, 1.2, 8.0)


static func light_flash(pos: Vector3, color: Color, energy: float, duration: float, light_range := 6.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	_parent().add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


## Números de dano (opcionais, desligados por padrão): fonte serifada, cor por tipo.
static func damage_number(pos: Vector3, amount: float, color: Color, big := false) -> void:
	if not Settings.get_value("damage_numbers", false):
		return
	var lbl := Label3D.new()
	lbl.text = str(int(round(amount)))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0011 if big else 0.0008
	lbl.font_size = 48
	lbl.outline_size = 10
	lbl.modulate = color
	lbl.outline_modulate = Color("120E12")
	lbl.font = UITheme.text_font()
	if Settings.is_retro():
		lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		lbl.font_size = 54
		lbl.outline_size = 12
	_parent().add_child(lbl)
	lbl.global_position = pos + Vector3(randf_range(-0.2, 0.2), 0.2, randf_range(-0.2, 0.2))
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position", lbl.global_position + Vector3.UP * 0.9, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(lbl.queue_free)


static func damage_color(type: String) -> Color:
	match type:
		"fogo": return Color("E07A2E")
		"gelo": return Color("DCEBF2")
		"raio": return Color("CFE3F0")
		"sombra": return Color("C2307A")
		"perfuracao": return Color("D8D0C0")
	return Color("E8DFCF")
