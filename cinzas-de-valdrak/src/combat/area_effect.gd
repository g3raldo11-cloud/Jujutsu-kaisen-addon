## Efeitos de área no chão: poças (bile, sombra), chão em chamas, nuvem de praga, pilar de luz,
## chuva de flechas, fenda do vazio, rachaduras, campo escorregadio, fumaça, armadilhas, minas e
## totens. Dano por segundo, lentidão, Mácula e gatilhos de proximidade.
class_name AreaEffect
extends Node3D

## Corpo atingível para totens e minas (recebe golpes como um ator).
class HitBox:
	extends StaticBody3D
	var fx: AreaEffect
	var faction := "enemy"
	var radius := 0.6

	func take_hit(h: Dictionary) -> float:
		return fx.take_hit(h)

	func is_alive() -> bool:
		return is_instance_valid(fx) and not fx.ended

	func is_boss() -> bool:
		return false

	func max_hp() -> float:
		return fx.hp_max


var kind := ""
var faction := "enemy"            # facção de quem criou; atinge os hostis a ela
var radius := 3.0
var duration := 5.0
var t := 0.0
var tick := 0.5
var _tick_t := 0.0
var hit: Dictionary = {}          # golpe aplicado a cada pulso (amount por pulso)
var slow := 0.0
var macula_per_s := 0.0
var heal_allies_pct_s := 0.0
var buildup := {}
var trigger_radius := 0.0
var armed_after := 0.0
var follow: Node3D = null
var hp := 0.0
var hp_max := 0.0
var ended := false
var on_trigger: Callable
var on_end: Callable
var on_tick: Callable
var once := false
var visual: Node3D
var data: Dictionary = {}
var hitbox: HitBox
var light: OmniLight3D


static func create(k: String, pos: Vector3, opts: Dictionary = {}) -> AreaEffect:
	var a := AreaEffect.new()
	a.kind = k
	a.faction = str(opts.get("faction", "enemy"))
	a.radius = float(opts.get("radius", 3.0))
	a.duration = float(opts.get("duration", 5.0))
	a.tick = float(opts.get("tick", 0.5))
	a.hit = opts.get("hit", {})
	a.slow = float(opts.get("slow", 0.0))
	a.macula_per_s = float(opts.get("macula_per_s", 0.0))
	a.heal_allies_pct_s = float(opts.get("heal_allies_pct_s", 0.0))
	a.buildup = opts.get("buildup", {})
	a.trigger_radius = float(opts.get("trigger_radius", 0.0))
	a.armed_after = float(opts.get("armed_after", 0.0))
	a.follow = opts.get("follow", null)
	a.hp = float(opts.get("hp", 0.0))
	a.hp_max = a.hp
	a.once = bool(opts.get("once", false))
	a.data = opts.get("data", {})
	if opts.has("on_trigger"):
		a.on_trigger = opts["on_trigger"]
	if opts.has("on_end"):
		a.on_end = opts["on_end"]
	if opts.has("on_tick"):
		a.on_tick = opts["on_tick"]
	FX.root().add_child(a)
	a.global_position = Hits.ground_at(pos) if not opts.get("keep_y", false) else pos
	a.add_to_group("area_effect")
	a._build_visual(opts.get("color", null))
	return a


func _build_visual(col: Variant) -> void:
	var colors := {
		"fire": "#E06020", "burning_ground": "#E06020", "arena_fire": "#E06020", "bile": "#8AA040", "poison_cloud": "#7FBF5A",
		"plague": "#7FBF5A", "pillar": "#FFF2C0", "void_rift": "#8A4AB8", "shadow_pool": "#3A1A4A", "cracks": "#6A5A48",
		"slippery": "#BFE3F2", "smoke": "#6A6A70", "trap": "#9A9AA2", "mine": "#2A2A30", "totem": "#8A5A2A",
		"arrow_rain": "#DCD6C8", "lantern": "#FFD070", "web": "#DCEBF2", "mud": "#4A4A30", "consecrated": "#F2D27A",
		"bubble": "#F2D27A", "flood": "#3A4A44",
	}
	var c := Color(str(colors.get(kind, "#C2307A"))) if col == null else Color(str(col))
	visual = Node3D.new()
	add_child(visual)
	if kind in ["trap", "mine", "totem"]:
		var mi := MeshInstance3D.new()
		match kind:
			"trap":
				mi.mesh = _box_mesh(Vector3(0.7, 0.12, 0.7))
				mi.material_override = Shaders.world_mat(c)
			"mine":
				mi.mesh = _box_mesh(Vector3(0.35, 0.18, 0.35))
				mi.material_override = Shaders.world_mat(c)
				light = OmniLight3D.new()
				light.light_color = Color("#FF4020")
				light.omni_range = 2.0
				light.light_energy = 0.8
				light.position.y = 0.3
				add_child(light)
			"totem":
				mi.mesh = Models.prop_mesh("totem")
				mi.material_override = Shaders.world_mat()
		visual.add_child(mi)
		if data.get("invisible", false):
			mi.visible = false
		if kind == "totem" or kind == "mine":
			hitbox = HitBox.new()
			hitbox.fx = self
			hitbox.faction = faction
			hitbox.collision_layer = 4
			hitbox.collision_mask = 0
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 0.4 if kind == "mine" else 0.5
			sh.height = 0.5 if kind == "mine" else 2.0
			cs.shape = sh
			cs.position.y = sh.height * 0.5
			hitbox.add_child(cs)
			add_child(hitbox)
		return
	# disco no chão
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.05
	cm.radial_segments = 20
	cm.rings = 1
	disc.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, 0.33 if kind != "smoke" else 0.2)
	disc.material_override = m
	disc.position.y = 0.07
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(disc)
	var p := CPUParticles3D.new()
	p.amount = int(clamp(radius * radius * 4.0, 8, 64) * clamp(Settings.gf("graphics", "particles"), 0.2, 1.5))
	p.lifetime = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14) if kind != "smoke" else Vector2(0.6, 0.6)
	p.mesh = q
	p.material_override = Shaders.glow_mat(c)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius * 0.8, 0.1, radius * 0.8)
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.5 if kind != "pillar" else 6.0
	if kind == "arrow_rain":
		p.direction = Vector3.DOWN
		p.gravity = Vector3(0, -20, 0)
		p.initial_velocity_min = 10.0
		p.initial_velocity_max = 14.0
		p.position.y = 8.0
	if kind == "smoke":
		p.lifetime = 2.5
		p.emission_box_extents = Vector3(radius, 1.2, radius)
	visual.add_child(p)
	if kind in ["fire", "burning_ground", "pillar", "void_rift", "lantern", "consecrated", "arena_fire"]:
		light = OmniLight3D.new()
		light.light_color = c
		light.omni_range = radius * 2.2
		light.light_energy = 1.4
		light.position.y = 1.0
		add_child(light)
	if kind == "pillar":
		var col_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius * 0.8
		cyl.bottom_radius = radius
		cyl.height = 14.0
		cyl.radial_segments = 10
		col_mi.mesh = cyl
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.albedo_color = Color(1.0, 0.95, 0.75, 0.3)
		mm.cull_mode = BaseMaterial3D.CULL_DISABLED
		col_mi.material_override = mm
		col_mi.position.y = 7.0
		visual.add_child(col_mi)
	if kind == "bubble":
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = 12
		sm.rings = 6
		sp.mesh = sm
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(0.95, 0.82, 0.48, 0.18)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sp.material_override = bm
		visual.add_child(sp)


func _box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func take_hit(h: Dictionary) -> float:
	if ended or hp_max <= 0.0:
		return 0.0
	if str(h.get("faction", "")) == faction:
		return 0.0
	var dmg: float = float(h.get("amount", 0.0)) * float(h.get("mult", 1.0))
	hp -= dmg
	FX.burst(global_position + Vector3(0, 0.8, 0), "wood" if kind == "totem" else "spark", 8)
	Audio.play("hit_wood" if kind == "totem" else "hit_metal", global_position, -4.0)
	if hp <= 0.0:
		if kind == "mine":
			_trigger(null)
		else:
			end()
	return dmg


func _physics_process(delta: float) -> void:
	if ended:
		return
	t += delta
	if follow and is_instance_valid(follow):
		global_position = global_position.lerp(Hits.ground_at(follow.global_position), clamp(delta * 1.5, 0.0, 1.0))
	if duration > 0.0 and t >= duration:
		end()
		return
	if light and kind == "mine":
		light.visible = int(t * 4.0) % 2 == 0
	if trigger_radius > 0.0 and t >= armed_after:
		for a in Hits.hostiles_of(faction):
			if a.global_position.distance_to(global_position) <= trigger_radius:
				_trigger(a)
				return
		return
	_tick_t += delta
	if _tick_t < tick:
		return
	var dt := _tick_t
	_tick_t = 0.0
	if on_tick.is_valid():
		on_tick.call(self, dt)
	var victims := Hits.actors_in(global_position, radius, faction)
	for a in victims:
		if not hit.is_empty():
			var h: Dictionary = hit.duplicate(true)
			h["amount"] = float(hit.get("amount", 0.0)) * dt / max(tick, 0.05)
			h["kind"] = "aoe"
			h["dot"] = true
			h["pos"] = a.global_position
			h["no_flinch"] = true
			Hits.deliver(a, h)
		for b in buildup.keys():
			if a.get("statuses"):
				a.statuses.add(b, float(buildup[b]) * dt)
		if slow > 0.0 and a.get("statuses"):
			a.statuses.apply("slow", tick + 0.2, slow)
		if macula_per_s > 0.0 and a.has_method("add_macula"):
			a.add_macula(macula_per_s * dt)
		if macula_per_s < 0.0 and a.has_method("add_macula"):
			a.add_macula(macula_per_s * dt)
	if heal_allies_pct_s > 0.0:
		var allies := Hits.hostiles_of("enemy" if faction == "player" else "player")
		for al in allies:
			if al.global_position.distance_to(global_position) <= radius and al.has_method("heal"):
				al.heal(al.max_hp() * heal_allies_pct_s * dt)
	if once and victims.size() > 0:
		end()


func _trigger(victim: Object) -> void:
	if ended:
		return
	if on_trigger.is_valid():
		on_trigger.call(self, victim)
	if kind == "mine":
		FX.burst(global_position, "fire", 24, 0.14, 6.0)
		FX.ring(global_position, radius, Color("#E06020"))
		Audio.play("explosion", global_position)
		for a in Hits.actors_in(global_position, radius, faction):
			var h: Dictionary = hit.duplicate(true)
			h["kind"] = "aoe"
			h["pos"] = global_position
			h["dir"] = (a.global_position - global_position).normalized()
			Hits.deliver(a, h)
	elif kind == "trap" and victim:
		var h2: Dictionary = hit.duplicate(true)
		h2["pos"] = global_position
		Hits.deliver(victim, h2)
		if victim.get("statuses"):
			var root_s := float(data.get("root_s", 3.0))
			if victim.has_method("is_heavy") and victim.is_heavy():
				root_s = float(data.get("heavy_root_s", 1.5))
			victim.statuses.apply("rooted", root_s)
			victim.statuses.add("bleed", float(data.get("bleed", 40)))
		Audio.play("trap_snap", global_position)
		FX.burst(global_position, "blood", 10)
		if data.get("poison_cloud", false):
			AreaEffect.create("poison_cloud", global_position, {"faction": faction, "radius": float(data.get("cloud_radius", 3.0)), "duration": float(data.get("cloud_s", 4.0)), "buildup": {"poison": 30.0}})
	end()


func end() -> void:
	if ended:
		return
	ended = true
	if on_end.is_valid():
		on_end.call(self)
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3(1, 0.01, 1), 0.3)
	tw.tween_callback(queue_free)
