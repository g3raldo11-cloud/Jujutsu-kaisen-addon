## Chefe (seção 12): fases com troca de ataques, transição invulnerável, ondas de reforços,
## barreira na arena, barra de vida e música por camadas, e a mecânica própria de cada chefe:
## Grizzik (montaria Bolota com correntes, fogo na arena), Afogada-Mãe (cheia, redemoinho, coração),
## Mãe-Tecelã (crias, braseiros, escuridão), Bispo Sem Rosto (sinos, crescimento, Mácula),
## Grok (devorar goblins das jaulas, joelhos) e o Arauto da Fenda (cristais, espelho, olho).
class_name Boss
extends Enemy

var boss_id := ""
var bdef: Dictionary = {}
var phase := 0
var phases: Array = []
var arena_c := Vector3.ZERO
var arena_r := 20.0
var engaged := false
var transition_t := 0.0
var wave_t := 0.0
var spawn_t := 0.0
var barrier: StaticBody3D
var adds: Array = []
var mount_rig: Rig
var mount_hp := 0.0
var mount_hp_max := 0.0
var chain_hp: Array = []
var betray_t := 0.0
var fire_r := 0.0
var fire_fx: AreaEffect
var bells: Array = []
var bell_t := 0.0
var crystals: Array = []
var vulnerable_t := 0.0
var heart_t := 0.0
var crown_used := {}
var eat_t := 0.0
var flood_level := -100.0
var flood_mesh: MeshInstance3D
var braziers: Array = []
var used_abilities := {}
var start_pos := Vector3.ZERO
var flee_done := false
var eye_mesh: MeshInstance3D


func is_boss() -> bool:
	return true


func is_heavy() -> bool:
	return true


func setup_boss(bid: String, center: Vector3, r: float) -> void:
	boss_id = bid
	bdef = DB.bosses.get(bid, {})
	phases = bdef.get("phases", [])
	arena_c = center
	arena_r = r
	var fam := str(bdef.get("family", "goblin"))
	var spd := {"goblin": [3.2, 6.5], "corrupted": [2.4, 4.5], "beast": [3.5, 7.0], "ogre": [2.6, 5.0], "rift": [3.2, 6.0]}
	var sp: Array = spd.get(fam, [3.0, 5.5])
	var d := {
		"id": bid, "name": bdef.get("name", bid), "family": fam, "level": int(bdef.get("level", 10)),
		"hp": float(bdef.get("hp", 1000)), "posture": float(bdef.get("posture", 200)), "defense": float(bdef.get("defense", 40)),
		"resist": bdef.get("resist", {}), "xp": float(bdef.get("xp", 1000)), "weakpoints": bdef.get("weakpoints", {}),
		"model": bdef.get("model", {}), "speed": {"walk": sp[0], "run": sp[1]}, "attacks": phases[0].get("attacks", []) if phases.size() > 0 else [],
		"behavior": {}, "immune": bdef.get("immune", []), "sfx": "boss_" + fam,
	}
	setup(bid, Game.ng_level(int(bdef.get("level", 10))), {"def": d, "uid": "boss_" + bid})
	display_name = str(bdef.get("name", bid))
	statuses.immune.append("fear")
	start_pos = global_position
	home = center
	ai_state = "idle"
	match boss_id:
		"grizzik":
			_setup_grizzik()
		"faceless_bishop":
			pass
		"weaver_mother":
			_setup_braziers()
		"rift_herald":
			pass
	Events.player_death.connect(_on_player_death)


func title() -> String:
	return str(bdef.get("title", ""))


func bars() -> int:
	return int(bdef.get("bars", 1))


# =============================================================== laço
func _physics_process(delta: float) -> void:
	if dead:
		_corpse(delta)
		return
	var raw_delta := delta
	# a câmera lenta do mundo também vale para os chefes (Enemy escala o próprio delta)
	delta *= Hits.world_time
	if not engaged:
		_wait_for_player()
		if not engaged:
			rig.play("idle")
			return
	if transition_t > 0.0:
		transition_t -= delta
		invuln = true
		rig.play("cast")
		velocity = Vector3(0, velocity.y - 20.0 * delta, 0)
		move_and_slide()
		if transition_t <= 0.0:
			invuln = false
		return
	_phase_mechanics(delta)
	super._physics_process(raw_delta)
	# o chefe nunca sai da arena
	var off := global_position - arena_c
	off.y = 0
	if off.length() > arena_r + 2.0:
		global_position = arena_c + off.normalized() * (arena_r + 1.5) + Vector3(0, global_position.y - arena_c.y, 0)


func _wait_for_player() -> void:
	var p: Node3D = Game.player
	if p == null or not is_instance_valid(p) or not p.is_alive():
		return
	var d := Vector2(p.global_position.x - arena_c.x, p.global_position.z - arena_c.z).length()
	if d < arena_r - 2.0:
		_engage()


func _engage() -> void:
	engaged = true
	target = Game.player
	ai_state = "combat"
	awareness = 2.0
	global_cd = 2.0
	_build_barrier()
	Events.boss_started.emit(self)
	Audio.boss_layers = 1
	Audio.set_intensity(2.0)
	Audio.stinger("boss")
	var intro := str(bdef.get("intro", ""))
	if intro != "":
		Events.subtitle.emit(display_name, intro, 5.0)
	if bdef.has("weather") and Game.world and Game.world.get("sky"):
		Game.world.sky.set_weather(str(bdef["weather"]))
	_enter_phase(0, false)


func _build_barrier() -> void:
	if barrier:
		return
	barrier = StaticBody3D.new()
	barrier.collision_layer = 1
	barrier.collision_mask = 0
	var segs := 20
	var rr := arena_r + 3.0
	for i in range(segs):
		var a := TAU * i / segs
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(TAU * rr / segs + 0.6, 10.0, 0.8)
		cs.shape = bs
		cs.position = Vector3(cos(a) * rr, 4.0, sin(a) * rr)
		cs.rotation.y = -a + PI * 0.5
		barrier.add_child(cs)
	var fx := CPUParticles3D.new()
	fx.amount = 160
	fx.lifetime = 2.0
	var q := QuadMesh.new()
	q.size = Vector2(0.25, 0.25)
	fx.mesh = q
	fx.material_override = Shaders.glow_mat(Color("#8A4AB8") if boss_id in ["rift_herald", "faceless_bishop"] else Color("#C89050"))
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fx.emission_ring_axis = Vector3.UP
	fx.emission_ring_radius = rr
	fx.emission_ring_inner_radius = rr - 0.3
	fx.emission_ring_height = 1.0
	fx.direction = Vector3.UP
	fx.gravity = Vector3(0, 0.8, 0)
	fx.initial_velocity_min = 0.5
	fx.initial_velocity_max = 1.5
	barrier.add_child(fx)
	get_parent().add_child(barrier)
	barrier.global_position = arena_c


func _remove_barrier() -> void:
	if barrier and is_instance_valid(barrier):
		barrier.queue_free()
	barrier = null


# =============================================================== fases
func _phase_def() -> Dictionary:
	if phase < phases.size():
		return phases[phase]
	return {}


func _enter_phase(i: int, with_transition: bool = true) -> void:
	phase = i
	var pd := _phase_def()
	attacks = (pd.get("attacks", []) as Array).duplicate(true)
	if pd.get("mirror_class", false):
		attacks = _mirror_attacks()
	speed_mult = float(pd.get("speed_mult", 1.0))
	atk_speed_mult = 1.0 + (float(pd.get("speed_mult", 1.0)) - 1.0) * 0.5
	wave_t = 0.0
	spawn_t = 0.0
	if with_transition:
		var tr: Array = DB.raw.get("bosses", {}).get("rules", {}).get("transition_s", [1.5, 3.0])
		transition_t = randf_range(float(tr[0]), float(tr[1]))
		_cancel_attack()
		FX.ring(global_position, 8.0, Color("#B8242A"))
		Audio.play("roar", global_position)
		if Game.player and Game.player.has_method("shake"):
			Game.player.shake(0.3, 0.6)
	Events.boss_phase.emit(self, phase + 1)
	Audio.boss_layers = phase + 1
	var pname := str(pd.get("name", ""))
	if pname != "":
		Events.notify.emit(T.t("boss.phase", [phase + 1, pname]), "bad")
	# entrada de cada fase
	match boss_id:
		"grizzik":
			if phase == 1:
				_dismount()
			if phase == 2:
				fire_r = arena_r
		"drowned_mother":
			if pd.get("flood", false):
				_start_flood()
		"faceless_bishop":
			if phase == 1:
				_spawn_bells()
			if phase == 2:
				var g: float = float(pd.get("grow", 5.0)) / max(height, 0.5)
				var tw := create_tween()
				tw.tween_property(rig, "scale", Vector3.ONE * g, 1.5)
				height *= g
				for b in bells:
					if is_instance_valid(b):
						b.end()
				bells.clear()
		"weaver_mother":
			if pd.get("darkness", false) and Game.main and Game.main.has_method("fx"):
				Game.main.fx("dark", 0.6)
		"rift_herald":
			if phase == 0:
				_spawn_crystals()
			if pd.get("form", "") == "eye":
				_eye_form()


func _check_phase() -> void:
	if phase + 1 >= phases.size():
		return
	var until := float(_phase_def().get("until_hp", 0.0))
	if boss_id == "grizzik" and phase == 0:
		return
	if hp <= hp_max * until:
		_enter_phase(phase + 1)


func _phase_mechanics(delta: float) -> void:
	var pd := _phase_def()
	var p: Node3D = Game.player
	if vulnerable_t > 0.0:
		vulnerable_t -= delta
	if heart_t > 0.0:
		heart_t -= delta
	# ondas
	var wv: Dictionary = pd.get("waves", {})
	if not wv.is_empty():
		wave_t += delta
		if wave_t >= float(wv.get("every", 30)):
			wave_t = 0.0
			_spawn_adds(str(wv.get("enemy", "goblin_raider")), int(wv.get("count", 2)))
	var spn: Dictionary = pd.get("spawn", {})
	if not spn.is_empty():
		spawn_t += delta
		if spawn_t >= float(spn.get("every", 20)):
			spawn_t = 0.0
			_spawn_spiderlings(spn)
	# Mácula contínua (Bispo fase 3, Arauto fase 3)
	var mps := float(pd.get("macula_per_s", 0.0))
	if mps > 0.0 and p and is_instance_valid(p) and p.has_method("add_macula"):
		p.add_macula(mps * delta)
	match boss_id:
		"grizzik":
			_grizzik_tick(delta)
		"drowned_mother":
			_drowned_tick(delta)
		"faceless_bishop":
			_bishop_tick(delta)
		"grok":
			_grok_tick(delta)
		"rift_herald":
			_herald_tick(delta)


func _spawn_adds(eid: String, n: int) -> void:
	adds = adds.filter(func(e): return is_instance_valid(e) and e.is_alive())
	if adds.size() >= 6:
		return
	for i in range(n):
		var a := randf() * TAU
		var pos := arena_c + Vector3(cos(a), 0, sin(a)) * (arena_r * 0.8)
		if Game.world and Game.world.has_method("spawn_enemy"):
			var e: Node = Game.world.spawn_enemy(eid, max(1, level - 3), Hits.ground_at(pos), {"alerted": true})
			if e:
				adds.append(e)
				FX.burst(e.global_position + Vector3(0, 1, 0), "smoke", 10, 0.3, 2.0)


func _spawn_spiderlings(spn: Dictionary) -> void:
	adds = adds.filter(func(e): return is_instance_valid(e) and e.is_alive())
	if adds.size() >= 8:
		return
	var base: Dictionary = (DB.enemies.get("weaver_spider", {}) as Dictionary).duplicate(true)
	base["id"] = "spiderling"
	base["name"] = T.t("enemy.spiderling")
	base["hp"] = float(spn.get("hp", 40))
	base["xp"] = 5
	base["level"] = level
	base["loot"] = []
	base["gold"] = [0, 0]
	var md: Dictionary = base.get("model", {})
	md["height"] = 0.6
	base["model"] = md
	var atks: Array = []
	for a in base.get("attacks", []):
		if str(a.get("kind", "")) == "melee":
			var b: Dictionary = a.duplicate()
			b["damage"] = float(spn.get("damage", 20))
			atks.append(b)
	if atks.is_empty():
		atks.append({"id": "bite", "damage": float(spn.get("damage", 20)), "type": "pierce", "warning": 0.35, "range": 1.2, "kind": "melee"})
	base["attacks"] = atks
	for i in range(int(spn.get("count", 6))):
		var a2 := randf() * TAU
		var pos := Hits.ground_at(arena_c + Vector3(cos(a2), 0, sin(a2)) * (arena_r * 0.7))
		var e := Enemy.new()
		get_parent().add_child(e)
		e.global_position = pos + Vector3(0, 0.3, 0)
		e.setup("weaver_spider", level, {"def": base, "alerted": true, "no_gear": true})
		adds.append(e)


# =============================================================== Grizzik
func _setup_grizzik() -> void:
	var mount: Dictionary = phases[0].get("mount", {})
	mount_hp_max = float(mount.get("hp", 1200)) * Game.difficulty_v("enemy_hp", 1.0)
	mount_hp = mount_hp_max
	for i in range(int(mount.get("chains", 3))):
		chain_hp.append(float(mount.get("chain_hp", 150)))
	mount_rig = Rig.new()
	add_child(mount_rig)
	mount_rig.setup(DB.enemies.get("ogre_brute", {}).get("model", {"body": "ogre", "height": 3.0}))
	rig.position.y = mount_rig.height * 0.78
	rig.rotation.y = 0.0
	radius = 1.2


func _dismount() -> void:
	if mount_rig:
		mount_rig.play("death")
		var mr := mount_rig
		var tw := create_tween()
		tw.tween_interval(1.2)
		tw.tween_callback(func():
			if is_instance_valid(mr):
				mr.reparent(get_parent())
		)
		mount_rig = null
	var tw2 := create_tween()
	tw2.tween_property(rig, "position:y", 0.0, 0.5)
	radius = 0.5
	Events.subtitle.emit(display_name, T.t("boss.grizzik_dismount"), 3.0)


func _grizzik_tick(delta: float) -> void:
	if phase == 0 and mount_rig:
		mount_rig.speed = Vector2(velocity.x, velocity.z).length()
		mount_rig.play(rig.state if rig.state in ["windup", "windup_heavy", "strike", "strike_heavy"] else ("walk" if mount_rig.speed > 0.3 else "idle"))
		rig.play("sit" if not rig.state in ["throw", "aim"] else rig.state)
		if betray_t > 0.0:
			betray_t -= delta
			hp -= hp_max * 0.01 * delta * 6.0
			if betray_t <= 0.0:
				_enter_phase(1)
	if phase == 2:
		var pd := _phase_def()
		var af: Dictionary = pd.get("arena_fire", {})
		fire_r = max(float(af.get("min_radius", 8)), fire_r - float(af.get("shrink_per_s", 0.08)) * (arena_r - 8.0) * delta)
		var p: Node3D = Game.player
		if p and is_instance_valid(p):
			var d := Vector2(p.global_position.x - arena_c.x, p.global_position.z - arena_c.z).length()
			if d > fire_r:
				p.environment_damage(float(af.get("dps", 30)) * delta * Game.difficulty_v("enemy_damage", 1.0), "fire")
				if p.get("statuses"):
					p.statuses.add("burn", 25.0 * delta)
		if Engine.get_physics_frames() % 6 == 0:
			for i in range(3):
				var a := randf() * TAU
				FX.burst(arena_c + Vector3(cos(a) * fire_r, 0.3, sin(a) * fire_r), "fire", 4, 0.14, 2.0)
		var fb := float(pd.get("flee_below", 0.0))
		if fb > 0.0 and hp < hp_max * fb and not flee_done:
			flee_done = true
			ai_state = "flee"
			flee_t = 3.5
			Events.subtitle.emit(display_name, T.t("boss.grizzik_flee"), 3.0)


# =============================================================== Afogada-Mãe
func _start_flood() -> void:
	flood_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = arena_r + 2.0
	cm.bottom_radius = arena_r + 2.0
	cm.height = 0.1
	cm.radial_segments = 24
	flood_mesh.mesh = cm
	var m := ShaderMaterial.new()
	m.shader = Shaders.shader("water")
	m.set_shader_parameter("deep", Color("#1E2A26"))
	m.set_shader_parameter("shallow", Color("#3A4A44"))
	flood_mesh.material_override = m
	get_parent().add_child(flood_mesh)
	flood_mesh.global_position = arena_c + Vector3(0, -0.5, 0)
	var tw := create_tween()
	tw.tween_property(flood_mesh, "global_position:y", arena_c.y + 0.5, 4.0)


func _drowned_tick(delta: float) -> void:
	var p: Node3D = Game.player
	if p == null or not is_instance_valid(p):
		return
	if flood_mesh and p.get("statuses"):
		p.statuses.apply("slow", 0.3, 0.2)
		p.statuses.apply("wet", 1.0)
	var pd := _phase_def()
	var vx: Dictionary = pd.get("vortex", {})
	if not vx.is_empty() and p.has_method("push"):
		var to := arena_c - p.global_position
		to.y = 0
		if to.length() > 1.5:
			p.push(to.normalized() * float(vx.get("pull", 1.6)) * delta * 2.0)
		if Engine.get_physics_frames() % 8 == 0:
			FX.burst(arena_c + Vector3(randf_range(-6, 6), 0.4, randf_range(-6, 6)), "water", 3, 0.1, 2.0)


# =============================================================== Mãe-Tecelã
func _setup_braziers() -> void:
	var n := int(bdef.get("braziers", 4))
	for i in range(n):
		var a := TAU * i / n + 0.4
		var pos := Hits.ground_at(arena_c + Vector3(cos(a), 0, sin(a)) * (arena_r * 0.75))
		var it := Interactable.make("brazier", "brazier_%d" % i, T.t("prompt.brazier"), {"boss": self}, 0.6, 1.2)
		get_parent().add_child(it)
		it.global_position = pos
		it.set_visual(Models.prop_mesh("campfire"))
		braziers.append(it)


func light_brazier(it: Interactable) -> void:
	if not it.enabled:
		return
	it.enabled = false
	var dur := float(bdef.get("brazier_ground_s", 15))
	AreaEffect.create("fire", it.global_position, {"faction": "player", "radius": 4.0, "duration": dur, "hit": Hits.player_hit("pm", 30, "fire", {"posture_abs": 0.0}), "buildup": {"burn": 30.0}})
	FX.flash_light(it.global_position + Vector3(0, 1, 0), Color("#E06020"), 10.0, 1.0)
	Audio.play("fire_ignite", it.global_position)
	get_tree().create_timer(dur + 10.0).timeout.connect(func():
		if is_instance_valid(it):
			it.enabled = true
	)


# =============================================================== Bispo Sem Rosto
func _spawn_bells() -> void:
	var n := int(bdef.get("bells", 4))
	for i in range(n):
		var a := TAU * i / n
		var pos := arena_c + Vector3(cos(a), 0, sin(a)) * (arena_r * 0.7)
		var b := AreaEffect.create("totem", pos, {"faction": "enemy", "radius": 6.0, "duration": 0.0, "hp": float(bdef.get("bell_hp", 300)) * Game.difficulty_v("enemy_hp", 1.0), "tick": 999.0})
		for c in b.visual.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).mesh = Models.prop_mesh("bell")
				(c as MeshInstance3D).scale = Vector3.ONE * 1.6
		bells.append(b)


func _bishop_tick(delta: float) -> void:
	bells = bells.filter(func(b): return is_instance_valid(b) and not b.ended)
	var br: Dictionary = _phase_def().get("bells_ring", {})
	if br.is_empty() or bells.is_empty():
		return
	bell_t += delta
	if bell_t >= float(br.get("every", 6)):
		bell_t = 0.0
		for b in bells:
			FX.ring(b.global_position, float(br.get("radius", 6)), Color("#E8C070"))
			Audio.play("bell", b.global_position, 0.0, randf_range(0.7, 1.0))
			for v in Hits.actors_in(b.global_position, float(br.get("radius", 6)), "enemy"):
				if v.get("statuses"):
					v.statuses.apply("stun", float(br.get("stun", 1.5)))
		if _phase_def().get("teleport_bells", false) and bells.size() > 0:
			var bb: Node3D = bells[randi() % bells.size()]
			FX.burst(global_position + Vector3(0, 1.5, 0), "shadow", 24, 0.2, 3.0)
			global_position = Hits.ground_at(bb.global_position + Vector3(2.0, 0, 0))
			FX.burst(global_position + Vector3(0, 1.5, 0), "shadow", 24, 0.2, 3.0)


# =============================================================== Grok
func _grok_tick(delta: float) -> void:
	var eg: Dictionary = _phase_def().get("eat_goblin", {})
	if eg.is_empty():
		return
	eat_t += delta
	if eat_t >= float(eg.get("every", 45)):
		eat_t = 0.0
		var caged := 0
		for k in Game.w()["interacted"].keys():
			if str(k).begins_with("gf_cage"):
				caged += 1
		var total := int(bdef.get("cages", 6))
		if caged >= total:
			Events.subtitle.emit(display_name, T.t("boss.grok_hungry"), 3.0)
			return
		heal(hp_max * float(eg.get("heal_pct", 0.05)))
		_cancel_attack()
		rig.play("cast")
		_anim_lock = 1.5
		FX.burst(head_point(), "blood", 30, 0.14, 3.0)
		Events.subtitle.emit(display_name, T.t("boss.grok_eats"), 3.0)
		Audio.play("ogre_eat", global_position)


# =============================================================== Arauto da Fenda
func _spawn_crystals() -> void:
	var cd: Dictionary = bdef.get("crystals", {})
	var n := int(cd.get("count", 4))
	for i in range(n):
		var a := TAU * i / n + PI * 0.25
		var pos := Hits.ground_at(arena_c + Vector3(cos(a), 0, sin(a)) * (arena_r * 0.85))
		var it := Interactable.make("crystal", "herald_crystal_%d" % i, T.t("prompt.crystal"), {"boss": self, "hold": float(cd.get("interact_s", 2.0))}, 0.8, 2.0)
		get_parent().add_child(it)
		it.global_position = pos
		it.set_visual(Models.prop_mesh("crystal", i % 2), Shaders.glow_mat(Color("#C2307A"), 0.1), 1.8)
		crystals.append(it)


func light_crystal(it: Interactable) -> void:
	if not it.enabled:
		return
	it.enabled = false
	it.set_visual(Models.prop_mesh("crystal", 0), Shaders.glow_mat(Color("#FFD070"), 0.05), 1.8)
	var cd: Dictionary = bdef.get("crystals", {})
	var h := {"amount": float(cd.get("damage", 2000)), "type": "light", "level": Game.level(), "source": Game.player, "faction": "player", "mult": 1.0, "posture": 60.0, "kind": "crystal", "dot": true, "true_dot": true}
	take_hit(h)
	FX.beam(it.global_position + Vector3(0, 2, 0), aim_point(), Color("#FFD070"), 0.6, 0.3)
	Audio.play("lantern_light", it.global_position)
	var lit := 0
	for c in crystals:
		if is_instance_valid(c) and not c.enabled:
			lit += 1
	if lit >= crystals.size():
		vulnerable_t = float(cd.get("all_lit_vulnerable_s", 15))
		Events.notify.emit(T.t("boss.herald_vulnerable"), "good")
		rig.flash(Color("#FFD070"), 1.0)
		get_tree().create_timer(vulnerable_t + 20.0).timeout.connect(func():
			for c2 in crystals:
				if is_instance_valid(c2):
					c2.enabled = true
					c2.set_visual(Models.prop_mesh("crystal", 0), Shaders.glow_mat(Color("#C2307A"), 0.1), 1.8)
		)


func _herald_tick(_delta: float) -> void:
	if phase == 2 and Engine.get_physics_frames() % 20 == 0:
		FX.burst(arena_c + Vector3(randf_range(-arena_r, arena_r), 0.2, randf_range(-arena_r, arena_r)), "macula", 4, 0.12, 2.0)


func _mirror_attacks() -> Array:
	var cls := str(Game.state["player"]["class_id"])
	var lv_d := 180.0
	match cls:
		"warrior":
			return [
				{"id": "m_charge", "name": "Investida", "damage": lv_d, "type": "impact", "warning": 0.9, "range": 18.0, "kind": "charge", "cooldown": 6},
				{"id": "m_seismic", "name": "Golpe Sísmico", "damage": lv_d * 1.1, "type": "impact", "warning": 1.0, "range": 6.0, "kind": "aoe", "knockdown": true, "cooldown": 8},
				{"id": "m_whirl", "name": "Turbilhão", "damage": lv_d * 0.5, "type": "slash", "warning": 0.6, "range": 3.5, "kind": "combo", "hits": 5, "interval": 0.25},
			]
		"mage":
			return [
				{"id": "m_fireball", "name": "Bola de Fogo", "damage": lv_d, "type": "fire", "warning": 0.8, "range": 30.0, "kind": "projectile", "proj_speed": 24, "radius": 3.0, "buildup": {"burn": 30}},
				{"id": "m_nova", "name": "Nova Congelante", "damage": lv_d * 0.7, "type": "ice", "warning": 1.0, "range": 6.0, "kind": "aoe", "buildup": {"freeze": 60}, "cooldown": 10},
				{"id": "m_chain", "name": "Corrente de Raios", "damage": lv_d * 0.8, "type": "lightning", "warning": 0.7, "range": 25.0, "kind": "spread", "count": 3, "spread_deg": 20, "proj_speed": 40},
			]
		"archer":
			return [
				{"id": "m_volley", "name": "Saraivada", "damage": lv_d * 0.6, "type": "pierce", "warning": 0.7, "range": 35.0, "kind": "spread", "count": 5, "spread_deg": 30, "proj_speed": 40},
				{"id": "m_rain", "name": "Chuva de Flechas", "damage": lv_d * 0.8, "type": "pierce", "warning": 1.2, "range": 35.0, "kind": "ground_aoe", "count": 4, "radius": 3.5},
				{"id": "m_back", "name": "Salto para Trás", "damage": lv_d * 0.6, "type": "pierce", "warning": 0.3, "range": 4.0, "kind": "dodge_counter", "cooldown": 6},
			]
		"rogue":
			return [
				{"id": "m_step", "name": "Passo das Sombras", "damage": 0, "type": "none", "warning": 0.4, "range": 30.0, "kind": "teleport", "cooldown": 6},
				{"id": "m_dance", "name": "Dança das Lâminas", "damage": lv_d * 0.5, "type": "slash", "warning": 0.5, "range": 3.0, "kind": "combo", "hits": 6, "interval": 0.18, "buildup": {"bleed": 15}},
				{"id": "m_knives", "name": "Facas", "damage": lv_d * 0.4, "type": "pierce", "warning": 0.4, "range": 25.0, "kind": "spread", "count": 5, "spread_deg": 25, "proj_speed": 45},
			]
		"cleric":
			return [
				{"id": "m_hammer", "name": "Martelo Sagrado", "damage": lv_d, "type": "shadow", "warning": 0.7, "range": 20.0, "kind": "projectile", "proj_speed": 22},
				{"id": "m_pillar", "name": "Pilar Invertido", "damage": lv_d * 1.2, "type": "shadow", "warning": 1.0, "range": 30.0, "kind": "ground_aoe", "count": 2, "radius": 4.0},
				{"id": "m_heal", "name": "Bênção Invertida", "damage": 0, "type": "none", "warning": 1.5, "range": 50.0, "kind": "self_heal", "heal_pct": 0.05, "interruptible": true, "interrupt_damage": 200, "cooldown": 20},
			]
		_:
			return [
				{"id": "m_spear", "name": "Lança de Osso", "damage": lv_d, "type": "pierce", "warning": 0.6, "range": 30.0, "kind": "projectile", "proj_speed": 35},
				{"id": "m_raise", "name": "Erguer Mortos", "damage": 0, "type": "none", "warning": 1.0, "range": 50.0, "kind": "summon", "summon": "hollow_knight", "count": 2, "cooldown": 25},
				{"id": "m_plague", "name": "Praga", "damage": 40, "type": "poison", "warning": 1.0, "range": 25.0, "kind": "pools", "count": 3, "dps": 50, "duration": 6},
			]


func _eye_form() -> void:
	rig.visible = false
	eye_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.2
	sm.height = 4.4
	sm.radial_segments = 10
	sm.rings = 6
	eye_mesh.mesh = sm
	eye_mesh.material_override = Shaders.glow_mat(Color("#2A0E2E"))
	eye_mesh.position.y = 4.0
	add_child(eye_mesh)
	var iris := MeshInstance3D.new()
	var im := SphereMesh.new()
	im.radius = 0.9
	im.height = 1.8
	im.radial_segments = 8
	im.rings = 4
	iris.mesh = im
	iris.material_override = Shaders.glow_mat(Color("#C2307A"), 0.1)
	iris.position = Vector3(0, 0, -1.7)
	eye_mesh.add_child(iris)
	height = 6.0
	speed_mult = 0.0


## Ataques que dependem da arena: Decreto (só alguns pontos seguros) e Tentáculos na borda.
func _execute_arena(a: Dictionary, h: Dictionary) -> void:
	var k := str(a.get("kind", ""))
	if k == "arena_aoe":
		var safe: Array = cur_attack.get("_safe", [])
		for v in Hits.actors_in(arena_c, arena_r + 2.0, faction):
			var ok := false
			for s in safe:
				if Vector2(v.global_position.x - s.x, v.global_position.z - s.z).length() < float(a.get("radius", 4.0)):
					ok = true
			if not ok:
				_deliver(v, h)
		FX.ring(arena_c, arena_r, Color("#8A4AB8"), 0.6)
		FX.burst(arena_c + Vector3(0, 1, 0), "macula", 40, 0.2, 10.0)
	elif k == "edge_slam":
		for i in range(int(a.get("count", 3))):
			var ang := randf() * TAU
			var from := arena_c + Vector3(cos(ang), 0, sin(ang)) * arena_r
			var dir := (arena_c - from).normalized()
			FX.telegraph_rect(from, dir, arena_r, 3.0, 0.01)
			for v in Hits.strip(from, dir, arena_r, 3.0, faction):
				_deliver(v, h)
			FX.burst(from + dir * arena_r * 0.5, "macula", 20, 0.15, 4.0)


func _begin_attack(a: Dictionary) -> void:
	used_abilities[str(a.get("id", ""))] = true
	super._begin_attack(a)
	var k := str(a.get("kind", ""))
	if k == "arena_aoe":
		var safe: Array = []
		for i in range(int(a.get("safe_spots", 3))):
			var ang := randf() * TAU
			var p := Hits.ground_at(arena_c + Vector3(cos(ang), 0, sin(ang)) * randf_range(4.0, arena_r * 0.8))
			safe.append(p)
			FX.telegraph_circle(p, float(a.get("radius", 4.0)), atk_t, Color(0.3, 0.8, 0.4, 0.35))
		cur_attack = cur_attack.duplicate()
		cur_attack["_safe"] = safe
		FX.telegraph_circle(arena_c, arena_r, atk_t, Color(0.5, 0.1, 0.4, 0.2))
	elif k == "edge_slam":
		pass


# =============================================================== dano e morte
func take_hit(h: Dictionary) -> float:
	if not engaged and not dead:
		_engage()
	if transition_t > 0.0:
		return 0.0
	# Grizzik montado: o dano vai para Bolota; golpes pelas costas quebram correntes
	if boss_id == "grizzik" and phase == 0 and mount_rig:
		var hh := h.duplicate()
		var from_behind := not _attacker_in_front(h)
		var amt := Stats.final_damage(float(h.get("amount", 0.0)) * float(h.get("mult", 1.0)) * (float(h.get("crit_mult", 1.5)) if h.get("crit", false) else 1.0), Hits.split_type(str(h.get("type", "impact")))[0], int(h.get("level", 1)), defense * 0.8, 0.0, 1.0, 1.0)
		if from_behind and chain_hp.size() > 0:
			for i in range(chain_hp.size()):
				if float(chain_hp[i]) > 0.0:
					chain_hp[i] = float(chain_hp[i]) - amt
					if float(chain_hp[i]) <= 0.0:
						Events.notify.emit(T.t("boss.chain_broken"), "good")
						Audio.play("chain_break", global_position)
					break
			var broken := 0
			for c in chain_hp:
				if float(c) <= 0.0:
					broken += 1
			if broken >= chain_hp.size() and betray_t <= 0.0:
				betray_t = float(phases[0].get("mount", {}).get("betray_s", 10))
				Events.subtitle.emit("Bolota", T.t("boss.bolota_betray"), 4.0)
		mount_hp -= amt
		mount_rig.flash(Color("#F2E3C0"), 0.1)
		FX.burst(h.get("pos", aim_point()), "blood", 6, 0.08, 3.0)
		FX.damage_number(h.get("pos", aim_point()), amt, h.get("crit", false))
		Audio.play("hit_flesh", global_position, -2.0)
		Events.damage_dealt.emit({"attacker": h.get("source"), "target": self, "amount": amt, "type": str(h.get("type", "")), "crit": h.get("crit", false), "weak": false, "blocked": false, "zone": "mount", "kind": str(h.get("kind", "")), "stealth": false, "ability": str(h.get("ability", ""))})
		if mount_hp <= 0.0:
			_enter_phase(1)
		hh.clear()
		return amt
	if vulnerable_t > 0.0:
		h["mult"] = float(h.get("mult", 1.0)) * float(bdef.get("crystals", {}).get("vulnerable_mult", 2.0))
	var dealt := super.take_hit(h)
	if not dead:
		_check_phase()
	return dealt


func weak_mult_at(pos: Vector3, h: Dictionary) -> Array:
	var rel: float = (pos.y - global_position.y) / max(height, 0.1)
	var wp: Dictionary = bdef.get("weakpoints", {})
	var ph := phase + 1
	if rel > 0.78:
		if wp.has("crown") and ph in (wp["crown"].get("phases", []) as Array) and not crown_used.has(ph):
			crown_used[ph] = true
			statuses.apply("stun", float(wp["crown"].get("stun", 2.0)))
			Events.notify.emit(T.t("boss.crown_hit"), "good")
			return [1.5, "crown"]
		if wp.has("mask") and ph in (wp["mask"].get("phases", []) as Array):
			return [float(wp["mask"].get("impact_mult", 1.2)) if str(h.get("type", "")) == "impact" else 1.0, "mask"]
		if wp.has("eyes"):
			return [float(wp["eyes"]), "eyes"]
		if wp.has("head"):
			return [float(wp["head"]) if typeof(wp["head"]) != TYPE_DICTIONARY else 1.5, "head"]
	if rel < 0.3 and wp.has("knees"):
		_posture_damage(float(h.get("posture", 10.0)) * (float(wp["knees"].get("posture", 2.0)) - 1.0))
		return [1.0, "knees"]
	if rel > 0.35 and rel < 0.65:
		if wp.has("belly") and ph in (wp["belly"].get("phases", []) as Array):
			return [float(wp["belly"].get("mult", 1.5)), "belly"]
		if wp.has("heart") and heart_t > 0.0:
			return [float(wp["heart"].get("mult", 1.5)), "heart"]
		if wp.has("abdomen"):
			return [float(wp["abdomen"]), "abdomen"]
	return [1.0, ""]


func on_posture_broken() -> void:
	var wp: Dictionary = bdef.get("weakpoints", {})
	var t := 3.0
	if wp.has("knees"):
		t = float(wp["knees"].get("kneel", 4.0))
	statuses.active["stun"] = t
	statuses.active["broken"] = t
	_cancel_attack()
	rig.play("kneel")
	FX.burst(head_point(), "spark", 24, 0.12, 4.0)
	Audio.play("posture_break", global_position)
	Events.posture_broken.emit(self)


func _after_hit() -> void:
	if str(cur_attack.get("id", "")) == "arm_combo" and atk_hits_left <= 1:
		heart_t = float(cur_attack.get("exposes_heart", 4.0))
		Events.notify.emit(T.t("boss.heart_exposed"), "good")
	super._after_hit()


func die(killer: Node, silent: bool = false) -> void:
	if dead:
		return
	if phase + 1 < phases.size():
		# ainda há fases: força a próxima
		hp = max(1.0, hp_max * float(_phase_def().get("until_hp", 0.1)) - 1.0)
		_enter_phase(phase + 1)
		return
	Game.w()["dead"]["boss_" + boss_id] = true
	engaged = false
	_remove_barrier()
	for a in adds:
		if is_instance_valid(a) and a.is_alive():
			a.die(null)
	if flood_mesh and is_instance_valid(flood_mesh):
		flood_mesh.queue_free()
	for b in braziers + crystals:
		if is_instance_valid(b):
			b.queue_free()
	for b2 in bells:
		if is_instance_valid(b2):
			b2.end()
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("dark", 0.0)
	dead = true
	hp = 0.0
	ai_state = "dead"
	collision_layer = 0
	rig.play("death")
	if eye_mesh:
		var tw := create_tween()
		tw.tween_property(eye_mesh, "scale", Vector3.ONE * 0.01, 2.0)
	FX.burst(aim_point(), "macula" if family == "rift" else "blood", 60, 0.16, 6.0)
	FX.flash_light(aim_point(), Color("#FFD070"), 20.0, 1.5, 3.0)
	Audio.play("boss_death", global_position)
	Audio.boss_layers = 0
	Audio.stinger("victory")
	Audio.set_intensity(0.0)
	Game.gain_xp(float(bdef.get("xp", 1000)), "boss")
	_boss_loot()
	Events.enemy_killed.emit(self, killer)
	Events.boss_defeated.emit(boss_id)
	Events.notify.emit(T.t("boss.defeated", [display_name]), "good")


func _boss_loot() -> void:
	var rules: Dictionary = DB.raw.get("bosses", {}).get("rules", {})
	for it in rules.get("guaranteed", []):
		Game.inv.add(str(it), 1)
	var gold := int(float(rules.get("gold_per_level", 40)) * level)
	Game.inv.add_gold(gold)
	Events.notify.emit(T.t("loot.gold", [gold]), "loot")
	if rules.get("epic_item", true):
		var it2 := ItemGen.roll_gear(level, str(Game.state["player"]["class_id"]), float(Game.stats.get("item_find", 0.0)), false, "epic")
		if not it2.is_empty():
			Game.inv.add(it2, 1)
	var lt: Dictionary = bdef.get("loot", {})
	if lt.get("artifact") != null and str(lt.get("artifact", "")) != "":
		Game.give_artifact(str(lt["artifact"]))
	for pair in lt.get("items", []):
		Game.inv.add(str(pair[0]), int(pair[1]))


func _on_player_death() -> void:
	if dead:
		return
	# chefes recuperam toda a vida (5.10)
	engaged = false
	_remove_barrier()
	hp = hp_max
	posture = posture_max
	phase = 0
	attacks = (phases[0].get("attacks", []) as Array).duplicate(true) if phases.size() > 0 else []
	statuses.clear()
	_cancel_attack()
	ai_state = "idle"
	target = null
	speed_mult = 1.0
	for a in adds:
		if is_instance_valid(a):
			a.queue_free()
	adds.clear()
	if flood_mesh and is_instance_valid(flood_mesh):
		flood_mesh.queue_free()
		flood_mesh = null
	for b in bells:
		if is_instance_valid(b):
			b.end()
	bells.clear()
	crown_used.clear()
	flee_done = false
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("dark", 0.0)
	Audio.boss_layers = 0
	global_position = start_pos
	if boss_id == "grizzik" and mount_rig == null:
		chain_hp.clear()
		_setup_grizzik()
	elif boss_id == "grizzik":
		mount_hp = mount_hp_max
		for i in range(chain_hp.size()):
			chain_hp[i] = float(phases[0].get("mount", {}).get("chain_hp", 150))
	if boss_id == "faceless_bishop":
		rig.scale = Vector3.ONE
		height = rig.height
	if eye_mesh:
		eye_mesh.queue_free()
		eye_mesh = null
		rig.visible = true
		height = rig.height
