class_name WarriorKit
extends Node
## Combate do Guerreiro (seções 4.11, 6, 9): combo leve de 3 golpes, ataque pesado
## carregado, bloqueio, aparar, golpe de escudo, finalizações, assassinatos,
## Fúria e as 5 habilidades com graus (AbilitySystem desta classe).

enum A { IDLE, LIGHT_WIND, LIGHT_STRIKE, LIGHT_RECOVER, HEAVY_CHARGE, HEAVY_STRIKE, HEAVY_RECOVER, BASH, RICOCHET, GUARD_BROKEN, ABILITY, FINISHER }

const ABILITIES := ["warrior_brutal_charge", "warrior_war_cry", "warrior_seismic_slam", "warrior_steel_whirlwind", "warrior_blood_fury"]

## Arcos dos golpes no espaço da câmera: direção inicial e final da lâmina.
const ARCS := {
	"light1": [Vector3(0.75, 0.5, -1.0), Vector3(-0.75, -0.45, -1.0)],
	"light2": [Vector3(-0.75, 0.5, -1.0), Vector3(0.75, -0.45, -1.0)],
	"light3": [Vector3(0.04, -0.06, -1.0), Vector3(0.0, -0.08, -1.0)],
	"heavy": [Vector3(0.0, 0.9, -1.0), Vector3(0.0, -0.65, -1.0)],
	"bash": [Vector3(0.0, -0.1, -1.0), Vector3(0.0, -0.15, -1.0)],
}

var player: Player
var state: int = A.IDLE
var t := 0.0
var combo := 0
var queued := false
var queued_t := 0.0
var _attack_held_t := 0.0
var _charge := 0.0
var _swing := ""
var _swing_mult := 1.0
var _swing_type := "corte"
var _swing_reach := 2.3
var _hit_targets: Array = []
var _swing_hit_any := false
var blocking := false
var _block_press_time := -10.0
var _block_parried := false
var _parry_penalty := 0.0
var _guard_broken_t := 0.0
var cooldowns: Dictionary = {}
var ability := ""
var ability_t := 0.0
var _charge_dir := Vector3.ZERO
var _charge_hits: Array = []
var _seismic_stage := 0
var _seismic_fall_start := 0.0
var _seismic_from_air := false
var _whirl_hit_t := 0.0
var _whirl_time := 0.0
var _whirl_loop: AudioStreamPlayer
var _fury_kills_bonus := 0.0
var _fatigue_t := 0.0
var _finisher_target: Node = null
var _finisher_kind := ""
var _finisher_done := false
var _time := 0.0
var _heartbeat: AudioStreamPlayer


func _ready() -> void:
	for id in ABILITIES:
		cooldowns[id] = 0.0
	Events.enemy_killed.connect(_on_enemy_killed)


func stats() -> Stats:
	return Game.pdata.stats


func vm() -> Viewmodel:
	return player.vm


# ---------------------------------------------------------------- consultas
func is_attacking() -> bool:
	return state in [A.LIGHT_WIND, A.LIGHT_STRIKE, A.HEAVY_STRIKE, A.BASH] or (state == A.ABILITY and ability != "warrior_war_cry")


func is_blocking() -> bool:
	return blocking


func is_charging() -> bool:
	return state == A.ABILITY and ability == "warrior_brutal_charge"


func is_invulnerable() -> bool:
	if state == A.FINISHER:
		return true
	if state == A.ABILITY and ability == "warrior_seismic_slam" and ability_t >= 0.15 and ability_t < 0.35:
		return true
	return false


## Fúria de Sangue: imune a atordoamento, derrubada, empurrão e Medo.
func is_cc_immune() -> bool:
	return player.has_buff("blood_fury")


func allows_running() -> bool:
	return state == A.IDLE and not blocking


func allows_jump() -> bool:
	return state == A.IDLE


func can_dodge() -> bool:
	# A recuperação dos ataques pode ser cancelada com esquiva (4.11).
	return state in [A.IDLE, A.LIGHT_RECOVER, A.HEAVY_RECOVER, A.HEAVY_CHARGE, A.RICOCHET] or (state == A.ABILITY and ability == "warrior_war_cry")


func can_use_item() -> bool:
	return state == A.IDLE


func blocks_stamina_regen() -> bool:
	return state == A.ABILITY and ability == "warrior_steel_whirlwind"


func override_ignores_gravity() -> bool:
	return is_charging()


func attack_speed() -> float:
	var s := 1.0 + minf(stats().attr("DES"), 40) * 0.005
	if player.has_buff("blood_fury"):
		s += float(DataDB.get_ability("warrior_blood_fury").get("velocidade_ataque_bonus", 0.25))
	if player.is_exhausted():
		s *= 1.0 - Balance.num("stamina.exausto_lentidao_ataque", 0.3)
	return s


func stamina_cost(base: float) -> float:
	if player.has_buff("blood_fury"):
		return base * float(DataDB.get_ability("warrior_blood_fury").get("custo_stamina_mult", 0.5))
	return base


func ability_info(id: String) -> Dictionary:
	var a := DataDB.get_ability(id)
	var rank := stats().ability_rank(id)
	var rd := DataDB.ability_rank_data(id, maxi(rank, 1))
	var cd_total := float(rd.get("recarga_s", a.get("recarga_s", 0)))
	return {
		"id": id, "rank": rank, "locked": rank <= 0, "level": int(a.get("nivel_desbloqueio", 1)),
		"cd": float(cooldowns.get(id, 0.0)), "cd_total": cd_total, "name": String(a.get("nome", id)),
		"ultimate": bool(a.get("suprema", false)), "active": ability == id and state == A.ABILITY,
	}


# ---------------------------------------------------------------- ciclo
func _physics_process(delta: float) -> void:
	_time += delta
	for id in cooldowns.keys():
		if cooldowns[id] > 0.0 and not (id == ability and id == "warrior_steel_whirlwind" and state == A.ABILITY):
			cooldowns[id] = maxf(cooldowns[id] - delta, 0.0)
	_parry_penalty = maxf(_parry_penalty - delta, 0.0)
	if _fatigue_t > 0.0:
		_fatigue_t -= delta
	queued_t = maxf(queued_t - delta, 0.0)
	if queued_t <= 0.0:
		queued = false
	player.speed_mult = _speed_mult()
	if player.dead:
		return
	_update_fury_fx(delta)
	if player.move_state == Player.Move.NORMAL or player.move_state == Player.Move.DODGE:
		_read_input(delta)
	match state:
		A.LIGHT_WIND:
			_process_light_wind(delta)
		A.LIGHT_STRIKE:
			_process_strike(delta, false)
		A.LIGHT_RECOVER:
			_process_recover(delta, 0.25)
		A.HEAVY_CHARGE:
			_process_heavy_charge(delta)
		A.HEAVY_STRIKE:
			_process_strike(delta, true)
		A.HEAVY_RECOVER:
			_process_recover(delta, 0.45)
		A.BASH:
			_process_bash(delta)
		A.RICOCHET:
			t += delta
			if t >= 0.3:
				_to_idle()
		A.GUARD_BROKEN:
			t += delta
			if t >= Balance.num("bloqueio.quebra_guarda_s", 1.2):
				_to_idle()
		A.ABILITY:
			_process_ability(delta)
		A.FINISHER:
			_process_finisher(delta)


func _speed_mult() -> float:
	var m := 1.0
	if blocking:
		m *= Balance.num("movimento.bloqueando_mult", 0.5)
	if state == A.HEAVY_CHARGE:
		m *= 0.6
	if state in [A.LIGHT_STRIKE, A.HEAVY_STRIKE, A.BASH]:
		m *= 0.35
	if state == A.ABILITY and ability == "warrior_steel_whirlwind":
		m *= float(DataDB.get_ability("warrior_steel_whirlwind").get("velocidade_mult", 0.6))
	if state == A.ABILITY and ability == "warrior_seismic_slam":
		m *= 0.3
	if state == A.FINISHER or state == A.GUARD_BROKEN:
		m = 0.0 if state == A.FINISHER else 0.6
	if _fatigue_t > 0.0:
		m *= 1.0 - float(DataDB.get_ability("warrior_blood_fury").get("cansaco_lentidao", 0.2))
	return m


func _read_input(delta: float) -> void:
	if not player.can_control():
		blocking = false
		return
	var armed := Game.pdata.has_weapon
	var pad_lb := Input.is_action_pressed("pad_lb")
	# Habilidades (teclado e controle: LB + A/B/X/Y, LB + RB = suprema)
	var slot := -1
	if Input.is_action_just_pressed("ability_1") or (pad_lb and Input.is_action_just_pressed("pad_a")):
		slot = 0
	elif Input.is_action_just_pressed("ability_2") or (pad_lb and Input.is_action_just_pressed("pad_b")):
		slot = 1
	elif Input.is_action_just_pressed("ability_3") or (pad_lb and Input.is_action_just_pressed("pad_x")):
		slot = 2
	elif Input.is_action_just_pressed("ability_4") or (pad_lb and Input.is_action_just_pressed("pad_y")):
		slot = 3
	elif Input.is_action_just_pressed("ability_5") or (pad_lb and Input.is_action_just_pressed("pad_rb")):
		slot = 4
	if slot >= 0:
		try_ability(ABILITIES[slot])
	# Bloqueio / aparar
	var block_held := Input.is_action_pressed("block")
	if Input.is_action_just_pressed("block"):
		_block_press_time = _time
		_block_parried = false
	if block_held and armed and _can_block():
		if not blocking:
			blocking = true
			vm().pose("block", 0.1)
			Audio.play("shield_raise", -10.0)
	elif blocking:
		blocking = false
		# Apertar e soltar sem aparar nada deixa o escudo baixo por 0,3 s (9.6).
		if _time - _block_press_time < 0.3 and not _block_parried:
			_parry_penalty = Balance.num("aparar.penalidade_erro_s", 0.3)
		if state == A.IDLE:
			vm().pose(vm()._offhand_idle(), 0.15)
	# Ataque
	if not armed:
		if Input.is_action_just_pressed("attack"):
			Events.notify.emit(tr("NOTIFY_NO_WEAPON"), Mat.TEXT2)
		return
	var attack_held := Input.is_action_pressed("attack")
	if Input.is_action_just_pressed("attack"):
		_attack_held_t = 0.0
		if blocking and state == A.IDLE:
			_start_bash()
		elif state == A.IDLE and player.move_state == Player.Move.NORMAL and player.using_item.is_empty():
			_start_light(0)
		elif state in [A.LIGHT_STRIKE, A.LIGHT_RECOVER, A.HEAVY_RECOVER, A.LIGHT_WIND] or player.move_state == Player.Move.DODGE:
			queued = true
			queued_t = Balance.num("esquiva.buffer_s", 0.2) + 0.1
	if attack_held:
		_attack_held_t += delta
	# Fila: ataque logo após a esquiva (0,35 s) ou no fim da recuperação.
	if queued and state == A.IDLE and player.move_state == Player.Move.NORMAL and player.using_item.is_empty():
		queued = false
		_start_light(0)


func _can_block() -> bool:
	if player.torch_on or _parry_penalty > 0.0:
		return false
	return state in [A.IDLE, A.LIGHT_RECOVER, A.HEAVY_RECOVER] and player.using_item.is_empty() and player.move_state == Player.Move.NORMAL


# ---------------------------------------------------------------- ataques leves e pesados
func _start_light(index: int) -> void:
	var cost := stamina_cost(float(stats().weapon().get("stamina_leve", 12)))
	if not player.has_stamina(cost):
		Events.notify.emit(tr("NOTIFY_NO_STAMINA"), Mat.TEXT2)
		return
	combo = index
	state = A.LIGHT_WIND
	t = 0.0
	_swing = "light%d" % (index + 1)
	_swing_mult = [1.0, 1.0, 1.2][index]
	_swing_type = "perfuracao" if index == 2 else String(stats().weapon().get("tipo_dano", "corte"))
	_swing_reach = float(stats().weapon().get("alcance_m", 2.3)) + (0.25 if index == 2 else 0.0)
	player.spend_stamina(cost)
	var wind := 0.15 / attack_speed()
	vm().pose(_swing + "_wind", wind, true, Tween.TRANS_SINE, Tween.EASE_OUT)


func _process_light_wind(delta: float) -> void:
	t += delta
	var wind := 0.15 / attack_speed()
	# Segurar o botão transforma o golpe em ataque pesado (4.7).
	if Input.is_action_pressed("attack") and t >= wind * 0.9 and _attack_held_t >= wind * 0.9 and combo == 0:
		var hcost := stamina_cost(float(stats().weapon().get("stamina_pesado", 25)))
		if player.stamina >= 1.0:
			state = A.HEAVY_CHARGE
			t = 0.0
			_charge = _attack_held_t
			player.spend_stamina(hcost - stamina_cost(float(stats().weapon().get("stamina_leve", 12))))
			vm().pose("heavy_charge", 0.3, true, Tween.TRANS_QUAD, Tween.EASE_OUT)
			Audio.play("heavy_charge", -6.0)
			return
	if t >= wind:
		_begin_strike(false)


func _process_heavy_charge(delta: float) -> void:
	_charge += delta
	t += delta
	var min_c := 0.4
	var max_c := 1.0
	vm().set_tremble(clampf((_charge - min_c) / (max_c - min_c), 0.0, 1.0) * 0.8)
	var released := not Input.is_action_pressed("attack")
	if (released and _charge >= min_c) or _charge >= max_c + 0.6:
		var k := clampf((_charge - min_c) / (max_c - min_c), 0.0, 1.0)
		_swing = "heavy"
		_swing_mult = lerpf(1.5, 2.2, k)
		_swing_type = String(stats().weapon().get("tipo_dano", "corte"))
		_swing_reach = float(stats().weapon().get("alcance_m", 2.3)) + 0.15
		vm().set_tremble(0.0)
		_begin_strike(true)


func _begin_strike(heavy: bool) -> void:
	state = A.HEAVY_STRIKE if heavy else A.LIGHT_STRIKE
	t = 0.0
	_hit_targets.clear()
	_swing_hit_any = false
	var dur := (0.15 if heavy else 0.12) / attack_speed()
	vm().pose(_swing + "_end" if not heavy else "heavy_end", dur, true, Tween.TRANS_QUAD, Tween.EASE_IN)
	vm().trail.color = Color(0.95, 0.45, 0.4, 0.85) if player.fury > Balance.num("furia.limiar_bonus", 50) else Color(0.86, 0.86, 0.84, 0.85)
	vm().trail.active = true
	Audio.play("swing_heavy" if heavy else "swing_light", -3.0)
	if heavy:
		Audio.play("effort", -8.0)


func _process_strike(delta: float, heavy: bool) -> void:
	var dur := (0.15 if heavy else 0.12) / attack_speed()
	var prev := t / dur
	t += delta
	var p := clampf(t / dur, 0.0, 1.0)
	# Amostra o arco da lâmina entre o quadro anterior e o atual.
	var arc: Array = ARCS[_swing if ARCS.has(_swing) else "light1"]
	for i in range(3):
		var k := lerpf(prev, p, float(i + 1) / 3.0)
		var dir_local: Vector3 = (arc[0] as Vector3).lerp(arc[1], k).normalized()
		if _sweep(dir_local, heavy):
			return
	if p >= 1.0:
		if not _swing_hit_any:
			_magnetism(heavy)
		vm().trail.active = false
		state = A.HEAVY_RECOVER if heavy else A.LIGHT_RECOVER
		t = 0.0
		var rec := (0.45 if heavy else 0.25) / attack_speed()
		vm().pose(vm()._offhand_idle(), rec, true, Tween.TRANS_SINE, Tween.EASE_IN_OUT)


## Lança um raio ao longo da lâmina. Retorna true se ricocheteou numa parede.
func _sweep(dir_local: Vector3, heavy: bool) -> bool:
	var cam := player.camera
	var eye := cam.global_position
	var dir := (cam.global_basis * dir_local).normalized()
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * _swing_reach, Player.LAYER_WORLD | Player.LAYER_HURTBOX)
	q.collide_with_areas = true
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit.collider
		if col is Area3D and col.has_meta("enemy"):
			var e: Node = col.get_meta("enemy")
			if is_instance_valid(e) and e.is_alive() and not _hit_targets.has(e):
				_apply_hit(e, String(col.get_meta("part", "corpo")), hit.position, heavy)
			return false
		var dist := eye.distance_to(hit.position)
		if dist < _swing_reach * 0.55 and not _swing_hit_any and state != A.HEAVY_STRIKE:
			_ricochet(hit.position, hit.normal)
			return true
		return false
	# Esfera na ponta para golpes de raspão.
	var sq := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.32
	sq.shape = sphere
	sq.collide_with_areas = true
	sq.collide_with_bodies = false
	sq.collision_mask = Player.LAYER_HURTBOX
	for dist in [_swing_reach * 0.6, _swing_reach * 0.9]:
		sq.transform = Transform3D(Basis(), eye + dir * dist)
		for r in space.intersect_shape(sq, 6):
			var a: Object = r.collider
			if a is Area3D and a.has_meta("enemy"):
				var e2: Node = a.get_meta("enemy")
				if is_instance_valid(e2) and e2.is_alive() and not _hit_targets.has(e2):
					_apply_hit(e2, String(a.get_meta("part", "corpo")), (a as Area3D).global_position, heavy)
					return false
	return false


## Se a lâmina não pegou ninguém, acerta o inimigo mais centralizado num cone curto.
func _magnetism(heavy: bool) -> void:
	var eye := player.eye_position()
	var look := player.look_dir()
	var best: Node = null
	var best_dot := 0.86
	for e in AIDirector.enemies:
		if not is_instance_valid(e) or not e.is_alive() or _hit_targets.has(e):
			continue
		var to_e: Vector3 = e.chest_position() - eye
		if to_e.length() > _swing_reach + e.reach_radius() * 0.6:
			continue
		var dot := look.dot(to_e.normalized())
		if dot > best_dot:
			best_dot = dot
			best = e
	if best:
		_apply_hit(best, "corpo", best.chest_position(), heavy)


func _ricochet(pos: Vector3, normal: Vector3) -> void:
	state = A.RICOCHET
	t = 0.0
	combo = 0
	queued = false
	vm().trail.active = false
	vm().pose("recoil", 0.08)
	vm().pose(vm()._offhand_idle(), 0.25, false)
	VFX.sparks(pos, normal, 10)
	Audio.play_3d("ricochet", pos, -2.0)
	player.add_shake(0.08, 0.12)
	Game.hitstop(0.05)


func _process_recover(delta: float, base: float) -> void:
	t += delta
	var rec := base / attack_speed()
	if queued and state == A.LIGHT_RECOVER and combo < 2 and t >= rec * 0.25:
		queued = false
		_start_light(combo + 1)
		return
	if t >= rec:
		var next := combo + 1 if state == A.LIGHT_RECOVER else 0
		_to_idle()
		if queued and next <= 2 and next > 0:
			queued = false
			_start_light(next)


func _to_idle() -> void:
	state = A.IDLE
	t = 0.0
	if not queued:
		combo = 0
	vm().trail.active = false


# ---------------------------------------------------------------- dano
## Monta o DamageInfo do jogador e aplica no inimigo (9.3 / 9.4 / 9.10).
func _apply_hit(e: Node, part: String, pos: Vector3, heavy: bool) -> void:
	_hit_targets.append(e)
	_swing_hit_any = true
	var info := make_info(_swing_mult, _swing_type, heavy)
	info.hit_position = pos
	info.direction = (e.global_position - player.global_position).normalized()
	if state == A.BASH:
		info.push = info.direction * 1.6
	var posture := Balance.num("postura_ataques.pesado" if heavy else "postura_ataques.leve", 10)
	if heavy:
		posture *= 1.0 + Balance.num("passivas_guerreiro.treinamento_militar_postura", 0.2)
	if _swing_type == "impacto":
		posture *= Balance.num("postura_ataques.mult_impacto", 1.5)
	info.posture = posture * (1.0 + stats().attr("FOR") * Balance.num("postura_ataques.bonus_por_for_pct", 1.0) / 100.0)
	if not heavy and state != A.BASH and player.fury > Balance.num("furia.limiar_bonus", 50):
		info.bonus_pct += Balance.num("furia.bonus_dano_leve", 0.1)
	deal(e, info, part)
	add_hit_feedback(info, heavy)


func make_info(mult: float, dtype: String, heavy: bool) -> DamageInfo:
	var info := DamageInfo.new()
	info.source = player
	info.base = stats().physical_power()
	info.multiplier = mult
	info.bonus_pct = player.physical_damage_bonus()
	info.damage_type = dtype
	info.attacker_level = stats().level
	info.crit_chance = stats().crit_chance()
	info.crit_mult = stats().crit_damage()
	info.is_heavy = heavy
	info.is_melee = true
	if player.has_buff("blood_fury"):
		info.lifesteal = float(player.buff_data("blood_fury").get("roubo_vida", 0.15))
	return info


## Aplica o golpe: ponto fraco, furtividade e efeitos no inimigo; roubo de vida e Fúria.
func deal(e: Node, info: DamageInfo, part: String = "corpo") -> void:
	info.target = e
	info.weak_part = part
	info.weak_mult = e.weak_point_mult(part, player.global_position)
	if not e.is_aware():
		info.force_crit = true
		info.stealth_mult = float(Balance.get_value("furtividade.multiplicador_furtivo.guerreiro", 2.0))
	e.take_damage(info)
	if info.lifesteal > 0.0 and info.final_amount > 0.0:
		player.heal(info.final_amount * info.lifesteal)
	Events.noise.emit(player.global_position, Balance.num("furtividade.audicao.combate", 20), player)


func add_hit_feedback(info: DamageInfo, heavy: bool) -> void:
	player.add_fury(Balance.num("furia.por_golpe_pesado" if heavy else "furia.por_golpe", 5))
	var stop := Balance.num("hitstop.pesado" if heavy else "hitstop.leve", 0.04)
	if info.was_crit or info.weak_mult > 1.01:
		stop = Balance.num("hitstop.critico", 0.1)
	Game.hitstop(stop)
	var sh: Array = Balance.get_value("tremor.golpe_pesado" if heavy else "tremor.golpe_leve", [0.05, 0.1])
	player.add_shake(float(sh[0]), float(sh[1]))


# ---------------------------------------------------------------- escudo
func _start_bash() -> void:
	var cost := stamina_cost(15.0)
	if not player.has_stamina(cost):
		return
	player.spend_stamina(cost)
	state = A.BASH
	t = 0.0
	_hit_targets.clear()
	_swing_hit_any = false
	_swing = "bash"
	_swing_mult = 0.5
	_swing_type = "impacto"
	_swing_reach = 1.8
	blocking = false
	vm().pose("bash", 0.1, true, Tween.TRANS_QUAD, Tween.EASE_OUT)
	vm().pose("block", 0.2, false)
	Audio.play("swing_heavy", -6.0)


func _process_bash(delta: float) -> void:
	t += delta
	if t >= 0.06 and t < 0.16 and _hit_targets.is_empty():
		_sweep(Vector3(0, -0.1, -1), false)
		if _hit_targets.is_empty():
			_magnetism(false)
	if t >= 0.35:
		_to_idle()


## Bloqueio e aparar (9.5 / 9.6). Retorna "parried", "blocked" ou "".
func try_defend(info: DamageInfo, in_front: bool) -> String:
	if not in_front or not Game.pdata.has_weapon or player.torch_on:
		return ""
	if state in [A.GUARD_BROKEN, A.FINISHER] or (state == A.ABILITY and ability != "warrior_war_cry"):
		return ""
	var shield := stats().shield()
	if shield.is_empty():
		return ""
	var window := Balance.num("aparar.janela_s", 0.15)
	if String(shield.get("subtipo", "")) == "pequeno":
		window = Balance.num("aparar.janela_escudo_pequeno_s", 0.2)
	window *= Balance.diff("janela_mult", 1.0)
	var since_press := _time - _block_press_time
	var pressed_recently := since_press <= window and _parry_penalty <= 0.0
	if info.parryable and info.blockable and info.is_melee and not info.is_projectile and pressed_recently:
		_do_parry(info)
		return "parried"
	if not blocking or not info.blockable:
		return ""
	var raw := info.base * info.multiplier * (1.0 + info.bonus_pct)
	var stability := float(shield.get("estabilidade", 55))
	var cost := raw * (1.0 - stability / 100.0) * Balance.num("bloqueio.mult_custo_stamina", 1.5)
	var reduction := float(shield.get("reducao_fisica", 0.9)) if info.is_physical() else 0.5
	if player.stamina < cost:
		# Quebra de Guarda: o escudo é jogado para o lado, 1,2 s vulnerável.
		player.stamina = 0.0
		player.spend_stamina(0.0)
		blocking = false
		state = A.GUARD_BROKEN
		t = 0.0
		vm().pose("guard_break", 0.12)
		Audio.play("guard_break", 0.0)
		player.add_shake(0.25, 0.25)
		player._apply_damage(info, 0.5)
		return "blocked"
	player.spend_stamina(cost)
	player._apply_damage(info, 1.0 - reduction)
	vm().pose("block_hit", 0.05)
	vm().pose("block", 0.12, false)
	var heavy := info.is_heavy
	if heavy:
		player.add_fury(Balance.num("furia.por_bloqueio_pesado", 12))
		player.block_recoil(1.0)
		Audio.play("block_heavy", 0.0)
	else:
		Audio.play("block_wood", -2.0)
		player.block_recoil(0.4)
	VFX.sparks(player.eye_position() + player.look_dir() * 0.7 + Vector3.DOWN * 0.25, -player.look_dir(), 6, Color(0.9, 0.75, 0.5))
	Events.player_blocked.emit(info, heavy)
	return "blocked"


func _do_parry(info: DamageInfo) -> void:
	_block_parried = true
	info.was_parried = true
	vm().pose("parry", 0.06)
	vm().pose("block" if blocking else vm()._offhand_idle(), 0.18, false)
	Audio.play("parry", 0.0, 0.03, "SFX", true)
	Events.screen_flash.emit(Color.WHITE, 0.08)
	Game.hitstop(Balance.num("aparar.hitstop_s", 0.12))
	player.add_shake(0.06, 0.1)
	VFX.sparks(player.eye_position() + player.look_dir() * 0.8, -player.look_dir(), 18, Color(1.0, 0.95, 0.8))
	if info.source and is_instance_valid(info.source) and info.source.has_method("on_parried"):
		info.source.on_parried()
	Events.parry_success.emit(info.source)


# ---------------------------------------------------------------- habilidades
func try_ability(id: String) -> bool:
	var info := ability_info(id)
	if info["locked"]:
		Events.notify.emit(tr("NOTIFY_LOCKED_ABILITY") % info["level"], Mat.TEXT2)
		Audio.play("ui_error", -8.0, 0.0, "UI")
		return false
	if not Game.pdata.has_weapon:
		Events.notify.emit(tr("NOTIFY_NO_WEAPON"), Mat.TEXT2)
		return false
	if float(info["cd"]) > 0.0:
		Events.notify.emit(tr("NOTIFY_COOLDOWN"), Mat.TEXT2)
		return false
	if not (state in [A.IDLE, A.LIGHT_RECOVER, A.HEAVY_RECOVER]) or not player.can_act():
		return false
	var a := DataDB.ability_rank_data(id, int(info["rank"]))
	var cost: Dictionary = a.get("custo", {})
	if cost.has("stamina"):
		if not player.has_stamina(float(cost["stamina"])):
			Events.notify.emit(tr("NOTIFY_NO_STAMINA"), Mat.TEXT2)
			return false
		player.spend_stamina(float(cost["stamina"]))
	if cost.has("stamina_por_s") and not player.has_stamina(5.0):
		Events.notify.emit(tr("NOTIFY_NO_STAMINA"), Mat.TEXT2)
		return false
	if cost.has("furia"):
		if player.fury < float(cost["furia"]):
			Events.notify.emit(tr("NOTIFY_NEED_FURY"), Mat.TEXT2)
			return false
		player.fury = 0.0
	blocking = false
	state = A.ABILITY
	ability = id
	ability_t = 0.0
	cooldowns[id] = float(a.get("recarga_s", 0.0))
	Events.ability_used.emit(id)
	match id:
		"warrior_brutal_charge":
			_start_charge(a)
		"warrior_war_cry":
			_start_war_cry(a)
		"warrior_seismic_slam":
			_start_seismic(a)
		"warrior_steel_whirlwind":
			_start_whirlwind(a)
		"warrior_blood_fury":
			_start_blood_fury(a)
	return true


func _rank_data(id: String) -> Dictionary:
	return DataDB.ability_rank_data(id, maxi(stats().ability_rank(id), 1))


func _process_ability(delta: float) -> void:
	ability_t += delta
	match ability:
		"warrior_brutal_charge":
			_process_charge(delta)
		"warrior_war_cry":
			if ability_t >= 0.6:
				_end_ability()
		"warrior_seismic_slam":
			_process_seismic(delta)
		"warrior_steel_whirlwind":
			_process_whirlwind(delta)
		"warrior_blood_fury":
			if ability_t >= 0.7:
				vm().set_tremble(0.0)
				_end_ability()


func _end_ability() -> void:
	if ability == "warrior_steel_whirlwind":
		vm().set_whirl(false)
		if _whirl_loop:
			_whirl_loop.queue_free()
			_whirl_loop = null
		cooldowns[ability] = float(_rank_data(ability).get("recarga_s", 10))
	player.override_active = false
	player.set_fov_offset(0.0)
	player.cam_extra = Vector3.ZERO
	ability = ""
	state = A.IDLE
	t = 0.0
	vm().pose(vm()._offhand_idle(), 0.25)


# --- Investida Brutal (6.7.1)
func _start_charge(a: Dictionary) -> void:
	_charge_dir = player.forward_flat()
	_charge_hits.clear()
	player.override_active = true
	player.override_velocity = _charge_dir * float(a.get("distancia_m", 8.0)) / float(a.get("duracao_s", 0.5))
	player.velocity.y = 0.0
	player.set_fov_offset(10.0)
	player.cam_extra = Vector3(0, -0.15, 0)
	vm().pose("charge", 0.1)
	Audio.play("ability_charge", -2.0)


func _process_charge(_delta: float) -> void:
	var a := _rank_data("warrior_brutal_charge")
	var dur := float(a.get("duracao_s", 0.5))
	if int(Engine.get_physics_frames()) % 3 == 0:
		VFX.dust(player.global_position + Vector3.UP * 0.1, 2, Color("6B6A70"), 0.18)
	var mods: Array = a.get("modificadores", [])
	var pass_through := "atravessa_3_goblins" in mods
	for e in AIDirector.enemies:
		if not is_instance_valid(e) or not e.is_alive() or _charge_hits.has(e):
			continue
		var to_e: Vector3 = e.global_position - player.global_position
		to_e.y = 0.0
		if to_e.length() > e.reach_radius() + 0.9 or _charge_dir.dot(to_e.normalized()) < 0.35:
			continue
		if absf(e.global_position.y - player.global_position.y) > 2.2:
			continue
		_charge_hits.append(e)
		_charge_hit(e, a)
		var stop: bool = not pass_through or e.get("family") != "goblin" or _charge_hits.size() >= 3
		if stop:
			_end_ability()
			return
	if player.is_on_wall() and ability_t > 0.06:
		_end_ability()
		return
	if ability_t >= dur:
		_end_ability()


func _charge_hit(e: Node, a: Dictionary) -> void:
	var info := make_info(float(a.get("dano_pct_pf", 140)) / 100.0, "impacto", true)
	info.ability_id = "warrior_brutal_charge"
	info.posture = 30.0
	info.hit_position = e.chest_position()
	info.direction = _charge_dir
	var mods: Array = a.get("modificadores", [])
	var stun := float(a.get("atordoa_s", 1.0))
	var push_m := float(a.get("empurrao_m", 3.0))
	if e.get("family") == "ogro":
		stun *= 0.5
		push_m = 1.0 if "recupera_20_stamina_empurra_ogros" in mods else 0.0
	# Contra uma parede o atordoamento dobra.
	if push_m > 0.0 and e.wall_behind(_charge_dir, push_m + 0.4):
		stun *= 2.0
	info.stun_time = stun
	info.push = _charge_dir * push_m * 5.0
	deal(e, info, "corpo")
	add_hit_feedback(info, true)
	if "recupera_20_stamina_empurra_ogros" in mods:
		player.add_stamina(20.0)
	VFX.ring(e.global_position, 2.2, Color("D8C8A8"), 0.35, 0.15)
	Audio.play_3d("charge_impact", e.global_position, 0.0)


# --- Grito de Guerra (6.7.2)
func _start_war_cry(a: Dictionary) -> void:
	player.add_fury(float(a.get("furia", 30)))
	player.add_buff("war_cry", float(a.get("duracao_s", 8)), {"dano_bonus": float(a.get("dano_bonus", 0.15)), "reducao_dano": float(a.get("reducao_dano", 0.0))})
	if a.has("cura_pct"):
		player.heal(player.max_hp() * float(a["cura_pct"]) / 100.0)
	var radius := float(a.get("raio_m", 8.0))
	var fear_limit := float(a.get("medo_limite_vida", 0.5))
	for e in AIDirector.enemies:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		if e.global_position.distance_to(player.global_position) > radius:
			continue
		if e.get("family") == "goblin" and e.hp_ratio() < fear_limit and not e.is_boss():
			e.apply_fear(float(a.get("medo_s", 3.0)))
		else:
			e.apply_taunt(float(a.get("provocacao_s", 4.0)))
	vm().pose("warcry_open", 0.18)
	vm().pose("warcry_hit", 0.12, false)
	vm().pose(vm()._offhand_idle(), 0.3, false)
	VFX.wave(player.global_position + Vector3.UP, radius, Color(0.75, 0.08, 0.08), 0.7)
	Audio.play("ability_war_cry", 0.0, 0.0)
	player.add_shake(0.12, 0.3)
	var lines := ["BARK_WAR_CRY_1", "BARK_WAR_CRY_2", "BARK_WAR_CRY_3"]
	player.bark(lines[randi() % lines.size()])
	Events.noise.emit(player.global_position, 25.0, player)


# --- Golpe Sísmico (6.7.3)
func _start_seismic(_a: Dictionary) -> void:
	_seismic_stage = 0
	_seismic_from_air = not player.is_on_floor()
	_seismic_fall_start = player._fall_start_y if _seismic_from_air else player.global_position.y
	if not _seismic_from_air:
		player.velocity.y = sqrt(2.0 * 18.0 * 1.2)
	vm().pose("seismic_up", 0.3, true, Tween.TRANS_QUAD, Tween.EASE_OUT)
	Audio.play("effort", -4.0)


func _process_seismic(delta: float) -> void:
	if _seismic_stage == 0:
		if ability_t >= (0.08 if _seismic_from_air else 0.35):
			_seismic_stage = 1
			player.velocity.y = -22.0
			vm().pose("seismic_down", 0.14, true, Tween.TRANS_QUAD, Tween.EASE_IN)
	elif _seismic_stage == 1:
		player.velocity.y = minf(player.velocity.y, -22.0)
		if player.is_on_floor() or ability_t > 1.4:
			_seismic_stage = 2
			_seismic_impact()
	elif ability_t >= 0.9 or _seismic_stage == 3:
		_end_ability()


func _seismic_impact() -> void:
	var a := _rank_data("warrior_seismic_slam")
	var radius := float(a.get("raio_m", 5.0))
	var mult := float(a.get("dano_pct_pf", 180)) / 100.0
	var mods: Array = a.get("modificadores", [])
	var fall := _seismic_fall_start - player.global_position.y
	if "dano_dobrado_apos_queda_3m" in mods and fall >= 3.0:
		mult *= 2.0
	var center := player.global_position
	for e in AIDirector.enemies:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		var d: float = e.global_position.distance_to(center)
		if d > radius + e.reach_radius() * 0.5 or absf(e.global_position.y - center.y) > 3.0:
			continue
		var info := make_info(mult, "impacto", true)
		info.ability_id = "warrior_seismic_slam"
		info.hit_position = e.chest_position()
		info.direction = (e.global_position - center).normalized()
		if e.get("family") == "ogro" or e.is_boss():
			info.posture = 40.0
		else:
			info.knockdown = true
			info.stun_time = 1.5
			info.posture = 20.0
		deal(e, info, "corpo")
		if "rachaduras_lentidao_30_3s" in mods:
			e.apply_slow(0.3, 3.0)
	player.add_fury(Balance.num("furia.por_golpe_pesado", 8))
	VFX.cracks(center, radius)
	var sh: Array = Balance.get_value("tremor.sismico", [0.4, 0.4])
	player.add_shake(float(sh[0]), float(sh[1]))
	Game.hitstop(0.08)
	Audio.play_3d("ability_seismic", center, 2.0)
	Events.noise.emit(center, 30.0, player)


## Chamado pelo Player ao aterrissar. Retorna true para anular o dano de queda.
func on_landed(dist: float) -> bool:
	if state == A.ABILITY and ability == "warrior_seismic_slam":
		var mods: Array = _rank_data("warrior_seismic_slam").get("modificadores", [])
		return "dano_dobrado_apos_queda_3m" in mods or dist < 6.0
	return false


# --- Redemoinho de Aço (6.7.4)
func _start_whirlwind(_a: Dictionary) -> void:
	_whirl_hit_t = 0.0
	_whirl_time = 0.0
	vm().set_whirl(true)
	_whirl_loop = Audio.play_loop_2d("whirlwind_loop", -4.0, "SFX")


func _process_whirlwind(delta: float) -> void:
	var a := _rank_data("warrior_steel_whirlwind")
	_whirl_time += delta
	var max_t := float(a.get("duracao_max_s", 3.0))
	var held := Input.is_action_pressed("ability_4") or (Input.is_action_pressed("pad_lb") and Input.is_action_pressed("pad_y"))
	player.spend_stamina(stamina_cost(float(a.get("custo", {}).get("stamina_por_s", 15))) * delta)
	if Settings.get_value("whirl_spin", false):
		player._yaw += delta * TAU * 1.5
	if not held or _whirl_time >= max_t or player.stamina <= 0.0:
		_end_ability()
		return
	_whirl_hit_t -= delta
	if _whirl_hit_t <= 0.0:
		_whirl_hit_t = 1.0 / float(a.get("golpes_por_s", 4))
		var radius := float(a.get("raio_m", 3.0))
		var mods: Array = a.get("modificadores", [])
		var any := false
		for e in AIDirector.enemies:
			if not is_instance_valid(e) or not e.is_alive():
				continue
			var to_e: Vector3 = e.global_position - player.global_position
			if Vector2(to_e.x, to_e.z).length() > radius + e.reach_radius() * 0.5 or absf(to_e.y) > 2.0:
				continue
			var info := make_info(float(a.get("dano_pct_pf", 45)) / 100.0, "corte", false)
			info.ability_id = "warrior_steel_whirlwind"
			info.posture = 6.0
			info.buildups = {"sangramento": float(a.get("sangramento_por_golpe", 8))}
			info.hit_position = e.chest_position()
			info.direction = to_e.normalized()
			if "puxa_inimigos" in mods:
				info.push = -to_e.normalized() * 2.0
			deal(e, info, "corpo")
			player.add_fury(Balance.num("furia.por_golpe", 5) * 0.5)
			if a.has("stamina_por_acerto"):
				player.add_stamina(float(a["stamina_por_acerto"]))
			any = true
		if any:
			Game.hitstop(0.025)
			player.add_shake(0.04, 0.08)
			Audio.play("hit_flesh", -6.0)


# --- Fúria de Sangue (6.7.5)
func _start_blood_fury(a: Dictionary) -> void:
	_fury_kills_bonus = 0.0
	player.add_buff("blood_fury", float(a.get("duracao_s", 12)), {"roubo_vida": float(a.get("roubo_vida", 0.15)), "grau": int(a.get("grau", 1))})
	vm().set_tremble(1.5)
	vm().set_veins(true, 0.5)
	Audio.play("ability_blood_fury", 0.0, 0.0)
	Audio.set_muffled(true)
	_heartbeat = Audio.play_loop_2d("heartbeat_loop", -2.0, "UI")
	player.bark("BARK_BLOOD_FURY")
	VFX.wave(player.global_position + Vector3.UP, 4.0, Color(0.6, 0.0, 0.0), 0.5)


func _update_fury_fx(_delta: float) -> void:
	var on := player.has_buff("blood_fury")
	if on:
		var pulse := 0.5 + 0.5 * sin(_time * TAU * 1.6)
		vm().set_veins(true, 0.3 + pulse)
		player.edges_mat.set_shader_parameter("edge_color", Color(0.55, 0.03, 0.03, 1.0))
	else:
		player.edges_mat.set_shader_parameter("edge_color", Color(0.0706, 0.0549, 0.0706, 1.0))


func on_buff_expired(id: String) -> void:
	if id == "blood_fury":
		var rank := stats().ability_rank("warrior_blood_fury")
		var a := _rank_data("warrior_blood_fury")
		vm().set_veins(false)
		vm().set_tremble(0.0)
		Audio.set_muffled(false)
		if _heartbeat:
			_heartbeat.queue_free()
			_heartbeat = null
		if a.has("explosao_pct_pf"):
			var radius := float(a.get("explosao_raio_m", 5.0))
			for e in AIDirector.enemies:
				if is_instance_valid(e) and e.is_alive() and e.global_position.distance_to(player.global_position) <= radius:
					var info := make_info(float(a["explosao_pct_pf"]) / 100.0, "corte", true)
					info.hit_position = e.chest_position()
					deal(e, info, "corpo")
			VFX.wave(player.global_position + Vector3.UP, radius, Color(0.55, 0.0, 0.0), 0.5)
			VFX.blood(player.global_position + Vector3.UP, Vector3.UP, Mat.BLOOD, 16)
		if rank < 5:
			_fatigue_t = float(DataDB.get_ability("warrior_blood_fury").get("cansaco_s", 2.0))
			player.add_buff("fatigue", _fatigue_t, {})


func _on_enemy_killed(_enemy: Node, info: DamageInfo) -> void:
	if info == null or info.source != player:
		return
	player.add_fury(Balance.num("furia.por_abate", 15))
	# Grau 3+: cada abate estende a Fúria de Sangue em 1 s (máximo de +6 s).
	if player.has_buff("blood_fury") and stats().ability_rank("warrior_blood_fury") >= 3 and _fury_kills_bonus < 6.0:
		_fury_kills_bonus += 1.0
		player.buffs["blood_fury"]["left"] = float(player.buffs["blood_fury"]["left"]) + 1.0


# ---------------------------------------------------------------- finalizações (9.11)
func do_finisher(e: Node) -> void:
	_start_execution(e, "finish")


func do_assassinate(e: Node) -> void:
	_start_execution(e, "assassinate")


func _start_execution(e: Node, kind: String) -> void:
	if not (state in [A.IDLE, A.LIGHT_RECOVER, A.HEAVY_RECOVER]):
		return
	state = A.FINISHER
	t = 0.0
	blocking = false
	_finisher_target = e
	_finisher_kind = kind
	_finisher_done = false
	e.on_execution_start(kind)
	vm().pose("finisher_up", 0.35, true, Tween.TRANS_QUAD, Tween.EASE_OUT)
	vm().pose("finisher_down", 0.16, false, Tween.TRANS_QUAD, Tween.EASE_IN)
	vm().pose(vm()._offhand_idle(), 0.45, false)
	player.set_fov_offset(-5.0)
	player.cam_extra_roll = 5.0


func _process_finisher(delta: float) -> void:
	t += delta
	if not _finisher_done and t >= 0.5:
		_finisher_done = true
		var e := _finisher_target
		if is_instance_valid(e) and e.is_alive():
			var info := make_info(Balance.num("finalizacao.dano_pct_poder", 400) / 100.0, "corte", true)
			info.ability_id = _finisher_kind
			info.no_variation = true
			info.hit_position = e.chest_position()
			info.direction = (e.global_position - player.global_position).normalized()
			if _finisher_kind == "assassinate":
				if e.get("family") == "ogro":
					info.base = e.max_hp * Balance.num("finalizacao.assassinato_ogro_pct_vida", 30) / 100.0
					info.multiplier = 1.0
					info.bonus_pct = 0.0
					info.ignore_defense = true
				else:
					info.base = e.hp * 10.0 + 9999.0
					info.ignore_defense = true
			e.take_damage(info)
			player.add_fury(Balance.num("finalizacao.furia_gerada", 25))
			Game.hitstop(0.12)
			player.add_shake(0.2, 0.25)
			Audio.play_3d("finisher_impact", e.chest_position(), 2.0)
	if t >= 1.2:
		player.set_fov_offset(0.0)
		player.cam_extra_roll = 0.0
		_finisher_target = null
		_to_idle()


# ---------------------------------------------------------------- utilidades
func cancel_all() -> void:
	if state == A.ABILITY:
		_end_ability()
	state = A.IDLE
	t = 0.0
	blocking = false
	queued = false
	combo = 0
	vm().trail.active = false
	vm().set_tremble(0.0)
	player.override_active = false
	player.set_fov_offset(0.0)
	player.cam_extra = Vector3.ZERO
	player.cam_extra_roll = 0.0


func on_dodge() -> void:
	if state == A.ABILITY:
		_end_ability()
	state = A.IDLE
	blocking = false
	vm().trail.active = false
	vm().set_tremble(0.0)


func on_offhand_changed() -> void:
	blocking = false


func on_death() -> void:
	cancel_all()
	player.remove_buff("blood_fury")
	player.remove_buff("war_cry")
	vm().set_veins(false)
	Audio.set_muffled(false)
	if _heartbeat:
		_heartbeat.queue_free()
		_heartbeat = null
	vm().pose("hidden", 1.2)


func reset() -> void:
	cancel_all()
	for id in cooldowns.keys():
		cooldowns[id] = 0.0
	_fatigue_t = 0.0
	_parry_penalty = 0.0
	vm().set_veins(false)
	Audio.set_muffled(false)
