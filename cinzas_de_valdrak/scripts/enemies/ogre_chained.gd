class_name OgreChained
extends Enemy
## Ogro Acorrentado do Clã dos Trapos (14.7, elite fixo, Nv 9): 620 de vida,
## Porretada de 70. Preso por correntes num poste até o alarme tocar. É o primeiro
## ogro do jogo e apresenta os avisos de ataque dos ogros (14.4.1):
##   Porretada (porrete erguido 0,9 s + grunhido), Golpe Duplo (1,1 s; o segundo
##   golpe pega quem esquiva cedo), Pisão (pé levantado e chão tremendo 0,7 s),
##   Agarrão (imbloqueável, mão brilhando em vermelho 1,0 s) e Investida
##   (raspando o pé 1,5 s). Lento para virar; após 3 ataques para 2 s ofegante.

const SKIN := Color("6E6A55")
const SKIN_DARK := Color("5A5644")
const IRON := Color("4A4846")
const LEATHER := Color("4B3A2C")

var chained := true
var pole_pos := Vector3.ZERO
var chain_radius := 4.5
var _chain_mi: MeshInstance3D
var _collar: Node3D
var _grab_hand: MeshInstance3D
var _attacks_in_row := 0
var tired_t := 0.0
var _charge_cd := 3.0
var _charge_dir := Vector3.ZERO
var _choice_cd := 0.0
var _step_phase := 0.0
var _breath: AudioStreamPlayer3D
var _engaged_emitted := false
var _roar_t := 6.0

const POSES := {
	"porretada_wind": {"arm_r": Vector3(-165, 0, -15), "torso": Vector3(8, 0, 0), "head": Vector3(-10, 0, 0)},
	"porretada_strike": {"arm_r": Vector3(-20, 0, -5), "torso": Vector3(-28, 0, 0), "head": Vector3(15, 0, 0)},
	"duplo_wind": {"arm_r": Vector3(-150, -30, -45), "torso": Vector3(5, 25, 0)},
	"duplo_strike1": {"arm_r": Vector3(-30, 40, 20), "torso": Vector3(-15, -30, 0)},
	"duplo_strike2": {"arm_r": Vector3(-25, -10, -10), "torso": Vector3(-30, 5, 0)},
	"pisao_wind": {"leg_r": Vector3(-70, 0, 0), "torso": Vector3(10, 0, 0), "arm_r": Vector3(-30, 0, -40), "arm_l": Vector3(-30, 0, 40)},
	"pisao_strike": {"leg_r": Vector3(5, 0, 0), "torso": Vector3(-20, 0, 0)},
	"agarrao_wind": {"arm_l": Vector3(-85, 0, -10), "torso": Vector3(-15, 10, 0), "head": Vector3(10, 0, 0)},
	"agarrao_strike": {"arm_l": Vector3(-95, 0, 25), "torso": Vector3(-30, 0, 0)},
	"investida_wind": {"torso": Vector3(-35, 0, 0), "head": Vector3(30, 0, 0), "arm_r": Vector3(-40, 0, -30), "arm_l": Vector3(-40, 0, 30)},
	"investida_run": {"torso": Vector3(-45, 0, 0), "head": Vector3(35, 0, 0), "arm_l": Vector3(-60, 0, 30), "arm_r": Vector3(-60, 0, -30)},
	"cansado": {"torso": Vector3(-35, 0, 0), "head": Vector3(25, 0, 0), "arm_r": Vector3(-25, 0, -10), "arm_l": Vector3(-25, 0, 10)},
	"ajoelhado": {"leg_l": Vector3(-85, 0, 0), "leg_r": Vector3(-20, 0, 0), "torso": Vector3(-40, 0, 0), "head": Vector3(30, 0, 0), "arm_r": Vector3(-10, 0, -20), "arm_l": Vector3(-10, 0, 20)},
	"acorrentado": {"arm_l": Vector3(-30, 0, 35), "torso": Vector3(-12, 0, 0), "head": Vector3(15, 0, 0)},
	"rugido": {"torso": Vector3(10, 0, 0), "head": Vector3(-30, 0, 0), "arm_r": Vector3(-60, 0, -70), "arm_l": Vector3(-60, 0, 70)},
}


func _init() -> void:
	body_radius = 0.9
	body_height = 3.3


func reach_radius() -> float:
	return 1.0


func is_boss() -> bool:
	return false


func chest_position() -> Vector3:
	return global_position + Vector3.UP * 2.3


func eye_position() -> Vector3:
	return global_position + Vector3.UP * 3.0


func _ready() -> void:
	super._ready()
	pole_pos = home_pos + global_basis.z * 2.2 if pole_pos == Vector3.ZERO else pole_pos
	chain_radius = float(data.get("corrente_raio_m", 4.5))
	_breath = Audio.attach_loop("ogre_breath_loop", self, -6.0, 22.0, "SFX")
	if _breath:
		_breath.position = Vector3(0, 2.8, 0)
	_build_chain()


func _build_model() -> void:
	var root := Node3D.new()
	rig.add_child(root)
	rig.add_part("root", root)
	rig.set_base_height(0.0)
	rig.walk_amp = 18.0
	rig.arm_amp = 10.0
	rig.stride_speed = 0.55
	rig.bob_height = 0.08
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.42 * side, 1.25, 0.05)
		root.add_child(leg)
		var lk := MeshKit.new()
		lk.limb(Vector3.ZERO, Vector3(0, -0.6, -0.05), 0.3, 0.25, 8, SKIN)
		lk.limb(Vector3(0, -0.6, -0.05), Vector3(0, -1.15, 0.0), 0.23, 0.2, 8, SKIN_DARK)
		lk.box(Transform3D(Basis(), Vector3(0, -1.18, -0.12)), Vector3(0.38, 0.18, 0.56), SKIN_DARK)
		lk.torus(Transform3D(Basis(), Vector3(0, -1.02, 0.0)), 0.21, 0.035, 10, 4, IRON, 0.0, 0.4)
		add_mesh(leg, lk)
		rig.add_part("leg_l" if side < 0 else "leg_r", leg)
		add_hurtbox(leg, "joelho", GoblinModel._sphere(0.32), Vector3(0, -0.6, -0.08))
	var torso := Node3D.new()
	torso.position = Vector3(0, 1.3, 0)
	root.add_child(torso)
	rig.add_part("torso", torso, Vector3(-12, 0, 0))
	var tk := MeshKit.new()
	tk.sphere(Transform3D(Basis.from_scale(Vector3(0.8, 0.75, 0.72)), Vector3(0, 0.35, -0.12)), 1.0, 8, 12, SKIN)
	tk.sphere(Transform3D(Basis.from_scale(Vector3(0.88, 0.58, 0.62)), Vector3(0, 0.95, 0.05)), 1.0, 7, 12, SKIN_DARK)
	tk.box(Transform3D(Basis(), Vector3(0, -0.1, 0)), Vector3(1.25, 0.18, 1.0), LEATHER)
	tk.box(Transform3D(Basis.from_euler(Vector3(0.2, 0, 0)), Vector3(0, -0.4, -0.45)), Vector3(0.7, 0.55, 0.08), LEATHER)
	# Placas de metal pregadas na pele, cicatrizes e colar de crânios goblin
	tk.box(Transform3D(Basis.from_euler(Vector3(0.3, 0.3, 0.2)), Vector3(0.35, 1.0, -0.48)), Vector3(0.36, 0.3, 0.05), IRON, 0.0, 0.3)
	tk.box(Transform3D(Basis.from_euler(Vector3(-0.2, -0.4, -0.1)), Vector3(-0.42, 0.55, -0.6)), Vector3(0.3, 0.24, 0.05), IRON, 0.0, 0.3)
	tk.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.6)), Vector3(-0.1, 0.7, -0.75)), Vector3(0.4, 0.03, 0.02), Color("8A5A4A"))
	for i in range(7):
		var a := -1.0 + i * 0.33
		tk.sphere(Transform3D(Basis(), Vector3(sin(a) * 0.55, 1.22 - absf(a) * 0.08, -cos(a) * 0.42 + 0.05)), 0.09, 4, 6, Color("D8D0BC"))
	add_mesh(torso, tk)
	add_hurtbox(torso, "corpo", GoblinModel._capsule(0.9, 2.2), Vector3(0, 0.6, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 1.3, -0.3)
	torso.add_child(head)
	rig.add_part("head", head, Vector3(14, 0, 0))
	var hk := MeshKit.new()
	hk.sphere(Transform3D(Basis.from_scale(Vector3(1.0, 0.88, 1.05)), Vector3(0, 0.1, 0)), 0.33, 7, 10, SKIN)
	hk.box(Transform3D(Basis(), Vector3(0, 0.2, -0.27)), Vector3(0.5, 0.1, 0.14), SKIN_DARK)
	hk.box(Transform3D(Basis(), Vector3(0, -0.1, -0.2)), Vector3(0.46, 0.18, 0.34), SKIN_DARK)
	for side in [-1.0, 1.0]:
		if hk.low_poly:
			hk.box(Transform3D(Basis(), Vector3(0.11 * side, 0.12, -0.31)), Vector3(0.08, 0.055, 0.05), Color("C23030"), 0.7)
		else:
			hk.sphere(Transform3D(Basis(), Vector3(0.11 * side, 0.12, -0.31)), 0.04, 3, 6, Color("C23030"), 0.7)
		hk.cylinder(Transform3D(Basis(), Vector3(0.14 * side, 0.03, -0.33)), 0.035, 0.0, 0.14, 5, Color("D8D0BC"))
		hk.sphere(Transform3D(Basis.from_scale(Vector3(0.5, 1, 1)), Vector3(0.33 * side, 0.08, 0.0)), 0.09, 3, 6, SKIN_DARK)
	add_mesh(head, hk)
	add_hurtbox(head, "cabeca", GoblinModel._sphere(0.42), Vector3(0, 0.08, 0))
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.82 * side, 1.02, 0.0)
		torso.add_child(arm)
		rig.add_part("arm_l" if side < 0 else "arm_r", arm, Vector3(8, 0, -10 * side))
		var ak := MeshKit.new()
		ak.sphere(Transform3D(Basis(), Vector3.ZERO), 0.32, 5, 8, SKIN)
		ak.limb(Vector3.ZERO, Vector3(0.1 * side, -0.75, 0.0), 0.28, 0.23, 8, SKIN)
		ak.limb(Vector3(0.1 * side, -0.75, 0.0), Vector3(0.08 * side, -1.42, -0.12), 0.25, 0.22, 8, SKIN_DARK)
		ak.torus(Transform3D(Basis(), Vector3(0.08 * side, -1.3, -0.1)), 0.24, 0.05, 10, 4, IRON, 0.0, 0.4)
		add_mesh(arm, ak)
		var fist := MeshKit.new()
		fist.sphere(Transform3D(Basis(), Vector3(0.08 * side, -1.6, -0.14)), 0.26, 5, 8, SKIN_DARK)
		var fmi := add_mesh(arm, fist)
		if side < 0:
			_grab_hand = fmi
		else:
			# Porrete feito de tronco com pregos
			var club := Node3D.new()
			club.position = Vector3(0.08 * side, -1.6, -0.14)
			arm.add_child(club)
			var ck := MeshKit.new()
			ck.limb(Vector3(0, 0.1, 0.1), Vector3(0, -0.35, -1.55), 0.13, 0.25, 8, Color("4E3A26"))
			for i in range(6):
				var t := 0.45 + i * 0.1
				var p := Vector3(0, 0.1, 0.1).lerp(Vector3(0, -0.35, -1.55), t)
				var dir := Vector3(cos(i * 2.1), sin(i * 2.1), 0).normalized()
				ck.limb(p + dir * 0.18, p + dir * 0.32, 0.025, 0.0, 4, IRON, 0.0, 0.4)
			add_mesh(club, ck)
			rig.add_part("club", club, Vector3(0, 0, 0))
	# Coleira de ferro (onde a corrente prende)
	_collar = Node3D.new()
	_collar.position = Vector3(0, 1.22, -0.1)
	torso.add_child(_collar)
	var colk := MeshKit.new()
	colk.torus(Transform3D(Basis(), Vector3.ZERO), 0.45, 0.06, 12, 4, IRON, 0.0, 0.4)
	add_mesh(_collar, colk)


func _build_chain() -> void:
	_chain_mi = MeshInstance3D.new()
	var kit := MeshKit.new()
	for i in range(20):
		var basis := Basis.from_euler(Vector3(PI / 2 if i % 2 == 0 else 0.0, 0, PI / 2))
		kit.torus(Transform3D(basis, Vector3(0, 0, -0.5 + (i + 0.5) / 20.0)), 0.035, 0.012, 6, 3, IRON, 0.0, 0.4)
	_chain_mi.mesh = kit.build()
	_chain_mi.material_override = Mat.character()
	Game.world.call_deferred("add_child", _chain_mi)
	set_meta("chain", _chain_mi)


func _update_chain() -> void:
	if _chain_mi == null or not is_instance_valid(_chain_mi) or not _chain_mi.is_inside_tree():
		return
	if not chained:
		_chain_mi.visible = false
		return
	_chain_mi.visible = true
	var a := _collar.global_position
	var b := pole_pos + Vector3.UP * 1.6
	var mid := (a + b) * 0.5 + Vector3.DOWN * 0.4
	var length := a.distance_to(b)
	_chain_mi.global_position = mid
	_chain_mi.look_at(b, Vector3.UP)
	_chain_mi.scale = Vector3(1.6, 1.6, length)


# ---------------------------------------------------------------- correntes e alarme
func _on_alarm(camp_id: String, pos: Vector3) -> void:
	if camp_id == group_id and chained and is_alive():
		release_chain()
	super._on_alarm(camp_id, pos)


func release_chain() -> void:
	if not chained:
		return
	chained = false
	VFX.sparks(_collar.global_position, Vector3.UP, 20)
	Audio.play_3d("chain_break", _collar.global_position, 4.0, 60.0)
	Audio.play_3d("ogre_roar", eye_position(), 4.0, 80.0)
	Audio.subtitle("SUB_OGRE_ROAR", global_position)
	Events.notify.emit(tr("NOTIFY_OGRE_FREE"), Mat.BLOOD.lightened(0.35))
	rig.set_pose(POSES["rugido"], 6.0)


func _apply_movement(desired: Vector3, delta: float) -> void:
	super._apply_movement(desired, delta)
	if chained:
		var to_me := global_position - pole_pos
		to_me.y = 0.0
		if to_me.length() > chain_radius:
			var clamped := pole_pos + to_me.normalized() * chain_radius
			global_position.x = clamped.x
			global_position.z = clamped.z
	_update_chain()
	# Passos pesados: som e tremor de câmera a até 10 m.
	if _move_speed_now > 0.3 and state != S.DEAD:
		var before := _step_phase
		_step_phase += _move_speed_now * delta * 0.55
		if floor(before * 2.0) != floor(_step_phase * 2.0):
			Audio.play_3d("ogre_step", global_position, -2.0, 40.0)
			var p: Player = Game.player
			if p and p.global_position.distance_to(global_position) < 10.0:
				var sh: Array = Balance.get_value("tremor.passo_ogro", [0.04, 0.12])
				p.add_shake(float(sh[0]), float(sh[1]))
			VFX.dust(global_position + Vector3.UP * 0.1, 2, Color("6B6A70"), 0.3)


func rig_idle_activity() -> void:
	if chained:
		rig.set_pose(POSES["acorrentado"], 3.0)
		rig.parts["arm_l"].rotation_degrees.x = -30.0 + sin(state_t * 0.8) * 12.0
	else:
		rig.clear_pose(3.0)


# ---------------------------------------------------------------- combate
func _on_alerted() -> void:
	rig.set_pose(POSES["rugido"], 6.0)


func _combat(delta: float, p: Player) -> Vector3:
	if not _engaged_emitted:
		_engaged_emitted = true
		Events.boss_engaged.emit(self)
	_charge_cd -= delta
	_choice_cd -= delta
	if tired_t > 0.0:
		tired_t -= delta
		rig.set_pose(POSES["cansado"], 5.0)
		if tired_t <= 0.0:
			rig.clear_pose(4.0)
		return Vector3.ZERO
	var dist := flat_dist_to_player()
	var reach := 3.6
	if chained and p.global_position.distance_to(pole_pos) > chain_radius + reach + 1.0:
		# Preso: não alcança o jogador. Puxa a corrente e ruge às vezes.
		_face_point(p.global_position, delta)
		_roar_t -= delta
		if _roar_t <= 0.0:
			_roar_t = 7.0
			Audio.play_3d("ogre_roar", eye_position(), 0.0, 70.0)
			rig.set_pose(POSES["rugido"], 6.0)
		return _steer_to(p.global_position, walk_speed)
	if _choice_cd > 0.0:
		_face_point(p.global_position, delta)
		return Vector3.ZERO
	if dist <= reach + 0.3:
		if not AIDirector.request_token(self, "melee"):
			_face_point(p.global_position, delta)
			return Vector3.ZERO
		var behind := angle_to_player() > 100.0
		var choice := "porretada"
		if behind or dist < 1.8:
			choice = "pisao"
		else:
			var r := _rng.randf()
			if r < 0.38:
				choice = "porretada"
			elif r < 0.62:
				choice = "golpe_duplo"
			elif r < 0.84:
				choice = "agarrao"
			else:
				choice = "pisao"
		start_attack(choice)
		return Vector3.ZERO
	if not chained and dist >= 6.0 and dist <= 15.0 and _charge_cd <= 0.0 and sees_player:
		if AIDirector.request_token(self, "melee"):
			_charge_cd = 9.0
			start_attack("investida")
			return Vector3.ZERO
	return _steer_to(p.global_position, walk_speed)


func _face_wind(id: String, delta: float) -> void:
	# Gira devagar e trava a direção no fim do aviso (dá para circular por trás).
	var a: Dictionary = attacks[id]
	if float(action["t"]) < float(a.get("aviso_s", 0.9)) * 0.6 and Game.player:
		_face_point(Game.player.global_position, delta, 1.0)


func _wind_motion(id: String, _delta: float) -> Vector3:
	if id == "investida" and int(Engine.get_physics_frames()) % 8 == 0:
		VFX.dust(global_position + global_basis.z * 0.3 + Vector3.UP * 0.1, 2, Color("6B6A70"), 0.25)
	if id == "pisao" and Game.player and Game.player.global_position.distance_to(global_position) < 9.0:
		Game.player.add_shake(0.03, 0.08)
	return Vector3.ZERO


func _on_attack_wind(id: String) -> void:
	match id:
		"porretada":
			rig.set_pose(POSES["porretada_wind"], 5.0)
		"golpe_duplo":
			rig.set_pose(POSES["duplo_wind"], 4.5)
		"pisao":
			rig.set_pose(POSES["pisao_wind"], 6.0)
		"agarrao":
			rig.set_pose(POSES["agarrao_wind"], 5.0)
			# Imbloqueável: brilho vermelho na mão.
			_grab_hand.set_instance_shader_parameter("emissive_tint", Color(1.0, 0.1, 0.05))
			_grab_hand.set_instance_shader_parameter("tint", Color(1.6, 0.5, 0.45))
			_grab_hand.set_instance_shader_parameter("outline_tint", Color(0.9, 0.05, 0.05, 1.0))
		"investida":
			rig.set_pose(POSES["investida_wind"], 4.0)


func _on_attack_strike(id: String) -> void:
	match id:
		"porretada":
			rig.set_pose(POSES["porretada_strike"], 22.0)
			Audio.play_3d("ogre_swing", eye_position(), 0.0)
			_melee_check(id)
			_impact_fx(global_position - global_basis.z * 3.0)
		"golpe_duplo":
			rig.set_pose(POSES["duplo_strike1"], 22.0)
			Audio.play_3d("ogre_swing", eye_position(), 0.0)
			_melee_check(id)
		"pisao":
			rig.set_pose(POSES["pisao_strike"], 30.0)
			_melee_check(id)
			VFX.ring(global_position, 4.0, Color("C8B898"), 0.4, 0.2)
			VFX.dust(global_position, 10, Color("7B7A82"), 0.45)
			Audio.play_3d("ogre_stomp", global_position, 4.0, 50.0)
			if Game.player and Game.player.global_position.distance_to(global_position) < 12.0:
				Game.player.add_shake(0.3, 0.3)
		"agarrao":
			rig.set_pose(POSES["agarrao_strike"], 25.0)
			_melee_check(id)
		"investida":
			rig.set_pose(POSES["investida_run"], 10.0)
			_charge_dir = -global_basis.z
			_charge_dir.y = 0.0
			_charge_dir = _charge_dir.normalized()
			Audio.play_3d("ogre_roar", eye_position(), 2.0, 70.0)


func _strike_update(id: String, t: float, delta: float) -> Vector3:
	match id:
		"golpe_duplo":
			var gap := float(attacks[id].get("intervalo_2_s", 0.65))
			if t < gap * 0.6 and Game.player:
				_face_point(Game.player.global_position, delta, 0.8)
			if not bool(action["hit"]) and t >= gap:
				action["hit"] = true
				rig.set_pose(POSES["duplo_strike2"], 22.0)
				Audio.play_3d("ogre_swing", eye_position(), 0.0)
				_melee_check(id, "dano_2")
				_impact_fx(global_position - global_basis.z * 3.0)
		"investida":
			var speed := float(attacks[id].get("velocidade_m_s", 11.0))
			if int(Engine.get_physics_frames()) % 4 == 0:
				VFX.dust(global_position + Vector3.UP * 0.1, 2, Color("6B6A70"), 0.3)
			if not bool(action["hit"]) and Game.player:
				var to_p := Game.player.global_position - global_position
				if Vector2(to_p.x, to_p.z).length() < 1.8 and absf(to_p.y) < 2.0:
					action["hit"] = true
					var info := make_attack_info(id)
					info.direction = _charge_dir
					info.push = _charge_dir * 9.0
					Game.player.receive_hit(info)
			if is_on_wall() and t > 0.2:
				# Bateu numa árvore ou parede: fica atordoado (janela de punição).
				action["phase"] = "recover"
				action["t"] = 0.0
				apply_stun(1.2)
				Audio.play_3d("charge_impact", global_position + Vector3.UP * 2.0, 2.0)
				if Game.player:
					Game.player.add_shake(0.15, 0.2)
				return Vector3.ZERO
			return _charge_dir * speed
	return Vector3.ZERO


func _on_hit_result(id: String, result: String) -> void:
	if id == "agarrao" and result == "hit":
		Audio.play_3d("ogre_roar_short", eye_position(), 0.0)


func _impact_fx(pos: Vector3) -> void:
	pos.y = Game.terrain_height(pos.x, pos.z)
	VFX.dust(pos, 6, Color("7B7A82"), 0.35)
	VFX.ring(pos, 1.6, Color("C8B898"), 0.3, 0.2)
	if Game.player and Game.player.global_position.distance_to(pos) < 10.0:
		Game.player.add_shake(0.1, 0.15)


func _on_attack_recover(id: String) -> void:
	if id == "agarrao":
		_grab_hand.set_instance_shader_parameter("emissive_tint", Color(1, 1, 1))
		_grab_hand.set_instance_shader_parameter("tint", Color(1, 1, 1))
		_grab_hand.set_instance_shader_parameter("outline_tint", Color(0, 0, 0, 0))
	rig.clear_pose(3.0)


func _on_attack_finished(_id: String) -> void:
	AIDirector.release_token(self)
	_attacks_in_row += 1
	_choice_cd = _rng.randf_range(0.3, 0.9) * Balance.diff("reacao_mult", 1.0)
	if _attacks_in_row >= int(data.get("comportamento", {}).get("ataques_antes_de_cansar", 3)):
		_attacks_in_row = 0
		tired_t = float(data.get("comportamento", {}).get("cansado_s", 2.0))
		Audio.play_3d("ogre_pant", eye_position(), 0.0)


func cancel_action() -> void:
	if not action.is_empty() and String(action.get("id", "")) == "agarrao":
		_on_attack_recover("agarrao")
	super.cancel_action()


func _react_to_hit(info: DamageInfo) -> void:
	# Ogros ignoram golpes leves; a Investida Brutal atordoa só pela metade.
	if info.stun_time > 0.0:
		apply_stun(info.stun_time)
	if info.push.length() > 0.01 and info.ability_id == "warrior_brutal_charge":
		push_vel += info.push * 0.3


func _on_kneel() -> void:
	rig.set_pose(POSES["ajoelhado"], 8.0)
	tired_t = 0.0
	Audio.play_3d("ogre_hurt", eye_position(), 2.0)
	Events.hint.emit("HINT_FINISHER")


func _update_visuals(delta: float) -> void:
	if kneel_t > 0.0:
		rig.set_pose(POSES["ajoelhado"], 8.0)
	elif state == S.DEAD:
		pass
	super._update_visuals(delta)
	rig.tremble = 0.6 if tired_t > 0.0 else rig.tremble


func can_be_finished() -> bool:
	return kneel_t > 0.0 and not executing and state != S.DEAD


func _set_state(s: int) -> void:
	var was_engaged := is_engaged()
	super._set_state(s)
	if was_engaged and not is_engaged() and _engaged_emitted:
		_engaged_emitted = false
		Events.boss_disengaged.emit(self)


func _on_died() -> void:
	if _engaged_emitted:
		Events.boss_disengaged.emit(self)
	if _breath:
		_breath.stop()
	if _chain_mi and is_instance_valid(_chain_mi):
		_chain_mi.visible = false
	if Game.player:
		Game.player.bark("BARK_ELITE_DOWN")
	Game.set_objective("OBJ_MOTHER_TREE")


func reset_to_home() -> void:
	super.reset_to_home()
	tired_t = 0.0
	_attacks_in_row = 0
	if _engaged_emitted:
		_engaged_emitted = false
		Events.boss_disengaged.emit(self)


func _exit_tree() -> void:
	super._exit_tree()
	if _chain_mi and is_instance_valid(_chain_mi):
		_chain_mi.queue_free()
