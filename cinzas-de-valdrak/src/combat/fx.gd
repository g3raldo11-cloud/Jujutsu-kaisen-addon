## Efeitos visuais de combate: faíscas, sangue, explosões, rastros, avisos no chão (telegrafia),
## números de dano opcionais e brilhos de aviso. Tudo procedural, pixelado e de vida curta.
## Orçamento da 19.6: no máximo 300 partículas por sistema e 5.000 ao mesmo tempo; os sistemas de
## partículas e os textos flutuantes são reaproveitados (pooling) em vez de criados a cada golpe.
class_name FX
extends RefCounted

const POOL_MAX := 64

static var _tele_mats := {}
static var _quad_cache := {}
static var live_particles := 0                  # partículas vivas agora (todas as explosões)
static var _burst_pool: Array = []
static var _label_pool: Array = []


static func root() -> Node:
	if Game.world and is_instance_valid(Game.world):
		return Game.world
	return Engine.get_main_loop().root


static func _quad(s: float) -> QuadMesh:
	if _quad_cache.has(s):
		return _quad_cache[s]
	var q := QuadMesh.new()
	q.size = Vector2(s, s)
	_quad_cache[s] = q
	return q


static func reduce() -> bool:
	return Settings.gb("accessibility", "reduce_effects")


## Explosão de partículas quadradas (pixel). kind: spark, blood, dust, fire, ice, shadow, light,
## poison, bone, wood, stone, macula, gold, heal, smoke.
static func burst(pos: Vector3, kind: String, amount: int = 12, size: float = 0.09, speed: float = 3.0) -> void:
	var colors := {
		"spark": Color("#F2D27A"), "blood": Color("#7A1418"), "dust": Color("#8A8070"), "fire": Color("#E06020"),
		"ice": Color("#BFE3F2"), "shadow": Color("#3A1A4A"), "light": Color("#FFF2C0"), "poison": Color("#7FBF5A"),
		"bone": Color("#DCD6C8"), "wood": Color("#6A4A2A"), "stone": Color("#6A6A70"), "macula": Color("#C2307A"),
		"gold": Color("#E8C050"), "heal": Color("#9FE07A"), "smoke": Color("#4A4A50"), "lightning": Color("#C8E0FF"),
		"water": Color("#5A7A8A"), "ember": Color("#FFB040"),
	}
	if reduce():
		amount = max(2, amount / 3)
	var n := clampi(int(amount * clamp(Settings.gf("graphics", "particles"), 0.2, 1.5)), 1, int(DB.cfgf("performance.max_particles_per_system", 300)))
	if live_particles + n > int(DB.cfgf("performance.max_particles_total", 5000)):
		return
	var r := root()
	var p: CPUParticles3D = _pooled(_burst_pool, r)
	if p == null:
		p = CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.95
		p.direction = Vector3.UP
		p.spread = 180.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
		p.particle_flag_align_y = false
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(p)
	p.emitting = false
	p.amount = n
	p.lifetime = 0.55 if kind != "smoke" else 1.6
	p.mesh = _quad(size)
	p.material_override = Shaders.glow_mat(colors.get(kind, Color.WHITE))
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0) if kind in ["blood", "spark", "dust", "bone", "wood", "stone", "gold", "water"] else Vector3(0, 1.0, 0)
	p.visible = true
	p.global_position = pos
	p.restart()
	live_particles += n
	# guarda só o id: se a região for descarregada antes do fim, o nó já foi liberado com ela
	var pid := p.get_instance_id()
	var t := r.get_tree().create_timer(p.lifetime + 0.3)
	t.timeout.connect(func():
		live_particles = maxi(0, live_particles - n)
		_release(_burst_pool, instance_from_id(pid)))


## Tira um nó do pool (descartando os que já foram liberados com a região) e o põe sob "r".
static func _pooled(pool: Array, r: Node) -> Node:
	while not pool.is_empty():
		var nd: Variant = pool.pop_back()
		if is_instance_valid(nd):
			var node := nd as Node
			if node.get_parent() != r:
				if node.get_parent():
					node.get_parent().remove_child(node)
				r.add_child(node)
			return node
	return null


## Devolve o nó ao pool (escondido) ou o libera quando o pool está cheio.
static func _release(pool: Array, nd: Variant) -> void:
	if not is_instance_valid(nd):
		return
	var node := nd as Node3D
	if node is CPUParticles3D:
		(node as CPUParticles3D).emitting = false
	node.visible = false
	if pool.size() < POOL_MAX:
		pool.append(node)
	else:
		node.queue_free()


## Texto 3D flutuante reaproveitado (números de dano e avisos curtos).
static func _float_label(pos: Vector3, text: String, c: Color, font: int, rise: float, t: float) -> void:
	var r := root()
	var l: Label3D = _pooled(_label_pool, r)
	if l == null:
		l = Label3D.new()
		l.outline_modulate = Color("#120E12")
		l.outline_size = 6
		l.pixel_size = 0.006
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		r.add_child(l)
	l.text = text
	l.modulate = c
	l.font_size = font
	l.visible = true
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3(0, rise, 0), t)
	tw.tween_property(l, "modulate:a", 0.0, t)
	tw.chain().tween_callback(func(): _release(_label_pool, l))


## Luz curta (clarão de magia, explosão, faísca de aparar).
static func flash_light(pos: Vector3, c: Color, r: float = 6.0, t: float = 0.15, energy: float = 2.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = r
	l.light_energy = energy
	var rt := root()
	rt.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, t)
	tw.tween_callback(l.queue_free)


static func _tele_mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _tele_mats.has(key):
		return _tele_mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.render_priority = 1
	_tele_mats[key] = m
	return m


## Aviso no chão: círculo que se enche até o golpe (ataques de área de inimigos e chefes).
static func telegraph_circle(pos: Vector3, radius: float, t: float, c: Color = Color(0.85, 0.15, 0.1, 0.35)) -> Node3D:
	var n := Node3D.new()
	var outer := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.04
	cm.radial_segments = 24
	cm.rings = 1
	outer.mesh = cm
	outer.material_override = _tele_mat(c)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(outer)
	var inner := MeshInstance3D.new()
	inner.mesh = cm
	inner.material_override = _tele_mat(Color(c.r, c.g * 0.6, c.b * 0.6, min(0.6, c.a + 0.2)))
	inner.scale = Vector3(0.05, 1.2, 0.05)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(inner)
	var r := root()
	r.add_child(n)
	n.global_position = pos + Vector3(0, 0.06, 0)
	var tw := n.create_tween()
	tw.tween_property(inner, "scale", Vector3(1.0, 1.2, 1.0), max(t, 0.05))
	tw.tween_callback(n.queue_free)
	return n


## Aviso retangular (onda, linha, investida). dir no plano XZ.
static func telegraph_rect(from: Vector3, dir: Vector3, length: float, width: float, t: float, c: Color = Color(0.85, 0.15, 0.1, 0.35)) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.04, length)
	mi.mesh = bm
	mi.material_override = _tele_mat(c)
	mi.position = Vector3(0, 0, -length * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var r := root()
	r.add_child(n)
	n.global_position = from + Vector3(0, 0.08, 0)
	var d := Vector3(dir.x, 0, dir.z).normalized()
	if d.length() > 0.01:
		n.look_at(n.global_position + d, Vector3.UP)
	var tw := n.create_tween()
	tw.tween_interval(max(t, 0.05))
	tw.tween_callback(n.queue_free)
	return n


## Aviso em cone (sopro, lamento, varredura).
static func telegraph_cone(from: Vector3, dir: Vector3, length: float, angle_deg: float, t: float, c: Color = Color(0.85, 0.15, 0.1, 0.35)) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 12
	var half := deg_to_rad(angle_deg) * 0.5
	for i in range(seg):
		var a0 := -half + 2.0 * half * i / seg
		var a1 := -half + 2.0 * half * (i + 1) / seg
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0), 0, -cos(a0)) * length)
		st.add_vertex(Vector3(sin(a1), 0, -cos(a1)) * length)
	mi.mesh = st.commit()
	mi.material_override = _tele_mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var r := root()
	r.add_child(n)
	n.global_position = from + Vector3(0, 0.08, 0)
	var d := Vector3(dir.x, 0, dir.z).normalized()
	if d.length() > 0.01:
		n.look_at(n.global_position + d, Vector3.UP)
	var tw := n.create_tween()
	tw.tween_interval(max(t, 0.05))
	tw.tween_callback(n.queue_free)
	return n


## Brilho de aviso (flecha prestes a sair, golpe imbloqueável em vermelho).
static func glint(pos: Vector3, c: Color = Color("#FFF2C0"), t: float = 0.3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad(0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	mi.material_override = m
	var r := root()
	r.add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.6, t * 0.5)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.1, t * 0.5)
	tw.tween_callback(mi.queue_free)


## Número de dano flutuante (opção "Números de dano", desligada por padrão).
static func damage_number(pos: Vector3, amount: float, crit: bool, c: Color = Color("#E8DFCF")) -> void:
	if not Settings.gb("game", "damage_numbers"):
		return
	var p := pos + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3))
	_float_label(p, str(int(round(amount))) + ("!" if crit else ""), Color("#F2B544") if crit else c, 40 if crit else 30, 1.0, 0.8)


## Ícone de alerta sobre inimigos ("?" suspeita, "!" alerta).
## Texto flutuante curto ("Errou", "Imune"...).
static func float_text(pos: Vector3, text: String, c: Color = Color("#A8A8A8")) -> void:
	_float_label(pos, text, c, 26, 0.8, 0.7)


static func alert_icon(parent: Node3D, text: String, height: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = c
	l.outline_modulate = Color("#120E12")
	l.outline_size = 8
	l.font_size = 48
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, height + 0.5, 0)
	parent.add_child(l)
	return l


## Rastro simples (linha de luz curta entre dois pontos: raio, feixe, corrente).
static func beam(a: Vector3, b: Vector3, c: Color, t: float = 0.12, width: float = 0.08) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var len := a.distance_to(b)
	if len < 0.05:
		return
	bm.size = Vector3(width, width, len)
	mi.mesh = bm
	mi.material_override = Shaders.glow_mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := root()
	r.add_child(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(mi.queue_free)


## Raio em zigue-zague (Corrente de Raios).
static func lightning(a: Vector3, b: Vector3) -> void:
	var pts: Array = [a]
	var n := 5
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n) + Vector3(randf_range(-0.35, 0.35), randf_range(-0.35, 0.35), randf_range(-0.35, 0.35))
		pts.append(p)
	pts.append(b)
	for i in range(pts.size() - 1):
		beam(pts[i], pts[i + 1], Color("#C8E0FF"), 0.15, 0.06)
	flash_light(b, Color("#C8E0FF"), 5.0, 0.12)


## Anel de choque expandindo (Golpe Sísmico, Grito de Guerra, Nova Congelante).
static func ring(pos: Vector3, radius: float, c: Color, t: float = 0.35) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 16
	tm.ring_segments = 4
	mi.mesh = tm
	mi.material_override = Shaders.glow_mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := root()
	r.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.2, 0)
	mi.scale = Vector3(0.2, 0.3, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), t)
	tw.tween_callback(mi.queue_free)
