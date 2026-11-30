class_name Enemy
extends CharacterBody3D
## AISystem comum (14.1 / 9.14): máquina de estados Ocioso/Patrulha → Suspeita →
## Alerta → Combate → Fuga → Busca → Retorno; percepção por visão (cone, alcance de
## dia/noite, periferia) e audição; fichas de ataque; ataques com aviso visual e
## sonoro; Postura, atordoamento, derrubada, Medo, provocação; morte, saque e XP.
## As espécies (goblin_raider.gd, goblin_archer.gd, ogre_chained.gd) estendem esta classe.

enum S { IDLE, PATROL, SUSPICIOUS, ALERT, COMBAT, FLEE, SEARCH, RETURN, DEAD }

const LAYER_ENEMY := 4
const LAYER_HURTBOX := 8

# --- ficha (dados)
var enemy_id := ""
var data: Dictionary = {}
var family := "goblin"
var display_name := ""
var level := 1
var native_level := 1
var is_elite := false
var unique_id := ""
var group_id := ""
var is_camp := false
var max_hp := 60.0
var hp := 60.0
var max_posture := 30.0
var posture := 30.0
var defense := 10.0
var resistances: Dictionary = {}
var walk_speed := 3.0
var run_speed := 6.0
var turn_rate := 720.0
var vision_day := 25.0
var vision_night := 15.0
var cone_deg := 110.0
var attacks: Dictionary = {}
var damage_mult := 1.0
var blood_color := Color("2F3A1E")
var body_radius := 0.35
var body_height := 1.15
var high_post := false

# --- estado
var state: int = S.IDLE
var state_t := 0.0
var activity := "ocioso"
var home_pos := Vector3.ZERO
var home_yaw := 0.0
var patrol_route: Array = []
var patrol_idx := 0
var detection := 0.0
var last_known_pos := Vector3.ZERO
var investigate_pos := Vector3.ZERO
var lost_sight_t := 0.0
var sees_player := false
var flee_t := 0.0
var feared_t := 0.0
var taunt_t := 0.0
var stun_t := 0.0
var knock_t := 0.0
var kneel_t := 0.0
var open_t := 0.0
var slow_t := 0.0
var slow_amount := 0.0
var posture_delay := 0.0
var hit_flash := 0.0
var alert_outline_t := 0.0
var hp_bar_t := 0.0
var icon := ""
var icon_t := 0.0
var executing := false
var dead_t := 0.0
var stolen_coins := 0
var flee_checked := false
var push_vel := Vector3.ZERO
var token_cd := 0.0
var leader := false
var loot: Array = []
var action: Dictionary = {}
var status: StatusEffects
var rig: EnemyRig
var nav: NavigationAgent3D
var meshes: Array = []
var hurtboxes: Array = []
var corpse_interact: Interactable
var _perceive_t := 0.0
var _repath_t := 0.0
var _last_nav_target := Vector3.INF
var _move_speed_now := 0.0
var _idle_sound_t := 0.0
var _search_point := Vector3.ZERO
var _search_point_t := 0.0
var _rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- criação
## Configura a ficha antes de entrar na árvore (14.2: escala por nível do Apêndice A6).
func setup(type_id: String, lvl: int, spawn: Dictionary) -> void:
	enemy_id = type_id
	data = DataDB.get_enemy(type_id)
	family = String(data.get("familia", "goblin"))
	display_name = String(data.get("nome", type_id))
	native_level = int(data.get("nivel_nativo", 1))
	level = lvl if lvl > 0 else native_level
	is_elite = bool(data.get("elite", false))
	unique_id = String(spawn.get("elite_id", ""))
	activity = String(spawn.get("atividade", "ocioso"))
	high_post = bool(spawn.get("posto_alto", false))
	patrol_route = spawn.get("rota", [])
	var fixed := bool(data.get("valores_fixos", false))
	var hp_mult := 1.0 if fixed else Balance.enemy_mult("vida", level) / Balance.enemy_mult("vida", native_level)
	damage_mult = 1.0 if fixed else Balance.enemy_mult("dano", level) / Balance.enemy_mult("dano", native_level)
	if is_elite and not fixed:
		hp_mult *= Balance.num("inimigos.elite.vida_mult", 2.5)
		damage_mult *= Balance.num("inimigos.elite.dano_mult", 1.3)
	if Game.is_night():
		hp_mult *= Balance.num("inimigos.noite.vida_mult", 1.1)
		damage_mult *= float(data.get("noite", {}).get("dano_mult", Balance.num("inimigos.noite.dano_mult", 1.15)))
	hp_mult *= Balance.diff("vida_inimigo", 1.0)
	damage_mult *= Balance.diff("dano_inimigo", 1.0)
	max_hp = float(data.get("vida", 60)) * hp_mult
	hp = max_hp
	max_posture = float(data.get("postura", 30)) * (Balance.num("inimigos.elite.postura_mult", 1.5) if is_elite and not fixed else 1.0)
	posture = max_posture
	defense = float(data.get("defesa", 10))
	resistances = data.get("resistencias", {})
	walk_speed = float(data.get("velocidade", {}).get("andar", 3.0))
	run_speed = float(data.get("velocidade", {}).get("correr", 6.0))
	turn_rate = float(data.get("velocidade", {}).get("giro_graus_s", 720.0))
	vision_day = float(data.get("percepcao", {}).get("visao_dia_m", Balance.num("percepcao.visao_dia_m", 25)))
	vision_night = float(data.get("percepcao", {}).get("visao_noite_m", Balance.num("percepcao.visao_noite_m", 15)))
	cone_deg = float(data.get("percepcao", {}).get("cone_graus", Balance.num("percepcao.cone_graus", 110)))
	blood_color = Color(String(data.get("visual", {}).get("sangue", "#2F3A1E")))
	attacks = {}
	for a in data.get("ataques", []):
		attacks[a["id"]] = a
	_rng.randomize()


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = LAYER_ENEMY
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5
	home_pos = global_position
	home_yaw = rotation.y
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = body_height
	cs.shape = cap
	cs.position = Vector3(0, body_height * 0.5, 0)
	add_child(cs)
	rig = EnemyRig.new()
	add_child(rig)
	_build_model()
	nav = NavigationAgent3D.new()
	nav.path_desired_distance = 0.7
	nav.target_desired_distance = 0.9
	nav.radius = body_radius
	nav.height = body_height
	nav.avoidance_enabled = false
	add_child(nav)
	status = StatusEffects.new(self)
	AIDirector.register(self)
	Events.noise.connect(_on_noise)
	Events.alarm_raised.connect(_on_alarm)
	_enter_idle_state()
	_idle_sound_t = _rng.randf_range(3.0, 9.0)
	_perceive_t = _rng.randf_range(0.0, 0.15)


## Implementado pela espécie: monta o modelo no `rig` e chama add_hurtbox().
func _build_model() -> void:
	pass


func add_mesh(parent: Node3D, kit: MeshKit, outlined := true) -> MeshInstance3D:
	var mi := Mat.instance(kit.build(), Mat.character() if outlined else Mat.environment(0.0), true)
	parent.add_child(mi)
	meshes.append(mi)
	if Settings.get_value("thick_outlines", false):
		mi.set_instance_shader_parameter("outline_scale", 1.8)
	return mi


func add_hurtbox(parent: Node3D, part: String, shape: Shape3D, offset: Vector3) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = LAYER_HURTBOX
	a.collision_mask = 0
	a.monitoring = false
	a.monitorable = true
	a.set_meta("enemy", self)
	a.set_meta("part", part)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	a.add_child(cs)
	a.position = offset
	parent.add_child(a)
	hurtboxes.append(a)
	return a


func _exit_tree() -> void:
	AIDirector.unregister(self)


# ---------------------------------------------------------------- consultas
func is_alive() -> bool:
	return state != S.DEAD


func is_engaged() -> bool:
	return state in [S.ALERT, S.COMBAT] or (state == S.FLEE and feared_t <= 0.0)


func is_aware() -> bool:
	return is_engaged() or detection >= 1.0 or state == S.FLEE


func is_boss() -> bool:
	return false


func hp_ratio() -> float:
	return hp / maxf(max_hp, 1.0)


func reach_radius() -> float:
	return body_radius


func chest_position() -> Vector3:
	return global_position + Vector3.UP * body_height * 0.65


func eye_position() -> Vector3:
	return global_position + Vector3.UP * body_height * 0.9


func head_position() -> Vector3:
	return global_position + Vector3.UP * (body_height + 0.15)


func status_max_hp() -> float:
	return max_hp


func status_resist() -> float:
	return 0.0


func can_act() -> bool:
	return state != S.DEAD and stun_t <= 0.0 and knock_t <= 0.0 and kneel_t <= 0.0 and not executing


## Multiplicador de ponto fraco (9.10). As costas valem para ogros.
func weak_point_mult(part: String, attacker_pos: Vector3) -> float:
	for w in data.get("pontos_fracos", []):
		if String(w["parte"]) == part:
			return float(w["mult"])
	if part != "cabeca":
		var to_att := attacker_pos - global_position
		to_att.y = 0.0
		var fwd := -global_basis.z
		if to_att.length() > 0.01 and rad_to_deg(fwd.angle_to(to_att.normalized())) > 120.0:
			for w in data.get("pontos_fracos", []):
				if String(w["parte"]) == "costas":
					return float(w["mult"])
	return 1.0


func can_be_finished() -> bool:
	if state == S.DEAD or executing:
		return false
	return kneel_t > 0.0 or (stun_t > 0.0 and hp_ratio() < Balance.num("finalizacao.vida_limite_pct", 10) / 100.0)


## Assassinato (9.11): por trás, sem ter detectado o jogador.
func can_be_assassinated(p: Node3D) -> bool:
	if state == S.DEAD or executing or is_aware():
		return false
	if family == "ogro" and activity != "dormir":
		return false
	if absf(p.global_position.y - global_position.y) > 1.2:
		return false
	var to_p := p.global_position - global_position
	to_p.y = 0.0
	var fwd := -global_basis.z
	return rad_to_deg(fwd.angle_to(to_p.normalized())) > 110.0 or activity == "dormir"


func wall_behind(dir: Vector3, dist: float) -> bool:
	var from := chest_position()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (dist + body_radius), 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- ciclo
func _physics_process(delta: float) -> void:
	if state == S.DEAD:
		_process_dead(delta)
		return
	_tick(delta)
	if Game.state != Game.State.PLAYING and Game.state != Game.State.DEAD:
		rig.update_rig(delta, 0.0)
		return
	_perceive_t -= delta
	if _perceive_t <= 0.0:
		_perceive_t = 0.12
		_perceive(0.12)
	var desired := Vector3.ZERO
	if not action.is_empty():
		desired = _process_action(delta)
	elif can_act():
		desired = _think(delta)
	_apply_movement(desired, delta)
	_update_visuals(delta)


func _tick(delta: float) -> void:
	state_t += delta
	status.update(delta)
	for v in ["stun_t", "knock_t", "kneel_t", "open_t", "slow_t", "feared_t", "taunt_t", "hit_flash", "alert_outline_t", "hp_bar_t", "icon_t", "token_cd"]:
		var cur: float = get(v)
		if cur > 0.0:
			set(v, maxf(cur - delta, 0.0))
	if knock_t <= 0.0 and rig.lie > 0.0 and state != S.DEAD:
		rig.lie = move_toward(rig.lie, 0.0, delta * 4.0)
	if kneel_t <= 0.0 and posture <= 0.0:
		posture = max_posture
	posture_delay = maxf(posture_delay - delta, 0.0)
	if posture_delay <= 0.0 and posture < max_posture:
		posture = minf(posture + Balance.num("inimigos.postura_regen_por_s", 10) * delta, max_posture)
	if state == S.RETURN:
		hp = minf(hp + max_hp * Balance.num("inimigos.retorno_regen_pct_por_s", 2) / 100.0 * delta, max_hp)
	_idle_sound_t -= delta
	if _idle_sound_t <= 0.0:
		_idle_sound_t = _rng.randf_range(5.0, 12.0)
		var snd := String(data.get("sons", {}).get("ocioso", ""))
		if snd != "" and activity != "dormir" and state != S.FLEE:
			Audio.play_3d(snd, eye_position(), -8.0, 25.0)


# ---------------------------------------------------------------- percepção
func _perceive(dt: float) -> void:
	var p: Player = Game.player
	if p == null or p.dead:
		sees_player = false
		detection = maxf(0.0, detection - dt)
		return
	if activity == "dormir" and not is_engaged():
		sees_player = false
		return
	var eye := eye_position()
	var target := p.chest_position()
	var to_p := target - eye
	var dist := to_p.length()
	var range_m := vision_night if Game.is_night() else vision_day
	var fwd := -global_basis.z
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var ang := rad_to_deg(fwd.angle_to(flat.normalized())) if flat.length() > 0.01 else 0.0
	var in_view := false
	if is_engaged():
		in_view = dist <= range_m * 1.6
	elif dist <= range_m and ang <= cone_deg * 0.5:
		in_view = true
	elif dist <= Balance.num("percepcao.periferia_m", 8) and ang <= Balance.num("percepcao.periferia_graus", 160) * 0.5 and p.is_moving_fast():
		in_view = true
	sees_player = in_view and (_los(eye, target) or _los(eye, p.eye_position()))
	if sees_player:
		last_known_pos = p.global_position
		lost_sight_t = 0.0
		if not is_engaged():
			var vis := p.visibility_factor()
			var t_det := lerpf(Balance.num("furtividade.deteccao_min_s", 0.5), Balance.num("furtividade.deteccao_max_s", 1.5), clampf(dist / range_m, 0.0, 1.0))
			t_det = t_det / maxf(vis, 0.05) * Balance.diff("reacao_mult", 1.0)
			if dist < 2.5:
				t_det *= 0.4
			detection = minf(detection + dt / t_det, 1.0)
			if detection >= 1.0:
				become_alert(p.global_position)
			elif detection > 0.2 and state in [S.IDLE, S.PATROL, S.RETURN, S.SEARCH]:
				_enter_suspicious(p.global_position)
	else:
		if is_engaged():
			lost_sight_t += dt
		elif state != S.SUSPICIOUS:
			detection = maxf(0.0, detection - Balance.num("furtividade.decaimento_por_s", 0.35) * dt)
		else:
			detection = maxf(0.0, detection - Balance.num("furtividade.decaimento_por_s", 0.35) * dt * 0.5)


func _los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _on_noise(pos: Vector3, radius: float, source: Node) -> void:
	if state == S.DEAD or source == self:
		return
	var hear_radius := radius * (0.5 if activity == "dormir" else 1.0)
	var d := global_position.distance_to(pos)
	if d > hear_radius:
		return
	if is_engaged():
		if source is Player:
			last_known_pos = (source as Node3D).global_position
		return
	if activity == "dormir":
		activity = "ocioso"
	if radius >= Balance.num("furtividade.audicao.combate", 20) and source is Player:
		become_alert((source as Node3D).global_position)
	else:
		detection = maxf(detection, 0.35)
		_enter_suspicious(pos)


func _on_alarm(camp_id: String, pos: Vector3) -> void:
	if state == S.DEAD or group_id != camp_id:
		return
	if not is_engaged() and Game.player:
		become_alert(Game.player.global_position, false)


## Viu o jogador: grita para os aliados num raio de 15 m e mostra "!" por 1 s.
func become_alert(player_pos: Vector3, shout := true) -> void:
	if state == S.DEAD or is_engaged():
		return
	if activity == "dormir":
		activity = "ocioso"
	detection = 1.0
	last_known_pos = player_pos
	_set_state(S.ALERT)
	icon = "!"
	icon_t = 1.0
	alert_outline_t = 0.5
	if shout:
		var snd := String(data.get("sons", {}).get("alerta", "goblin_alert"))
		Audio.play_3d(snd, eye_position(), 0.0, 45.0)
		Audio.subtitle("SUB_OGRE_ROAR" if family == "ogro" else "SUB_GOBLIN_ALERT", global_position)
		var r := Balance.num("inimigos.grito_alerta_raio_m", 15)
		var any_leader := false
		for e in AIDirector.enemies:
			if is_instance_valid(e) and e != self and e.is_alive() and e.get("group_id") == group_id and e.leader:
				any_leader = true
		if not any_leader:
			leader = true
		for e in AIDirector.enemies:
			if is_instance_valid(e) and e != self and e.is_alive() and e.global_position.distance_to(global_position) <= r:
				e.call_deferred("become_alert", player_pos, false)
	Events.enemy_alerted.emit(self)
	_on_alerted()


func _on_alerted() -> void:
	pass


func _enter_suspicious(pos: Vector3) -> void:
	if state == S.DEAD or is_engaged():
		return
	investigate_pos = pos
	if state != S.SUSPICIOUS:
		_set_state(S.SUSPICIOUS)
		icon = "?"
		icon_t = 2.5
		Audio.play_3d(String(data.get("sons", {}).get("ocioso", "goblin_chatter")), eye_position(), -6.0, 20.0)


func _set_state(s: int) -> void:
	if state == S.DEAD:
		return
	if s != S.COMBAT and s != S.ALERT:
		AIDirector.release_token(self)
	state = s
	state_t = 0.0


func _enter_idle_state() -> void:
	_set_state(S.PATROL if patrol_route.size() >= 2 else S.IDLE)


# ---------------------------------------------------------------- decisão
## Retorna a velocidade desejada (no plano XZ). As espécies sobrescrevem _combat().
func _think(delta: float) -> Vector3:
	var p: Player = Game.player
	match state:
		S.IDLE:
			rig_idle_activity()
			_face_yaw(home_yaw, delta, 0.3)
			if global_position.distance_to(home_pos) > 1.2:
				return _steer_to(home_pos, walk_speed * 0.8)
			return Vector3.ZERO
		S.PATROL:
			rig_idle_activity()
			if patrol_route.is_empty():
				_set_state(S.IDLE)
				return Vector3.ZERO
			var wp: Array = patrol_route[patrol_idx]
			var tgt := Vector3(float(wp[0]), global_position.y, float(wp[1]))
			if Vector2(tgt.x - global_position.x, tgt.z - global_position.z).length() < 1.0:
				patrol_idx = (patrol_idx + 1) % patrol_route.size()
				return Vector3.ZERO
			return _steer_to(tgt, walk_speed * 0.55)
		S.SUSPICIOUS:
			rig.clear_pose()
			# Para, olha na direção e depois vai investigar o ponto.
			if state_t < 1.0:
				_face_point(investigate_pos, delta)
				return Vector3.ZERO
			if global_position.distance_to(investigate_pos) > 1.5 and state_t < 12.0:
				return _steer_to(investigate_pos, walk_speed * 0.7)
			_face_yaw(rotation.y + sin(state_t * 1.3) * 0.8, delta, 0.5)
			if state_t > 8.0:
				detection = 0.0
				_set_state(S.RETURN)
			return Vector3.ZERO
		S.ALERT:
			rig.clear_pose()
			if p:
				_face_point(p.global_position, delta)
			if state_t >= 0.6 * Balance.diff("reacao_mult", 1.0):
				_set_state(S.COMBAT)
			return Vector3.ZERO
		S.COMBAT:
			if p == null or p.dead:
				_set_state(S.RETURN)
				return Vector3.ZERO
			if feared_t > 0.0:
				_set_state(S.FLEE)
				return Vector3.ZERO
			if global_position.distance_to(home_pos) > Balance.num("inimigos.leash_m", 40) and taunt_t <= 0.0:
				_set_state(S.RETURN)
				detection = 0.0
				return Vector3.ZERO
			if lost_sight_t > 3.0 and taunt_t <= 0.0:
				if global_position.distance_to(last_known_pos) < 2.0 or lost_sight_t > 8.0:
					_set_state(S.SEARCH)
					_search_point = last_known_pos
					return Vector3.ZERO
				return _steer_to(last_known_pos, run_speed)
			return _combat(delta, p)
		S.FLEE:
			if p == null:
				_set_state(S.RETURN)
				return Vector3.ZERO
			if feared_t <= 0.0 and flee_t <= 0.0:
				_set_state(S.COMBAT if not p.dead else S.RETURN)
				return Vector3.ZERO
			flee_t = maxf(flee_t - delta, 0.0)
			var away := global_position - p.global_position
			away.y = 0.0
			var dest := global_position + away.normalized() * 6.0
			return _steer_to(dest, run_speed)
		S.SEARCH:
			# Procura no último local conhecido por 15 s.
			_search_point_t -= delta
			if _search_point_t <= 0.0:
				_search_point_t = 3.0
				var a := _rng.randf() * TAU
				_search_point = last_known_pos + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 6.0)
			if state_t > Balance.num("inimigos.busca_s", 15):
				detection = 0.0
				_set_state(S.RETURN)
			return _steer_to(_search_point, walk_speed * 0.8)
		S.RETURN:
			rig.clear_pose()
			if global_position.distance_to(home_pos) < 1.5:
				detection = 0.0
				_enter_idle_state()
				return Vector3.ZERO
			return _steer_to(home_pos, walk_speed)
	return Vector3.ZERO


## Comportamento de combate da espécie.
func _combat(_delta: float, _p: Player) -> Vector3:
	return Vector3.ZERO


## Pose da atividade ociosa (comer, afiar, dormir...). As espécies sobrescrevem.
func rig_idle_activity() -> void:
	pass


# ---------------------------------------------------------------- movimento
func _steer_to(target: Vector3, speed: float) -> Vector3:
	var next := target
	if nav and NavigationServer3D.map_get_iteration_id(nav.get_navigation_map()) > 0:
		_repath_t -= get_physics_process_delta_time()
		if _repath_t <= 0.0 or target.distance_to(_last_nav_target) > 1.0:
			_repath_t = 0.35
			_last_nav_target = target
			nav.target_position = target
		var np := nav.get_next_path_position()
		if np.distance_to(global_position) > 0.2:
			next = np
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		return Vector3.ZERO
	return dir.normalized() * speed


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for e in AIDirector.enemies:
		if e == self or not is_instance_valid(e) or not e.is_alive():
			continue
		var d: Vector3 = global_position - e.global_position
		d.y = 0.0
		var min_d: float = body_radius + e.body_radius + 0.25
		var l := d.length()
		if l < min_d and l > 0.001:
			push += d / l * (min_d - l) * 4.0
	return push


func _apply_movement(desired: Vector3, delta: float) -> void:
	var speed_scale := 1.0
	if slow_t > 0.0:
		speed_scale *= 1.0 - slow_amount
	if not can_act():
		desired = Vector3.ZERO
	desired *= speed_scale
	desired += _separation()
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	hv = hv.move_toward(desired, 30.0 * delta)
	hv += push_vel
	push_vel = push_vel.move_toward(Vector3.ZERO, 18.0 * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5
	if high_post and state != S.DEAD and push_vel.length() < 0.1:
		# Arqueiros em postos altos não saem andando da plataforma.
		var to_home := home_pos - global_position
		to_home.y = 0.0
		if to_home.length() > 1.2:
			velocity.x = to_home.x * 2.0
			velocity.z = to_home.z * 2.0
		elif desired.length() > 0.01:
			velocity.x *= 0.2
			velocity.z *= 0.2
	move_and_slide()
	_move_speed_now = Vector2(velocity.x, velocity.z).length()
	if desired.length() > 0.2 and action.is_empty() and can_act():
		_face_dir(desired, delta)


func _face_dir(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	var want := atan2(-dir.x, -dir.z)
	_face_yaw(want, delta, 1.0)


func _face_point(p: Vector3, delta: float, rate_mult := 1.0) -> void:
	var d := p - global_position
	d.y = 0.0
	if d.length() < 0.05:
		return
	_face_yaw(atan2(-d.x, -d.z), delta, rate_mult)


func _face_yaw(want: float, delta: float, rate_mult := 1.0) -> void:
	var diff := wrapf(want - rotation.y, -PI, PI)
	var step := deg_to_rad(turn_rate) * rate_mult * delta
	rotation.y += clampf(diff, -step, step)


func angle_to_player() -> float:
	var p: Player = Game.player
	if p == null:
		return 180.0
	var d := p.global_position - global_position
	d.y = 0.0
	return rad_to_deg((-global_basis.z).angle_to(d.normalized()))


func flat_dist_to_player() -> float:
	var p: Player = Game.player
	if p == null:
		return 999.0
	var d := p.global_position - global_position
	return Vector2(d.x, d.z).length()


## O jogador está de costas para este inimigo? (ataques por trás: 20% menos frequentes)
func behind_player() -> bool:
	var p: Player = Game.player
	if p == null:
		return false
	var to_me := global_position - p.global_position
	to_me.y = 0.0
	return p.forward_flat().angle_to(to_me.normalized()) > deg_to_rad(100.0)


# ---------------------------------------------------------------- ataques
## Inicia um ataque com aviso (telegraph) visual e sonoro (9.1).
func start_attack(id: String) -> void:
	if not attacks.has(id):
		return
	var a: Dictionary = attacks[id]
	action = {"id": id, "phase": "wind", "t": 0.0, "data": a, "hit": false, "n": 0}
	var snd := String(a.get("som_aviso", ""))
	if snd != "":
		Audio.play_3d(snd, eye_position(), 0.0, 40.0, 0.06)
		if snd == "archer_whistle":
			Audio.subtitle("SUB_ARCHER", global_position)
	var unblock := bool(a.get("imbloqueavel", false))
	Events.enemy_telegraph.emit(self, id, float(a.get("aviso_s", 0.5)), unblock)
	_on_attack_wind(id)


func _process_action(delta: float) -> Vector3:
	var a: Dictionary = action["data"]
	action["t"] = float(action["t"]) + delta
	var t: float = action["t"]
	var id := String(action["id"])
	match String(action["phase"]):
		"wind":
			_face_wind(id, delta)
			if t >= float(a.get("aviso_s", 0.5)):
				action["phase"] = "strike"
				action["t"] = 0.0
				_on_attack_strike(id)
			return _wind_motion(id, delta)
		"strike":
			var v := _strike_update(id, t, delta)
			if float(action["t"]) >= float(a.get("golpe_s", 0.15)) and String(action.get("phase", "")) == "strike":
				action["phase"] = "recover"
				action["t"] = 0.0
				_on_attack_recover(id)
			return v
		"recover":
			if t >= float(a.get("recuperacao_s", 0.5)):
				var done_id := id
				action = {}
				_on_attack_finished(done_id)
	return Vector3.ZERO


func _face_wind(_id: String, delta: float) -> void:
	if Game.player:
		_face_point(Game.player.global_position, delta, 0.8)


func _wind_motion(_id: String, _delta: float) -> Vector3:
	return Vector3.ZERO


func _on_attack_wind(_id: String) -> void:
	pass


func _on_attack_strike(id: String) -> void:
	_melee_check(id)


func _strike_update(_id: String, _t: float, _delta: float) -> Vector3:
	return Vector3.ZERO


func _on_attack_recover(_id: String) -> void:
	pass


func _on_attack_finished(_id: String) -> void:
	pass


func cancel_action() -> void:
	if action.is_empty():
		return
	action = {}
	rig.clear_pose(10.0)
	AIDirector.release_token(self)


## Monta o golpe a partir da ficha do ataque (com escala de nível e dificuldade).
func make_attack_info(id: String, damage_key := "dano") -> DamageInfo:
	var a: Dictionary = attacks[id]
	var info := DamageInfo.new()
	info.source = self
	info.attack_id = id
	info.base = float(a.get(damage_key, a.get("dano", 10))) * damage_mult
	info.damage_type = String(a.get("tipo", "corte"))
	info.attacker_level = level
	info.posture = float(a.get("postura", 10))
	info.is_heavy = bool(a.get("pesado", false))
	info.blockable = bool(a.get("bloqueavel", true))
	info.parryable = info.blockable and not bool(a.get("imbloqueavel", false))
	info.knockdown = bool(a.get("derruba", false))
	info.crit_chance = 0.0
	info.buildups = a.get("acumulo", {}).duplicate()
	info.is_melee = not a.has("projetil")
	info.is_projectile = a.has("projetil")
	return info


## Verifica se o jogador está no alcance e no ângulo do golpe e aplica.
func _melee_check(id: String, damage_key := "dano") -> String:
	var p: Player = Game.player
	if p == null or p.dead:
		return ""
	var a: Dictionary = attacks[id]
	var to_p := p.global_position - global_position
	var dy := absf(to_p.y)
	to_p.y = 0.0
	var reach := float(a.get("alcance_m", 1.6)) + 0.35
	if to_p.length() > reach or dy > 2.2:
		return "miss"
	if not bool(a.get("area", false)):
		var half := float(a.get("angulo_graus", 90.0)) * 0.5
		if to_p.length() > 0.5 and rad_to_deg((-global_basis.z).angle_to(to_p.normalized())) > half:
			return "miss"
	var info := make_attack_info(id, damage_key)
	info.direction = to_p.normalized()
	info.push = to_p.normalized() * (7.0 if info.knockdown else 2.0)
	var r: String = p.receive_hit(info)
	_on_hit_result(id, r)
	return r


func _on_hit_result(_id: String, _result: String) -> void:
	pass


## Aparar (9.6): perde 50 de Postura e fica aberto por 1 s.
func on_parried() -> void:
	cancel_action()
	open_t = Balance.num("aparar.aberto_s", 1.0)
	posture_delay = Balance.num("inimigos.postura_regen_atraso_s", 3)
	posture -= Balance.num("aparar.dano_postura_inimigo", 50)
	if posture <= 0.0:
		_posture_break()
	else:
		stun_t = maxf(stun_t, 0.6)
		_on_staggered()


# ---------------------------------------------------------------- dano recebido
func take_damage(info: DamageInfo) -> void:
	if state == S.DEAD:
		return
	if open_t > 0.0:
		info.bonus_pct += Balance.num("aparar.bonus_dano_aberto", 0.5)
	if knock_t > 0.0:
		info.bonus_pct += Balance.num("status.derrubado_bonus_dano", 0.25)
	Balance.compute_damage(info, defense, resistances)
	hp -= info.final_amount
	hit_flash = 1.0
	hp_bar_t = 5.0
	for k in info.buildups.keys():
		status.add(String(k), float(info.buildups[k]))
	var pmult := 1.0
	for w in data.get("pontos_fracos", []):
		if String(w["parte"]) == info.weak_part and w.has("postura_mult"):
			pmult = float(w["postura_mult"])
	posture -= info.posture * pmult
	posture_delay = Balance.num("inimigos.postura_regen_atraso_s", 3)
	var hit_pos := info.hit_position if info.hit_position != Vector3.ZERO else chest_position()
	VFX.blood(hit_pos, info.direction, blood_color, 6 if not info.is_heavy else 10)
	var col := VFX.damage_color(info.damage_type)
	if info.weak_mult > 1.01:
		col = Color("D4A23A")
		Audio.play_3d("weakpoint", hit_pos, 0.0)
	VFX.damage_number(hit_pos + Vector3.UP * 0.3, info.final_amount, col, info.was_crit)
	Audio.play_3d("hit_flesh_heavy" if info.is_heavy else "hit_flesh", hit_pos, 0.0)
	if info.was_crit:
		Audio.play_3d("crit", hit_pos, -4.0)
	Events.damage_dealt.emit(info)
	if hp <= 0.0:
		die(info)
		return
	Audio.play_3d(String(data.get("sons", {}).get("dor", "goblin_hurt")), eye_position(), -4.0, 30.0)
	if not is_engaged() and Game.player:
		become_alert(Game.player.global_position)
		_set_state(S.COMBAT)
	if activity == "dormir":
		activity = "ocioso"
	_react_to_hit(info)
	if posture <= 0.0 and kneel_t <= 0.0:
		_posture_break()


## Reação ao golpe: goblins recuam (cancelam o golpe no aviso); ogros ignoram golpes leves.
func _react_to_hit(info: DamageInfo) -> void:
	if info.stun_time > 0.0:
		apply_stun(info.stun_time)
	if info.knockdown:
		knock_down(maxf(info.stun_time, 1.5))
	if info.push.length() > 0.01:
		push_vel += info.push
	if family != "ogro" and not action.is_empty() and String(action.get("phase", "")) == "wind":
		cancel_action()
		stun_t = maxf(stun_t, 0.25)
		_on_staggered()
	# Fuga com pouca vida (14.3.1)
	var flee_pct := float(data.get("comportamento", {}).get("foge_abaixo_vida_pct", 0)) / 100.0
	if not flee_checked and flee_pct > 0.0 and hp_ratio() < flee_pct:
		flee_checked = true
		var chance := float(data.get("comportamento", {}).get("chance_fuga", 0.0))
		if Game.is_night():
			chance = float(data.get("noite", {}).get("chance_fuga", chance))
		if _rng.randf() < chance:
			flee_t = 4.0
			_set_state(S.FLEE)


func _on_staggered() -> void:
	pass


func _posture_break() -> void:
	posture = 0.0
	cancel_action()
	Events.posture_broken.emit(self)
	Audio.play_3d("posture_break", chest_position(), 0.0)
	if family == "ogro":
		kneel_t = Balance.num("inimigos.ajoelhado_quebra_postura_s", 3.0)
		_on_kneel()
	else:
		apply_stun(Balance.num("inimigos.atordoamento_quebra_postura_s", 1.2))
		posture = max_posture


func _on_kneel() -> void:
	pass


func apply_stun(duration: float) -> void:
	if state == S.DEAD:
		return
	stun_t = maxf(stun_t, duration)
	cancel_action()
	_on_staggered()


func knock_down(duration: float) -> void:
	if family == "ogro" or state == S.DEAD:
		return
	knock_t = maxf(knock_t, duration)
	cancel_action()
	rig.lie = 1.0
	rig.lie_side = 1.0 if _rng.randf() < 0.5 else -1.0


func apply_slow(amount: float, duration: float) -> void:
	slow_amount = amount
	slow_t = maxf(slow_t, duration)


## Medo: foge do jogador por um tempo (9.7).
func apply_fear(duration: float) -> void:
	if state == S.DEAD or is_boss():
		return
	feared_t = duration
	cancel_action()
	_set_state(S.FLEE)
	Audio.play_3d("goblin_fear", eye_position(), -2.0)


## Provocação: passa a mirar o jogador (Grito de Guerra).
func apply_taunt(duration: float) -> void:
	if state == S.DEAD:
		return
	taunt_t = duration
	if not is_engaged() and Game.player:
		become_alert(Game.player.global_position, false)
	if state == S.FLEE and feared_t <= 0.0:
		_set_state(S.COMBAT)


func status_triggered_vfx(type: String) -> void:
	if type == "sangramento":
		VFX.blood(chest_position(), Vector3.UP, blood_color, 14)


func _status_damage(amount: float, type: String) -> void:
	if state == S.DEAD:
		return
	hp -= amount
	hp_bar_t = 5.0
	if hp <= 0.0:
		var info := DamageInfo.new()
		info.source = Game.player
		info.damage_type = type
		info.final_amount = amount
		die(info)


func _status_triggered(type: String) -> void:
	status_triggered_vfx(type)
	if type == "queimadura" and (family == "goblin"):
		flee_t = Balance.num("status.queimadura.panico_s", 1.5)
		_set_state(S.FLEE)


func on_execution_start(_kind: String) -> void:
	executing = true
	cancel_action()
	stun_t = maxf(stun_t, 2.0)


# ---------------------------------------------------------------- morte e saque
func die(info: DamageInfo) -> void:
	if state == S.DEAD:
		return
	info.killed = true
	state = S.DEAD
	hp = 0.0
	executing = false
	action = {}
	AIDirector.release_token(self)
	AIDirector.unregister(self)
	collision_layer = 0
	collision_mask = 1
	for h in hurtboxes:
		h.monitorable = false
		h.collision_layer = 0
	rig.lie = 1.0
	rig.lie_side = 1.0 if _rng.randf() < 0.5 else -1.0
	rig.clear_pose(6.0)
	Audio.play_3d(String(data.get("sons", {}).get("morte", "goblin_death")), eye_position(), 0.0, 35.0)
	VFX.blood(chest_position(), info.direction, blood_color, 16)
	# XP (5.6 / 5.7)
	if info.source == Game.player or info.source == null:
		var xp := float(data.get("xp", 10))
		if not bool(data.get("valores_fixos", false)):
			xp = Balance.scale_enemy_value(xp, "xp", native_level, level)
			if is_elite:
				xp *= Balance.num("inimigos.elite.xp_mult", 4)
		xp *= Balance.xp_level_mult(level, Game.pdata.stats.level)
		Game.give_xp(int(round(xp)), "inimigo")
	_roll_loot()
	if unique_id != "" and Game.pdata and not Game.pdata.dead_uniques.has(unique_id):
		Game.pdata.dead_uniques.append(unique_id)
	if leader and group_id != "":
		AIDirector.notify_leader_death(group_id)
	corpse_interact = Interactable.new("ACT_LOOT", 0.8)
	corpse_interact.callback = _loot_corpse
	corpse_interact.position = Vector3(0, 0.4, 0)
	add_child(corpse_interact)
	Events.enemy_killed.emit(self, info)
	_on_died()


func _on_died() -> void:
	pass


func _roll_loot() -> void:
	loot.clear()
	var luck := 1.0 + (Game.pdata.stats.item_find() if Game.pdata else 0.0)
	for entry in data.get("saque", []):
		var item := String(entry["item"])
		if item == "moedas":
			var n := _rng.randi_range(int(entry.get("min", 1)), int(entry.get("max", 1)))
			if is_elite:
				n *= int(data.get("moedas_mult_elite", 1))
			loot.append([item, n])
			continue
		if _rng.randf() < float(entry.get("chance", 1.0)) * luck:
			var q := _rng.randi_range(int(entry.get("min", 1)), int(entry.get("max", 1)))
			loot.append([item, q])
	if stolen_coins > 0:
		loot.append(["moedas", stolen_coins * 2])


func _loot_corpse(_player: Node) -> void:
	if loot.is_empty():
		corpse_interact.enabled = false
		return
	for l in loot:
		var id := String(l[0])
		var n := int(l[1])
		Game.pdata.add_item(id, n)
		Events.item_picked.emit(id, n)
	loot.clear()
	corpse_interact.enabled = false
	Audio.play("loot", -4.0, 0.05, "UI")
	Events.hint.emit("HINT_INVENTORY")


func _process_dead(delta: float) -> void:
	dead_t += delta
	if not is_on_floor():
		velocity.y -= 18.0 * delta
		velocity.x = move_toward(velocity.x, 0.0, 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 6.0 * delta)
		move_and_slide()
	rig.update_rig(delta, 0.0)
	var stay := Balance.num("inimigos.corpo_permanece_s", 30)
	if dead_t > stay:
		var k := clampf((dead_t - stay) / 2.0, 0.0, 1.0)
		for m in meshes:
			if is_instance_valid(m):
				m.set_instance_shader_parameter("dissolve", k)
				m.set_instance_shader_parameter("dissolve_edge", Color(0.45, 0.42, 0.4))
		if k >= 1.0:
			queue_free()


# ---------------------------------------------------------------- visual
func _update_visuals(delta: float) -> void:
	rig.update_rig(delta, _move_speed_now)
	var flash := 1.0 if hit_flash > 0.86 else 0.0
	var outline := Color(0, 0, 0, 0)
	if is_elite:
		outline = Color(Mat.GOLD, 0.85)
	if alert_outline_t > 0.0:
		outline = Color(Color("5A0E0E"), 1.0)
	var burning := 1.0 if status.is_active("queimadura") else 0.0
	for m in meshes:
		if is_instance_valid(m):
			m.set_instance_shader_parameter("flash", flash)
			m.set_instance_shader_parameter("outline_tint", outline)
			m.set_instance_shader_parameter("burning", burning)
	if stun_t > 0.0 or kneel_t > 0.0:
		rig.tremble = 1.5
	else:
		rig.tremble = 0.0


## Volta para casa com vida cheia (descanso na Lanterna / morte do jogador).
func reset_to_home() -> void:
	if state == S.DEAD:
		return
	cancel_action()
	global_position = home_pos
	rotation.y = home_yaw
	velocity = Vector3.ZERO
	hp = max_hp
	posture = max_posture
	detection = 0.0
	stun_t = 0.0
	knock_t = 0.0
	kneel_t = 0.0
	feared_t = 0.0
	taunt_t = 0.0
	flee_checked = false
	executing = false
	status.clear()
	rig.lie = 0.0
	patrol_idx = 0
	_enter_idle_state()


func debug_kill() -> void:
	var info := DamageInfo.new()
	info.source = Game.player
	info.base = hp * 10.0 + 1000.0
	info.ignore_defense = true
	info.no_variation = true
	take_damage(info)
