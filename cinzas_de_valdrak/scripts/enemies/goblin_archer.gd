class_name GoblinArcher
extends Enemy
## Goblin Arqueiro (14.3.2): fica em pontos altos, mantém 12–25 m de distância,
## puxa o arco por 0,8 s com brilho na ponta da flecha e assobio (aviso),
## muda de posição após 3 disparos, Flecha Incendiária perto de fogueiras e
## Facada de Pânico se o jogador chegar a menos de 2 m. À noite só ataca a 15 m.

var _nodes: Dictionary = {}
var _shots := 0
var _shoot_cd := 0.0
var _relocate_to := Vector3.INF
var _panic_flee := 0.0

const POSES := {
	"draw": {"arm_l": Vector3(-88, 0, 8), "arm_r": Vector3(-82, 0, -38), "torso": Vector3(-10, 0, 0), "head": Vector3(5, 0, 0)},
	"release": {"arm_l": Vector3(-88, 0, 8), "arm_r": Vector3(-70, 0, -55), "torso": Vector3(-10, 0, 0)},
	"facada_wind": {"arm_r": Vector3(-140, 0, -20)},
	"facada_strike": {"arm_r": Vector3(55, 0, 10), "torso": Vector3(-30, 0, 0)},
	"vigia": {"torso": Vector3(-10, 0, 0), "head": Vector3(8, 0, 0), "arm_l": Vector3(-20, 0, 8)},
	"atordoado": {"torso": Vector3(8, 0, 0), "head": Vector3(25, 0, 18), "arm_r": Vector3(-20, 0, -40), "arm_l": Vector3(-20, 0, 40)},
}


func _init() -> void:
	body_radius = 0.32
	body_height = 1.08


func _build_model() -> void:
	_nodes = GoblinModel.build(self, "archer")


func reach_radius() -> float:
	return 0.45


func rig_idle_activity() -> void:
	rig.set_pose(POSES["vigia"], 4.0)


func _update_visuals(delta: float) -> void:
	if stun_t > 0.0 and knock_t <= 0.0 and state != S.DEAD:
		rig.set_pose(POSES["atordoado"], 14.0)
	elif action.is_empty() and state != S.IDLE and state != S.PATROL:
		rig.set_pose(POSES["vigia"], 6.0)
	if action.is_empty() or not String(action.get("id", "")).begins_with("flecha"):
		_nodes["arrow"].visible = false
	super._update_visuals(delta)


func _combat(delta: float, p: Player) -> Vector3:
	_shoot_cd -= delta
	var dist := flat_dist_to_player()
	var c: Dictionary = data.get("comportamento", {})
	var max_range := float(attacks["flecha"].get("alcance_m", 30.0))
	if Game.is_night():
		max_range = minf(max_range, float(c.get("noite_ataca_dentro_m", 15)))
	if _panic_flee > 0.0:
		_panic_flee -= delta
		var away := global_position - p.global_position
		away.y = 0.0
		return away.normalized() * run_speed
	if dist < float(c.get("panico_m", 2.0)) and absf(p.global_position.y - global_position.y) < 1.4:
		start_attack("facada_panico")
		return Vector3.ZERO
	if _relocate_to != Vector3.INF:
		if global_position.distance_to(_relocate_to) < 1.5 or state_t > 8.0:
			_relocate_to = Vector3.INF
		else:
			return _steer_to(_relocate_to, run_speed)
	if sees_player and dist <= max_range and dist >= 2.5:
		_face_point(p.global_position, delta)
		if _shoot_cd <= 0.0 and AIDirector.request_token(self, "ranged"):
			var near_fire: bool = Game.world != null and Game.world.has_method("near_campfire") and Game.world.near_campfire(global_position, float(attacks["flecha_incendiaria"].get("requer_fogueira_m", 7.0)))
			start_attack("flecha_incendiaria" if near_fire else "flecha")
		if not high_post and dist < float(c.get("distancia_min_m", 12)) - 2.0:
			var back := global_position - p.global_position
			back.y = 0.0
			return back.normalized() * walk_speed
		return Vector3.ZERO
	if high_post:
		_face_point(p.global_position, delta)
		return Vector3.ZERO
	# Sem linha de visão ou longe demais: aproxima-se até ~18 m.
	if dist > 18.0 or not sees_player:
		return _steer_to(p.global_position, run_speed)
	return Vector3.ZERO


func _face_wind(_id: String, delta: float) -> void:
	if Game.player:
		_face_point(Game.player.global_position, delta, 1.5)


func _on_attack_wind(id: String) -> void:
	if id.begins_with("flecha"):
		rig.set_pose(POSES["draw"], 9.0)
		_nodes["arrow"].visible = true
		Audio.play_3d("bow_draw", eye_position(), -4.0)
	else:
		rig.set_pose(POSES["facada_wind"], 16.0)


func _on_attack_strike(id: String) -> void:
	if id.begins_with("flecha"):
		rig.set_pose(POSES["release"], 20.0)
		_nodes["arrow"].visible = false
		_fire_arrow(id)
	else:
		rig.set_pose(POSES["facada_strike"], 30.0)
		_melee_check(id)


func _on_attack_finished(id: String) -> void:
	AIDirector.release_token(self)
	if id.begins_with("flecha"):
		_shots += 1
		_shoot_cd = _rng.randf_range(1.2, 2.4) * Balance.diff("reacao_mult", 1.0)
		var c: Dictionary = data.get("comportamento", {})
		if _shots >= int(c.get("disparos_antes_de_mudar", 3)):
			_shots = 0
			if not high_post:
				_pick_relocation()
	else:
		_panic_flee = 1.6


func _fire_arrow(id: String) -> void:
	var p: Player = Game.player
	if p == null:
		return
	var pr := Projectile.new()
	pr.kind = "flecha_fogo" if id == "flecha_incendiaria" else "flecha"
	pr.owner_node = self
	pr.gravity = 3.0
	var hand: Node3D = _nodes["hand_l"]
	var start := hand.global_position + Vector3.UP * 0.05
	var target := p.chest_position()
	var speed := 32.0
	var tf := start.distance_to(target) / speed
	target += p.velocity * tf * 0.5
	tf = start.distance_to(target) / speed
	pr.velocity = (target - start) / tf + Vector3.UP * 0.5 * pr.gravity * tf
	pr.info = make_attack_info(id)
	Game.world.add_child(pr)
	pr.global_position = start
	Audio.play_3d("bow_release", start, -2.0)


func _pick_relocation() -> void:
	var p: Player = Game.player
	if p == null:
		return
	for i in range(8):
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(13.0, 22.0)
		var pos := p.global_position + Vector3(cos(a), 0, sin(a)) * r
		pos.y = Game.terrain_height(pos.x, pos.z)
		if pos.distance_to(home_pos) < Balance.num("inimigos.leash_m", 40) * 0.8 and _los(pos + Vector3.UP * 1.0, p.chest_position()):
			_relocate_to = pos
			return
