class_name GoblinRaider
extends Enemy
## Goblin Saqueador (14.3.1): ataca em grupo, recua depois de golpear, rodeia o
## jogador. Golpe de Faca (aviso 0,35 s), Pulo Selvagem (0,5 s), Arremesso de Lixo
## quando não alcança o jogador, Roubo de moedas. Também toca o gongo do acampamento.

var _nodes: Dictionary = {}
var _retreat_t := 0.0
var _leap_cd := 0.0
var _junk_cd := 0.0
var _decide_t := 0.0
var _leap_target := Vector3.ZERO
var _leap_from := Vector3.ZERO
var ring_alarm := false
var gong_pos := Vector3.INF
var _ring_t := 0.0
var _activity_t := 0.0

const POSES := {
	"faca_wind": {"arm_r": Vector3(-150, 0, -20), "torso": Vector3(-8, 0, 0), "head": Vector3(10, 0, 0)},
	"faca_strike": {"arm_r": Vector3(60, 0, 15), "torso": Vector3(-38, 0, 0), "head": Vector3(25, 0, 0)},
	"pulo_wind": {"torso": Vector3(-48, 0, 0), "leg_l": Vector3(45, 0, 0), "leg_r": Vector3(45, 0, 0), "arm_r": Vector3(-70, 0, -30), "arm_l": Vector3(-70, 0, 30), "head": Vector3(40, 0, 0)},
	"pulo_air": {"torso": Vector3(-25, 0, 0), "arm_r": Vector3(-165, 0, -10), "arm_l": Vector3(-130, 0, 20), "leg_l": Vector3(-25, 0, 0), "leg_r": Vector3(15, 0, 0)},
	"lixo_wind": {"arm_r": Vector3(-170, 0, -10), "torso": Vector3(-5, 0, 0)},
	"lixo_throw": {"arm_r": Vector3(45, 0, 0), "torso": Vector3(-35, 0, 0)},
	"comer": {"arm_r": Vector3(-75, 0, 18), "arm_l": Vector3(-80, 0, -18), "head": Vector3(38, 0, 0), "torso": Vector3(-30, 0, 0)},
	"afiar": {"arm_r": Vector3(-60, 0, 25), "arm_l": Vector3(-55, 0, -20), "head": Vector3(35, 0, 0)},
	"aquecer": {"arm_r": Vector3(-65, 0, 10), "arm_l": Vector3(-65, 0, -10), "torso": Vector3(-28, 0, 0)},
	"vigia": {"torso": Vector3(-12, 0, 0), "head": Vector3(5, 0, 0)},
	"atordoado": {"torso": Vector3(8, 0, 0), "head": Vector3(25, 0, 18), "arm_r": Vector3(-20, 0, -40), "arm_l": Vector3(-20, 0, 40)},
	"medo": {"arm_r": Vector3(-170, 0, -25), "arm_l": Vector3(-170, 0, 25), "torso": Vector3(-35, 0, 0)},
	"gongo": {"arm_r": Vector3(-140, 0, -40), "torso": Vector3(-15, 0, 0)},
	"gongo_hit": {"arm_r": Vector3(-20, 0, 30), "torso": Vector3(-30, 0, 0)},
}


func _init() -> void:
	body_radius = 0.32
	body_height = 1.1


func _build_model() -> void:
	_nodes = GoblinModel.build(self, "raider")


func reach_radius() -> float:
	return 0.45


# ---------------------------------------------------------------- ociosidade
func rig_idle_activity() -> void:
	_activity_t += get_physics_process_delta_time()
	var rat: Node3D = _nodes.get("rat")
	if rat:
		rat.visible = activity == "comer"
	match activity:
		"comer":
			rig.set_pose(POSES["comer"], 6.0)
			rig.parts["head"].rotation_degrees.x = 38.0 + sin(_activity_t * 6.0) * 8.0
		"afiar":
			var p: Dictionary = POSES["afiar"].duplicate()
			p["arm_r"] = Vector3(-60 + sin(_activity_t * 5.0) * 18.0, 0, 25)
			rig.set_pose(p, 10.0)
		"aquecer":
			rig.set_pose(POSES["aquecer"], 4.0)
		"vigia":
			rig.set_pose(POSES["vigia"], 4.0)
		"dormir":
			rig.clear_pose()
			rig.lie = 1.0
		_:
			rig.clear_pose(4.0)


func _update_visuals(delta: float) -> void:
	if activity != "comer" and _nodes.has("rat"):
		_nodes["rat"].visible = false
	if state == S.FLEE and feared_t > 0.0:
		rig.set_pose(POSES["medo"], 10.0)
	elif stun_t > 0.0 and state != S.DEAD and knock_t <= 0.0:
		rig.set_pose(POSES["atordoado"], 14.0)
	elif state != S.IDLE and state != S.PATROL and action.is_empty() and not ring_alarm:
		rig.clear_pose(8.0)
	super._update_visuals(delta)


# ---------------------------------------------------------------- combate
func _combat(delta: float, p: Player) -> Vector3:
	_leap_cd -= delta
	_junk_cd -= delta
	_decide_t -= delta
	if ring_alarm:
		return _ring_alarm(delta)
	var dist := flat_dist_to_player()
	if _retreat_t > 0.0:
		_retreat_t -= delta
		_face_point(p.global_position, delta)
		if _retreat_t <= 0.0:
			AIDirector.release_token(self)
			token_cd = _rng.randf_range(0.8, 1.8) * (1.25 if behind_player() else 1.0) * Balance.diff("reacao_mult", 1.0)
		var away := global_position - p.global_position
		away.y = 0.0
		return away.normalized() * walk_speed
	var reachable := absf(p.global_position.y - global_position.y) < 1.6
	if not reachable:
		if _junk_cd <= 0.0 and dist <= 12.0 and sees_player and AIDirector.request_token(self, "ranged"):
			_junk_cd = 2.5
			start_attack("arremesso_lixo")
			return Vector3.ZERO
		return _circle(p, 4.5, delta)
	var has_tok := AIDirector.has_token(self)
	if not has_tok and token_cd <= 0.0 and _decide_t <= 0.0:
		_decide_t = 0.25
		has_tok = AIDirector.request_token(self, "melee")
	if has_tok:
		var knife_reach := float(attacks["faca"].get("alcance_m", 1.7)) + 0.2
		if dist <= knife_reach:
			start_attack("faca")
			return Vector3.ZERO
		if dist >= 2.6 and dist <= 4.6 and _leap_cd <= 0.0 and sees_player and _rng.randf() < 0.04:
			_leap_cd = 5.0
			start_attack("pulo_selvagem")
			return Vector3.ZERO
		return _steer_to(p.global_position, run_speed)
	if dist > 5.0 and dist < 12.0 and _junk_cd <= 0.0 and sees_player and _rng.randf() < 0.006:
		if AIDirector.request_token(self, "ranged"):
			_junk_cd = 5.0
			start_attack("arremesso_lixo")
			return Vector3.ZERO
	return _circle(p, float(data.get("comportamento", {}).get("distancia_cerco_m", 3.6)), delta)


## Rodeia o jogador numa posição em arco (14.1: goblins tentam cercar).
func _circle(p: Player, radius: float, delta: float) -> Vector3:
	var centroid := Vector3.ZERO
	var n := 0
	for e in AIDirector.engaged_enemies():
		if e.get("family") == "goblin":
			centroid += e.global_position
			n += 1
	var base_dir := global_position - p.global_position
	if n > 0:
		base_dir = centroid / float(n) - p.global_position
	base_dir.y = 0.0
	if base_dir.length() < 0.1:
		base_dir = global_position - p.global_position
	var base_ang := atan2(base_dir.x, base_dir.z)
	var ang := base_ang + AIDirector.surround_angle(self) + sin(state_t * 0.7 + float(get_instance_id() % 7)) * 0.25
	var slot := p.global_position + Vector3(sin(ang), 0.0, cos(ang)) * radius
	var to_slot := slot - global_position
	to_slot.y = 0.0
	_face_point(p.global_position, delta)
	if to_slot.length() < 0.5:
		return Vector3.ZERO
	var speed := walk_speed if to_slot.length() < 4.0 else run_speed
	var v := _steer_to(slot, speed)
	return v


func _face_wind(id: String, delta: float) -> void:
	if id == "pulo_selvagem" and float(action["t"]) > 0.35:
		return
	super._face_wind(id, delta)


func _on_attack_wind(id: String) -> void:
	match id:
		"faca":
			rig.set_pose(POSES["faca_wind"], 14.0)
		"pulo_selvagem":
			rig.set_pose(POSES["pulo_wind"], 10.0)
		"arremesso_lixo":
			rig.set_pose(POSES["lixo_wind"], 10.0)


func _on_attack_strike(id: String) -> void:
	match id:
		"faca":
			rig.set_pose(POSES["faca_strike"], 30.0)
			Audio.play_3d("goblin_swing", eye_position(), -4.0)
			_melee_check(id)
		"pulo_selvagem":
			rig.set_pose(POSES["pulo_air"], 20.0)
			var p: Player = Game.player
			_leap_from = global_position
			_leap_target = p.global_position if p else global_position - global_basis.z * 4.0
			var d := _leap_target - _leap_from
			d.y = 0.0
			if d.length() > float(attacks[id].get("salto_m", 4.0)):
				_leap_target = _leap_from + d.normalized() * float(attacks[id].get("salto_m", 4.0))
			velocity.y = 5.0
			Audio.play_3d("goblin_laugh", eye_position(), -2.0)
		"arremesso_lixo":
			rig.set_pose(POSES["lixo_throw"], 25.0)
			_throw_junk()


func _strike_update(id: String, t: float, _delta: float) -> Vector3:
	if id == "pulo_selvagem":
		var dur := float(attacks[id].get("golpe_s", 0.45))
		if not bool(action["hit"]) and Game.player:
			var p: Player = Game.player
			var to_p := p.global_position - global_position
			if Vector2(to_p.x, to_p.z).length() < 1.1 and absf(to_p.y) < 1.6:
				action["hit"] = true
				_melee_check(id)
		var d := _leap_target - _leap_from
		d.y = 0.0
		if t < dur:
			return d / dur
	return Vector3.ZERO


func _on_attack_recover(_id: String) -> void:
	rig.clear_pose(6.0)


func _on_attack_finished(id: String) -> void:
	if id == "arremesso_lixo":
		AIDirector.release_token(self)
		return
	_retreat_t = float(data.get("comportamento", {}).get("recua_apos_golpe_m", 2.5)) / walk_speed


func _melee_check(id: String, damage_key := "dano") -> String:
	if id == "pulo_selvagem" and not bool(action.get("hit", false)):
		return "miss"
	return super._melee_check(id, damage_key)


func _on_hit_result(id: String, result: String) -> void:
	if result != "hit" or id != "faca":
		return
	# Roubo (5%): leva 10 a 30 moedas e foge. Matar devolve em dobro.
	var c: Dictionary = data.get("comportamento", {})
	if _rng.randf() < float(c.get("rouba_moedas_chance", 0.0)) and Game.pdata.coins > 0:
		var r: Array = c.get("rouba_moedas", [10, 30])
		var n := mini(_rng.randi_range(int(r[0]), int(r[1])), Game.pdata.coins)
		Game.pdata.coins -= n
		stolen_coins += n
		Events.coins_changed.emit(Game.pdata.coins)
		Events.notify.emit(tr("NOTIFY_STOLEN") % n, Mat.EMBER)
		Audio.play_3d("goblin_laugh", eye_position(), 0.0)
		flee_t = 6.0
		_set_state(S.FLEE)


func _throw_junk() -> void:
	var p: Player = Game.player
	if p == null:
		return
	var pr := Projectile.new()
	pr.kind = "lixo"
	pr.owner_node = self
	pr.gravity = 12.0
	var start := global_position + Vector3.UP * 1.1 - global_basis.z * 0.3
	var target := p.chest_position()
	var dist := start.distance_to(target)
	var tf := clampf(dist / 13.0, 0.25, 1.2)
	pr.velocity = (target - start) / tf + Vector3.UP * 0.5 * pr.gravity * tf
	pr.info = make_attack_info("arremesso_lixo")
	Game.world.add_child(pr)
	pr.global_position = start
	Audio.play_3d("throw", start, -4.0)


# ---------------------------------------------------------------- alarme do acampamento
func assign_alarm(pos: Vector3) -> void:
	ring_alarm = true
	gong_pos = pos
	_ring_t = 0.0


func _ring_alarm(delta: float) -> Vector3:
	var to_g := gong_pos - global_position
	to_g.y = 0.0
	if to_g.length() > 1.3:
		return _steer_to(gong_pos, run_speed)
	_face_point(gong_pos, delta)
	_ring_t += delta
	rig.set_pose(POSES["gongo"] if fmod(_ring_t, 0.5) < 0.25 else POSES["gongo_hit"], 18.0)
	if _ring_t >= 1.0:
		ring_alarm = false
		Audio.play_3d("alarm_gong", gong_pos + Vector3.UP * 1.5, 4.0, 90.0, 0.0)
		Audio.subtitle("SUB_ALARM", gong_pos)
		AIDirector.raise_alarm(group_id, gong_pos)
		rig.clear_pose()
	return Vector3.ZERO


func _on_died() -> void:
	if ring_alarm and Game.world and Game.world.has_method("on_alarm_ringer_died"):
		Game.world.on_alarm_ringer_died(self)
