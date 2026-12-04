## Projétil genérico: flechas, virotes, facas, bolas de fogo, estilhaços de osso, orbes, bombas
## arremessadas e projéteis inimigos. Física simples com gravidade opcional, perseguição (orbes),
## perfuração, explosão em área e flechas que ficam cravadas (e podem ser recuperadas).
class_name Projectile
extends Node3D

const MASK_WORLD := 1
const MASK_PLAYER := 2
const MASK_ACTORS := 4

var vel := Vector3.ZERO
var gravity := 0.0
var max_dist := 40.0
var traveled := 0.0
var hit: Dictionary = {}          # modelo do golpe (Hits)
var faction := "player"
var pierce := 0
var radius := 0.0                 # > 0: explode em área ao tocar
var homing: Node3D = null
var homing_turn := 2.0
var stick := false
var recover_item := ""
var recover_chance := 0.0
var drop_after := -1.0            # metros antes de começar a cair (Bola de Fogo)
var on_hit: Callable
var on_end: Callable
var kind := "arrow"
var hits_done: Array = []
var exclude: Array = []
var life := 8.0
var _stuck := false
var _stuck_t := 0.0
var trail: CPUParticles3D
var dead := false
var mask := 7


static func spawn(k: String, from: Vector3, dir: Vector3, speed: float, h: Dictionary, opts: Dictionary = {}) -> Projectile:
	var p := Projectile.new()
	p.kind = k
	p.vel = dir.normalized() * speed
	p.hit = h
	p.faction = str(opts.get("faction", "player"))
	p.gravity = float(opts.get("gravity", 0.0))
	p.max_dist = float(opts.get("range", 40.0))
	p.pierce = int(opts.get("pierce", 0))
	p.radius = float(opts.get("radius", 0.0))
	p.homing = opts.get("homing", null)
	p.homing_turn = float(opts.get("homing_turn", 2.0))
	p.stick = bool(opts.get("stick", k in ["arrow", "bolt", "knife"]))
	p.recover_item = str(opts.get("recover_item", ""))
	p.recover_chance = float(opts.get("recover_chance", 0.0))
	p.drop_after = float(opts.get("drop_after", -1.0))
	p.mask = int(opts.get("mask", MASK_WORLD | MASK_PLAYER | MASK_ACTORS))
	p.life = float(opts.get("life", 8.0))
	if opts.has("on_hit"):
		p.on_hit = opts["on_hit"]
	if opts.has("on_end"):
		p.on_end = opts["on_end"]
	if opts.has("exclude"):
		p.exclude = opts["exclude"]
	FX.root().add_child(p)
	p.global_position = from
	p._build_visual(str(opts.get("color", "")))
	p._face()
	return p


func _build_visual(col: String) -> void:
	var mi := MeshInstance3D.new()
	var c := Color("#DCD6C8")
	match kind:
		"arrow", "bolt":
			var b := BoxMesh.new()
			b.size = Vector3(0.04, 0.04, 0.75 if kind == "arrow" else 0.5)
			mi.mesh = b
			mi.material_override = Shaders.world_mat(Color("#6A4A2A"))
			var tip := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = Vector3(0.06, 0.06, 0.1)
			tip.mesh = tb
			tip.position = Vector3(0, 0, -0.38 if kind == "arrow" else -0.25)
			tip.material_override = Shaders.world_mat(Color("#9A9AA2"))
			mi.add_child(tip)
			if hit.get("type", "") == "fire":
				tip.material_override = Shaders.glow_mat(Color("#E06020"))
		"knife":
			var b2 := BoxMesh.new()
			b2.size = Vector3(0.03, 0.08, 0.3)
			mi.mesh = b2
			mi.material_override = Shaders.world_mat(Color("#B8B8C0"))
		"bone":
			var b3 := BoxMesh.new()
			b3.size = Vector3(0.07, 0.07, 0.45)
			mi.mesh = b3
			mi.material_override = Shaders.glow_mat(Color("#E8DFCF"))
			c = Color("#7FBF5A")
		"rock", "junk", "bomb", "barrel", "table", "mud":
			var bb := BoxMesh.new()
			var s := 0.25
			if kind == "rock":
				s = 0.55
			elif kind == "barrel":
				s = 0.6
			elif kind == "table":
				bb.size = Vector3(2.4, 0.3, 1.2)
			if kind != "table":
				bb.size = Vector3(s, s, s)
			mi.mesh = bb
			var cc := {"rock": "#6A6A70", "junk": "#6A5A40", "bomb": "#2A2A30", "barrel": "#6A4A2A", "table": "#5A3E24", "mud": "#4A4A30"}
			mi.material_override = Shaders.world_mat(Color(str(cc.get(kind, "#6A6A70"))))
			if kind == "bomb":
				var fuse := OmniLight3D.new()
				fuse.light_color = Color("#FF9030")
				fuse.omni_range = 3.0
				add_child(fuse)
		_:
			# esferas mágicas: missile, fireball, orb, spark, web, shadow, light, holy
			var sm := SphereMesh.new()
			var r := 0.14
			match kind:
				"fireball":
					r = 0.3
					c = Color("#E06020")
				"missile", "shadow":
					r = 0.16
					c = Color("#8A4AB8")
				"orb", "light", "holy":
					r = 0.22
					c = Color("#FFF2C0")
				"spark", "lightning":
					r = 0.1
					c = Color("#C8E0FF")
				"web":
					r = 0.25
					c = Color("#DCEBF2")
				"ice":
					r = 0.18
					c = Color("#BFE3F2")
				"poison":
					r = 0.18
					c = Color("#7FBF5A")
				"hammer":
					r = 0.25
					c = Color("#F2D27A")
			if col != "":
				c = Color(col)
			sm.radius = r
			sm.height = r * 2.0
			sm.radial_segments = 6
			sm.rings = 3
			mi.mesh = sm
			mi.material_override = Shaders.glow_mat(c)
			var l := OmniLight3D.new()
			l.light_color = c
			l.omni_range = 4.0 if r > 0.2 else 2.5
			l.light_energy = 1.2
			add_child(l)
			trail = CPUParticles3D.new()
			trail.amount = 16
			trail.lifetime = 0.35
			var q := QuadMesh.new()
			q.size = Vector2(r * 0.8, r * 0.8)
			trail.mesh = q
			trail.material_override = Shaders.glow_mat(c.darkened(0.35))
			trail.gravity = Vector3.ZERO
			trail.initial_velocity_min = 0.0
			trail.initial_velocity_max = 0.3
			trail.local_coords = false
			add_child(trail)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _face() -> void:
	if vel.length() > 0.01:
		var up := Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT
		look_at(global_position + vel, up)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if _stuck:
		_stuck_t += delta
		if recover_item != "" and Game.player and is_instance_valid(Game.player):
			if Game.player.global_position.distance_to(global_position) < 1.8:
				Game.inv.add(recover_item, 1, false)
				Events.notify.emit(T.t("combat.arrow_recovered"), "loot")
				queue_free()
				return
		if _stuck_t > DB.cfgf("world.arrow_stick_s", 30):
			queue_free()
		return
	if faction != "player":
		delta *= Hits.world_time
	life -= delta
	if life <= 0.0:
		_finish(global_position, null)
		return
	if homing and is_instance_valid(homing) and (not homing.has_method("is_alive") or homing.is_alive()):
		var aim: Vector3 = homing.global_position + Vector3(0, 1.0, 0)
		var want := (aim - global_position).normalized() * vel.length()
		vel = vel.lerp(want, clamp(homing_turn * delta, 0.0, 1.0))
	var g := gravity
	if drop_after >= 0.0 and traveled > drop_after:
		g = max(g, 9.8)
	vel.y -= g * delta
	var step := vel * delta
	var from := global_position
	var to := from + step
	var space := get_world_3d().direct_space_state
	var excl: Array = exclude.duplicate()
	for i in range(4):
		var q := PhysicsRayQueryParameters3D.create(from, to, mask)
		q.exclude = excl
		q.collide_with_areas = false
		var res := space.intersect_ray(q)
		if res.is_empty():
			break
		var col: Object = res["collider"]
		var pos: Vector3 = res["position"]
		if col and col.has_method("take_hit"):
			var fac: String = str(col.get("faction")) if col.get("faction") != null else "neutral"
			if fac == faction or col in hits_done or (col.has_method("is_alive") and not col.is_alive()):
				excl.append(col.get_rid())
				continue
			if radius > 0.0:
				_explode(pos)
				return
			_hit_target(col, pos)
			hits_done.append(col)
			if pierce > 0:
				pierce -= 1
				excl.append(col.get_rid())
				continue
			_finish(pos, col)
			return
		# chão, parede, árvore: projétil para
		if radius > 0.0:
			_explode(pos)
			return
		if on_hit.is_valid():
			on_hit.call(null, pos)
		_stick_at(pos, res.get("normal", Vector3.UP))
		return
	global_position = to
	traveled += step.length()
	_face()
	if traveled > max_dist + (20.0 if gravity > 0.0 else 0.0):
		if radius > 0.0:
			_explode(global_position)
		else:
			_finish(global_position, null)


func _hit_target(col: Object, pos: Vector3) -> void:
	var h := hit.duplicate(true)
	h["pos"] = pos
	h["dir"] = vel.normalized()
	h["kind"] = h.get("kind", "ranged")
	if col.has_method("weak_mult_at"):
		var wk: Array = col.weak_mult_at(pos, h)
		h["weak"] = float(h.get("weak", 1.0)) * float(wk[0])
		h["zone"] = wk[1]
	if Game.player and is_instance_valid(Game.player):
		h["range_m"] = Game.player.global_position.distance_to(pos)
	Hits.deliver(col, h)
	if on_hit.is_valid():
		on_hit.call(col, pos)
	if kind in ["arrow", "bolt"] and recover_item != "" and randf() < recover_chance and col.has_method("add_recoverable"):
		col.add_recoverable(recover_item)


func _explode(pos: Vector3) -> void:
	var r := radius
	var c := {"fireball": "fire", "bomb": "fire", "barrel": "fire", "ice": "ice", "poison": "poison", "mud": "poison", "shadow": "shadow", "light": "light", "holy": "light"}
	FX.burst(pos, str(c.get(kind, "dust")), 26, 0.14, 6.0)
	FX.flash_light(pos, Color("#E06020") if kind in ["fireball", "bomb", "barrel"] else Color("#C8C0FF"), r * 2.5, 0.25)
	FX.ring(pos, r, Color("#E06020") if kind in ["fireball", "bomb", "barrel"] else Color("#8A4AB8"), 0.3)
	Audio.play("explosion" if kind in ["bomb", "barrel"] else "fireball_hit", pos)
	for a in Hits.actors_in(pos, r, faction):
		if a in hits_done:
			continue
		var h := hit.duplicate(true)
		h["pos"] = pos
		h["dir"] = (a.global_position - pos).normalized()
		h["kind"] = "aoe"
		var d: float = a.global_position.distance_to(pos)
		if d > r * 0.5:
			h["amount"] = float(h.get("amount", 0.0)) * 0.7
		Hits.deliver(a, h)
	Hits.hit_breakables(pos, r, hit)
	if Game.player and is_instance_valid(Game.player):
		Game.player.noise_event(pos, Hits.ai_f("hearing.explosion", 35))
	if on_hit.is_valid():
		on_hit.call(null, pos)
	_finish(pos, null)


func _stick_at(pos: Vector3, normal: Vector3) -> void:
	if stick and kind in ["arrow", "bolt", "knife"]:
		_stuck = true
		global_position = pos - vel.normalized() * 0.2
		if trail:
			trail.emitting = false
		FX.burst(pos, "dust", 4, 0.05, 1.5)
		Audio.play("arrow_hit", pos, -6.0)
		if randf() >= recover_chance:
			recover_item = ""
		return
	FX.burst(pos, "dust" if kind in ["rock", "junk", "table"] else "spark", 8, 0.08, 2.5)
	_finish(pos, null)


func _finish(pos: Vector3, col: Object) -> void:
	if dead:
		return
	dead = true
	if on_end.is_valid():
		on_end.call(pos, col)
	queue_free()
