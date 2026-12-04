## Região do mundo (seção 3): monta terreno, céu, água, vilarejo, Lanternas, saídas, NPCs, notas,
## segredos, baús, recursos, destrutíveis, quebra-cabeças, acampamentos, cenário espalhado,
## navegação e inimigos (encontros, acampamentos, patrulhas nas estradas e grupos que surgem longe
## da vista do jogador). A borda é uma cordilheira com uma barreira invisível na encosta.
## Também responde consultas (altura, alvos de missão, luz de Lanterna) e cuida de regras locais
## (Mácula da Fenda, queda no vazio, lava, descoberta de locais, arena do chefe).
class_name Region
extends Node3D

var id := ""
var data: Dictionary
var terrain: Terrain
var sky: SkySystem
var view: PixelView
var props: Node3D
var stuff: Node3D
var enemies_root: Node3D
var lanterns := {}
var lantern_lights := {}
var npcs := {}
var exits: Array = []
var gates := {}
var bridges := {}
var destroyables: Array = []
var interactables: Array = []
var boss_node: Node = null
var nav := AStarGrid2D.new()
var blockers: Array = []
var rng := RandomNumberGenerator.new()
var level_min := 1
var level_max := 3
var last_safe := Vector3.ZERO
var spots := {}
var _tick := 0.0
var _bells_progress: Array = []
var ember_echo: Node3D
var indoor := false
var water_mesh: MeshInstance3D
var camps := {}                  # id -> {pos: Vector3, r: float, def: Dictionary}
var scatter_nodes: Array = []    # blocos de MultiMesh do cenário (alcance de visão)
var _nav_off := -127.0
var _nav_cells := 128
var _dir_t := 0.0


func is_indoor() -> bool:
	return indoor


func height_at(x: float, z: float) -> float:
	return terrain.height_at(x, z) if terrain else 0.0


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


## Posição guardada por uma versão com outro relevo (save antigo): nunca começa enterrada.
func above_ground(p: Vector3) -> Vector3:
	var gy := height_at(p.x, p.z)
	if p.y < gy - 0.5:
		p.y = gy + 0.3
	return p


func v2(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func gpos(a: Variant) -> Vector3:
	return ground(float(a[0]), float(a[1]))


# =============================================================== construção
func build(rid: String, pv: PixelView) -> void:
	id = rid
	name = "Region_" + rid
	data = DB.regions.get(rid, {})
	view = pv
	indoor = data.get("indoor", false)
	rng.seed = int(data.get("seed", 1)) * 7 + int(Game.w().get("day", 1))
	var lv: Array = data.get("level", [1, 3])
	level_min = int(lv[0])
	level_max = int(lv[1])
	props = Node3D.new()
	props.name = "Props"
	add_child(props)
	stuff = Node3D.new()
	stuff.name = "Stuff"
	add_child(stuff)
	enemies_root = Node3D.new()
	enemies_root.name = "Enemies"
	add_child(enemies_root)
	terrain = Terrain.new()
	terrain.name = "Terrain"
	terrain.build(data)
	add_child(terrain)
	_build_border()
	await get_tree().process_frame
	sky = SkySystem.new()
	sky.name = "Sky"
	add_child(sky)
	sky.setup(data, pv)
	_build_water()
	if data.has("village"):
		_build_village(data["village"])
	_build_structures()
	await get_tree().process_frame
	_build_lanterns()
	_build_exits()
	_build_points()
	_build_camps()
	_build_npcs()
	await get_tree().process_frame
	_build_scatter()
	await get_tree().process_frame
	_build_nav()
	_spawn_enemies()
	_build_ember_echo()
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.settings_changed.connect(_apply_view_range)
	await get_tree().process_frame


func _block(p: Vector2, r: float) -> void:
	blockers.append([p, r])


func _free_at(p: Vector2, r: float) -> bool:
	for b in blockers:
		if p.distance_to(b[0]) < float(b[1]) + r:
			return false
	if terrain.road_dist(p) < 3.5 + r:
		return false
	if terrain.is_hole(p.x, p.y):
		return false
	if terrain.height_at(p.x, p.y) < terrain.water_level + 0.2:
		return false
	var ph := terrain.play_half()
	return absf(p.x) < ph and absf(p.y) < ph


## Quanto a área de jogo cresceu em relação ao mapa antigo de 256 m (para manter a densidade).
func _area_scale() -> float:
	return pow((terrain.play_half() - 2.0) / 115.0, 2.0)


# =============================================================== borda
## Barreira invisível dentro da encosta da cordilheira: ninguém passa para além do mapa.
func _build_border() -> void:
	var b := terrain.barrier_half()
	var length := terrain.half * 2.0 + 8.0
	for i in range(4):
		var along_x := i < 2
		var sgn := -1.0 if i % 2 == 0 else 1.0
		var sb := StaticBody3D.new()
		sb.name = "Border%d" % i
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.set_meta("surface", "border")
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length, 400.0, 2.0) if along_x else Vector3(2.0, 400.0, length)
		cs.shape = box
		sb.add_child(cs)
		sb.position = Vector3(0, 0, sgn * (b + 1.0)) if along_x else Vector3(sgn * (b + 1.0), 0, 0)
		add_child(sb)


## A cordilheira da borda não se escala: o jogador não se agarra em beiradas nela.
func climb_blocked(p: Vector3) -> bool:
	return terrain != null and terrain.mountain_t(p.x, p.z) > 0.0


func _build_water() -> void:
	var ter: Dictionary = data.get("terrain", {})
	if terrain.water_level > -50.0:
		water_mesh = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(terrain.half * 2.0, terrain.half * 2.0)
		pm.subdivide_width = 48
		pm.subdivide_depth = 48
		water_mesh.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = Shaders.shader("water")
		var fogc := Color(str(data.get("env", {}).get("fog_color", "#5F6E5E")))
		m.set_shader_parameter("deep", fogc.darkened(0.6))
		m.set_shader_parameter("shallow", fogc.darkened(0.35))
		water_mesh.material_override = m
		water_mesh.position.y = terrain.water_level
		water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water_mesh)
	if ter.has("lava"):
		var pts: Array = terrain.lava
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var mi := MeshInstance3D.new()
			var bm := PlaneMesh.new()
			bm.size = Vector2(terrain.lava_w * 1.6, a.distance_to(b) + 2.0)
			mi.mesh = bm
			var m2 := ShaderMaterial.new()
			m2.shader = Shaders.shader("water")
			m2.set_shader_parameter("deep", Color("#5A1A08"))
			m2.set_shader_parameter("shallow", Color("#C04010"))
			m2.set_shader_parameter("glow", Color("#E06020"))
			m2.set_shader_parameter("speed", 0.3)
			mi.material_override = m2
			var mid := (a + b) * 0.5
			mi.position = Vector3(mid.x, height_at(mid.x, mid.y) + 0.6, mid.y)
			mi.rotation.y = -atan2(b.y - a.y, b.x - a.x) + PI * 0.5
			add_child(mi)
			var lt := OmniLight3D.new()
			lt.light_color = Color("#E06020")
			lt.omni_range = 9.0
			lt.light_energy = 1.2
			lt.position = mi.position + Vector3(0, 1.5, 0)
			add_child(lt)
	if ter.get("islands", false):
		var mi := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(terrain.half * 2.0 + 300.0, terrain.half * 2.0 + 300.0)
		mi.mesh = pm2
		mi.material_override = Shaders.glow_mat(Color("#1A0A22"))
		mi.position.y = -45.0
		add_child(mi)


func _build_village(v: Dictionary) -> void:
	var c := Vector2.ZERO
	var r := float(v.get("palisade_r", 40))
	Buildings.palisade(props, terrain, c, r, v.get("gates", []))
	_block(c, 4.0)
	for g in v.get("gates", []):
		var gp := v2(g)
		var gnode := Buildings.gate(props, ground(gp.x, gp.y), atan2(gp.x, gp.y))
		gates["village_%d_%d" % [int(gp.x), int(gp.y)]] = gnode
		if gp.y > 0.0 and absf(gp.x) < 1.0:
			gates["gate_open"] = gnode
		else:
			Buildings.set_gate_open(gnode, true)
	for b in v.get("buildings", []):
		var p := v2(b["pos"])
		var sz := v2(b["size"])
		var rot := float(b.get("rot", 0.0))
		var k := str(b.get("kind", "hut"))
		match k:
			"tent":
				Buildings.tent(props, ground(p.x, p.y), rot, rng.randi() % 2)
			"forge", "market":
				Buildings.shelter(props, ground(p.x, p.y), sz, rot)
			"chapel":
				Buildings.house(props, ground(p.x, p.y), sz, rot, "brick", "thatch", 4.5)
				Buildings.static_prop(props, "cross", ground(p.x, p.y) + Vector3(0, 6.2, 0), rot, 1.0)
			"tavern", "barracks":
				Buildings.house(props, ground(p.x, p.y), sz, rot, "planks", "thatch", 3.6)
			"tower":
				Buildings.house(props, ground(p.x, p.y), sz, rot, "logs", "planks", 7.0)
			_:
				Buildings.house(props, ground(p.x, p.y), sz, rot, "logs" if rng.randf() < 0.6 else "plaster", "thatch")
		_block(p, max(sz.x, sz.y) * 0.7)
	for k in v.get("spots", {}).keys():
		spots[k] = gpos(v["spots"][k])
	# estações de criação e baú pessoal
	var station_props := {"forge": ["anvil", "forge"], "alchemy": ["alchemy_table", "alchemy_table"], "tailor": ["tailor_bench", "tailor"], "chapel": ["altar", "altar"], "tavern": ["campfire", "campfire"]}
	for sk in station_props.keys():
		if spots.has(sk):
			var sp: Vector3 = spots[sk] + Vector3(1.6, 0, 1.2)
			var it := Interactable.make("station", str(station_props[sk][1]), T.t("prompt.station." + str(station_props[sk][1])), {}, 0.9, 1.2)
			it.position = ground(sp.x, sp.z)
			it.set_visual(Models.prop_mesh(str(station_props[sk][0])))
			if sk == "forge":
				Buildings.static_prop(props, "forge_hearth", spots[sk] + Vector3(-1.5, 0, 2.0), 0.0, 1.0, 1.0, 1.2)
				_fire_light(spots[sk] + Vector3(-1.5, 1.2, 2.0), Color("#E06020"), 7.0)
			if sk == "tavern":
				_fire_light(sp + Vector3(0, 0.6, 0), Color("#FF9030"), 8.0)
			_add_it(it)
	if spots.has("chest"):
		var st := Interactable.make("stash", "stash", T.t("prompt.stash"), {}, 0.7, 0.8)
		st.position = spots["chest"]
		st.set_visual(Models.prop_mesh("chest_iron"))
		_add_it(st)
	if spots.has("market"):
		for i in range(4):
			Buildings.static_prop(props, "barrel" if i % 2 == 0 else "crate", spots["market"] + Vector3(-2 + i * 1.3, 0, 2.2), rng.randf() * TAU, 1.0, 0.5, 1.0)


func _fire_light(p: Vector3, c: Color, r: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.light_color = c
	lt.omni_range = r
	lt.light_energy = 1.4
	lt.shadow_enabled = false
	lt.position = p
	add_child(lt)
	return lt


func _build_structures() -> void:
	for b in data.get("bridges", []):
		var p := v2(b["pos"])
		var broken: bool = b.get("broken", false) and not Game.flag(str(b.get("fix_flag", "")))
		var node := Buildings.bridge(props, terrain, p, float(b.get("rot", 0.0)), float(b.get("length", 12)), broken)
		bridges[str(b["id"])] = node
		if b.get("broken", false) and broken:
			var it := Interactable.make("quest", str(b["id"]), T.t("prompt.fix_bridge"), {"bridge": b}, 1.2, 1.0)
			it.position = ground(p.x, p.y + float(b.get("length", 12)) * 0.5 + 1.0)
			_add_it(it)
	for wd in data.get("walls", []):
		var a := v2(wd["from"])
		var b2 := v2(wd["to"])
		var gate_p: Variant = v2(wd["gate"]) if wd.has("gate") else null
		Buildings.wall(props, terrain, a, b2, float(wd.get("height", 8)), gate_p)
		if gate_p != null:
			var gn := Buildings.gate(props, ground(gate_p.x, gate_p.y), 0.0, 9.0, 7.0)
			gates[str(wd.get("gate_flag", "wall_gate"))] = gn
			Buildings.set_gate_open(gn, Game.flag(str(wd.get("gate_flag", ""))))
	for g in data.get("gates", []):
		var p2 := v2(g["pos"])
		var it2 := Interactable.make("quest", str(g["id"]), T.t("prompt.elevator") if g.get("kind", "") == "elevator" else T.t("prompt.gate"), {"gate": g}, 1.6, 1.0)
		it2.position = ground(p2.x, p2.y)
		it2.set_visual(Models.prop_mesh("elevator"), null, 1.0)
		_add_it(it2)
		gates[str(g.get("open_flag", g["id"]))] = it2
	if data.has("tutorial") and not QuestSys.is_done("q_awakening"):
		var tut: Dictionary = data["tutorial"]
		if not Game.w()["interacted"].has("tutorial_corpse"):
			var it3 := Interactable.make("quest", "tutorial_corpse", T.t("prompt.corpse_weapon"), {}, 0.9, 0.6)
			it3.position = gpos(tut["corpse"])
			it3.set_visual(Models.prop_mesh("corpse"))
			_add_it(it3)
		Buildings.static_prop(props, "corpse", gpos(tut["goblin_eating"]), 1.2)
		Buildings.static_prop(props, "cart", gpos(tut["wagon"]), 0.7, 1.0, 1.4, 1.2, 1)
	if data.has("tutorial"):
		var ch: Variant = data["tutorial"].get("chest")
		if ch != null:
			_make_chest("tut_chest", gpos(ch), "wood")
	if data.has("field_bench"):
		var fb := Interactable.make("station", "field_bench", T.t("prompt.station.field_bench"), {}, 0.9, 1.0)
		fb.position = gpos(data["field_bench"])
		fb.set_visual(Models.prop_mesh("field_bench"))
		_add_it(fb)
		_fire_light(fb.position + Vector3(0, 1, 0), Color("#FF9030"), 6.0)
	# arena do chefe: anel de pedras
	if data.has("boss"):
		var bd: Dictionary = data["boss"]
		var c := v2(bd["arena"])
		var r := float(bd["r"])
		for i in range(14):
			var a2 := TAU * i / 14.0
			var p3 := c + Vector2(cos(a2), sin(a2)) * (r + 1.5)
			Buildings.static_prop(props, "rock_big", ground(p3.x, p3.y) - Vector3(0, 0.3, 0), rng.randf() * TAU, rng.randf_range(0.8, 1.4), 1.2, 2.0, i)
		_block(c, r)


func _add_it(it: Interactable) -> void:
	stuff.add_child(it)
	interactables.append(it)
	_block(Vector2(it.position.x, it.position.z), it.radius + 1.0)


func _build_lanterns() -> void:
	for l in data.get("lanterns", []):
		var lid := str(l["id"])
		var p := gpos(l["pos"])
		var lit: bool = Game.w()["lanterns_lit"].has(lid) or l.get("main", false)
		if l.get("main", false):
			Game.w()["lanterns_lit"][lid] = true
		var it := Interactable.make("lantern", lid, "", {"def": l}, 0.6, 2.2)
		it.position = p
		var mi := it.set_visual(Models.prop_mesh("lantern_post"))
		var glass := MeshInstance3D.new()
		glass.mesh = Models.prop_mesh("lantern_glass")
		glass.position = Vector3(0.31, 1.44, -0.06)
		glass.material_override = Shaders.glow_mat(Color("#FFD070") if lit else Color("#3A3430"), 0.03 if lit else 0.0)
		glass.name = "Glass"
		it.add_child(glass)
		var lt := OmniLight3D.new()
		lt.light_color = Color("#FFE0A0")
		lt.omni_range = 15.0
		lt.light_energy = 1.6
		lt.omni_attenuation = 1.2
		lt.position = Vector3(0.4, 1.6, 0)
		lt.visible = lit
		it.add_child(lt)
		lantern_lights[lid] = lt
		lanterns[lid] = it
		_update_lantern_label(lid)
		_add_it(it)
		_block(Vector2(p.x, p.z), 3.0)
		if mi:
			mi.scale = Vector3.ONE


func _update_lantern_label(lid: String) -> void:
	var it: Interactable = lanterns[lid]
	var l: Dictionary = it.data["def"]
	var lit: bool = Game.w()["lanterns_lit"].has(lid)
	it.label = T.t("prompt.lantern_rest", [str(l.get("name", ""))]) if lit else T.t("prompt.lantern_light", [str(l.get("name", ""))])


func light_lantern(lid: String) -> void:
	if not lanterns.has(lid):
		return
	Game.w()["lanterns_lit"][lid] = true
	Game.w()["last_lantern"] = lid
	Game.w()["last_lantern_region"] = id
	lantern_lights[lid].visible = true
	var glass: MeshInstance3D = lanterns[lid].get_node("Glass")
	glass.material_override = Shaders.glow_mat(Color("#FFD070"), 0.03)
	_update_lantern_label(lid)
	Game.gain_xp(DB.cfgf("xp.light_lantern", 100), "lantern")
	Audio.play("lantern_light")
	Audio.stinger("lantern")
	Events.lantern_lit.emit(lid)


func lantern_pos(lid: String) -> Variant:
	if lanterns.has(lid):
		return lanterns[lid].global_position
	return null


## Está dentro da luz de uma Lanterna acesa (raio 15 m)?
## Área segura (vila de Brumavale): sem combate, servos somem e supremas ficam bloqueadas.
func in_safe_zone(p: Vector3) -> bool:
	if not data.has("safe_zone"):
		return false
	return Vector2(p.x, p.z).distance_to(v2(data["safe_zone"]["center"])) < float(data["safe_zone"]["r"])


func in_lantern_light(p: Vector3, r: float = 15.0) -> bool:
	for lid in lanterns.keys():
		if Game.w()["lanterns_lit"].has(lid) and lanterns[lid].global_position.distance_to(p) < r:
			return true
	return false


func nearest_lantern(p: Vector3) -> String:
	var best := ""
	var bd := 1e9
	for lid in lanterns.keys():
		var d: float = lanterns[lid].global_position.distance_to(p)
		if d < bd:
			bd = d
			best = lid
	return best


func _build_exits() -> void:
	for e in data.get("exits", []):
		var p := gpos(e["pos"])
		var to := str(e["to"])
		var it := Interactable.make("exit", to, T.t("prompt.exit", [str(DB.regions.get(to, {}).get("name", to))]), {"exit": e}, 2.0, 3.0)
		it.position = p
		var sign_n := Buildings.static_prop(it, "sign", Vector3(2.5, 0, 0), 0.0, 1.0)
		sign_n.position = Vector3(2.5, 0, 0)
		_add_it(it)
		exits.append(it)
		_block(Vector2(p.x, p.z), 6.0)
		var d := terrain.outward(Vector2(p.x, p.z))
		if d != Vector2.ZERO:
			for k in range(3):
				var side := Vector2(-d.y, d.x) * (k - 1) * 3.2
				var rp := Vector2(p.x, p.z) + d * 8.0 + side
				Buildings.static_prop(props, "rock_pile", ground(rp.x, rp.y), rng.randf() * TAU, 2.0, 2.4, 3.0, k)


func exit_toward(rid: String) -> Variant:
	for e in exits:
		if e.id == rid:
			return e.global_position
	# caminho até outra região: primeira saída que leva a uma região mais próxima do destino
	if exits.size() > 0:
		return exits[0].global_position
	return null


func spawn_point(sp: String) -> Vector3:
	var s: Dictionary = data.get("spawns", {})
	if s.has(sp):
		return gpos(s[sp]) + Vector3(0, 0.2, 0)
	if sp.begins_with("lantern:"):
		var lp: Variant = lantern_pos(sp.substr(8))
		if lp != null:
			return lp + Vector3(1.5, 0.2, 1.5)
	return gpos(s.get("default", [0, 0])) + Vector3(0, 0.2, 0)


func _build_points() -> void:
	# notas
	for n in data.get("notes", []):
		var nid := str(n[0])
		var it := Interactable.make("note", nid, T.t("prompt.read"), {}, 0.5, 0.5)
		it.position = gpos(n[1])
		it.set_visual(Models.prop_mesh("note"))
		if Game.w()["notes"].has(nid):
			it.visual.visible = false
		_add_it(it)
	# itens de missão
	var qi_i := 0
	for q in data.get("quest_items", []):
		var key := "%s_%s_%d" % [id, str(q[0]), qi_i]
		qi_i += 1
		if Game.w()["picked"].has(key):
			continue
		var it2 := Interactable.make("pickup", str(q[0]), T.t("prompt.pickup", [DB.item_name(str(q[0]))]), {"key": key, "qty": 1}, 0.5, 0.6)
		it2.position = gpos(q[1])
		it2.set_visual(Models.prop_mesh("quest_item"), Shaders.glow_mat(Color("#E8C070"), 0.2))
		_add_it(it2)
	# ecos da torre
	for e in data.get("echoes", []):
		var eid := str(e[0])
		var npc := NPC.new()
		npc.setup(eid)
		npc.position = gpos(e[1])
		stuff.add_child(npc)
		npcs[eid] = npc
		_block(v2(e[1]), 2.0)
	# segredos
	for s in data.get("secrets", []):
		var sid := str(s["id"])
		var p := gpos(s["pos"])
		var k := str(s.get("kind", "hidden_chest"))
		var rew: Variant = s.get("reward")
		if typeof(rew) == TYPE_STRING:
			_make_chest(sid, p, str(rew), true)
		elif typeof(rew) == TYPE_DICTIONARY and rew.has("chest"):
			_make_chest(sid, p, str(rew["chest"]), true)
		else:
			var it3 := Interactable.make("secret", sid, T.t("prompt.secret." + k) if T.table.has("prompt.secret." + k) else T.t("prompt.search"), {"secret": s}, 0.8, 1.2)
			it3.position = p
			var mesh_name := "chest_ornate"
			match k:
				"hollow_tree":
					mesh_name = "tree_dead"
				"tomb", "crypt":
					mesh_name = "grave"
				"well":
					mesh_name = "well"
				"house", "treasury", "sealed_chamber", "collapsed":
					mesh_name = "chest_ornate"
				"bell_tower":
					mesh_name = "bell"
				"nest":
					mesh_name = "bones"
				"island":
					mesh_name = "crystal"
			it3.set_visual(Models.prop_mesh(mesh_name), null, 0.6 if mesh_name == "tree_dead" else 1.0)
			if Game.w()["secrets"].has(sid):
				it3.enabled = false
			_add_it(it3)
	# baús espalhados
	var tier := int(DB.loot_tables.get("region_tier", {}).get(id, 1))
	for i in range(int(round(int(data.get("chests", 0)) * DB.cfgf("world.chest_scale", 1.0)))):
		var p2 := _random_free(4.0, 30)
		if p2 == Vector2.INF:
			continue
		var roll := rng.randf()
		var kind := "wood" if roll < 0.55 else ("iron" if roll < 0.88 else "ornate")
		if data.get("env", {}).get("maculate_enemies", false) and rng.randf() < 0.3:
			kind = "maculate"
		_make_chest("%s_c%d" % [id, i], ground(p2.x, p2.y), kind)
	# recursos
	var res: Array = data.get("resources", [])
	for i in range(int(round(int(data.get("resource_nodes", 0)) * DB.cfgf("world.resource_scale", 1.0)))):
		if res.is_empty():
			break
		var p3 := _random_free(1.5, 20)
		if p3 == Vector2.INF:
			continue
		var pick: Array = res[rng.randi() % res.size()]
		var mid := str(pick[0])
		var key2 := "%s_r%d" % [id, i]
		if Game.w()["picked"].has(key2):
			continue
		var mdef: Dictionary = DB.materials.get(mid, {})
		var node_kind := _resource_kind(mid, mdef)
		var gather_s := float(DB.loot_tables.get("resource_nodes", {}).get(node_kind, {}).get("gather_s", 1.0))
		var it4 := Interactable.make("resource", mid, T.t("prompt.gather", [DB.item_name(mid)]), {"key": key2, "qty": int(pick[1]), "node": node_kind, "hold": gather_s}, 0.6, 0.8)
		it4.position = ground(p3.x, p3.y)
		var mesh := "herb"
		match node_kind:
			"ore":
				mesh = "ore"
			"wood":
				mesh = "wood_node"
			"crystal":
				mesh = "crystal"
			"mushroom":
				mesh = "mushroom"
		it4.set_visual(Models.prop_mesh(mesh, 1 if mid in ["black_iron", "coal"] else 0), null, 0.6 if mesh == "crystal" else 1.0)
		_add_it(it4)
	# destrutíveis
	var di := 0
	for d in data.get("destroyables", []):
		var key3 := "%s_d%d" % [str(d["id"]), di]
		di += 1
		if Game.w()["destroyed"].has(key3):
			continue
		var dn := Destroyable.new()
		dn.setup(str(d["id"]), key3, float(d.get("hp", 300)), str(d.get("kind", "rock_pile")))
		dn.position = gpos(d["pos"])
		stuff.add_child(dn)
		destroyables.append(dn)
		_block(v2(d["pos"]), 3.0)
	# quebra-cabeças (sinos)
	for pz in data.get("puzzles", []):
		if pz.get("kind", "") == "bells" and not Game.w()["secrets"].has(str(pz["id"])):
			var poss: Array = pz.get("positions", [])
			for i in range(poss.size()):
				var it5 := Interactable.make("bell", str(pz["id"]), T.t("prompt.bell"), {"index": i, "puzzle": pz}, 0.8, 2.0)
				it5.position = gpos(poss[i])
				var sz: float = float(pz.get("sizes", [1.0])[i % (pz.get("sizes", [1.0]) as Array).size()])
				it5.set_visual(Models.prop_mesh("bell"), null, sz)
				_add_it(it5)
	# interações de missão do mapa
	var ii := 0
	for x in data.get("interactables", []):
		var key4 := "%s_i%d" % [str(x["id"]), ii]
		ii += 1
		var k2 := str(x.get("kind", ""))
		var it6 := Interactable.make("quest", str(x["id"]), T.t("prompt.interact." + k2) if T.table.has("prompt.interact." + k2) else T.t("prompt.interact"), {"key": key4, "kind": k2}, 0.9, 1.6)
		it6.position = gpos(x["pos"])
		var mesh2: String = str({"candles": "candles", "cage": "cage", "king_body": "king_body", "banner": "banner", "waymark": "grave"}.get(k2, "crate"))
		it6.set_visual(Models.prop_mesh(str(mesh2)), null, 1.6 if k2 in ["cage", "waymark"] else 1.0)
		if Game.w()["interacted"].has(key4):
			it6.enabled = false
			if k2 == "cage":
				it6.visual.visible = false
		_add_it(it6)
	# carta do tesouro de Gor'Thak (missão "O Devorador")
	if id == "gorthak_fortress":
		var it7 := Interactable.make("quest", "gf_treasury_letter", T.t("prompt.read"), {}, 0.5, 0.6)
		it7.position = ground(-44, -98)
		it7.set_visual(Models.prop_mesh("note"))
		_add_it(it7)


func _resource_kind(mid: String, mdef: Dictionary) -> String:
	var cat := str(mdef.get("category", ""))
	if mid in ["iron_ore", "black_iron", "coal", "blessed_silver", "silver_ore", "ancient_steel"] or cat == "ore":
		return "ore"
	if "wood" in mid or "reed" in mid or "branch" in mid or cat == "wood":
		return "wood"
	if "crystal" in mid or "fragment" in mid or "essence" in mid:
		return "crystal"
	if "mushroom" in mid:
		return "mushroom"
	return "herb"


func _make_chest(key: String, p: Vector3, kind: String, secret: bool = false) -> void:
	var opened: bool = Game.w()["opened"].has(key)
	var cdef: Dictionary = DB.loot_tables.get("chests", {}).get(kind, {})
	var locked := ""
	if not opened:
		if cdef.get("locked", false):
			locked = "hard" if kind == "ornate" else "medium"
		elif rng.randf() < float(cdef.get("lock_chance", 0.0)):
			locked = "simple" if rng.randf() < 0.5 else "medium"
	var label := T.t("prompt.open", [str(cdef.get("name", T.t("item.chest"))) ])
	if locked != "":
		label = T.t("prompt.locked", [str(cdef.get("name", ""))])
	var it := Interactable.make("chest", key, label, {"kind": kind, "locked": locked, "secret": secret}, 0.7, 0.8)
	it.position = p
	it.rotation.y = rng.randf() * TAU
	it.set_visual(Models.prop_mesh("chest_" + kind))
	if opened:
		it.enabled = false
		it.visual.rotation.x = 0.0
		it.label = ""
	_add_it(it)


func _random_free(r: float, tries: int) -> Vector2:
	var ph := terrain.play_half() - 2.0
	for i in range(tries):
		var p := Vector2(rng.randf_range(-ph, ph), rng.randf_range(-ph, ph))
		if _free_at(p, r):
			return p
	return Vector2.INF


func _build_npcs() -> void:
	if id == "brumavale":
		for nid in DB.npcs.keys():
			var d: Dictionary = DB.npcs[nid]
			var sp := str(d.get("spot", ""))
			if sp == "" or not spots.has(sp):
				continue
			if nid == "hal" and not Game.flag("hal_merchant"):
				continue
			if nid == "lise" and QuestSys.is_done("sq_palisade_girl") and false:
				continue
			var npc := NPC.new()
			npc.setup(nid)
			var off := Vector3(-1.2, 0, 0.6) if nid != "board" else Vector3(2.5, 0, -2.0)
			npc.position = spots[sp] + off
			npc.position.y = height_at(npc.position.x, npc.position.z)
			stuff.add_child(npc)
			npcs[nid] = npc
	for n in data.get("npcs", []):
		var nid2 := str(n["id"])
		if n.has("flag_hidden") and Game.flag(str(n["flag_hidden"])):
			continue
		var npc2 := NPC.new()
		npc2.setup(nid2)
		npc2.position = gpos(n["pos"])
		stuff.add_child(npc2)
		npcs[nid2] = npc2


## Árvores, pedras, grama, cristais e ruínas com MultiMesh.
func _build_scatter() -> void:
	var ter: Dictionary = data.get("terrain", {})
	var kind := str(ter.get("tree_kind", "dead"))
	if ter.get("snow", false):
		kind = "snow" if kind == "dead" else kind
	var area_k := _area_scale()
	var n_trees := int(float(ter.get("trees", 0.0)) * 520.0 * area_k)
	var variants := 4
	var per_var: Array = []
	for i in range(variants):
		per_var.append([])
	for i in range(n_trees):
		var p := _random_free(1.5, 6)
		if p == Vector2.INF:
			continue
		if data.has("safe_zone") and p.distance_to(v2(data["safe_zone"]["center"])) < float(data["safe_zone"]["r"]) + 2.0:
			continue
		var y := height_at(p.x, p.y) - 0.2
		var s := rng.randf_range(0.8, 1.25)
		per_var[i % variants].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(p.x, y, p.y)))
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.3 * s
		sh.height = 4.0
		cs.shape = sh
		sb.position = Vector3(p.x, y + 2.0, p.y)
		sb.add_child(cs)
		props.add_child(sb)
		_block(p, 1.0)
	for v in range(variants):
		_multimesh("tree_" + ("dead_pine" if kind == "dead_pine" else kind), v, per_var[v], 0.0, true)
	var n_rocks := int(float(ter.get("rocks", 0.0)) * 380.0 * area_k)
	var rocks: Array = [[], [], []]
	for i in range(n_rocks):
		var p := _random_free(1.0, 4)
		if p == Vector2.INF:
			continue
		var s := rng.randf_range(0.6, 2.2)
		rocks[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), ground(p.x, p.y) - Vector3(0, 0.15 * s, 0)))
		if s > 1.3:
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := SphereShape3D.new()
			sh.radius = 0.6 * s
			cs.shape = sh
			sb.position = ground(p.x, p.y)
			sb.add_child(cs)
			props.add_child(sb)
		_block(p, 0.6 * s)
	# pedras grandes no pé da cordilheira
	var foot := terrain.half - terrain.mtn_band
	for i in range(int(terrain.half * 0.6)):
		var t := rng.randf_range(-terrain.half, terrain.half)
		var e := foot + rng.randf_range(-1.0, 7.0)
		var side := rng.randi() % 4
		var fp := Vector2(t, -e) if side == 0 else (Vector2(t, e) if side == 1 else (Vector2(-e, t) if side == 2 else Vector2(e, t)))
		if terrain.is_hole(fp.x, fp.y) or terrain.road_dist(fp) < 6.0:
			continue
		var s2 := rng.randf_range(1.6, 3.6)
		rocks[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2, s2 * rng.randf_range(0.8, 1.4), s2)), ground(fp.x, fp.y) - Vector3(0, 0.3 * s2, 0)))
	for v in range(3):
		_multimesh("rock", v, rocks[v], 0.0, true)
	var n_grass := int(float(ter.get("grass", 0.0)) * 2600.0 * area_k * clamp(Settings.gf("graphics", "particles"), 0.3, 1.5))
	var grass: Array = [[], []]
	var gh := terrain.play_half()
	for i in range(n_grass):
		var p := Vector2(rng.randf_range(-gh, gh), rng.randf_range(-gh, gh))
		if terrain.grass_density_at(p.x, p.y) < 0.5 or terrain.road_dist(p) < 3.0 or terrain.is_hole(p.x, p.y):
			continue
		if height_at(p.x, p.y) < terrain.water_level + 0.1:
			continue
		var s := rng.randf_range(0.8, 1.4)
		grass[i % 2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), ground(p.x, p.y)))
	for v in range(2):
		_multimesh("grass", v, grass[v], 1.0, false)
	var n_cr := int(float(ter.get("crystals", 0.0)) * 300.0 * area_k)
	var crs: Array = [[], []]
	for i in range(n_cr):
		var p := _random_free(1.0, 4)
		if p == Vector2.INF:
			continue
		var s := rng.randf_range(0.5, 1.6)
		crs[i % 2].append(Transform3D(Basis(Vector3(rng.randf(), 0, rng.randf()).normalized() if rng.randf() < 0.5 else Vector3.UP, rng.randf_range(-0.3, 0.3)).scaled(Vector3(s, s, s)), ground(p.x, p.y)))
	for v in range(2):
		_multimesh("crystal", v, crs[v], 0.0, false, true)
	if n_cr > 0:
		for i in range(int(8 * area_k)):
			var p := _random_free(1.0, 4)
			if p != Vector2.INF:
				_fire_light(ground(p.x, p.y) + Vector3(0, 1, 0), Color("#C2307A"), 10.0)
	var n_ruins := int(float(ter.get("ruins", 0.0)) * 90.0 * area_k)
	for i in range(n_ruins):
		var p := _random_free(3.0, 4)
		if p != Vector2.INF:
			Buildings.ruin(props, ground(p.x, p.y), rng)
			_block(p, 3.0)
	# narrativa ambiental: cenas pequenas (fogueiras apagadas, carroças, ossos, forcas, túmulos)
	var scene_props := ["campfire", "bones", "cart", "grave", "barrel", "crate", "banner", "gallows", "cross", "totem"]
	for i in range(int(12 * area_k)):
		var p := _random_free(3.0, 6)
		if p == Vector2.INF:
			continue
		var pn: String = scene_props[rng.randi() % scene_props.size()]
		if indoor and pn in ["gallows", "banner", "cross"]:
			pn = "crate"
		Buildings.static_prop(props, pn, ground(p.x, p.y), rng.randf() * TAU, 1.0, 0.6 if pn in ["cart", "gallows", "barrel", "crate"] else 0.0, 1.0)
		_block(p, 2.0)
	# luzes de tochas em áreas internas (minas)
	if indoor:
		for a in data.get("areas", []):
			_fire_light(gpos(a["pos"]) + Vector3(0, 2.5, 0), Color("#E0A050"), 12.0)


## Instâncias agrupadas em blocos (64 m): cada bloco some além do alcance de visão, para o mapa
## maior não custar mais para desenhar.
func _multimesh(mesh_name: String, variant: int, xs: Array, wind: float, shadows: bool, glow: bool = false) -> void:
	if xs.is_empty():
		return
	var tile := DB.cfgf("world.scatter_tile_m", 64.0)
	var groups := {}
	for t in xs:
		var o: Vector3 = (t as Transform3D).origin
		var key := Vector2i(floori(o.x / tile), floori(o.z / tile))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(t)
	var mesh := Models.prop_mesh(mesh_name, variant)
	var mat: Material = Shaders.glow_mat(Color(1, 1, 1)) if glow else Shaders.world_mat(Color.WHITE, null, wind)
	for key in groups.keys():
		var lst: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = lst.size()
		for i in range(lst.size()):
			mm.set_instance_transform(i, lst[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("small", mesh_name == "grass")
		props.add_child(mmi)
		scatter_nodes.append(mmi)
	_apply_view_range()


## Alcance de visão dos blocos de cenário (a grama some antes; o resto, perto da névoa).
func _apply_view_range() -> void:
	var vd := float(Settings.g("graphics", "view_distance", 140.0))
	var half_tile := DB.cfgf("world.scatter_tile_m", 64.0) * 0.75
	for mmi in scatter_nodes:
		if is_instance_valid(mmi):
			var gi := mmi as GeometryInstance3D
			gi.visibility_range_end = (minf(vd, 70.0) if bool(gi.get_meta("small", false)) else vd + 20.0) + half_tile


# =============================================================== navegação
func _build_nav() -> void:
	_nav_cells = int(terrain.half)
	_nav_off = -(terrain.half - 1.0)
	nav.region = Rect2i(0, 0, _nav_cells, _nav_cells)
	nav.cell_size = Vector2(2, 2)
	nav.offset = Vector2(_nav_off, _nav_off)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for z in range(_nav_cells):
		for x in range(_nav_cells):
			var p := Vector2(x * 2 + _nav_off, z * 2 + _nav_off)
			var solid := terrain.is_hole(p.x, p.y) or height_at(p.x, p.y) < terrain.water_level - 1.2 or terrain.mountain_t(p.x, p.y) > 0.15
			if not solid:
				var n := terrain.normal_at(p.x, p.y)
				solid = n.y < 0.6
			if solid:
				nav.set_point_solid(Vector2i(x, z), true)
	for b in blockers:
		var bp: Vector2 = b[0]
		var br: float = b[1]
		if br > 2.5 and br < 15.0:
			for dz in range(-int(br / 2), int(br / 2) + 1):
				for dx in range(-int(br / 2), int(br / 2) + 1):
					var c := Vector2i(int((bp.x - _nav_off) / 2) + dx, int((bp.y - _nav_off) / 2) + dz)
					if nav.is_in_boundsv(c) and Vector2(dx, dz).length() * 2.0 < br * 0.6:
						nav.set_point_solid(c, true)


func nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := Vector2i(clampi(int((from.x - _nav_off) / 2), 0, _nav_cells - 1), clampi(int((from.z - _nav_off) / 2), 0, _nav_cells - 1))
	var b := Vector2i(clampi(int((to.x - _nav_off) / 2), 0, _nav_cells - 1), clampi(int((to.z - _nav_off) / 2), 0, _nav_cells - 1))
	if nav.is_point_solid(a) or nav.is_point_solid(b):
		return out
	var pts := nav.get_point_path(a, b, true)
	for p in pts:
		out.append(ground(p.x + 1.0, p.y + 1.0))
	return out


# =============================================================== inimigos
func _depth_level(p: Vector2) -> int:
	var start := v2(data.get("spawns", {}).get("default", [0, 0]))
	var t: float = clamp(p.distance_to(start) / 200.0, 0.0, 1.0)
	var lv := int(round(lerp(float(level_min), float(level_max), t)))
	for a in data.get("areas", []):
		if p.distance_to(v2(a["pos"])) < float(a.get("r", 10)):
			lv += int(a.get("level_bonus", 0))
	return Game.ng_level(clampi(lv, 1, 70))


func _spawn_enemies() -> void:
	var encs: Array = DB.raw.get("enemies", {}).get("encounters", {}).get(id, [])
	var nights: Array = DB.raw.get("enemies", {}).get("night_encounters", {}).get(id, [])
	var night := Game.is_night()
	var maculate_all: bool = data.get("env", {}).get("maculate_enemies", false)
	var spacing: Array = DB.raw.get("enemies", {}).get("ai", {}).get("encounter_spacing_m", [40, 70])
	var placed: Array = []
	var spawn_p := v2(data.get("spawns", {}).get("default", [0, 0]))
	var scale := DB.cfgf("world.population.encounter_scale", 1.0)
	var day_count := int(round(int(data.get("encounters", 0)) * scale))
	var count := day_count
	if night and nights.size() > 0:
		count += int(round(3 * scale))
	for i in range(count):
		var group: Array
		if i >= day_count and nights.size() > 0:
			group = nights[rng.randi() % nights.size()]
		elif encs.size() > 0:
			group = encs[rng.randi() % encs.size()]
		else:
			break
		var p := Vector2.INF
		for t in range(30):
			var c := _random_free(3.0, 2)
			if c == Vector2.INF or c.distance_to(spawn_p) < 35.0:
				continue
			var ok := true
			for q in placed:
				if c.distance_to(q) < float(spacing[0]) * 0.6:
					ok = false
					break
			if data.has("safe_zone") and c.distance_to(v2(data["safe_zone"]["center"])) < float(data["safe_zone"]["r"]) + 15.0:
				ok = false
			for cd in data.get("camps", []):
				if c.distance_to(v2(cd["pos"])) < float(cd.get("r", 16)) + 25.0:
					ok = false
			if ok:
				p = c
				break
		if p == Vector2.INF:
			continue
		placed.append(p)
		var lv := _depth_level(p)
		var j := 0
		for pair in group:
			for k in range(int(pair[1])):
				var uid := "enc_%s_%d_%d" % [id, i, j]
				j += 1
				if Game.w()["dead"].has(uid):
					continue
				var off := Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
				var opts := {"uid": uid, "maculate": maculate_all or (lv >= 8 and rng.randf() < (0.08 if night else 0.03))}
				if rng.randf() < float(DB.raw.get("enemies", {}).get("elites", {}).get("random_chance", 0.06)):
					opts["random_elite"] = true
				spawn_enemy(str(pair[0]), lv, ground(p.x + off.x, p.y + off.y), opts)
	_spawn_camps()
	_spawn_patrols()
	# elites fixos
	for e in data.get("elites", []):
		var eid := str(e["id"])
		if Game.w()["dead"].has(eid):
			continue
		if e.get("night_only", false) and not night:
			continue
		var ed: Dictionary = DB.elites_fixed.get(eid, {})
		var opts2 := {"uid": eid, "elite_id": eid, "drops": e.get("drops", [])}
		spawn_enemy(str(ed.get("base", "goblin_raider")), Game.ng_level(int(ed.get("level", level_max))), gpos(e["pos"]), opts2)
	# inimigos especiais (missões)
	for s in data.get("special_enemies", []):
		var uid2 := "sp_%s_%s" % [id, str(s.get("tag", ""))]
		if Game.w()["dead"].has(uid2):
			continue
		spawn_enemy(str(s["enemy"]), Game.ng_level(int(s.get("level", level_min))), gpos(s["pos"]), {"uid": uid2, "tag": str(s.get("tag", "")), "name": str(s.get("name", ""))})
	# tutorial
	if data.has("tutorial") and Game.ng_plus() == 0 and not QuestSys.is_done("q_awakening") and QuestSys.stage("q_awakening") <= 1:
		var gi := 0
		for gp in data["tutorial"].get("goblins", []):
			var uid3 := "tut_gob_%d" % gi
			gi += 1
			if Game.w()["dead"].has(uid3):
				continue
			var en := spawn_enemy("goblin_raider", 1, gpos(gp), {"uid": uid3, "tag": "tutorial", "no_gear": true})
			if en and gi == 1:
				en.set("eating", true)
	# arena de ossos (Gor'Thak) e chefes ficam para gatilhos


# =============================================================== acampamentos
## Acampamentos de monstros (fogueira, tendas, estandarte, baú de guerra) nos cantos do mapa.
func _build_camps() -> void:
	for c in data.get("camps", []):
		var cid := str(c["id"])
		var cp := v2(c["pos"])
		var r := float(c.get("r", 16))
		var center := ground(cp.x, cp.y)
		camps[cid] = {"pos": center, "r": r, "def": c}
		var style := str(c.get("style", "goblin"))
		var purple := style in ["rift", "cult"]
		Buildings.static_prop(props, "campfire", center, 0.0, 1.0)
		_fire_light(center + Vector3(0, 1.2, 0), Color("#C2307A") if purple else Color("#FF9030"), 11.0)
		_block(cp, 3.0)
		var tents := int(c.get("tents", 3))
		for i in range(tents):
			var a := TAU * (i + 0.3) / tents
			var tp := cp + Vector2(cos(a), sin(a)) * r * 0.6
			match style:
				"undead":
					Buildings.ruin(props, ground(tp.x, tp.y), rng)
				"beast", "rift":
					Buildings.static_prop(props, "rock_big", ground(tp.x, tp.y), a, rng.randf_range(1.0, 1.5), 1.5, 2.5, i % 3)
				_:
					Buildings.tent(props, ground(tp.x, tp.y), -a + PI * 0.5, i % 2)
			_block(tp, 3.0)
		var deco: Array = {"goblin": ["totem", "bones", "crate", "barrel"], "ogre": ["bones", "cage", "crate", "barrel"],
			"cult": ["candles", "cult_altar", "crate", "bones"], "rift": ["candles", "crystal", "bones", "cult_altar"],
			"undead": ["grave", "cross", "bones", "candles"], "beast": ["bones", "corpse", "bones", "rock"]}.get(style, ["bones", "crate"])
		for i in range(5):
			var a2 := rng.randf() * TAU
			var dp := cp + Vector2(cos(a2), sin(a2)) * rng.randf_range(3.5, r * 0.85)
			if not _free_at(dp, 1.0):
				continue
			var pn: String = deco[i % deco.size()]
			Buildings.static_prop(props, pn, ground(dp.x, dp.y), rng.randf() * TAU, 1.0, 0.6 if pn in ["crate", "barrel", "cage", "cult_altar"] else 0.0, 1.0)
			_block(dp, 1.5)
		_make_chest("camp_" + cid, ground(cp.x + r * 0.25, cp.y - r * 0.3), str(c.get("chest", "iron")))
		# estandarte do acampamento: queimá-lo depois de limpar o lugar (missão do acampamento)
		var bkey := "%s_banner" % cid
		var bp := cp + Vector2(-r * 0.3, r * 0.2)
		var itb := Interactable.make("quest", bkey, T.t("prompt.interact.banner"), {"key": bkey, "kind": "banner", "camp": cid}, 0.9, 2.2)
		itb.position = ground(bp.x, bp.y)
		itb.set_visual(Models.prop_mesh("banner"), null, 1.3)
		if Game.w()["interacted"].has(bkey):
			itb.enabled = false
			itb.visual.visible = false
		_add_it(itb)
		_block(bp, 1.5)


## Inimigos dos acampamentos (marcados "camp:<id>"); o chefe do acampamento é um elite.
func _spawn_camps() -> void:
	for c in data.get("camps", []):
		var cid := str(c["id"])
		var cp := v2(c["pos"])
		var r := float(c.get("r", 16))
		var lv := _depth_level(cp)
		var tag := "camp:" + cid
		var j := 0
		for pair in c.get("enemies", []):
			for k in range(int(pair[1])):
				var uid := "camp_%s_%d" % [cid, j]
				j += 1
				if Game.w()["dead"].has(uid):
					continue
				var a := rng.randf() * TAU
				var off := Vector2(cos(a), sin(a)) * rng.randf_range(2.5, r * 0.6)
				spawn_enemy(str(pair[0]), lv, ground(cp.x + off.x, cp.y + off.y), {"uid": uid, "tag": tag})
		var ld: Dictionary = c.get("leader", {})
		if not ld.is_empty() and not Game.w()["dead"].has("camp_%s_leader" % cid):
			spawn_enemy(str(ld.get("enemy", "goblin_raider")), lv + int(ld.get("level_bonus", 2)), ground(cp.x + 1.5, cp.y + 1.5),
				{"uid": "camp_%s_leader" % cid, "tag": tag, "name": str(ld.get("name", "")), "random_elite": true})


## Um acampamento fica limpo quando morre o último inimigo dele.
func _on_enemy_killed(enemy: Node, _killer: Node) -> void:
	if enemy == null or not is_instance_valid(enemy) or enemy.get("quest_tag") == null:
		return
	var tag := str(enemy.get("quest_tag"))
	if not tag.begins_with("camp:"):
		return
	for e in enemies_root.get_children():
		if e != enemy and e is Enemy and not e.dead and e.quest_tag == tag:
			return
	camp_cleared(tag.substr(5))


func camp_cleared(cid: String) -> void:
	if not camps.has(cid):
		return
	var st: Dictionary = Game.w().get("camps", {})
	if st.has(cid):
		return
	st[cid] = int(Game.w().get("day", 1))
	Game.w()["camps"] = st
	var done: Dictionary = Game.w().get("camps_done", {})
	var first := not done.has(cid)
	done[cid] = true
	Game.w()["camps_done"] = done
	Game.gain_xp(DB.cfgf("xp.clear_camp_per_level", 30.0) * level_max * (1.0 if first else 0.35), "camp")
	Events.notify.emit(T.t("world.camp_cleared", [str(camps[cid]["def"].get("name", cid))]), "good")
	Audio.ui("ui_confirm")
	QuestSys.progress("clear_camp", {"camp": cid})


## Acampamento ainda ocupado?
func camp_active(cid: String) -> bool:
	return not Game.w().get("camps", {}).has(cid)


# =============================================================== patrulhas
## Grupos que andam pelas estradas, para quem viaja encontrar inimigos pelo caminho.
func _spawn_patrols() -> void:
	var encs: Array = DB.raw.get("enemies", {}).get("encounters", {}).get(id, [])
	var roads: Array = terrain.roads
	if encs.is_empty() or roads.is_empty():
		return
	var n := int(DB.cfgf("world.population.patrols", 2))
	if Game.is_night():
		n += int(DB.cfgf("world.population.patrols_night", 1))
	var spawn_p := v2(data.get("spawns", {}).get("default", [0, 0]))
	for i in range(n):
		var path := _patrol_path(roads[(i + rng.randi()) % roads.size()])
		if path.size() < 4:
			continue
		var start: Vector3 = path[rng.randi() % path.size()]
		if Vector2(start.x, start.z).distance_to(spawn_p) < 40.0:
			start = path[0] if Vector2(path[0].x, path[0].z).distance_to(spawn_p) > Vector2(path[-1].x, path[-1].z).distance_to(spawn_p) else path[-1]
		var group: Array = encs[rng.randi() % encs.size()]
		var lv := _depth_level(Vector2(start.x, start.z))
		var j := 0
		for pair in group:
			for k in range(int(pair[1])):
				var uid := "pat_%s_%d_%d" % [id, i, j]
				j += 1
				if Game.w()["dead"].has(uid):
					continue
				var off := Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
				spawn_enemy(str(pair[0]), lv, start + off, {"uid": uid, "patrol": path, "patrol_off": off})


## Pontos a cada 6 m de uma estrada, só o maior trecho andável (sem água, buraco, montanha ou vila).
func _patrol_path(road: Array) -> Array:
	var best: Array = []
	var cur: Array = []
	for i in range(road.size() - 1):
		var a: Vector2 = road[i]
		var b: Vector2 = road[i + 1]
		var steps := maxi(1, int(a.distance_to(b) / 6.0))
		for s in range(steps):
			var p := a.lerp(b, float(s) / steps)
			var ok := not terrain.is_hole(p.x, p.y) and height_at(p.x, p.y) > terrain.water_level + 0.3 and terrain.mountain_t(p.x, p.y) <= 0.0
			if ok and data.has("safe_zone") and p.distance_to(v2(data["safe_zone"]["center"])) < float(data["safe_zone"]["r"]) + 12.0:
				ok = false
			if ok:
				cur.append(ground(p.x, p.y))
			else:
				if cur.size() > best.size():
					best = cur
				cur = []
	if cur.size() > best.size():
		best = cur
	return best


# =============================================================== mais monstros pelo mapa
## Quando há poucos inimigos perto do jogador, surge um grupo longe da vista dele (atrás, a 70–115 m),
## fora da vila e da luz das Lanternas. Esses grupos não são salvos e somem quando ficam longe.
func _director(pp: Vector3) -> void:
	var cfgp: Dictionary = DB.cfg("world.population", {})
	if in_safe_zone(pp) or (boss_node != null and is_instance_valid(boss_node) and bool(boss_node.get("engaged"))):
		return
	var pool: Array = (DB.raw.get("enemies", {}).get("encounters", {}).get(id, []) as Array).duplicate()
	if Game.is_night():
		pool.append_array(DB.raw.get("enemies", {}).get("night_encounters", {}).get(id, []))
	if pool.is_empty():
		return
	var near_r := float(cfgp.get("director_near_r", 110.0))
	var near := 0
	var total := 0
	for e in enemies_root.get_children():
		if e is Enemy and not e.dead and e.faction == "enemy" and not (e is Boss):
			total += 1
			if e.global_position.distance_to(pp) < near_r:
				near += 1
	var target := int(cfgp.get("director_target_night" if Game.is_night() else "director_target_day", 9))
	if near >= target or total >= int(cfgp.get("max_alive", 160)):
		return
	var fwd: Vector3 = Game.player.forward_flat() if Game.player and Game.player.has_method("forward_flat") else Vector3.FORWARD
	for t in range(24):
		var a := rng.randf() * TAU
		var dist := rng.randf_range(float(cfgp.get("director_min_dist", 70.0)), float(cfgp.get("director_max_dist", 115.0)))
		var c := Vector2(pp.x, pp.z) + Vector2(cos(a), sin(a)) * dist
		if not _free_at(c, 3.0):
			continue
		var c3 := ground(c.x, c.y)
		if fwd.dot((c3 - pp).normalized()) > 0.3 or in_lantern_light(c3, 25.0):
			continue
		if data.has("safe_zone") and c.distance_to(v2(data["safe_zone"]["center"])) < float(data["safe_zone"]["r"]) + 20.0:
			continue
		var group: Array = pool[rng.randi() % pool.size()]
		var lv := _depth_level(c)
		var night := Game.is_night()
		for pair in group:
			for k in range(int(pair[1])):
				var off := Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
				spawn_enemy(str(pair[0]), lv, ground(c.x + off.x, c.y + off.y), {"dyn": true, "maculate": lv >= 8 and rng.randf() < (0.08 if night else 0.03)})
		return


func spawn_enemy(eid: String, lv: int, p: Vector3, opts: Dictionary = {}) -> Node:
	if not DB.enemies.has(eid):
		return null
	var e := Enemy.new()
	enemies_root.add_child(e)
	e.global_position = p + Vector3(0, 0.3, 0)
	e.setup(eid, lv, opts)
	return e


func enemies_near(p: Vector3, r: float) -> Array:
	var out: Array = []
	for e in enemies_root.get_children():
		if e.has_method("is_alive") and e.is_alive() and e.global_position.distance_to(p) < r:
			out.append(e)
	return out


func any_alert_near(p: Vector3, r: float) -> bool:
	for e in enemies_near(p, r):
		if e.get("ai_state") in ["alert", "combat", "search"]:
			return true
	return false


## Descanso: inimigos comuns reaparecem (registros "enc_" e "sp_" são limpos).
func respawn_enemies() -> void:
	for k in Game.w()["dead"].keys():
		if str(k).begins_with("enc_") or str(k).begins_with("tut_") or str(k).begins_with("pat_"):
			Game.w()["dead"].erase(k)
	# acampamentos: os ocupados se completam; os limpos voltam a ser ocupados depois de alguns dias
	var st: Dictionary = Game.w().get("camps", {})
	var days := int(DB.cfgf("world.population.camp_respawn_days", 2))
	for rid in DB.regions.keys():
		for c in DB.regions[rid].get("camps", []):
			var cid := str(c["id"])
			if st.has(cid):
				if int(Game.w().get("day", 1)) - int(st[cid]) < days:
					continue
				st.erase(cid)
			for k2 in Game.w()["dead"].keys():
				if str(k2).begins_with("camp_%s_" % cid):
					Game.w()["dead"].erase(k2)
	for e in enemies_root.get_children():
		if e.has_method("is_boss") and e.is_boss():
			continue
		e.queue_free()
	await get_tree().process_frame
	_spawn_enemies()


# =============================================================== Eco de Brasa
func _build_ember_echo() -> void:
	var ee: Dictionary = Game.w().get("ember_echo", {})
	if ee.is_empty() or str(ee.get("region", "")) != id:
		return
	var it := Interactable.make("ember_echo", "ember_echo", T.t("prompt.ember_echo", [str(ee.get("xp", 0))]), {}, 0.8, 1.0)
	var p: Array = ee["pos"]
	it.position = above_ground(Vector3(float(p[0]), float(p[1]), float(p[2])))
	var fx := CPUParticles3D.new()
	fx.amount = 24
	fx.lifetime = 1.2
	fx.mesh = QuadMesh.new()
	(fx.mesh as QuadMesh).size = Vector2(0.12, 0.12)
	fx.material_override = Shaders.glow_mat(Color("#FFD070"))
	fx.direction = Vector3.UP
	fx.initial_velocity_min = 0.5
	fx.initial_velocity_max = 1.2
	fx.gravity = Vector3.ZERO
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fx.emission_sphere_radius = 0.4
	it.add_child(fx)
	var lt := OmniLight3D.new()
	lt.light_color = Color("#FFD070")
	lt.omni_range = 5.0
	lt.position.y = 0.8
	it.add_child(lt)
	_add_it(it)
	ember_echo = it


# =============================================================== consultas de missão
func find_target(o: Dictionary) -> Variant:
	var t := str(o.get("type", ""))
	match t:
		"interact", "destroy", "puzzle":
			var tid := str(o.get("target", ""))
			var best: Variant = null
			var bd := 1e9
			for it in interactables:
				if is_instance_valid(it) and it.id == tid and it.enabled:
					var d: float = it.global_position.distance_to(_ppos())
					if d < bd:
						bd = d
						best = it.global_position
			for dn in destroyables:
				if is_instance_valid(dn) and dn.target_id == tid and dn.hp > 0.0:
					var d2: float = dn.global_position.distance_to(_ppos())
					if d2 < bd:
						bd = d2
						best = dn.global_position
			return best
		"light_lantern":
			return lantern_pos(str(o.get("lantern", "")))
		"light_lanterns":
			for lid in lanterns.keys():
				if not Game.w()["lanterns_lit"].has(lid):
					return lanterns[lid].global_position
		"reach":
			if str(o.get("region", id)) == id and spots.has(str(o.get("spot", ""))):
				return spots[str(o["spot"])]
		"talk", "escort":
			var nid := str(o.get("npc", ""))
			if t == "escort" and npcs.has(nid) and npcs[nid].following:
				for e in exits:
					return e.global_position
			if npcs.has(nid):
				return npcs[nid].global_position
		"discover":
			for a in data.get("areas", []):
				if str(a["id"]) == str(o.get("location", "")):
					return gpos(a["pos"])
		"collect":
			var best3: Variant = null
			var bd3 := 1e9
			for it2 in interactables:
				if is_instance_valid(it2) and it2.kind == "pickup" and it2.enabled and str(it2.id).begins_with(str(o.get("item", "?"))):
					var d4: float = it2.global_position.distance_to(_ppos())
					if d4 < bd3:
						bd3 = d4
						best3 = it2.global_position
			return best3
		"kill_boss":
			if data.has("boss") and str(data["boss"]["id"]) == str(o.get("boss", "")):
				return gpos(data["boss"]["arena"])
		"kill_elite":
			for e in data.get("elites", []):
				if str(e["id"]) == str(o.get("elite", "")):
					return gpos(e["pos"])
		"kill":
			var best2: Variant = null
			var bd2 := 1e9
			for e2 in enemies_root.get_children():
				if e2.has_method("is_alive") and e2.is_alive() and str(e2.get("enemy_id")) == str(o.get("enemy", "")):
					if o.has("tag") and str(e2.get("quest_tag")) != str(o["tag"]):
						continue
					var d3: float = e2.global_position.distance_to(_ppos())
					if d3 < bd2:
						bd2 = d3
						best2 = e2.global_position
			return best2
		"arena":
			for a2 in data.get("areas", []):
				if str(a2.get("kind", "")) == "arena":
					return gpos(a2["pos"])
		"clear_camp":
			var cid := str(o.get("camp", ""))
			if camps.has(cid):
				return camps[cid]["pos"]
	return null


## Orçamento de IA (19.6): no máximo 20 inimigos com a IA completa, primeiro os atentos ao jogador e
## depois os mais próximos; inimigos calmos a mais de 60 m usam a IA simplificada. Chefes e servos
## sempre pensam por completo. Também esconde quem está além da distância de visão, tira os grupos
## soltos que ficaram longe e dá por morto quem caiu no vazio da Fenda.
func _ai_budget(pp: Vector3) -> void:
	var cap := int(DB.cfgf("enemies.max_full_ai", 20))
	var far := DB.cfgf("enemies.simple_ai_distance", 60.0)
	var ranked: Array = []
	var vis := float(Settings.g("graphics", "view_distance", 140.0)) + 15.0
	var despawn := DB.cfgf("world.population.despawn_dist", 175.0)
	for e in enemies_root.get_children():
		if not (e is Enemy) or e.dead:
			continue
		if e.global_position.y < -40.0 and not (e is Boss):
			e.die(Game.player)
			continue
		if e is Boss or e is Minion or e.faction != "enemy":
			e.set_full_ai(true)
			continue
		var d: float = e.global_position.distance_to(pp)
		var engaged: bool = e.is_engaged()
		if not engaged and d > despawn and bool(e.opts.get("dyn", false)):
			e.queue_free()
			continue
		if not e.hidden:
			e.visible = d < vis or engaged
		if not engaged and d > far:
			e.set_full_ai(false)
			continue
		ranked.append([0 if engaged else 1, d, e])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for i in range(ranked.size()):
		ranked[i][2].set_full_ai(i < cap)


## Quantos inimigos estão com a IA completa agora (para o teste e o console).
func full_ai_count() -> int:
	var n := 0
	for e in enemies_root.get_children():
		if e is Enemy and not e.dead and e.full_ai:
			n += 1
	return n


func _ppos() -> Vector3:
	if Game.player and is_instance_valid(Game.player):
		return Game.player.global_position
	return Vector3.ZERO


# =============================================================== laço da região
func _process(delta: float) -> void:
	if not Game.playing or Game.player == null or not is_instance_valid(Game.player):
		return
	var pl: Node3D = Game.player
	var pp := pl.global_position
	_tick += delta
	# Mácula da Fenda fora da luz das Lanternas
	var mps := float(data.get("macula_per_s", 0.0))
	if mps > 0.0 and not in_lantern_light(pp):
		pl.add_macula(mps * delta)
	# lava
	if terrain.in_lava(pp.x, pp.z) and pp.y < height_at(pp.x, pp.z) + 1.0:
		pl.environment_damage(40.0 * delta, "fire")
	# queda no vazio da Fenda / fora do mapa
	if pp.y < -25.0:
		pl.environment_damage(pl.max_hp() * 0.2, "fall", true)
		pl.teleport(last_safe if last_safe != Vector3.ZERO else spawn_point("default"))
	if _tick >= 0.5:
		_tick = 0.0
		if pl.is_on_floor() and not terrain.is_hole(pp.x, pp.z):
			last_safe = pp
		_check_discovery(pp)
		_check_boss(pp)
		_check_reach(pp)
		_update_gates()
		_ai_budget(pp)
		_dir_t += 0.5
		if _dir_t >= DB.cfgf("world.population.director_interval_s", 20.0):
			_dir_t = 0.0
			_director(pp)


func _check_discovery(pp: Vector3) -> void:
	for a in data.get("areas", []):
		var aid := str(a["id"])
		if Game.w()["discovered"].has(aid):
			continue
		if Vector2(pp.x, pp.z).distance_to(v2(a["pos"])) < float(a.get("r", 10)):
			Game.w()["discovered"][aid] = true
			Game.gain_xp(DB.cfgf("xp.discover_location", 50), "discover")
			Events.notify.emit(T.t("world.discovered", [str(a.get("name", aid))]), "info")
			Events.location_discovered.emit(aid)
	if not Game.w()["map_reveal"].has(id):
		Game.w()["map_reveal"][id] = {}
	var rev: Dictionary = Game.w()["map_reveal"][id]
	var cx := floori(pp.x / 16.0)
	var cz := floori(pp.z / 16.0)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			rev["%d_%d" % [cx + dx, cz + dz]] = true


func _check_reach(pp: Vector3) -> void:
	for k in spots.keys():
		if pp.distance_to(spots[k]) < 6.0:
			QuestSys.progress("reach", {"spot": k})
	# escolta de Hal até a saída
	if npcs.has("hal") and npcs["hal"].following:
		for e in exits:
			if npcs["hal"].global_position.distance_to(e.global_position) < 10.0:
				npcs["hal"].following = false
				Game.set_flag("hal_merchant")
				QuestSys.progress("escort", {"npc": "hal", "to": "gf_exit"})
				npcs["hal"].queue_free()
				npcs.erase("hal")
				break


func _check_boss(pp: Vector3) -> void:
	if not data.has("boss"):
		return
	var bd: Dictionary = data["boss"]
	var bid := str(bd["id"])
	if Game.w()["dead"].has("boss_" + bid):
		return
	var c := gpos(bd["arena"])
	var dist := Vector2(pp.x, pp.z).distance_to(Vector2(c.x, c.z))
	if boss_node == null or not is_instance_valid(boss_node):
		if dist < float(bd["r"]) + 30.0:
			boss_node = Boss.new()
			enemies_root.add_child(boss_node)
			boss_node.global_position = c + Vector3(0, 0.5, -float(bd["r"]) * 0.4)
			boss_node.setup_boss(bid, c, float(bd["r"]))
	elif dist > float(bd["r"]) + 60.0 and not boss_node.engaged:
		boss_node.queue_free()
		boss_node = null


func _update_gates() -> void:
	for f in gates.keys():
		var g: Node = gates[f]
		if g is Interactable:
			continue
		if f == "gate_open" or Game.state["flags"].has(f):
			Buildings.set_gate_open(g, Game.flag(f) or f.begins_with("village_"))


## Ponte consertada (missão "A Ponte Caída").
func fix_bridge(bid: String) -> void:
	if not bridges.has(bid):
		return
	var b: Dictionary = {}
	for x in data.get("bridges", []):
		if str(x["id"]) == bid:
			b = x
	bridges[bid].queue_free()
	bridges[bid] = Buildings.bridge(props, terrain, v2(b["pos"]), float(b.get("rot", 0.0)), float(b.get("length", 12)), false)
	Game.set_flag(str(b.get("fix_flag", "bridge_fixed")))


func ring_bell(it: Interactable) -> void:
	var pz: Dictionary = it.data["puzzle"]
	var idx := int(it.data["index"])
	var sizes: Array = pz.get("sizes", [1.0])
	Audio.play("bell", it.global_position, 0.0, 1.0 / float(sizes[idx % sizes.size()]))
	_bells_progress.append(idx)
	var order: Array = pz.get("order", [])
	var n := _bells_progress.size()
	for i in range(n):
		if int(_bells_progress[i]) != int(order[i]):
			_bells_progress.clear()
			Events.notify.emit(T.t("puzzle.wrong"), "bad")
			return
	if n == order.size():
		_bells_progress.clear()
		Game.w()["secrets"][str(pz["id"])] = true
		Events.notify.emit(T.t("puzzle.solved"), "good")
		QuestSys.progress("puzzle", {"target": str(pz["id"])})
		for x in interactables:
			if is_instance_valid(x) and x.kind == "bell":
				x.enabled = false
		var chest_p := it.global_position + Vector3(2, 0, 2)
		_make_chest(str(pz["id"]) + "_reward", ground(chest_p.x, chest_p.z), "ornate")
