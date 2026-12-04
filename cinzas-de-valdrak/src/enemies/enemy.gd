## Inimigo com IA (seção 11): percepção (visão em cone, visão periférica, audição, suspeita),
## estados (ocioso, comendo, suspeito, alerta, combate, busca, retorno, fuga), fichas de ataque
## (máximo de atacantes por dificuldade), ataques com aviso (telegrafia), postura, estados,
## pontos fracos, elites (afixos), Maculados, noite, saque e XP.
## A mesma classe serve aos servos do Necromante (facção "player") e é a base dos chefes.
class_name Enemy
extends CharacterBody3D

static var tokens := {"melee": [], "ranged": []}

var enemy_id := ""
var def: Dictionary = {}
var family := ""
var level := 1
var native_level := 1
var hp := 100.0
var hp_max := 100.0
var posture := 30.0
var posture_max := 30.0
var defense := 0.0
var resist := {}
var dmg_scale := 1.0               # escala de dano por nível (A6)
var dmg_mult := 1.0                # dificuldade, noite, elite, Maculado
var xp_value := 0.0
var faction := "enemy"
var uid := ""
var quest_tag := ""
var elite_id := ""
var elite_mods: Array = []
var is_elite := false
var maculate := false
var macula_hit := 0.0
var display_name := ""
var rig: Rig
var statuses: StatusSet
var ai_state := "idle"
var target: Node3D = null
var awareness := 0.0
var home := Vector3.ZERO
var eating := false
var no_gear := false
var attacks: Array = []
var attack_cd := {}
var cur_attack: Dictionary = {}
var atk_phase := ""
var atk_t := 0.0
var atk_hits_left := 0
var atk_target_pos := Vector3.ZERO
var global_cd := 1.0
var path: PackedVector3Array = PackedVector3Array()
var path_t := 0.0
var path_i := 0
var search_t := 0.0
var last_seen := Vector3.ZERO
var flee_t := 0.0
var retreat_t := 0.0
var strafe_dir := 1.0
var strafe_t := 0.0
var alert_icon: Label3D
var guard_t := 0.0
var front_immune := false
var dead := false
var corpse_t := 0.0
var corpse_used := false
var lifesteal := 0.0
var reflect := 0.0
var summon_t := 0.0
var speed_mult := 1.0
var atk_speed_mult := 1.0
var height := 1.7
var radius := 0.5
var walk_speed := 3.0
var run_speed := 6.0
var behavior: Dictionary = {}
var weakpoints: Dictionary = {}
var _sense_t := 0.0
var _react_t := 0.0
var posture_wait := 0.0
var taunt_t := 0.0
var opened_t := 0.0
var recoverables: Array = []
var minion_owner: Node = null
var lifetime := -1.0
var extra_drops: Array = []
var invuln := false
var hidden := false
var buff_t := 0.0
var buff_mult := 0.0
var leap_from := Vector3.ZERO
var leap_to := Vector3.ZERO
var leap_t := -1.0
var charge_dir := Vector3.ZERO
var charge_left := 0.0
var charge_hit: Array = []
var beam_t := 0.0
var beam_dir := Vector3.ZERO
var grabbed: Node = null
var grab_t := 0.0
var fused := false
var name_override := ""
var opts: Dictionary = {}
var last_attacker: Node = null
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _wander_t := 0.0
var _wander_to := Vector3.ZERO
var _fear_checked := false
var _footstep_t := 0.0
var _anim_lock := 0.0
var full_ai := true             # orçamento de IA (19.6): a região decide quem pensa por completo
var _patrol: Array = []          # patrulha: pontos da estrada (vai e volta)
var _patrol_i := 0
var _patrol_dir := 1
var _patrol_off := Vector3.ZERO
var _lod_acc := 0.0


# =============================================================== criação
func setup(eid: String, lv: int, o: Dictionary = {}) -> void:
	enemy_id = eid
	opts = o
	def = DB.enemies.get(eid, {})
	if o.has("def"):
		def = o["def"]
	family = str(def.get("family", "goblin"))
	native_level = int(def.get("level", 1))
	level = max(1, lv + (Game.enemy_level_bonus() if faction == "enemy" else 0))
	uid = str(o.get("uid", ""))
	quest_tag = str(o.get("tag", ""))
	elite_id = str(o.get("elite_id", ""))
	no_gear = bool(o.get("no_gear", false))
	name_override = str(o.get("name", ""))
	extra_drops = o.get("drops", [])
	maculate = bool(o.get("maculate", false))
	behavior = def.get("behavior", {})
	weakpoints = def.get("weakpoints", {})
	var sp: Dictionary = def.get("speed", {"walk": 3.0, "run": 6.0})
	walk_speed = float(sp.get("walk", 3.0))
	run_speed = float(sp.get("run", 6.0))
	attacks = (def.get("attacks", []) as Array).duplicate(true)
	_compute_stats()
	if elite_id != "":
		_apply_fixed_elite()
	elif o.get("random_elite", false):
		_apply_random_elite()
	if maculate:
		_apply_maculate()
	statuses = StatusSet.new(self)
	statuses.immune = def.get("immune", [])
	name = "E_%s_%d" % [eid, get_instance_id()]
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.6
	_build_body()
	home = global_position
	_last_pos = global_position
	_patrol = o.get("patrol", [])
	_patrol_off = o.get("patrol_off", Vector3.ZERO)
	if not _patrol.is_empty():
		var bd := INF
		for i in range(_patrol.size()):
			var dd := (_patrol[i] as Vector3).distance_squared_to(global_position)
			if dd < bd:
				bd = dd
				_patrol_i = i
		_patrol_dir = 1 if randf() < 0.5 else -1
	add_to_group("enemy" if faction == "enemy" else "minion")
	display_name = _make_name()
	if opts.get("alerted", false):
		call_deferred("alert", Game.player)


func _compute_stats() -> void:
	var diff_hp := Game.difficulty_v("enemy_hp", 1.0)
	var diff_dmg := Game.difficulty_v("enemy_damage", 1.0)
	var night := Game.is_night() and faction == "enemy"
	var ng := Game.ng_plus()
	var hpm := Stats.enemy_mult("hp", level) / Stats.enemy_mult("hp", native_level)
	hp_max = float(def.get("hp", 50)) * hpm
	if faction == "enemy":
		hp_max *= diff_hp
		if night:
			hp_max *= DB.cfgf("enemies.night_hp_mult", 1.1)
		if ng > 0:
			hp_max *= pow(DB.cfgf("difficulty.ng_plus_enemy_mult", 1.6), ng)
	posture_max = float(def.get("posture", 30)) * sqrt(hpm)
	defense = float(def.get("defense", 0)) * pow(max(1.0, float(level) / max(1.0, float(native_level))), 0.8)
	resist = (def.get("resist", {}) as Dictionary).duplicate()
	dmg_scale = Stats.enemy_mult("damage", level) / Stats.enemy_mult("damage", native_level)
	dmg_mult = 1.0
	if faction == "enemy":
		dmg_mult = diff_dmg
		if night:
			dmg_mult *= float(def.get("night", {}).get("damage_mult", DB.cfgf("enemies.night_damage_mult", 1.15)))
		if ng > 0:
			dmg_mult *= pow(DB.cfgf("difficulty.ng_plus_enemy_mult", 1.6), ng)
	xp_value = float(def.get("xp", 10)) * Stats.enemy_mult("xp", level) / Stats.enemy_mult("xp", native_level)
	hp = hp_max
	posture = posture_max


func _apply_fixed_elite() -> void:
	var ed: Dictionary = DB.elites_fixed.get(elite_id, {})
	is_elite = true
	var st: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("stats", {})
	if ed.has("hp"):
		hp_max = float(ed["hp"]) * Game.difficulty_v("enemy_hp", 1.0)
	else:
		hp_max *= DB.cfgf("enemies.elite_hp_mult", 2.5)
	posture_max *= float(st.get("posture_mult", 1.5))
	dmg_mult *= DB.cfgf("enemies.elite_damage_mult", 1.3)
	xp_value *= DB.cfgf("enemies.elite_xp_mult", 3.0)
	elite_mods = ed.get("modifiers", [])
	var ad: Dictionary = ed.get("attack_damage", {})
	for a in attacks:
		if ad.has(a.get("id", "")):
			a["damage"] = float(ad[a["id"]]) / max(dmg_scale, 0.01)
	if ed.get("tower_shield", false):
		front_immune = true
	_apply_mods()
	hp = hp_max
	posture = posture_max


func _apply_random_elite() -> void:
	is_elite = true
	var mods: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("modifiers", {})
	var keys: Array = mods.keys()
	keys.erase("maculate")
	keys.shuffle()
	var n := int(DB.cfgf("enemies.elite_affix_count", 2))
	elite_mods = keys.slice(0, n)
	var st: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("stats", {})
	hp_max *= DB.cfgf("enemies.elite_hp_mult", 2.5)
	posture_max *= float(st.get("posture_mult", 1.5))
	dmg_mult *= DB.cfgf("enemies.elite_damage_mult", 1.3)
	xp_value *= DB.cfgf("enemies.elite_xp_mult", 3.0)
	_apply_mods()
	hp = hp_max
	posture = posture_max


func _apply_mods() -> void:
	var mods: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("modifiers", {})
	for m in elite_mods:
		var md: Dictionary = mods.get(m, {})
		match m:
			"furious":
				atk_speed_mult += float(md.get("attack_speed", 0.25))
			"armored":
				defense *= 1.0 + float(md.get("defense_pct", 0.5))
			"vampiric":
				lifesteal = float(md.get("lifesteal", 0.1))
			"thorny":
				reflect = float(md.get("reflect_melee", 0.15))
			"fast":
				speed_mult += float(md.get("move_speed", 0.4))
			"maculate":
				maculate = true


func _apply_maculate() -> void:
	var mc: Dictionary = DB.raw.get("enemies", {}).get("maculate", {})
	hp_max *= float(mc.get("hp_mult", 1.3))
	dmg_mult *= float(mc.get("damage_mult", 1.2))
	macula_hit = float(mc.get("macula_per_hit", 10))
	if "maculate" in elite_mods:
		macula_hit = float(DB.raw.get("enemies", {}).get("elites", {}).get("modifiers", {}).get("maculate", {}).get("macula_per_hit", 15))
	for k in mc.get("resist", {}).keys():
		resist[k] = float(resist.get(k, 0.0)) + float(mc["resist"][k])
	hp = hp_max
	var extra := str(mc.get("extra_attack", {}).get(family, ""))
	match extra:
		"shadow_bolt":
			attacks.append({"id": "shadow_bolt", "damage": 22, "type": "shadow", "warning": 0.8, "range": 20.0, "kind": "projectile", "proj_speed": 18, "cooldown": 6, "macula": 5})
		"shadow_bite":
			attacks.append({"id": "shadow_bite", "damage": 26, "type": "shadow", "warning": 0.45, "range": 2.0, "kind": "melee", "cooldown": 5, "macula": 8})
		"shadow_thrust_plus":
			attacks.append({"id": "shadow_thrust", "damage": 40, "type": "shadow", "warning": 0.6, "range": 3.2, "kind": "melee", "cooldown": 7, "macula": 10})
		"shadow_wave_on_stomp":
			attacks.append({"id": "shadow_wave", "damage": 35, "type": "shadow", "warning": 0.9, "range": 5.0, "kind": "aoe", "cooldown": 10, "macula": 10})


func _make_name() -> String:
	if name_override != "":
		return name_override
	if elite_id != "":
		return str(DB.elites_fixed.get(elite_id, {}).get("name", T.field("enemy", def)))
	var n := T.field("enemy", def)
	if is_elite:
		var mods: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("modifiers", {})
		var parts: Array = []
		for m in elite_mods:
			parts.append(str(mods.get(m, {}).get("name", m)))
		n += " " + " ".join(parts)
	if maculate and not is_elite:
		n += " " + T.t("enemy.maculate_suffix")
	return n


func _build_body() -> void:
	var model: Dictionary = (def.get("model", {}) as Dictionary).duplicate(true)
	if maculate:
		model["maculate"] = true
	rig = Rig.new()
	rig.name = "Rig"
	add_child(rig)
	rig.setup(model, true)
	height = rig.height
	var kind := str(rig.data.get("kind", "biped"))
	radius = clamp(height * 0.24, 0.3, 2.2)
	if kind == "quad":
		radius = clamp(height * 0.45, 0.4, 1.6)
	elif kind == "spider":
		radius = clamp(height * 0.55, 0.5, 2.5)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = max(height, radius * 2.0 + 0.1)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	var oc := Color("#120E12")
	if maculate:
		oc = Color(str(DB.raw.get("enemies", {}).get("maculate", {}).get("outline", "#C2307A")))
		rig.set_emission(Color(0.25, 0.05, 0.18))
	if is_elite:
		oc = Color("#D4A23A") if not maculate else oc
	if is_elite or maculate:
		rig.set_outline(oc)
	if faction == "player":
		rig.set_emission(Color(0.1, 0.25, 0.08))


func set_eating(v: bool) -> void:
	eating = v
	if v:
		ai_state = "eating"


# =============================================================== consultas
func is_alive() -> bool:
	return not dead


func is_boss() -> bool:
	return false


func is_heavy() -> bool:
	return family == "ogre" or height > 2.4


func max_hp() -> float:
	return hp_max


func aim_point() -> Vector3:
	return global_position + Vector3(0, height * 0.6, 0)


func head_point() -> Vector3:
	return global_position + Vector3(0, height * 0.9, 0)


func forward() -> Vector3:
	return -global_transform.basis.z


func dist_to(n: Node3D) -> float:
	return global_position.distance_to(n.global_position)


func flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


## Multiplicador de ponto fraco pela altura do acerto (cabeça) e regras do inimigo.
func weak_mult_at(pos: Vector3, h: Dictionary) -> Array:
	var rel: float = (pos.y - global_position.y) / max(height, 0.1)
	if rel > 0.78 and weakpoints.has("head"):
		var v: Variant = weakpoints["head"]
		var m := float(v) if typeof(v) != TYPE_DICTIONARY else float(v.get("mult", 1.5))
		if h.get("source") == Game.player and Game.state["player"]["class_id"] == "archer" and str(h.get("kind", "")) == "ranged":
			m = max(m, 2.0)
		return [m, "head"]
	return [1.0, ""]


func add_recoverable(item: String) -> void:
	recoverables.append(item)


# =============================================================== laço principal
func _physics_process(delta: float) -> void:
	var wt := Hits.world_time if faction == "enemy" else 1.0
	if rig:
		rig.time_scale = wt
	delta *= wt
	if dead:
		_corpse(delta)
		return
	if hidden:
		_update_attack(delta)
		return
	if not full_ai and _simple_tick(delta):
		return
	var dot := statuses.tick(delta)
	if dot > 0.0:
		apply_dot(dot, "dot")
		if dead:
			return
	_timers(delta)
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			_expire()
			return
	if leap_t >= 0.0:
		_update_leap(delta)
		return
	if charge_left > 0.0:
		_update_charge(delta)
		return
	var move_v := Vector3.ZERO
	if statuses.incapacitated() or opened_t > 0.0 or _anim_lock > 0.0:
		if statuses.has("freeze"):
			rig.play("frozen")
		elif statuses.has("knockdown"):
			rig.play("stagger")
		elif opened_t > 0.0 or statuses.has("stun"):
			rig.play("stun")
		_cancel_attack(false)
	else:
		_sense_t -= delta
		if _sense_t <= 0.0:
			_sense_t = 0.2 + randf() * 0.1
			_sense()
		move_v = _think(delta)
	var mm := statuses.move_mult() * speed_mult
	if statuses.has("fear") and ai_state != "flee":
		move_v = _away_from(target) * run_speed
	velocity.x = move_v.x * mm * wt
	velocity.z = move_v.z * mm * wt
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5
	move_and_slide()
	_animate(delta, Vector2(velocity.x, velocity.z).length())
	_check_stuck(delta)


## IA simplificada (19.6): um inimigo calmo a mais de 60 m do jogador, ou além dos 20 que pensam por
## completo, só atualiza estados, recargas e tempo de vida 4 vezes por segundo, parado e sem
## percepção nem animação. Devolve false quando precisa do laço completo (no ar, atacando, saltando).
func _simple_tick(delta: float) -> bool:
	if not is_on_floor() or atk_phase != "" or leap_t >= 0.0 or charge_left > 0.0:
		return false
	_lod_acc += delta
	if _lod_acc < 0.25:
		return true
	var dt := _lod_acc
	_lod_acc = 0.0
	var dot := statuses.tick(dt)
	if dot > 0.0:
		apply_dot(dot, "dot")
		if dead:
			return true
	_timers(dt)
	if lifetime > 0.0:
		lifetime -= dt
		if lifetime <= 0.0:
			_expire()
	velocity = Vector3.ZERO
	return true


## Liga ou desliga a IA completa (chamado pelo orçamento de IA da região).
func set_full_ai(v: bool) -> void:
	if v == full_ai:
		return
	full_ai = v
	_lod_acc = 0.0
	if rig:
		rig.set_process(v)


## Está atento ao jogador (em alerta, combate, busca, fuga ou desconfiado)?
func is_engaged() -> bool:
	return not ai_state in ["idle", "eating", "return"]


func _timers(delta: float) -> void:
	global_cd -= delta
	for k in attack_cd.keys():
		attack_cd[k] = float(attack_cd[k]) - delta
	posture_wait -= delta
	if posture_wait <= 0.0 and posture < posture_max:
		posture = min(posture_max, posture + DB.cfgf("posture.regen_per_s", 10) * delta * (posture_max / 60.0 + 0.5))
	if guard_t > 0.0:
		guard_t -= delta
	if opened_t > 0.0:
		opened_t -= delta
	if retreat_t > 0.0:
		retreat_t -= delta
	if flee_t > 0.0:
		flee_t -= delta
	if taunt_t > 0.0:
		taunt_t -= delta
	if buff_t > 0.0:
		buff_t -= delta
		if buff_t <= 0.0:
			buff_mult = 0.0
	if _anim_lock > 0.0:
		_anim_lock -= delta
	if "summoner" in elite_mods and ai_state == "combat":
		summon_t += delta
		var md: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("modifiers", {}).get("summoner", {})
		if summon_t >= float(md.get("summon_every", 20)):
			summon_t = 0.0
			_summon(enemy_id if not is_heavy() else "goblin_raider", int(md.get("summon_count", 2)), max(1, level - 2))


func _check_stuck(delta: float) -> void:
	if ai_state in ["idle", "eating", "dead"]:
		return
	var moved := global_position.distance_to(_last_pos)
	_last_pos = global_position
	if moved < 0.01 and Vector2(velocity.x, velocity.z).length() > 0.5:
		_stuck_t += delta
		if _stuck_t > 0.8:
			_stuck_t = 0.0
			path_t = 0.0
			velocity.y = 4.5
	else:
		_stuck_t = 0.0


# =============================================================== percepção
func _sense() -> void:
	if faction != "enemy":
		_minion_sense()
		return
	var p: Node3D = Game.player
	if p == null or not is_instance_valid(p) or not p.is_alive():
		return
	var to := p.global_position - global_position
	var dist := to.length()
	if dist > 70.0:
		return
	if ai_state in ["combat", "alert"]:
		if target == null or not is_instance_valid(target) or not target.is_alive():
			target = _nearest_hostile(30.0)
			if target == null:
				_enter_search(last_seen)
		elif _can_see(target, 40.0):
			last_seen = target.global_position
			search_t = 0.0
		return
	var vision := DB.cfgf("enemies.vision_night_m", 15) if Game.is_night() else DB.cfgf("enemies.vision_day_m", 25)
	vision = float(def.get("night", {}).get("engage_range", vision)) if Game.is_night() else vision
	if Game.world and Game.world.get("sky") and Game.world.sky.weather == "fog":
		vision *= 0.7
	if p.has_method("in_light") and p.in_light():
		vision *= 1.3
	if eating:
		vision *= 0.5
	# preço da Lâmina Sussurrante: o jogador é visto de mais longe
	vision *= 1.0 + Game.m("detection_range_pct")
	var fwd := forward()
	var flat := Vector3(to.x, 0, to.z)
	var ang := rad_to_deg(fwd.angle_to(flat)) if flat.length() > 0.01 else 0.0
	var half_cone := DB.cfgf("enemies.cone_deg", 110) * 0.5
	var per: Dictionary = Hits.ai("peripheral", {"to_deg": 160, "range": 8})
	var seen := false
	var vis_mult: float = p.visibility() if p.has_method("visibility") else 1.0
	if (ang <= half_cone and dist <= vision) or (ang <= float(per.get("to_deg", 160)) * 0.5 and dist <= float(per.get("range", 8))):
		if _can_see(p, vision):
			seen = true
	var gain := 0.0
	if seen:
		var dfac: float = clamp(1.0 - dist / max(vision, 1.0), 0.0, 1.0)
		gain = vis_mult * DB.cfgf("stealth.suspicion_rate", 1.0) * (0.25 + dfac * 2.2)
		if dist < 4.0:
			gain += 1.0
		last_seen = p.global_position
	# audição
	var noise: float = p.noise_radius() if p.has_method("noise_radius") else 0.0
	if noise > 0.0 and dist < noise:
		gain += 0.9 * (1.0 - dist / noise) + 0.3
		last_seen = p.global_position
	if gain > 0.0:
		awareness += gain * 0.25
	else:
		awareness = max(0.0, awareness - DB.cfgf("stealth.decay_per_s", 0.25) * 0.25)
	if awareness >= DB.cfgf("stealth.detect_threshold", 1.0):
		alert(p)
	elif awareness >= DB.cfgf("stealth.suspicious_threshold", 0.35):
		if ai_state in ["idle", "eating", "return"]:
			ai_state = "suspicious"
			eating = false
			_show_icon("?", Color("#F2D27A"))
			Audio.play(str(def.get("sfx", "goblin")) + "_suspicious", global_position, -4.0)
	elif ai_state == "suspicious" and awareness <= 0.05:
		ai_state = "return"
		_hide_icon()


func _minion_sense() -> void:
	if minion_owner == null or not is_instance_valid(minion_owner):
		return
	var cmd: Variant = minion_owner.get("minion_command")
	if cmd is Node3D and is_instance_valid(cmd) and cmd.is_alive():
		target = cmd
	elif target == null or not is_instance_valid(target) or not target.is_alive() or dist_to(minion_owner) > 25.0:
		target = null
		var best := 18.0
		for e in Hits.hostiles_of("player"):
			var d: float = e.global_position.distance_to(minion_owner.global_position)
			if d < best:
				best = d
				target = e
	ai_state = "combat" if target else "follow"


func _can_see(n: Node3D, max_d: float) -> bool:
	var a := global_position + Vector3(0, height * 0.85, 0)
	var b: Vector3 = n.global_position + Vector3(0, 1.4, 0)
	if a.distance_to(b) > max_d:
		return false
	return Hits.los(a, b, [get_rid()])


func _nearest_hostile(r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for a in Hits.hostiles_of(faction):
		var d: float = a.global_position.distance_to(global_position)
		if d < bd:
			bd = d
			best = a
	return best


func alert(by: Node3D, spread: bool = true) -> void:
	if dead or by == null:
		return
	if ai_state == "flee" and flee_t > 0.0:
		return
	var was := ai_state
	if taunt_t <= 0.0:
		target = by
	last_seen = by.global_position
	awareness = 1.5
	eating = false
	if was in ["combat", "alert"]:
		return
	ai_state = "alert"
	_react_t = randf_range(0.3, 0.6) * Game.difficulty_v("reaction_mult", 1.0)
	_show_icon("!", Color("#B8242A"))
	# Dente de Grizzik: goblins comuns podem fugir ao ver o jogador
	if family == "goblin" and not is_elite and not is_boss() and by == Game.player and randf() < Game.m("goblin_flee_chance"):
		ai_state = "flee"
		flee_t = 8.0
		_show_icon("!", Color("#F2D27A"))
	Audio.play(str(def.get("sfx", "goblin")) + "_alert", global_position)
	Events.enemy_alerted.emit(self)
	if spread:
		var ar := Hits.ai_f("alert_radius", 15.0)
		for e in get_tree().get_nodes_in_group("enemy"):
			if e != self and is_instance_valid(e) and e.is_alive() and e.global_position.distance_to(global_position) < ar:
				e.alert(by, false)


func noise_heard(pos: Vector3, radius_m: float) -> void:
	if dead or faction != "enemy" or ai_state in ["combat", "alert"]:
		return
	if global_position.distance_to(pos) < radius_m:
		last_seen = pos
		awareness = max(awareness, 0.5)
		ai_state = "suspicious"
		eating = false
		_show_icon("?", Color("#F2D27A"))


func _show_icon(txt: String, c: Color) -> void:
	if not Settings.gb("game", "enemy_alert_icons"):
		return
	if alert_icon == null or not is_instance_valid(alert_icon):
		alert_icon = FX.alert_icon(self, txt, height, c)
	alert_icon.text = txt
	alert_icon.modulate = c
	alert_icon.visible = true
	var tw := alert_icon.create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(_hide_icon)


func _hide_icon() -> void:
	if alert_icon and is_instance_valid(alert_icon):
		alert_icon.visible = false


# =============================================================== decisão
func _think(delta: float) -> Vector3:
	match ai_state:
		"idle":
			if not _patrol.is_empty():
				return _patrol_step(delta)
			return _wander(delta)
		"eating":
			rig.play("sit")
			return Vector3.ZERO
		"suspicious":
			if flat_dist(last_seen) > 2.0:
				return _move_to(last_seen, walk_speed, delta)
			_face_dir(Vector3(sin(Time.get_ticks_msec() * 0.001), 0, cos(Time.get_ticks_msec() * 0.001)), delta)
			return Vector3.ZERO
		"alert":
			_react_t -= delta
			if target:
				_face(target.global_position, delta * 3.0)
			if _react_t <= 0.0:
				ai_state = "combat"
				Audio.set_intensity(2.0)
			return Vector3.ZERO
		"combat":
			return _combat(delta)
		"follow":
			if minion_owner and is_instance_valid(minion_owner):
				var fm := 4.0
				if flat_dist(minion_owner.global_position) > fm:
					return _move_to(minion_owner.global_position, run_speed, delta)
			return Vector3.ZERO
		"search":
			search_t += delta
			if search_t > Hits.ai_f("search_s", 15.0):
				ai_state = "return"
				_release_tokens()
				_hide_icon()
				return Vector3.ZERO
			if flat_dist(last_seen) > 2.0:
				return _move_to(last_seen, walk_speed, delta)
			return _wander(delta, 6.0)
		"return":
			hp = min(hp_max, hp + hp_max * Hits.ai_f("return_regen_pct_s", 0.02) * delta)
			if flat_dist(home) > 2.0:
				return _move_to(home, walk_speed, delta)
			ai_state = "idle"
			awareness = 0.0
			return Vector3.ZERO
		"flee":
			if flee_t <= 0.0:
				ai_state = "combat"
			return _away_from(target) * run_speed
	return Vector3.ZERO


## Patrulha pelas estradas: anda de ponto em ponto e volta ao chegar no fim do caminho.
## O ponto atual vira a "casa", para onde o inimigo volta depois de perder o jogador.
func _patrol_step(delta: float) -> Vector3:
	var p: Vector3 = (_patrol[_patrol_i] as Vector3) + _patrol_off
	if flat_dist(p) < 1.5:
		home = p
		var ni := _patrol_i + _patrol_dir
		if ni < 0 or ni >= _patrol.size():
			_patrol_dir = -_patrol_dir
			ni = _patrol_i + _patrol_dir
		_patrol_i = clampi(ni, 0, _patrol.size() - 1)
		return Vector3.ZERO
	return _move_to(p, walk_speed * 0.7, delta)


func _enter_search(p: Vector3) -> void:
	ai_state = "search"
	search_t = 0.0
	last_seen = p
	_release_tokens()
	_cancel_attack(false)
	_show_icon("?", Color("#F2D27A"))


func _wander(delta: float, r: float = 5.0) -> Vector3:
	_wander_t -= delta
	if _wander_t <= 0.0:
		_wander_t = randf_range(3.0, 7.0)
		if randf() < 0.5:
			_wander_to = global_position
		else:
			var base := home if ai_state == "idle" else last_seen
			_wander_to = base + Vector3(randf_range(-r, r), 0, randf_range(-r, r))
	if flat_dist(_wander_to) > 1.0:
		return _move_to(_wander_to, walk_speed * 0.6, delta)
	return Vector3.ZERO


func _combat(delta: float) -> Vector3:
	if target == null or not is_instance_valid(target) or not target.is_alive():
		target = _nearest_hostile(25.0)
		if target == null:
			_release_tokens()
			if faction == "enemy":
				_enter_search(last_seen)
			else:
				ai_state = "follow"
			return Vector3.ZERO
	# alvo mais próximo (servo) se o atual estiver longe
	if faction == "enemy" and taunt_t <= 0.0 and atk_phase == "":
		var near := _nearest_hostile(3.5)
		if near and near != target and dist_to(target) > 6.0:
			target = near
	var tp := target.global_position
	var dist := flat_dist(tp)
	# corda (leash)
	if faction == "enemy" and flat_dist(home) > Hits.ai_f("leash_m", 40.0) + 20.0 and dist > 12.0 and not is_boss():
		ai_state = "return"
		_release_tokens()
		_cancel_attack(false)
		return Vector3.ZERO
	# fuga com pouca vida
	var fl := float(behavior.get("flee_hp", 0.0))
	if fl > 0.0 and hp < hp_max * fl and not _fear_checked:
		_fear_checked = true
		var ch := float(behavior.get("flee_chance", 0.3))
		if Game.is_night():
			ch = float(def.get("night", {}).get("flee_chance", ch))
		if randf() < ch:
			ai_state = "flee"
			flee_t = 4.0
			_cancel_attack(false)
			_release_tokens()
			return Vector3.ZERO
	if atk_phase != "":
		_update_attack(delta)
		if atk_phase in ["windup", "recovery"] or cur_attack.get("kind", "") in ["beam", "beam_sweep"]:
			_face(tp, delta * (2.0 if atk_phase == "windup" and atk_t > 0.2 else 0.5))
		return Vector3.ZERO
	_face(tp, delta * 4.0)
	if global_cd <= 0.0:
		var a := _choose_attack(dist)
		if not a.is_empty():
			if _take_token(a):
				_begin_attack(a)
				return Vector3.ZERO
	# movimento de combate
	if retreat_t > 0.0:
		return _away_from(target) * walk_speed
	var ranged: bool = behavior.get("ranged", false)
	if ranged:
		var kd: Array = behavior.get("keep_distance", [10, 22])
		if dist < float(kd[0]):
			return _away_from(target) * walk_speed
		if dist > float(kd[1]) or not _can_see(target, 60.0):
			return _move_to(tp, run_speed, delta)
		return _strafe(delta, 0.6)
	var best_r := _melee_range()
	var has_tok := _has_token("melee")
	if not has_tok and _tokens_full("melee") and dist < 7.0 and faction == "enemy":
		# espera a vez circulando
		if dist < 4.0:
			return _away_from(target) * walk_speed * 0.7
		return _strafe(delta, 0.7)
	if dist > best_r * 0.85:
		return _move_to(tp, run_speed if dist > 4.0 else walk_speed, delta)
	if behavior.get("circle", false):
		return _strafe(delta, 0.5)
	return Vector3.ZERO


func _melee_range() -> float:
	var r := 1.6
	for a in attacks:
		if str(a.get("kind", "")) in ["melee", "combo"]:
			r = max(r, float(a.get("range", 1.6)))
	return r + radius * 0.5


func _strafe(delta: float, mult: float) -> Vector3:
	strafe_t -= delta
	if strafe_t <= 0.0:
		strafe_t = randf_range(1.2, 2.6)
		strafe_dir = -strafe_dir if randf() < 0.6 else strafe_dir
	if target == null:
		return Vector3.ZERO
	var to := target.global_position - global_position
	to.y = 0
	var side := to.normalized().cross(Vector3.UP) * strafe_dir
	return side * walk_speed * mult


func _away_from(n: Node3D) -> Vector3:
	if n == null or not is_instance_valid(n):
		return Vector3.ZERO
	var d := global_position - n.global_position
	d.y = 0
	return d.normalized()


func _move_to(p: Vector3, spd: float, delta: float) -> Vector3:
	var to := p - global_position
	to.y = 0
	if to.length() < 0.3:
		return Vector3.ZERO
	var dir := to.normalized()
	# caminho pela grade (A*) quando há obstáculo
	path_t -= delta
	if to.length() > 5.0 and path_t <= 0.0:
		path_t = 1.0 + randf() * 0.5
		path = PackedVector3Array()
		path_i = 0
		var eye := global_position + Vector3(0, 1.0, 0)
		if not Hits.los(eye, p + Vector3(0, 1.0, 0), [get_rid()]) and Game.world and Game.world.has_method("nav_path"):
			path = Game.world.nav_path(global_position, p)
	if path.size() > 0 and path_i < path.size():
		var wp := path[path_i]
		var tw := wp - global_position
		tw.y = 0
		if tw.length() < 1.2:
			path_i += 1
		else:
			dir = tw.normalized()
	_face_dir(dir, delta * 6.0)
	return dir * spd


func _face(p: Vector3, k: float) -> void:
	var to := p - global_position
	to.y = 0
	if to.length() > 0.05:
		_face_dir(to.normalized(), k)


func _face_dir(d: Vector3, k: float) -> void:
	if d.length() < 0.01:
		return
	var yaw := atan2(-d.x, -d.z)
	rotation.y = lerp_angle(rotation.y, yaw, clamp(k, 0.0, 1.0))


func _animate(delta: float, spd: float) -> void:
	if atk_phase != "" or statuses.incapacitated() or opened_t > 0.0 or _anim_lock > 0.0:
		return
	if ai_state == "eating":
		return
	rig.speed = spd
	if guard_t > 0.0:
		rig.play("block")
	elif spd > walk_speed * 1.15:
		rig.play("run")
	elif spd > 0.2:
		rig.play("walk")
	else:
		rig.play("idle")
	if spd > 0.5:
		_footstep_t -= delta * spd
		if _footstep_t <= 0.0:
			_footstep_t = 1.6
			if is_heavy() and Game.player and dist_to(Game.player) < 18.0:
				Audio.play("ogre_step", global_position, -2.0)
				if Game.player.has_method("shake"):
					var sh: Array = DB.cfg("player.shake.ogre_step", [0.04, 0.12])
					Game.player.shake(float(sh[0]) * (1.0 - dist_to(Game.player) / 18.0), float(sh[1]))


# =============================================================== fichas de ataque
func _max_tokens(kind: String) -> int:
	if kind == "ranged":
		return int(DB.cfgf("combat.max_ranged_attackers", 2))
	return int(Game.difficulty_v("max_attackers", 2))


func _tokens_full(kind: String) -> bool:
	_clean_tokens()
	return (tokens[kind] as Array).size() >= _max_tokens(kind)


func _has_token(kind: String) -> bool:
	return self in (tokens[kind] as Array)


func _take_token(a: Dictionary) -> bool:
	if faction != "enemy" or is_boss() or is_elite or target != Game.player:
		return true
	var kind := "ranged" if str(a.get("kind", "")) in ["projectile", "spread", "lob", "homing"] else "melee"
	if _has_token(kind):
		return true
	if _tokens_full(kind):
		return false
	(tokens[kind] as Array).append(self)
	return true


func _release_tokens() -> void:
	for k in tokens.keys():
		(tokens[k] as Array).erase(self)


static func _clean_tokens() -> void:
	for k in tokens.keys():
		var arr: Array = tokens[k]
		for i in range(arr.size() - 1, -1, -1):
			var e: Variant = arr[i]
			if not is_instance_valid(e) or not e.is_alive() or e.ai_state != "combat":
				arr.remove_at(i)


static func reset_tokens() -> void:
	tokens = {"melee": [], "ranged": []}


# =============================================================== ataques
func _choose_attack(dist: float) -> Dictionary:
	var options: Array = []
	var can_reach := true
	if target and absf(target.global_position.y - global_position.y) > 2.5:
		can_reach = false
	for a in attacks:
		var id := str(a.get("id", ""))
		if float(attack_cd.get(id, 0.0)) > 0.0:
			continue
		var r := float(a.get("range", 2.0))
		var k := str(a.get("kind", "melee"))
		if k in ["melee", "combo", "grab", "spin", "cone", "sweep", "sweep360", "aoe", "debuff_player", "gaze_stun", "dodge_counter"]:
			if dist > r + radius + 0.3:
				continue
		elif dist > r:
			continue
		if a.has("min_range") and dist < float(a["min_range"]):
			continue
		if a.get("only_unreachable", false) and can_reach:
			continue
		if a.get("hp_below", 0.0) > 0.0 and hp > hp_max * float(a["hp_below"]):
			continue
		if a.get("once", false) and attack_cd.has(id + "_used"):
			continue
		if a.get("near_fire_only", false) and not _near_fire():
			continue
		if a.get("needs_goblin", false) and _allies_near(8.0, "goblin").is_empty():
			continue
		if k in ["heal_allies", "buff_allies"] and _allies_near(float(a.get("radius", 10.0)), "").size() == 0:
			continue
		if k == "self_heal" and hp > hp_max * 0.6:
			continue
		if k in ["summon", "call_pack"] and _allies_near(20.0, "").size() > 6:
			continue
		if k in ["projectile", "spread", "lob", "homing", "beam"] and target and not _can_see(target, r + 5.0):
			continue
		var w := 1.0
		if k in ["melee", "combo"]:
			w = 2.0
		if a.has("cooldown"):
			w = 1.6
		options.append([a, w])
	if options.is_empty():
		return {}
	var total := 0.0
	for o in options:
		total += float(o[1])
	var roll := randf() * total
	for o in options:
		roll -= float(o[1])
		if roll <= 0.0:
			return o[0]
	return options[0][0]


func _near_fire() -> bool:
	return Game.is_night() or (Game.world and Game.world.get("data") and str(Game.world.data.get("id", "")) in ["gorthak_fortress", "brumavale"])


func _allies_near(r: float, fam: String) -> Array:
	var out: Array = []
	for e in get_tree().get_nodes_in_group("enemy" if faction == "enemy" else "minion"):
		if e != self and is_instance_valid(e) and e.is_alive() and e.global_position.distance_to(global_position) < r:
			if fam == "" or str(e.family) == fam:
				out.append(e)
	return out


func _begin_attack(a: Dictionary) -> void:
	cur_attack = a
	atk_phase = "windup"
	var warn := float(a.get("warning", 0.5)) * Game.difficulty_v("reaction_mult", 1.0) / _atk_speed()
	if Game.difficulty_v("window_mult", 1.0) > 1.0:
		warn *= Game.difficulty_v("window_mult", 1.0)
	atk_t = warn
	atk_hits_left = int(a.get("hits", a.get("count", 1)))
	atk_target_pos = target.global_position if target else global_position
	var k := str(a.get("kind", "melee"))
	match k:
		"projectile", "spread", "homing":
			rig.play("aim" if str(def.get("model", {}).get("weapon", "")) in ["bow", "crossbow"] else "throw")
			if a.get("glint", false):
				FX.glint(global_position + Vector3(0, height * 0.8, 0) + forward() * 0.5, Color("#FFF2C0"), warn)
		"lob", "mine", "totem":
			rig.play("throw")
		"heal_allies", "buff_allies", "self_heal", "summon", "call_pack", "debuff_player", "teleport", "smoke_teleport", "sacrifice":
			rig.play("cast")
		"block", "advance", "formation":
			rig.play("block")
		"leap", "drop", "charge":
			rig.play("windup_heavy")
		_:
			rig.play("windup_heavy" if float(a.get("damage", 0)) > 60.0 or warn > 0.8 else "windup")
	if a.get("unblockable", false):
		FX.glint(global_position + Vector3(0, height * 0.9, 0), Color("#B8242A"), warn)
		rig.flash(Color("#B8242A"), warn * 0.6)
	_telegraph(a, warn)
	Audio.play(str(def.get("sfx", "goblin")) + "_attack", global_position, -3.0, randf_range(0.9, 1.1))


func _telegraph(a: Dictionary, warn: float) -> void:
	var k := str(a.get("kind", ""))
	var r := float(a.get("radius", a.get("range", 3.0)))
	match k:
		"aoe", "spin", "sweep360":
			FX.telegraph_circle(global_position, float(a.get("range", 3.0)), warn)
		"cone":
			FX.telegraph_cone(global_position, forward(), float(a.get("range", 6.0)), float(a.get("angle", 60.0)), warn)
		"sweep":
			FX.telegraph_cone(global_position, forward(), float(a.get("range", 5.0)), float(a.get("angle", 180.0)), warn)
		"wave", "line":
			if target:
				var d := (target.global_position - global_position)
				FX.telegraph_rect(global_position, d, float(a.get("range", 8.0)), float(a.get("width", 3.0)), warn)
		"charge":
			if target:
				FX.telegraph_rect(global_position, target.global_position - global_position, min(float(a.get("range", 10.0)), dist_to(target) + 4.0), radius * 2.0 + 0.6, warn)
		"drop", "leap", "dive_emerge":
			FX.telegraph_circle(atk_target_pos, max(float(a.get("radius", 2.0)), 2.0), warn)
		"ground_aoe", "rockfall", "pools":
			_place_ground_points(a)
			for p in cur_attack.get("_points", []):
				FX.telegraph_circle(p, r if k != "pools" else 2.5, warn)
		"ground_grab":
			_place_ground_points(a)
			for p in cur_attack.get("_points", []):
				FX.telegraph_circle(p, 1.6, warn, Color(0.3, 0.15, 0.4, 0.4))
		"lob":
			FX.telegraph_circle(atk_target_pos, r, warn + 0.6)


func _place_ground_points(a: Dictionary) -> void:
	var pts: Array = []
	var n := int(a.get("count", a.get("points", a.get("rocks", 1))))
	var base := atk_target_pos
	for i in range(n):
		var off := Vector3.ZERO
		if i > 0:
			off = Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		pts.append(Hits.ground_at(base + off))
	cur_attack = cur_attack.duplicate()
	cur_attack["_points"] = pts


func _update_attack(delta: float) -> void:
	if atk_phase == "":
		return
	atk_t -= delta
	var k := str(cur_attack.get("kind", "melee"))
	if atk_phase == "active" and k in ["beam", "beam_sweep"]:
		_update_beam(delta)
	if atk_t > 0.0:
		return
	match atk_phase:
		"windup":
			atk_phase = "active"
			rig.play("strike_heavy" if rig.state == "windup_heavy" else "strike")
			_execute(cur_attack)
			if atk_phase == "active" and not k in ["beam", "beam_sweep"]:
				_after_hit()
		"active":
			_after_hit()
		"recovery":
			atk_phase = ""
			var id := str(cur_attack.get("id", ""))
			var cd := float(cur_attack.get("cooldown", 0.0))
			if cd > 0.0:
				attack_cd[id] = cd
			if cur_attack.get("once", false):
				attack_cd[id + "_used"] = 1.0
			global_cd = randf_range(0.8, 1.8) / _atk_speed()
			if is_boss():
				global_cd *= 0.6
			if behavior.get("hit_and_retreat", false):
				retreat_t = 1.2
			if cur_attack.get("then_flee", false):
				ai_state = "flee"
				flee_t = 2.0
			cur_attack = {}
			if faction == "enemy" and not is_boss():
				get_tree().create_timer(0.8).timeout.connect(_release_if_idle)


func _release_if_idle() -> void:
	if is_instance_valid(self) and atk_phase == "":
		_release_tokens()


func _after_hit() -> void:
	atk_hits_left -= 1
	var k := str(cur_attack.get("kind", "melee"))
	if atk_hits_left > 0 and k in ["combo", "spread", "homing", "rockfall"] and not dead:
		atk_phase = "active"
		atk_t = float(cur_attack.get("interval", 0.3)) / _atk_speed()
		if k == "combo":
			rig.play("windup" if atk_hits_left % 2 == 0 else "strike")
		return
	atk_phase = "recovery"
	atk_t = (0.45 if float(cur_attack.get("damage", 0)) < 60.0 else 0.75) / _atk_speed()
	if is_boss():
		atk_t *= 0.8


func _cancel_attack(release: bool = true) -> void:
	if atk_phase == "":
		return
	atk_phase = ""
	cur_attack = {}
	global_cd = 0.8
	if release:
		_release_tokens()


## Executa o golpe no momento ativo. Cobre todos os tipos de ataque de inimigos e chefes.
func _execute(a: Dictionary) -> void:
	var k := str(a.get("kind", "melee"))
	var rng := float(a.get("range", 2.0))
	var dmg_list: Array = a.get("damages", [])
	var dmg_override := -1.0
	if dmg_list.size() > 0:
		var idx := int(a.get("hits", dmg_list.size())) - atk_hits_left
		dmg_override = float(dmg_list[clamp(idx, 0, dmg_list.size() - 1)])
	var h := Hits.enemy_hit(self, a, dmg_override)
	h["mult"] = float(h["mult"]) * (1.0 + buff_mult)
	var fwd := forward()
	match k:
		"melee", "combo", "dodge_counter":
			if k == "dodge_counter":
				global_position -= fwd * 2.5
				_face(target.global_position if target else global_position + fwd, 1.0)
				fwd = forward()
			var victims := Hits.cone(global_position, fwd, rng + radius * 0.5, float(a.get("angle", 110.0)), faction)
			for v in victims.slice(0, 1 if not is_boss() else 3):
				_deliver(v, h)
			if victims.is_empty():
				Audio.play("swing_heavy" if float(a.get("damage", 0)) > 50 else "swing_light", global_position, -6.0)
		"spin", "sweep360", "aoe":
			for v in Hits.actors_in(global_position, rng, faction):
				_deliver(v, h)
			FX.ring(global_position, rng, Color("#8A8070"))
			FX.burst(global_position, "dust", 18, 0.12, 4.0)
			if is_heavy() and Game.player and Game.player.has_method("shake"):
				Game.player.shake(0.25 * clamp(1.0 - dist_to(Game.player) / 20.0, 0.0, 1.0), 0.3)
			Audio.play("stomp" if is_heavy() else "swing_heavy", global_position)
		"sweep":
			for v in Hits.cone(global_position, fwd, rng + radius * 0.5, float(a.get("angle", 180.0)), faction):
				_deliver(v, h)
			Audio.play("swing_heavy", global_position)
		"cone":
			for v in Hits.cone(global_position, fwd, rng, float(a.get("angle", 60.0)), faction):
				if float(a.get("damage", 0)) > 0.0:
					_deliver(v, h)
				elif v.get("statuses"):
					if a.has("slow"):
						v.statuses.apply("slow", float(a.get("duration", 3.0)), float(a["slow"]))
					if a.has("applies"):
						v.statuses.apply(str(a["applies"]), float(a.get("duration", 3.0)), 0.25)
			FX.burst(global_position + fwd * rng * 0.5 + Vector3(0, 1, 0), "shadow" if str(a.get("type", "")) == "shadow" else "dust", 16, 0.12, 4.0)
		"wave", "line":
			var d := (atk_target_pos - global_position)
			for v in Hits.strip(global_position, d, rng, float(a.get("width", 3.0)), faction):
				_deliver(v, h)
			FX.burst(global_position + Vector3(d.x, 0, d.z).normalized() * rng * 0.5, "water" if k == "wave" else "wood", 24, 0.14, 5.0)
		"charge":
			if target:
				charge_dir = target.global_position - global_position
				charge_dir.y = 0
				charge_dir = charge_dir.normalized()
				charge_left = min(rng, dist_to(target) + 4.0)
				charge_hit = []
				cur_attack = a
				rig.play("run")
				Audio.play("charge", global_position)
		"leap":
			if target:
				leap_from = global_position
				leap_to = target.global_position - (target.global_position - global_position).normalized() * 1.0
				leap_t = 0.0
				rig.play("leap")
		"drop", "dive_emerge":
			hidden = true
			visible = false
			collision_layer = 0
			get_tree().create_timer(0.6).timeout.connect(_land_drop.bind(a, h, k))
		"projectile":
			_shoot(a, h, 0.0)
		"spread":
			var n := int(a.get("count", 3))
			var sd := float(a.get("spread_deg", 20.0))
			for i in range(n):
				_shoot(a, h, -sd * 0.5 + sd * i / max(1, n - 1))
			atk_hits_left = 1
		"homing":
			for i in range(int(a.get("count", 3))):
				var from := global_position + Vector3(randf_range(-1.5, 1.5), height + 0.5, randf_range(-1.5, 1.5))
				var dir := (target.global_position - from).normalized() if target else fwd
				Projectile.spawn("orb", from, dir, float(a.get("proj_speed", 7.0)), h, {"faction": faction, "range": float(a.get("range", 25.0)) + 10.0, "homing": target, "homing_turn": 1.4, "color": "#E8C070"})
			atk_hits_left = 1
		"lob":
			var tgt := atk_target_pos
			var from2 := global_position + Vector3(0, height * 0.9, 0)
			var tt: float = clamp(from2.distance_to(tgt) / 12.0, 0.6, 1.6)
			var g := 14.0
			var v0 := Vector3((tgt.x - from2.x) / tt, (tgt.y - from2.y + 0.5 * g * tt * tt) / tt, (tgt.z - from2.z) / tt)
			var pk := "barrel" if str(a.get("id", "")) == "barrel" else ("rock" if "rock" in str(a.get("id", "")) else ("mud" if str(a.get("type", "")) == "poison" else "bomb"))
			Projectile.spawn(pk, from2, v0.normalized(), v0.length(), h, {"faction": faction, "gravity": g, "range": 80.0, "radius": float(a.get("radius", 3.0)), "exclude": [get_rid()]})
		"ground_aoe", "rockfall":
			for p in cur_attack.get("_points", [atk_target_pos]):
				var rr2 := float(a.get("radius", 2.5))
				for v in Hits.actors_in(p, rr2, faction):
					_deliver(v, h)
				FX.burst(p, "macula" if str(a.get("type", "")) == "shadow" else ("poison" if str(a.get("type", "")) == "poison" else "stone"), 18, 0.13, 5.0)
				FX.ring(p, rr2, Color("#8A4AB8") if str(a.get("type", "")) == "shadow" else Color("#8A8070"))
			Audio.play("explosion", atk_target_pos, -4.0)
			atk_hits_left = 1
		"pools":
			for p in cur_attack.get("_points", [atk_target_pos]):
				AreaEffect.create("bile", p, {"faction": faction, "radius": 2.5, "duration": float(a.get("duration", 8.0)), "hit": Hits.enemy_hit(self, {"damage": float(a.get("dps", 40.0)) * 0.5, "type": str(a.get("type", "poison"))}), "macula_per_s": float(a.get("macula_per_s", 0.0)), "buildup": {"poison": 8.0}})
			atk_hits_left = 1
		"ground_grab":
			for p in cur_attack.get("_points", [atk_target_pos]):
				for v in Hits.actors_in(p, 1.6, faction):
					_deliver(v, h)
					if v.get("statuses"):
						v.statuses.apply("rooted", 1.0)
				FX.burst(p, "shadow", 14, 0.12, 5.0)
			atk_hits_left = 1
		"grab":
			if target and dist_to(target) <= rng + radius + 0.5 and not (target.has_method("is_dodging") and target.is_dodging()):
				if target == Game.player and family == "ogre" and Game.m("immune_grab") > 0.0:
					# Grilhão Partido: o agarrão de ogro vira um golpe comum
					_deliver(target, h)
					FX.float_text(target.global_position + Vector3(0, 1.9, 0), T.t("combat.grab_immune"))
				else:
					grabbed = target
					if grabbed.get("statuses"):
						grabbed.statuses.apply("stun", 1.2)
					get_tree().create_timer(0.8).timeout.connect(_grab_bite.bind(h))
		"pull":
			if target and _can_see(target, rng + 2.0):
				var to := global_position - target.global_position
				to.y = 0
				var pull_d: float = max(0.0, to.length() - 2.5)
				if target.has_method("push"):
					target.push(to.normalized() * pull_d * 3.0)
				_deliver(target, h)
				FX.beam(global_position + Vector3(0, height * 0.7, 0), target.global_position + Vector3(0, 1.2, 0), Color("#6A6A70"), 0.4, 0.06)
		"gaze_stun":
			if target and dist_to(target) <= rng and target.has_method("looking_at"):
				if target.looking_at(global_position + Vector3(0, height * 0.8, 0), 0.6):
					target.statuses.apply("stun", float(a.get("stun", 1.5)))
					Events.notify.emit(T.t("combat.gazed"), "bad")
			FX.burst(head_point(), "macula", 20, 0.1, 3.0)
			Audio.play("roar", global_position)
		"debuff_player":
			if target and dist_to(target) <= rng + 2.0 and target.get("statuses"):
				var ap := str(a.get("applies", "slow"))
				target.statuses.apply(ap, float(a.get("duration", 4.0)), float(a.get("slow", 0.3)))
				FX.burst(target.global_position + Vector3(0, 1, 0), "shadow", 14)
		"totem":
			var tp := global_position + fwd * 2.0
			var heal := float(a.get("heal_pct_s", 0.02))
			AreaEffect.create("totem", tp, {"faction": faction, "radius": float(a.get("radius", 10.0)), "duration": float(a.get("duration", 30.0)), "hp": float(a.get("totem_hp", 120)) * dmg_scale, "heal_allies_pct_s": heal})
		"mine":
			var mp := global_position + fwd * 1.5
			AreaEffect.create("mine", mp, {"faction": faction, "radius": float(a.get("radius", 3.0)), "duration": 40.0, "trigger_radius": 1.4, "armed_after": float(a.get("fuse", 1.0)), "hp": 10.0, "hit": h})
		"summon", "call_pack":
			var sid := str(a.get("summon", enemy_id))
			_summon(sid, int(a.get("count", 2)), max(1, level - 1))
		"buff_allies":
			for al in _allies_near(float(a.get("radius", 10.0)), ""):
				al.buff_mult = float(a.get("buff", 0.25))
				al.buff_t = float(a.get("duration", 8.0))
				al.rig.flash(Color("#B8242A"), 0.3)
			FX.ring(global_position, float(a.get("radius", 10.0)), Color("#B8242A"))
		"heal_allies":
			for al in _allies_near(float(a.get("radius", 10.0)), ""):
				al.heal(al.hp_max * float(a.get("heal_pct", 0.2)))
			FX.ring(global_position, float(a.get("radius", 10.0)), Color("#7FBF5A"))
		"self_heal":
			heal(hp_max * float(a.get("heal_pct", 0.2)))
		"block", "advance", "formation":
			guard_t = float(a.get("duration", 2.5))
			front_immune = front_immune or bool(a.get("front_immune", false))
		"suicide":
			for v in Hits.actors_in(global_position, float(a.get("radius", 4.0)), faction):
				_deliver(v, h)
			FX.burst(global_position, "fire", 30, 0.16, 7.0)
			FX.ring(global_position, float(a.get("radius", 4.0)), Color("#E06020"))
			Audio.play("explosion", global_position)
			die(null)
		"sacrifice":
			var gob := _allies_near(8.0, "goblin")
			if gob.size() > 0:
				var victim: Node = gob[0]
				victim.die(null, true)
				heal(hp_max * float(a.get("heal_pct", 0.25)))
				buff_mult = 0.3
				buff_t = 10.0
				FX.burst(victim.global_position + Vector3(0, 1, 0), "blood", 20)
		"teleport", "smoke_teleport":
			if target:
				FX.burst(global_position + Vector3(0, 1, 0), "smoke", 20, 0.4, 2.0)
				var behind: Vector3 = target.global_position - (target.global_position - global_position).normalized() * -3.0
				if target.has_method("forward_flat"):
					behind = target.global_position - target.forward_flat() * 3.0
				global_position = Hits.ground_at(behind) + Vector3(0, 0.2, 0)
				FX.burst(global_position + Vector3(0, 1, 0), "smoke", 20, 0.4, 2.0)
				Audio.play("teleport", global_position)
		"levitate":
			if target and target.get("statuses"):
				target.statuses.apply("levitate", float(a.get("duration", 3.0)))
		"beam", "beam_sweep":
			beam_t = float(a.get("duration", 3.0))
			atk_t = beam_t
			beam_dir = (atk_target_pos - global_position).normalized()
			if k == "beam_sweep":
				beam_dir = beam_dir.rotated(Vector3.UP, deg_to_rad(-60))
		"arena_aoe", "edge_slam", "wave_line":
			_execute_arena(a, h)
		_:
			for v in Hits.cone(global_position, fwd, rng + radius * 0.5, 100.0, faction):
				_deliver(v, h)
				break


func _land_drop(a: Dictionary, h: Dictionary, k: String) -> void:
	if not is_instance_valid(self) or dead:
		return
	global_position = Hits.ground_at(atk_target_pos)
	hidden = false
	visible = true
	collision_layer = 4
	var rr: float = max(float(a.get("radius", 3.0)), 3.0)
	for v in Hits.actors_in(global_position, rr, faction):
		_deliver(v, h)
	FX.burst(global_position, "water" if k == "dive_emerge" else "dust", 30, 0.16, 6.0)
	FX.ring(global_position, rr, Color("#8A8070"))
	Audio.play("stomp", global_position)


func _grab_bite(h: Dictionary) -> void:
	if is_instance_valid(self) and not dead and grabbed and is_instance_valid(grabbed):
		_deliver(grabbed, h)
	grabbed = null


func _execute_arena(_a: Dictionary, _h: Dictionary) -> void:
	pass


func _update_beam(delta: float) -> void:
	var a := cur_attack
	if str(a.get("kind", "")) == "beam_sweep":
		beam_dir = beam_dir.rotated(Vector3.UP, deg_to_rad(120.0 / max(float(a.get("duration", 3.0)), 0.5)) * delta)
	elif target:
		var want := (target.global_position - global_position).normalized()
		beam_dir = beam_dir.lerp(want, clamp(delta * 0.8, 0.0, 1.0)).normalized()
	var from := head_point()
	var to := from + Vector3(beam_dir.x, 0, beam_dir.z).normalized() * float(a.get("range", 30.0))
	to.y = from.y - 1.0
	FX.beam(from, to, Color("#C2307A"), delta * 1.5, 0.35)
	for v in Hits.strip(global_position, beam_dir, float(a.get("range", 30.0)), 1.6, faction):
		var h := Hits.enemy_hit(self, a)
		h["amount"] = float(h["amount"]) * delta
		h["no_flinch"] = true
		h["dot"] = true
		v.take_hit(h)


func _shoot(a: Dictionary, h: Dictionary, yaw_off: float) -> void:
	if target == null:
		return
	var from := global_position + Vector3(0, height * 0.8, 0) + forward() * 0.6
	var aim: Vector3 = target.global_position + Vector3(0, 1.1, 0)
	var spd := float(a.get("proj_speed", 20.0))
	var grav := 9.8 if a.get("gravity", false) else 0.0
	# antecipação simples do movimento do alvo
	if target is CharacterBody3D:
		aim += (target as CharacterBody3D).velocity * clamp(from.distance_to(aim) / spd, 0.0, 1.2) * 0.5
	var dir := Enemy.ballistic_dir(from, aim, spd, grav)
	if yaw_off != 0.0:
		dir = dir.rotated(Vector3.UP, deg_to_rad(yaw_off))
	var pk := "arrow"
	var w := str(def.get("model", {}).get("weapon", ""))
	var tp := str(a.get("type", "pierce"))
	if w == "crossbow":
		pk = "bolt"
	elif tp in ["shadow", "light", "fire", "ice", "poison", "lightning"]:
		pk = tp if tp != "fire" else "fireball"
		if tp == "shadow":
			pk = "shadow"
	elif str(a.get("id", "")) in ["junk_throw", "rock_throw", "boulder"] or "rock" in str(a.get("id", "")):
		pk = "rock" if "rock" in str(a.get("id", "")) or "boulder" in str(a.get("id", "")) else "junk"
	elif str(a.get("applies", "")) == "rooted":
		pk = "web"
	elif w == "knife" or w == "spear":
		pk = "knife" if w == "knife" else "arrow"
	var p := Projectile.spawn(pk, from, dir, spd, h, {"faction": faction, "gravity": grav, "range": float(a.get("range", 30.0)) + 10.0, "exclude": [get_rid()], "radius": float(a.get("radius", 0.0)) if pk == "fireball" else 0.0})
	p.stick = pk in ["arrow", "bolt"]
	Audio.play("bow_release" if pk in ["arrow", "bolt"] else "throw", global_position, -3.0)


static func ballistic_dir(from: Vector3, to: Vector3, spd: float, g: float) -> Vector3:
	var d := to - from
	if g <= 0.0:
		return d.normalized()
	var flat := Vector2(d.x, d.z)
	var x := flat.length()
	var y := d.y
	var v2 := spd * spd
	var disc := v2 * v2 - g * (g * x * x + 2.0 * y * v2)
	if disc < 0.0 or x < 0.01:
		var dd := d.normalized()
		return Vector3(dd.x, dd.y + 0.35, dd.z).normalized()
	var ang := atan((v2 - sqrt(disc)) / (g * x))
	var fd := flat.normalized()
	return Vector3(fd.x * cos(ang), sin(ang), fd.y * cos(ang)).normalized()


## Velocidade de ataque atual (Praga reduz em 20%).
func _atk_speed() -> float:
	var s := atk_speed_mult
	if statuses and statuses.has("plague"):
		s *= 0.8
	return maxf(s, 0.1)


func _deliver(v: Node, h: Dictionary) -> void:
	if v == null or not is_instance_valid(v) or not v.has_method("take_hit"):
		return
	# Cegueira (50%) e tosse da Cortina de Fumaça: chance de errar o golpe
	var miss := 0.0
	if statuses.has("blind"):
		miss = 0.5
	if statuses.has("cough"):
		miss = maxf(miss, float(statuses.power.get("cough", 0.2)))
	if miss > 0.0 and randf() < miss:
		FX.float_text(v.global_position + Vector3(0, 1.9, 0), T.t("combat.miss"))
		return
	var hh := h.duplicate(true)
	hh["pos"] = v.global_position + Vector3(0, 1.1, 0)
	hh["dir"] = (v.global_position - global_position).normalized()
	var dealt: float = v.take_hit(hh)
	if dealt > 0.0 and lifesteal > 0.0:
		heal(dealt * lifesteal)


func _update_leap(delta: float) -> void:
	leap_t += delta / 0.55
	var p := leap_from.lerp(leap_to, clamp(leap_t, 0.0, 1.0))
	p.y += sin(clamp(leap_t, 0.0, 1.0) * PI) * 2.2
	global_position = p
	if leap_t >= 1.0:
		leap_t = -1.0
		var h := Hits.enemy_hit(self, cur_attack)
		for v in Hits.actors_in(global_position, 2.0, faction):
			_deliver(v, h)
		FX.burst(global_position, "dust", 14, 0.1, 3.0)
		Audio.play("land_heavy", global_position, -4.0)
		_after_hit()


func _update_charge(delta: float) -> void:
	var spd := run_speed * 2.6
	var step := charge_dir * spd * delta
	velocity = Vector3(charge_dir.x * spd, -2.0, charge_dir.z * spd)
	var before := global_position
	move_and_slide()
	charge_left -= step.length()
	rig.speed = spd
	rig.play("run")
	var h := Hits.enemy_hit(self, cur_attack)
	h["knockback"] = 4.0
	for v in Hits.actors_in(global_position + charge_dir * radius, radius + 0.8, faction):
		if v in charge_hit:
			continue
		charge_hit.append(v)
		_deliver(v, h)
	if global_position.distance_to(before) < step.length() * 0.3:
		charge_left = 0.0
		FX.burst(global_position + charge_dir * radius + Vector3(0, 1, 0), "dust", 12)
		if is_heavy():
			statuses.apply("stun", 1.0)
	if charge_left <= 0.0:
		charge_left = 0.0
		_after_hit()


func _summon(sid: String, n: int, lv: int) -> void:
	if not DB.enemies.has(sid):
		return
	for i in range(n):
		var off := Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		var e: Node = null
		if Game.world and Game.world.has_method("spawn_enemy"):
			e = Game.world.spawn_enemy(sid, lv, Hits.ground_at(global_position + off), {"alerted": true})
		if e:
			FX.burst(e.global_position + Vector3(0, 1, 0), "smoke", 12, 0.3, 2.0)


func heal(v: float) -> void:
	if dead or v <= 0.0:
		return
	if statuses and statuses.has("plague"):
		return
	if statuses and statuses.has("poison"):
		v *= DB.cfgf("status.poison.healing_mult", 0.5)
	hp = min(hp_max, hp + v)


# =============================================================== receber dano
func take_hit(h: Dictionary) -> float:
	if dead or invuln or hidden:
		return 0.0
	if str(h.get("faction", "")) == faction:
		return 0.0
	var src: Node = h.get("source", null)
	var t0: String = Hits.split_type(str(h.get("type", "impact")))[0]
	var t1: String = Hits.split_type(str(h.get("type", "impact")))[1]
	var mult := float(h.get("mult", 1.0)) * float(h.get("weak", 1.0))
	if is_boss():
		mult = min(mult, float(h.get("mult", 1.0)) * DB.cfgf("damage.boss_weakpoint_cap", 1.5)) if float(h.get("weak", 1.0)) > 1.0 else mult
	var crit: bool = h.get("crit", false)
	if crit:
		mult *= float(h.get("crit_mult", 1.5))
	# Necromante: servos causam mais dano em alvos com Ruína (talento)
	if src and is_instance_valid(src) and src.get("minion_owner") != null and statuses.has("ruin"):
		mult *= 1.0 + Game.m("minion_vs_ruin_pct")
	# ataque furtivo
	var unaware: bool = faction == "enemy" and ai_state in ["idle", "eating", "suspicious", "return"] and src == Game.player
	if unaware and not h.get("dot", false):
		var cls := str(Game.state["player"]["class_id"])
		var sm: float = float(DB.cfg("damage.stealth_mult", {}).get(cls, 2.0))
		if cls == "rogue" and _attacker_in_front(h):
			sm = float(DB.classes.get("rogue", {}).get("basic_attacks", {}).get("frontal_stealth_mult", 2.5))
		mult *= sm + Game.m("stealth_damage_pct")
		h["stealth"] = true
	mult *= statuses.damage_taken_mult()
	if opened_t > 0.0:
		mult *= 1.0 + DB.cfgf("damage.open_after_parry_bonus", 0.5)
	if statuses.has("freeze") and t0 == "impact":
		mult *= 1.0 + DB.cfgf("damage.frozen_impact_bonus", 0.5)
	if t0 == "lightning" and statuses.has("wet"):
		mult *= 1.0 + DB.cfgf("damage.wet_lightning_bonus", 0.3)
	if t0 == "light" and family in ["undead", "corrupted"]:
		mult *= 1.0 + DB.cfgf("damage.light_vs_undead_corrupted", 0.5)
	if t0 == "shadow" and family == "corrupted":
		mult *= 1.0 - DB.cfgf("damage.shadow_absorbed_by_corrupted", 0.25)
	# guarda frontal
	var blocked := false
	if (guard_t > 0.0 or front_immune) and _attacker_in_front(h) and not h.get("pierce_shields", false) and not h.get("dot", false):
		if t0 in Stats.PHYS or front_immune:
			mult *= 0.0 if front_immune and guard_t > 0.0 else 0.25
			blocked = true
	var res := (float(resist.get(t0, 0.0)) + float(resist.get(t1, 0.0))) * 0.5
	var var_r: Array = DB.cfg("damage.variance", [0.95, 1.05])
	var defn := defense * (1.0 - float(h.get("ignore_def", 0.0)))
	if statuses.has("cracked"):
		defn *= 1.0 - absf(float(statuses.power.get("cracked", 0.2)))
	var amount := 0.0
	if h.get("dot", false) and h.get("true_dot", false):
		amount = float(h.get("amount", 0.0)) * mult
	else:
		amount = Stats.final_damage(float(h.get("amount", 0.0)), t0, int(h.get("level", 1)), defn, res, mult, randf_range(float(var_r[0]), float(var_r[1])))
	if blocked and amount <= 1.0:
		amount = 0.0
	hp -= amount
	last_attacker = src
	# postura
	if not h.get("dot", false):
		# o multiplicador de impacto (×1,5) já vem no posture_mult da arma de quem golpeia
		var pd := float(h.get("posture", 10.0))
		if blocked:
			pd *= 0.5
		_posture_damage(pd)
	# estados
	var bu: Dictionary = h.get("buildup", {})
	for s in bu.keys():
		statuses.add(s, float(bu[s]), float(resist.get(s, resist.get(_status_res_type(s), 0.0))))
	if h.has("applies"):
		var ap: Array = h["applies"]
		statuses.apply(str(ap[0]), float(ap[1]), float(ap[2]) if ap.size() > 2 else 0.25)
	if h.get("wet", false):
		statuses.apply("wet", DB.cfgf("status.wet.duration_after", 10))   # Lágrima da Afogada
	if h.has("stun") and float(h["stun"]) > 0.0:
		statuses.apply("stun", float(h["stun"]) * (0.5 if is_heavy() else 1.0))
	if h.has("knockdown") and float(h["knockdown"]) > 0.0 and not is_heavy():
		statuses.apply("knockdown", float(h["knockdown"]))
	if h.has("slow"):
		var sl: Array = h["slow"]
		statuses.apply("slow", float(sl[1]), float(sl[0]))
	if h.has("knockback") and float(h["knockback"]) > 0.0 and not is_heavy():
		var kb: Vector3 = h.get("dir", -forward())
		kb.y = 0
		push(kb.normalized() * float(h["knockback"]) * 4.0)
	# reflexo de espinhos
	if reflect > 0.0 and str(h.get("kind", "")) == "melee" and src and src.has_method("take_hit") and amount > 0.0:
		src.take_hit({"amount": amount * reflect, "type": "pierce", "level": level, "source": self, "faction": faction, "mult": 1.0, "posture": 0.0, "kind": "reflect", "dot": true, "true_dot": true})
	# reação
	if amount > 0.0 and not h.get("no_flinch", false):
		rig.flash(Color("#F2E3C0") if not crit else Color("#F2B544"), 0.1)
		FX.burst(h.get("pos", aim_point()), "blood" if family != "undead" and family != "rift" else "bone", 6 if not crit else 12, 0.08, 3.0)
		Audio.play(str(def.get("hit_sound", "hit_flesh")) if not blocked else "block_hit", global_position, -2.0, randf_range(0.9, 1.1))
		if atk_phase == "windup" and cur_attack.get("interruptible", false) and amount >= float(cur_attack.get("interrupt_damage", 0.0)) * dmg_scale:
			_cancel_attack()
			_anim_lock = 0.5
			rig.play("hit")
		elif atk_phase == "" and posture > 0.0 and randf() < 0.35 and not is_heavy() and not is_boss():
			rig.play("hit")
			_anim_lock = 0.2
	FX.damage_number(h.get("pos", aim_point()), amount, crit, Color("#E8DFCF") if not blocked else Color("#9A9AA2"))
	Events.damage_dealt.emit({"attacker": src, "target": self, "amount": amount, "type": t0, "crit": crit, "weak": float(h.get("weak", 1.0)) > 1.0, "blocked": blocked, "zone": str(h.get("zone", "")), "kind": str(h.get("kind", "")), "stealth": h.get("stealth", false), "ability": str(h.get("ability", ""))})
	# reage ao atacante
	if src and is_instance_valid(src) and src is Node3D and src.has_method("is_alive"):
		if faction == "enemy":
			if ai_state != "combat":
				alert(src)
			elif taunt_t <= 0.0 and src != target and randf() < 0.4:
				target = src
		elif faction == "player" and target == null:
			target = src
	if hp <= 0.0:
		die(src)
	return amount


func _status_res_type(s: String) -> String:
	match s:
		"burn":
			return "fire"
		"freeze":
			return "ice"
		"poison":
			return "poison"
	return s


func _attacker_in_front(h: Dictionary) -> bool:
	var src: Node = h.get("source", null)
	var from: Vector3
	if src and is_instance_valid(src) and src is Node3D:
		from = (src as Node3D).global_position
	else:
		from = h.get("pos", global_position + forward())
	var to := from - global_position
	to.y = 0
	return to.length() < 0.01 or rad_to_deg(forward().angle_to(to)) < 65.0


func _posture_damage(pd: float) -> void:
	posture -= pd
	posture_wait = DB.cfgf("posture.regen_delay_s", 3)
	if posture <= 0.0:
		posture = posture_max
		on_posture_broken()


func on_posture_broken() -> void:
	var t := DB.cfgf("posture.kneel_s", 3.0) if is_heavy() else DB.cfgf("posture.stun_common_s", 1.2)
	statuses.apply("stun", t)
	statuses.active["broken"] = t
	_cancel_attack()
	rig.play("kneel" if is_heavy() else "stun")
	FX.burst(head_point(), "spark", 16, 0.1, 3.0)
	Audio.play("posture_break", global_position)
	Events.posture_broken.emit(self)


## O jogador aparou este golpe (seção 9.5): perde postura e fica aberto.
func on_parried(by: Node) -> void:
	_posture_damage(DB.cfgf("block.parry_posture", 50))
	opened_t = DB.cfgf("block.parry_open_s", 1.0)
	_cancel_attack()
	rig.play("stagger")
	Events.parry_success.emit(self)
	if by and by.has_method("on_parry_success"):
		by.on_parry_success(self)


func is_broken() -> bool:
	return statuses.has("broken") or statuses.has("knockdown")


func push(v: Vector3) -> void:
	if is_boss() or dead:
		return
	velocity += v
	velocity.y = max(velocity.y, 2.0)
	move_and_slide()


func apply_dot(amount: float, kind: String) -> void:
	if dead:
		return
	hp -= amount
	if randf() < 0.1:
		FX.burst(aim_point(), {"bleed": "blood", "burn": "fire", "poison": "poison"}.get(kind, "blood"), 3, 0.06, 1.5)
	if hp <= 0.0:
		die(last_attacker)


func on_burn_panic(t: float) -> void:
	if is_boss() or family in ["undead", "rift"]:
		return
	flee_t = t
	if ai_state == "combat":
		ai_state = "flee"


func taunt(by: Node3D, t: float) -> void:
	target = by
	taunt_t = t
	if ai_state != "combat":
		alert(by)


func fear(t: float, from: Node3D) -> void:
	if is_boss():
		return
	statuses.apply("fear", t)
	target = from
	_cancel_attack()


# =============================================================== morte e saque
func die(killer: Node, silent: bool = false) -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	ai_state = "dead"
	_release_tokens()
	_hide_icon()
	collision_layer = 0
	collision_mask = 1
	rig.play("death")
	rig.set_outline(Color(0, 0, 0, 0))
	corpse_t = 0.0
	if uid != "":
		Game.w()["dead"][uid] = true
	if silent:
		queue_free()
		return
	Audio.play(str(def.get("sfx", "goblin")) + "_death", global_position)
	FX.burst(aim_point(), "blood" if family != "undead" else "bone", 16, 0.1, 3.0)
	if faction == "player":
		if minion_owner and is_instance_valid(minion_owner) and minion_owner.has_method("on_minion_died"):
			minion_owner.on_minion_died(self)
		var tw := create_tween()
		tw.tween_interval(1.0)
		tw.tween_callback(queue_free)
		return
	# Elite explosivo
	if "explosive" in elite_mods:
		var ex: Dictionary = DB.raw.get("enemies", {}).get("elites", {}).get("modifiers", {}).get("explosive", {}).get("death_explosion", {})
		var r := float(ex.get("radius", 4))
		FX.telegraph_circle(global_position, r, 0.8)
		var h := Hits.enemy_hit(self, {"damage": 40.0 * float(ex.get("damage_mult", 1.5)), "type": "fire"})
		var pos := global_position
		get_tree().create_timer(0.8).timeout.connect(func():
			for v in Hits.actors_in(pos, r, "enemy"):
				v.take_hit(h)
			FX.burst(pos, "fire", 30, 0.16, 7.0)
			Audio.play("explosion", pos))
	if maculate and family == "goblin":
		AreaEffect.create("shadow_pool", global_position, {"faction": "enemy", "radius": 2.5, "duration": 6.0, "macula_per_s": 4.0})
	var kp: Node = killer
	if kp and kp.get("minion_owner") != null and is_instance_valid(kp.get("minion_owner")):
		kp = kp.minion_owner
	if kp == Game.player or killer == null:
		var mult := Stats.level_diff_xp_mult(Game.level(), level)
		Game.gain_xp(xp_value * mult, "kill")
	Events.enemy_killed.emit(self, killer)
	_drop_loot()


func _expire() -> void:
	die(null)


func _corpse(delta: float) -> void:
	corpse_t += delta
	if not is_on_floor():
		velocity = Vector3(0, velocity.y - 20.0 * delta, 0)
		move_and_slide()
	if corpse_t > DB.cfgf("world.corpse_time_s", 30):
		var tw := create_tween()
		tw.tween_property(rig, "scale", Vector3(1, 0.01, 1), 0.6)
		tw.tween_callback(queue_free)
		set_physics_process(false)


func _drop_loot() -> void:
	var items: Array = []
	var find := float(Game.stats.get("item_find", 0.0))
	var night := Game.is_night()
	for l in def.get("loot", []):
		var ch := float(l.get("chance", 0.0))
		if randf() < ch * (1.0 + find * 0.5):
			var q: Variant = l.get("qty", 1)
			var qty := 1
			if typeof(q) == TYPE_ARRAY:
				qty = randi_range(int(q[0]), int(q[1]))
			else:
				qty = int(q)
			if randf() < float(Game.stats.get("extra_material", 0.0)):
				qty += 1
			items.append([str(l["item"]), qty])
	for r in recoverables:
		items.append([r, 1])
	for d in extra_drops:
		if typeof(d) == TYPE_ARRAY:
			items.append([str(d[0]), int(d[1]) if d.size() > 1 else 1])
		elif typeof(d) == TYPE_STRING:
			items.append([str(d), 1])
	var gold := 0
	var gr: Array = def.get("gold", [0, 0])
	if gr.size() >= 2:
		gold = int(randi_range(int(gr[0]), int(gr[1])) * (1.0 + level * 0.05))
	if is_elite:
		gold *= 3
	# equipamento
	var gear: Dictionary = def.get("gear", {})
	var gear_chance := float(gear.get("chance", 0.0))
	if is_elite:
		gear_chance = 1.0
	var cls := str(Game.state["player"]["class_id"])
	var drops: Array = []
	if not no_gear and randf() < gear_chance * (1.0 + find):
		var min_r := ""
		if is_elite:
			min_r = "uncommon"
		var it := ItemGen.roll_gear(level, cls, find, night, min_r, str(gear.get("category", "")))
		if not it.is_empty():
			drops.append(it)
	# Maculados: Fragmento da Fenda
	if maculate:
		var mc: Dictionary = DB.raw.get("enemies", {}).get("maculate", {})
		var fc := float(mc.get("rift_fragment_chance_elite", 0.25)) if is_elite else float(mc.get("rift_fragment_chance", 0.05))
		if randf() < fc:
			items.append(["rift_fragment", 1])
	if items.is_empty() and drops.is_empty() and gold <= 0:
		return
	var bag := Interactable.make("loot", "loot", T.t("prompt.loot"), {"items": items, "gear": drops, "gold": gold}, 0.6, 0.8)
	if Game.world and Game.world.get("stuff"):
		Game.world.stuff.add_child(bag)
	else:
		get_parent().add_child(bag)
	bag.global_position = Hits.ground_at(global_position)
	var best := "common"
	for it2 in drops:
		if ItemGen.rarity_rank(str(it2.get("rarity", "common"))) > ItemGen.rarity_rank(best):
			best = str(it2.get("rarity", "common"))
	bag.set_visual(Models.prop_mesh("quest_item"), Shaders.glow_mat(ItemGen.rarity_color(best)) if drops.size() > 0 else null, 0.8)
	if drops.size() > 0 and ItemGen.rarity_rank(best) >= 3:
		var lt := OmniLight3D.new()
		lt.light_color = ItemGen.rarity_color(best)
		lt.omni_range = 4.0
		lt.position.y = 0.6
		bag.add_child(lt)
