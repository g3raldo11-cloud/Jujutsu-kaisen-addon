class_name GameWorld
extends Node3D
## WorldSystem da área de teste (Marco 1): monta o Bosque dos Enforcados a partir de
## data/world_bosque.json, cria o jogador e os inimigos, Lanternas, notas, navegação,
## ambiente (céu, neblina, dia e noite, partículas), música dinâmica, morte e
## reaparecimento (5.10), descanso (3.7) e o alarme do acampamento.

var data: Dictionary
var terrain: Terrain
var builder: ForestBuilder
var sun: DirectionalLight3D
var environment: Environment
var sky_mat: ShaderMaterial
var day_night: DayNight
var tutorial: Tutorial
var player: Player
var lanterns: Dictionary = {}
var spawns: Array = []
var nav_region: NavigationRegion3D
var echo_node: Node3D
var weapon_pickup: Node3D
var osvin: Node3D
var _osvin_t := -1.0
var camp_alarm_rung := false
var camp_ringer: Node = null
var nav_ready := false
var _terrain_mesh: ArrayMesh
var _ash: GPUParticles3D
var _leaves: GPUParticles3D
var _wind: AudioStreamPlayer
var _crow_t := 6.0
var _time := 0.0
var _flicker: Array = []
var _locations: Array = []


func build(new_game: bool) -> void:
	data = DataDB.world
	Game.world = self
	name = "Mundo"
	_build_environment()
	terrain = Terrain.new()
	terrain.generate(data)
	_build_terrain()
	builder = ForestBuilder.new(self, terrain)
	_build_props()
	_build_lanterns()
	_build_notes()
	_spawn_player(new_game)
	_spawn_enemies()
	_build_particles()
	_build_ambience()
	day_night = DayNight.new()
	add_child(day_night)
	day_night.setup(environment, sun, sky_mat)
	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.setup(self)
	if new_game:
		_build_weapon_pickup()
		_start_osvin()
		tutorial.start_intro()
	elif not Game.pdata.has_weapon:
		_build_weapon_pickup()
	_restore_echo()
	for loc in [["LOC_ESTRADA", Vector2(1, 80), 18.0], ["LOC_PONTE", Vector2(-11, 1), 12.0], ["LOC_TORRE", Vector2(34, -20), 12.0],
			["LOC_CLAREIRA", Vector2(10, -44), 20.0], ["LOC_ARVORE_MAE", Vector2(-34, -76), 22.0], ["LOC_CABANA", Vector2(-36, 20), 10.0]]:
		_locations.append(loc)
	Events.player_died.connect(_on_player_died)
	Events.enemy_alerted.connect(_on_enemy_alerted)
	Events.alarm_raised.connect(_on_alarm_raised)
	call_deferred("_bake_navmesh")


# ---------------------------------------------------------------- ambiente
func _build_environment() -> void:
	environment = Environment.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.4
	environment.glow_strength = 1.0
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.fog_enabled = true
	environment.fog_density = 0.02
	environment.fog_sky_affect = 0.55
	environment.fog_aerial_perspective = 0.2
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.85
	environment.adjustment_contrast = 1.06
	if Settings.get_value("volumetric_fog", false):
		environment.volumetric_fog_enabled = true
		environment.volumetric_fog_density = 0.015
		environment.volumetric_fog_length = 60.0
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.name = "SolLua"
	sun.shadow_enabled = true
	var q := int(Settings.get_value("quality", 2))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0 if q >= 2 else 45.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	add_child(sun)


func _build_terrain() -> void:
	_terrain_mesh = terrain.build_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Terreno"
	mi.mesh = _terrain_mesh
	mi.material_override = Mat.terrain()
	add_child(mi)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = terrain.build_shape()
	sb.add_child(cs)
	add_child(sb)


func height_at(x: float, z: float) -> float:
	return terrain.height_at(x, z) if terrain else 0.0


# ---------------------------------------------------------------- cenário
func _build_props() -> void:
	var b := builder
	var start: Array = data["jogador_inicio"]["pos"]
	var ditch: Dictionary = data["vala_comum"]
	var weapon: Array = data["corpo_com_arma"]["pos"]
	b.build_ditch(ditch, Vector2(float(weapon[0]), float(weapon[1])))
	var m: Dictionary = data["marcos"]
	b.build_mother_tree(Vector2(float(m["arvore_mae"][0]), float(m["arvore_mae"][1])))
	b.build_watchtower(Vector2(float(m["torre_queimada"][0]), float(m["torre_queimada"][1])))
	b.build_bridge(Vector2(float(m["ponte_caida"][0]), float(m["ponte_caida"][1])))
	b.build_camp(data["acampamento"])
	for c in data.get("clareiras", []):
		if c["id"] == "clareira_fogueira":
			b.campfire(Vector2(float(c["pos"][0]), float(c["pos"][1])))
	for sc in data.get("cenas", []):
		var p := Vector2(float(sc["pos"][0]), float(sc["pos"][1]))
		var yaw := float(sc.get("yaw", 0.0))
		match String(sc["tipo"]):
			"carroca_tombada":
				b.build_cart(p, yaw, true)
				# Pedras dos dois lados: só dá para passar agachado por baixo da carroça.
				b.big_rock(p.x - 4.6, p.y, Vector3(2.0, 2.6, 3.2), 11)
				b.big_rock(p.x + 4.0, p.y + 0.4, Vector3(2.2, 2.8, 3.0), 12)
				b.big_rock(p.x - 8.0, p.y - 1.0, Vector3(2.6, 3.4, 2.6), 13)
				b.big_rock(p.x + 7.6, p.y + 1.5, Vector3(2.6, 3.0, 2.8), 14)
			"carroca":
				b.build_cart(p, yaw)
			"carroca_familia":
				b.build_cart(p, yaw, false, true)
			"cabana_lenhador":
				b.build_cabin(p, yaw)
			"barricada_garras":
				b.build_barricade(p, yaw)
			"goblin_boneco":
				b.build_goblin_doll(p, yaw)
	# Rocha alta do arqueiro vigia
	b.big_rock(-42.0, -24.0, Vector3(2.6, 3.6, 2.6), 21, 0.05)
	var slab := MeshKit.new()
	slab.box(Transform3D(), Vector3(2.4, 0.3, 2.4), Color("4A4850"))
	var top := Vector3(-42.0, height_at(-42, -24) + 3.25, -24.0)
	b.add_static(slab, Transform3D(Basis(), top))
	b.collider_box(Transform3D(Basis(), top), Vector3(2.4, 0.3, 2.4), false)
	b.build_trees(Vector2(float(start[0]), float(start[1])))
	b.build_rocks(150)
	b.build_grass(3800, [[Vector2(-6, -30), 7.0], [Vector2(22, -32), 6.0], [Vector2(-8, 50), 5.5], [Vector2(18, 20), 5.0], [Vector2(-28, -46), 6.0]])
	b.build_boundary()
	b.build_water()
	for l in b.point_lights:
		if l.has_meta("flicker"):
			_flicker.append(l)


func _build_lanterns() -> void:
	for l in data.get("lanternas", []):
		var lan := VigilLantern.new()
		lan.lantern_id = String(l["id"])
		lan.display_name = String(l["nome"])
		var p := Vector2(float(l["pos"][0]), float(l["pos"][1]))
		lan.lit = Game.pdata.lit_lanterns.has(lan.lantern_id)
		add_child(lan)
		lan.global_position = Vector3(p.x, height_at(p.x, p.y) - 0.05, p.y)
		# A frente (lado do reaparecimento) aponta para a estrada.
		var best := Vector2.ZERO
		var best_d := 1e9
		for rp in terrain.road:
			var d := (rp as Vector2).distance_to(p)
			if d < best_d:
				best_d = d
				best = rp
		var to_road := best - p
		lan.rotation.y = atan2(to_road.x, to_road.y)
		lanterns[lan.lantern_id] = lan
		builder.occupy(p.x, p.y, 3.0)
		builder.point_lights.append(lan.light)


func _build_notes() -> void:
	for n in data.get("notas", []):
		var p: Array = n["pos"]
		var node := WorldObjects.make_note(n, height_at(float(p[0]), float(p[1])))
		add_child(node)


func _build_weapon_pickup() -> void:
	var w: Array = data["corpo_com_arma"]["pos"]
	var pos := Vector3(float(w[0]), height_at(float(w[0]), float(w[1])), float(w[1]))
	weapon_pickup = Node3D.new()
	add_child(weapon_pickup)
	weapon_pickup.global_position = pos
	var kit := MeshKit.new()
	kit.box(Transform3D(Basis.from_euler(Vector3(0, 0.6, PI / 2)), Vector3(-0.3, 0.06, -0.5)), Vector3(0.06, 0.9, 0.015), Color("8C8A86"), 0.0, 0.3)
	kit.box(Transform3D(Basis.from_euler(Vector3(0, 0.6, PI / 2)), Vector3(0.12, 0.06, -0.22)), Vector3(0.04, 0.17, 0.04), Color("4E4A46"))
	kit.box(Transform3D(Basis.from_euler(Vector3(-1.3, 0.3, 0)), Vector3(0.5, 0.25, 0.3)), Vector3(0.52, 0.64, 0.04), Color("6B4A2E"))
	var mi := Mat.instance(kit.build(), Mat.prop_outlined(), true)
	weapon_pickup.add_child(mi)
	var it := Interactable.new("ACT_PICK_WEAPON", 0.7)
	it.position = Vector3(0, 0.4, 0)
	it.radius = 2.6
	it.one_shot = true
	it.callback = func(p):
		Game.pdata.has_weapon = true
		p.refresh_equipment()
		p.vm.pose("inspect", 0.5)
		p.vm.pose(p.vm._offhand_idle(), 0.6, false)
		Audio.play("weapon_pickup", -2.0)
		Game.set_objective("OBJ_LANTERN")
		weapon_pickup.queue_free()
		weapon_pickup = null
	weapon_pickup.add_child(it)


## Irmão Osvin ao longe, com uma tocha, indo embora (Apêndice B, passo 3).
func _start_osvin() -> void:
	var o: Dictionary = data["osvin"]
	osvin = Node3D.new()
	add_child(osvin)
	var kit := MeshKit.new()
	kit.cylinder(Transform3D(Basis(), Vector3(0, 0.75, 0)), 0.42, 0.22, 1.5, 8, Color("3A3430"))
	kit.sphere(Transform3D(Basis(), Vector3(0, 1.62, 0)), 0.17, 5, 8, Color("2E2824"))
	kit.limb(Vector3(0.25, 1.2, -0.1), Vector3(0.35, 1.9, -0.2), 0.03, 0.03, 4, Color("4A3322"))
	osvin.add_child(Mat.instance(kit.build(), Mat.character(), true))
	var f := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.45)
	q.center_offset = Vector3(0, 0.22, 0)
	f.mesh = q
	f.material_override = Mat.flame(3.3)
	f.position = Vector3(0.35, 1.92, -0.2)
	osvin.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Mat.TORCH
	l.light_energy = 1.4
	l.omni_range = 7.0
	l.position = Vector3(0.35, 2.1, -0.2)
	osvin.add_child(l)
	_osvin_t = 0.0
	osvin.set_meta("from", Vector2(float(o["de"][0]), float(o["de"][1])))
	osvin.set_meta("to", Vector2(float(o["para"][0]), float(o["para"][1])))
	osvin.set_meta("dur", float(o["duracao_s"]))


# ---------------------------------------------------------------- jogador
func _spawn_player(new_game: bool) -> void:
	player = Player.new()
	player.name = "Jogador"
	add_child(player)
	Game.player = player
	var pos: Vector3
	var yaw := 0.0
	if not new_game and Game.pdata.last_lantern != "" and lanterns.has(Game.pdata.last_lantern):
		var lan: VigilLantern = lanterns[Game.pdata.last_lantern]
		pos = lan.respawn_point()
		yaw = lan.respawn_yaw()
	else:
		var s: Array = data["jogador_inicio"]["pos"]
		pos = Vector3(float(s[0]), height_at(float(s[0]), float(s[1])) + 0.1, float(s[1]))
		yaw = float(data["jogador_inicio"].get("yaw", 0.0))
	player.respawn_at(pos, yaw)
	if not new_game:
		player.invuln_t = 1.5


func respawn_point() -> Array:
	if Game.pdata.last_lantern != "" and lanterns.has(Game.pdata.last_lantern):
		var lan: VigilLantern = lanterns[Game.pdata.last_lantern]
		return [lan.respawn_point(), lan.respawn_yaw()]
	var s: Array = data["jogador_inicio"]["pos"]
	return [Vector3(float(s[0]), height_at(float(s[0]), float(s[1])) + 0.1, float(s[1])), 0.0]


# ---------------------------------------------------------------- inimigos
func _spawn_enemies() -> void:
	for enc in data.get("encontros", []):
		for sp in enc.get("inimigos", []):
			var rec := {"enc": enc, "spawn": sp, "node": null}
			spawns.append(rec)
			_spawn_record(rec)


func _spawn_record(rec: Dictionary) -> void:
	var sp: Dictionary = rec["spawn"]
	var enc: Dictionary = rec["enc"]
	var uid := String(sp.get("elite_id", ""))
	if uid != "" and Game.pdata.dead_uniques.has(uid):
		return
	var e := make_enemy(String(sp["tipo"]))
	if e == null:
		return
	e.setup(String(sp["tipo"]), int(sp.get("nivel", 0)), sp)
	e.group_id = String(enc["id"])
	e.is_camp = bool(enc.get("acampamento", false))
	var p := Vector2(float(sp["pos"][0]), float(sp["pos"][1]))
	var y := height_at(p.x, p.y) + float(sp.get("altura", 0.0)) + 0.05
	if e is OgreChained:
		var po: Array = data["acampamento"]["poste_ogro"]
		(e as OgreChained).pole_pos = Vector3(float(po[0]), height_at(float(po[0]), float(po[1])), float(po[1]))
	e.position = Vector3(p.x, y, p.y)
	e.rotation.y = deg_to_rad(float(sp.get("yaw", 0.0)))
	add_child(e)
	rec["node"] = e


func make_enemy(type_id: String) -> Enemy:
	match type_id:
		"goblin_raider":
			return GoblinRaider.new()
		"goblin_archer":
			return GoblinArcher.new()
		"ogre_chained":
			return OgreChained.new()
	push_warning("Tipo de inimigo desconhecido: %s" % type_id)
	return null


## Descanso ou morte: inimigos comuns reaparecem; os feridos voltam com vida cheia.
func respawn_enemies() -> void:
	camp_alarm_rung = false
	camp_ringer = null
	for rec in spawns:
		var n = rec["node"]
		if n != null and is_instance_valid(n) and n.is_alive():
			n.reset_to_home()
			if n is OgreChained and not (n as OgreChained).chained:
				var o := n as OgreChained
				o.chained = true
			continue
		if n != null and is_instance_valid(n):
			n.queue_free()
		rec["node"] = null
		_spawn_record(rec)


func debug_spawn(type_id: String, lvl: int) -> void:
	var e := make_enemy(type_id)
	if e == null:
		return
	var sp := {"atividade": "ocioso"}
	e.setup(type_id, lvl, sp)
	e.group_id = "debug"
	var p := player.global_position + player.forward_flat() * 8.0
	e.position = Vector3(p.x, height_at(p.x, p.z) + 0.2, p.z)
	if e is OgreChained:
		(e as OgreChained).pole_pos = e.position
		(e as OgreChained).chained = false
	add_child(e)
	e.rotation.y = player.rotation.y + PI
	e.call_deferred("become_alert", player.global_position, false)


func _on_enemy_alerted(e: Node) -> void:
	if e.get("is_camp") and not camp_alarm_rung and (camp_ringer == null or not is_instance_valid(camp_ringer)):
		_assign_ringer(null)


func _assign_ringer(exclude: Node) -> void:
	var gong: Array = data["acampamento"]["gongo"]
	var gp := Vector3(float(gong[0]), height_at(float(gong[0]), float(gong[1])), float(gong[1]))
	var best: Node = null
	var best_d := 1e9
	for rec in spawns:
		var n = rec["node"]
		if n == null or not is_instance_valid(n) or n == exclude or not n.is_alive():
			continue
		if not (n is GoblinRaider) or not n.is_camp:
			continue
		var d: float = n.global_position.distance_to(gp)
		if d < best_d:
			best_d = d
			best = n
	if best:
		camp_ringer = best
		(best as GoblinRaider).assign_alarm(gp)


func on_alarm_ringer_died(e: Node) -> void:
	camp_ringer = null
	if not camp_alarm_rung and randf() < 0.5:
		_assign_ringer(e)


func _on_alarm_raised(_camp: String, _pos: Vector3) -> void:
	if not camp_alarm_rung:
		camp_alarm_rung = true
		Events.notify.emit(tr("NOTIFY_ALARM"), Mat.BLOOD.lightened(0.35))


# ---------------------------------------------------------------- navegação
func _bake_navmesh() -> void:
	nav_region = NavigationRegion3D.new()
	add_child(nav_region)
	var src := NavigationMeshSourceGeometryData3D.new()
	src.add_faces(terrain.nav_faces(), Transform3D.IDENTITY)
	src.add_faces(builder.nav_kit.faces(), Transform3D.IDENTITY)
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5
	nm.agent_height = 1.5
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 42.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.filter_baking_aabb = AABB(Vector3(-96, -20, -96), Vector3(192, 70, 192))
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func():
		if is_instance_valid(nav_region):
			nav_region.navigation_mesh = nm
			nav_ready = true)


# ---------------------------------------------------------------- partículas e som
func _build_particles() -> void:
	_ash = _make_particles(380, Vector3(22, 7, 22), 10.0, Color(0.78, 0.76, 0.74, 0.75), 0.045, Vector3(0.2, -0.12, 0.05), 0.15)
	_leaves = _make_particles(110, Vector3(24, 5, 24), 8.0, Color(0.42, 0.32, 0.2, 1.0), 0.13, Vector3(0.6, -0.9, 0.2), 0.6)


func _make_particles(amount: int, extents: Vector3, life: float, color: Color, size: float, vel: Vector3, rand_v: float) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = amount
	gp.lifetime = life
	gp.preprocess = life
	gp.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = vel.normalized() if vel.length() > 0.0 else Vector3.DOWN
	pm.spread = 40.0
	pm.initial_velocity_min = vel.length() * 0.5
	pm.initial_velocity_max = vel.length() * 1.2 + rand_v
	pm.gravity = Vector3(0, -0.05, 0)
	pm.angular_velocity_min = -90.0
	pm.angular_velocity_max = 90.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 4.0
	pm.color = color
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := Mat.particle(color)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	gp.draw_pass_1 = q
	gp.visibility_aabb = AABB(-extents * 1.5 - Vector3(0, 10, 0), extents * 3.0 + Vector3(0, 20, 0))
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gp)
	return gp


func _build_ambience() -> void:
	_wind = Audio.play_loop_2d("wind_loop", -10.0, "Ambience")
	Audio.set_music_state("explore")


# ---------------------------------------------------------------- consultas
func nearby_lights(pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for l in builder.point_lights:
		if is_instance_valid(l) and l.is_visible_in_tree() and l.global_position.distance_to(pos) < radius:
			out.append(l)
	return out


func is_lit(pos: Vector3) -> bool:
	for z in builder.light_zones:
		if (z[0] as Vector3).distance_to(pos) < float(z[1]):
			return true
	for id in lanterns.keys():
		var lan: VigilLantern = lanterns[id]
		if lan.lit and lan.global_position.distance_to(pos) < 11.0:
			return true
	return false


func fog_is_dense() -> bool:
	return environment.fog_density >= 0.02 * DayNight.fog_mult() - 0.00001


func in_vegetation(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for z in builder.veg_zones:
		if p.distance_to(z[0]) < float(z[1]):
			return true
	return false


func near_campfire(pos: Vector3, radius: float) -> bool:
	for c in builder.campfires:
		if (c as Vector3).distance_to(pos) < radius:
			return true
	return false


func teleport_target(name: String):
	var targets := {
		"inicio": Vector2(1, 84), "lanterna_estrada": Vector2(6, 41), "fogueira": Vector2(6, 34), "ponte": Vector2(-8, 9),
		"torre": Vector2(34, -12), "acampamento": Vector2(2, -28), "ogro": Vector2(8, -50), "arvore_mae": Vector2(-24, -66),
		"lanterna_arvore_mae": Vector2(-18, -57), "cabana": Vector2(-34, 26),
	}
	if not targets.has(name):
		return null
	var p: Vector2 = targets[name]
	return Vector3(p.x, height_at(p.x, p.y) + 0.3, p.y)


## Posição do objetivo atual, para o marcador da bússola.
func objective_target():
	match Game.pdata.objective:
		"OBJ_WAKE":
			return Vector3(2, 0, 85)
		"OBJ_WEAPON":
			var w: Array = data["corpo_com_arma"]["pos"]
			return Vector3(float(w[0]), 0, float(w[1]))
		"OBJ_LANTERN":
			var l: Array = data["lanternas"][0]["pos"]
			return Vector3(float(l[0]), 0, float(l[1]))
		"OBJ_CAMP":
			var c: Array = data["acampamento"]["centro"]
			return Vector3(float(c[0]), 0, float(c[1]))
		"OBJ_OGRE":
			for rec in spawns:
				var n = rec["node"]
				if n is OgreChained and is_instance_valid(n) and n.is_alive():
					return n.global_position
			var c2: Array = data["acampamento"]["poste_ogro"]
			return Vector3(float(c2[0]), 0, float(c2[1]))
		"OBJ_MOTHER_TREE":
			var m: Array = data["marcos"]["arvore_mae"]
			return Vector3(float(m[0]), 0, float(m[1]))
	return null


# ---------------------------------------------------------------- morte e descanso
func _on_player_died() -> void:
	Game.pdata.deaths += 1
	var loss_frac := Balance.diff("perda_xp", 0.25)
	var stats := Game.pdata.stats
	var loss := int(floor(stats.xp * loss_frac))
	if echo_node and is_instance_valid(echo_node):
		echo_node.queue_free()
		echo_node = null
		Events.notify.emit(tr("ECHO_LOST"), Mat.TEXT2)
	Game.pdata.echo = {}
	if loss > 0:
		stats.xp -= loss
		var pos := player.global_position
		Game.pdata.echo = {"pos": [pos.x, pos.y, pos.z], "xp": loss}
		_restore_echo()
	Events.stats_changed.emit()


func _restore_echo() -> void:
	if Game.pdata.echo.is_empty():
		return
	var p: Array = Game.pdata.echo["pos"]
	var pos := Vector3(float(p[0]), height_at(float(p[0]), float(p[2])), float(p[2]))
	echo_node = WorldObjects.make_echo(pos, int(Game.pdata.echo["xp"]))
	add_child(echo_node)


## "Voltar à Lanterna" (5.10).
func respawn_player() -> void:
	respawn_enemies()
	var rp := respawn_point()
	Game.pdata.flask_charges = Game.pdata.flask_max
	player.respawn_at(rp[0], rp[1])
	Audio.set_music_state("explore")


## Descansar na Lanterna (3.7): restaura tudo, reabastece o Frasco, inimigos voltam, salva.
func rest_at(lantern_id: String) -> void:
	Game.pdata.last_lantern = lantern_id
	Game.pdata.flask_charges = Game.pdata.flask_max
	player.full_restore()
	player.fury = 0.0
	respawn_enemies()
	SaveSystem.save_game()
	Events.lantern_rested.emit(lanterns.get(lantern_id))
	Events.notify.emit(tr("LANTERN_RESTED"), Color("F2D08A"))
	Events.notify.emit(tr("MENU_SAVED"), Mat.TEXT2)


func travel_to(lantern_id: String) -> bool:
	if AIDirector.player_in_combat():
		Events.notify.emit(tr("LANTERN_TRAVEL_BLOCKED"), Mat.TEXT2)
		return false
	if not lanterns.has(lantern_id) or not lanterns[lantern_id].lit:
		return false
	var lan: VigilLantern = lanterns[lantern_id]
	Game.pdata.last_lantern = lantern_id
	player.teleport(lan.respawn_point())
	player._yaw = deg_to_rad(lan.respawn_yaw())
	Events.screen_flash.emit(Color.BLACK, 1.2)
	return true


# ---------------------------------------------------------------- ciclo
func _process(delta: float) -> void:
	_time += delta
	if player == null:
		return
	var pp := player.global_position
	if _ash:
		_ash.global_position = pp + Vector3.UP * 2.0
		_leaves.global_position = pp + Vector3.UP * 7.0
	for l in _flicker:
		if is_instance_valid(l):
			var f: float = l.get_meta("flicker")
			l.light_energy = 1.9 * (1.0 + sin(_time * 4.0 * TAU) * f * 0.6 + sin(_time * 13.7) * f * 0.4)
	# Eco de Brasa: tocar devolve o XP.
	if echo_node and is_instance_valid(echo_node) and not player.dead:
		if echo_node.global_position.distance_to(pp) < 1.4:
			var xp := int(echo_node.get_meta("xp"))
			Game.pdata.echo = {}
			echo_node.queue_free()
			echo_node = null
			Game.give_xp(xp, "eco")
			Events.notify.emit(tr("ECHO_RECOVERED") % xp, Color("F2B544"))
			Audio.play("echo_recover", 0.0, 0.0)
	# Locais descobertos (+50 XP)
	for loc in _locations:
		var key := String(loc[0])
		if Game.pdata.locations_found.has(key):
			continue
		if Vector2(pp.x, pp.z).distance_to(loc[1]) < float(loc[2]):
			Game.pdata.locations_found.append(key)
			Events.notify.emit(tr("NOTIFY_LOCATION") % tr(key), Mat.TEXT)
			Game.give_xp(int(Balance.num("xp.local_descoberto", 50)), "local")
	_update_osvin(delta)
	_update_music()
	_crow_t -= delta
	if _crow_t <= 0.0:
		_crow_t = randf_range(12.0, 30.0)
		var a := randf() * TAU
		Audio.play_3d("crow", pp + Vector3(cos(a) * 25.0, 12.0, sin(a) * 25.0), -6.0, 80.0, 0.1, 15.0, "Ambience")


func _update_osvin(delta: float) -> void:
	if _osvin_t < 0.0 or osvin == null:
		return
	_osvin_t += delta
	var dur: float = osvin.get_meta("dur")
	var k := clampf(_osvin_t / dur, 0.0, 1.0)
	var a: Vector2 = osvin.get_meta("from")
	var b: Vector2 = osvin.get_meta("to")
	var p := a.lerp(b, k)
	osvin.global_position = Vector3(p.x, height_at(p.x, p.y), p.y)
	osvin.rotation.y = atan2(-(b - a).x, -(b - a).y)
	if k >= 1.0:
		osvin.queue_free()
		osvin = null
		_osvin_t = -1.0


func _update_music() -> void:
	if player.dead:
		return
	var state := "explore"
	if AIDirector.player_in_combat():
		state = "combat"
	else:
		for e in AIDirector.enemies:
			if is_instance_valid(e) and e.is_alive() and e.state == Enemy.S.SUSPICIOUS and e.global_position.distance_to(player.global_position) < 35.0:
				state = "tension"
				break
		if state == "explore":
			for id in lanterns.keys():
				var lan: VigilLantern = lanterns[id]
				if lan.lit and lan.global_position.distance_to(player.global_position) < 9.0:
					state = "lantern"
					break
	Audio.set_music_state(state)
