## Jogador em primeira pessoa (seções 4, 5, 9): movimento (andar, correr, agachar, pular, esquivar,
## nadar, escalar bordas, dano de queda), câmera (balanço, inclinação, tremor, campo de visão),
## vida, mana, stamina, postura, recurso de classe, estados, Mácula, furtividade (ruído e
## visibilidade), interação, cinto de consumíveis, tocha, trava de alvo e morte (Eco de Brasa).
class_name Player
extends CharacterBody3D

const GRAVITY := 20.0

var faction := "player"
var family := "human"
var radius := 0.35
var level := 1
var head: Node3D
var cam: Camera3D
var vm: Viewmodel
var combat: PlayerCombat
var abil: Abilities
var arts: ArtifactPowers
var body: PlayerBody                # sombra e reflexo do corpo inteiro (2.9)
var res: ClassResource
var statuses: StatusSet
var hp := 100.0
var mana := 50.0
var stamina := 80.0
var posture := 20.0
var resource: float:
	get:
		return res.value if res else 0.0
	set(v):
		if res:
			res.value = v
var dead := false
var god := false
var noclip := false
var input_enabled := true
var crouching := false
var sprinting := false
var swimming := false
var dodge_t := 0.0
var dodge_iframes := 0.0
var dodge_dir := Vector3.ZERO
var dodge_speed := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var exhausted_t := 0.0
var stamina_wait := 0.0
var fall_top := 0.0
var was_on_floor := true
var mantle_t := -1.0
var mantle_from := Vector3.ZERO
var mantle_to := Vector3.ZERO
var invuln_t := 0.0
var stagger_t := 0.0
var posture_wait := 0.0
var last_combat_t := 99.0
var bob_t := 0.0
var shake_amt := 0.0
var shake_t := 0.0
var tilt := 0.0
var fov_extra := 0.0
var fov_target_extra := 0.0
var pitch := 0.0
var _look_pending := Vector2.ZERO   # giro do mouse ainda por aplicar (suavização)
var yaw_v := 0.0
var lock_target: Node3D = null
var interact_target: Interactable = null
var hold_interact_t := 0.0
var belt_index := 0
var using_item := ""
var use_t := 0.0
var torch_on := false
var torch_t := 0.0
var torch_light: OmniLight3D
var buffs: Array = []                # [{id, stats, t}]
var heal_over: Array = []            # [{amount_per_s, t}]
var absorb := 0.0                    # escudo de absorção (Fé, Pacto)
var absorb_t := 0.0
var absorb_reflect := 0.0
var macula_immune_t := 0.0
var last_breath_cd := 0.0
var revive_used := false
var minion_command: Node3D = null
var minions: Array = []
var noise_t := 0.0
var noise_r := 0.0
var _footstep := 0.0
var _hurt_flash := 0.0
var _last_stage := 0
var _regen_tick := 0.0
var _sense_tick := 0.0
var _prompt := ""
var stealth_bonus_t := 0.0
var levitating := false
var _last_damaged_t := 99.0
var _special_prompt := ""
var breath := 1.0                    # fôlego debaixo d'água (1 = cheio)
var _drown_t := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	cs.name = "Shape"
	add_child(cs)
	head = Node3D.new()
	head.name = "Head"
	head.position.y = DB.cfgf("player.eye_height", 1.7)
	add_child(head)
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.05
	cam.far = 400.0
	cam.current = true
	head.add_child(cam)
	vm = Viewmodel.new()
	vm.name = "Viewmodel"
	cam.add_child(vm)
	torch_light = OmniLight3D.new()
	torch_light.light_color = Color("#FFB060")
	torch_light.omni_range = 8.0
	torch_light.light_energy = 1.3
	torch_light.shadow_enabled = false
	torch_light.position = Vector3(-0.4, -0.1, -0.3)
	torch_light.visible = false
	cam.add_child(torch_light)
	statuses = StatusSet.new(self)
	res = ClassResource.new()
	res.setup(str(Game.state["player"]["class_id"]))
	combat = PlayerCombat.new()
	combat.name = "Combat"
	add_child(combat)
	abil = Abilities.new()
	abil.name = "Abilities"
	add_child(abil)
	arts = ArtifactPowers.new()
	arts.name = "ArtifactPowers"
	add_child(arts)
	body = PlayerBody.new()
	body.name = "Body"
	add_child(body)
	var p: Dictionary = Game.state["player"]
	Game.player = self
	Game.recompute()
	hp = float(p.get("hp", -1.0))
	mana = float(p.get("mana", -1.0))
	stamina = float(p.get("stamina", -1.0))
	if hp <= 0.0:
		hp = max_hp()
	if mana < 0.0:
		mana = max_mana()
	if stamina < 0.0:
		stamina = max_stamina()
	res.value = float(p.get("resource", 0.0))
	posture = float(Game.stats.get("posture_max", 20.0))
	level = Game.level()
	_last_stage = _macula_stage()
	Events.equipment_changed.connect(_on_equipment_changed)
	Events.level_up.connect(func(_l: int):
		level = Game.level()
		hp = max_hp()
		mana = max_mana())
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.settings_changed.connect(_apply_settings)
	_apply_settings()
	vm.setup(self)
	body.setup(self)


func _apply_settings() -> void:
	cam.fov = float(Settings.g("camera", "fov", 90.0))


# =============================================================== consultas
func is_alive() -> bool:
	return not dead


func is_boss() -> bool:
	return false


func is_heavy() -> bool:
	return false


func max_hp() -> float:
	return float(Game.stats.get("hp_max", 100.0))


func max_mana() -> float:
	return float(Game.stats.get("mana_max", 40.0))


func max_stamina() -> float:
	return float(Game.stats.get("stamina_max", 80.0))


func aim_point() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func eye() -> Vector3:
	return cam.global_position


func look_dir() -> Vector3:
	return -cam.global_transform.basis.z


func forward_flat() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0
	return f.normalized()


func is_dodging() -> bool:
	return dodge_iframes > 0.0


## O jogador está olhando para o ponto (Rugido de Grok, olhares)?
func looking_at(p: Vector3, threshold: float) -> bool:
	return look_dir().dot((p - eye()).normalized()) > threshold


func in_combat() -> bool:
	return last_combat_t < DB.cfgf("combat.out_of_combat_delay_s", 6)


func in_light() -> bool:
	if torch_on or (arts != null and arts.has_own_light()):
		return true
	if Game.world and Game.world.has_method("in_lantern_light"):
		return Game.world.in_lantern_light(global_position, 12.0)
	return false


## Raio em que inimigos ouvem o jogador agora (seção 11.2).
func noise_radius() -> float:
	var r := 0.0
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.3:
		if sprinting:
			r = DB.cfgf("stealth.hearing_sprint_m", 14)
		elif crouching:
			r = DB.cfgf("stealth.hearing_crouch_m", 1.5)
			if res and res.cls == "archer":
				r *= 1.0 + float(res._passive("silent_predator").get("crouch_noise_pct", 0.0))
		else:
			r = DB.cfgf("stealth.hearing_walk_m", 6)
	if combat and combat.recent_attack_t < 1.0:
		r = max(r, DB.cfgf("stealth.hearing_combat_m", 20) * 0.5)
	if noise_t > 0.0:
		r = max(r, noise_r)
	r *= float(Game.stats.get("noise", 1.0))
	if Game.world and Game.world.get("sky") and Game.world.sky.weather in ["rain", "storm"]:
		r *= 0.8
	return r


## Fator de visibilidade para a suspeita dos inimigos (11.2, balance stealth).
func visibility() -> float:
	var v := DB.cfgf("stealth.standing", 0.5)
	if sprinting:
		v = DB.cfgf("stealth.sprinting", 1.5)
	if crouching:
		v += DB.cfgf("stealth.crouched", -0.5)
		if Vector2(velocity.x, velocity.z).length() < 0.2:
			v += Game.m("still_crouch_detection")
	if in_light():
		v += DB.cfgf("stealth.lit", 1.0)
	if str(Game.stats.get("load", "light")) in ["heavy", "overloaded"]:
		v += DB.cfgf("stealth.heavy_armor", 0.3)
	if Game.is_night():
		v += DB.cfgf("stealth.night", -0.3)
	if Game.world and Game.world.get("sky"):
		var w: String = Game.world.sky.weather
		if w == "fog":
			v += DB.cfgf("stealth.dense_fog", -0.2)
		elif w in ["rain", "storm"]:
			v += DB.cfgf("stealth.rain_sound", -0.2)
	if crouching and Game.world and Game.world.get("terrain") and Game.world.terrain.grass_density_at(global_position.x, global_position.z) > 0.6:
		v += DB.cfgf("stealth.tall_grass", -0.6)
	if stealth_bonus_t > 0.0:
		v -= 2.0
	return max(0.02, v) * float(Game.stats.get("detection_mult", 1.0))


## Som que atrai inimigos (pedra, explosão, combate).
func noise_event(pos: Vector3, r: float) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.has_method("noise_heard"):
			e.noise_heard(pos, r)


func _macula_stage() -> int:
	var m := float(Game.state["player"].get("macula", 0.0))
	if m >= DB.cfgf("macula.stage_consumed", 100):
		return 3
	if m >= DB.cfgf("macula.stage_delirium", 80):
		return 2
	if m >= DB.cfgf("macula.stage_whispers", 50):
		return 1
	return 0


func macula() -> float:
	return float(Game.state["player"].get("macula", 0.0))


func active_buffs() -> Array:
	var out: Array = []
	for b in buffs:
		out.append({"stats": b["stats"]})
	if res and res.id == "fury" and abil and abil.fury_t > 0.0:
		out.append({"stats": {"attack_speed_pct": float(DB.abilities.get("warrior_blood_fury", {}).get("params", {}).get("attack_speed", 0.25))}})
	return out


func add_buff(id: String, st: Dictionary, t: float) -> void:
	for b in buffs:
		if b["id"] == id:
			b["t"] = t * (1.0 + Game.m("buff_duration_pct"))
			b["stats"] = st
			Game.mark_dirty()
			return
	buffs.append({"id": id, "stats": st, "t": t * (1.0 + Game.m("buff_duration_pct"))})
	Game.mark_dirty()


func remove_buff(id: String) -> void:
	for i in range(buffs.size() - 1, -1, -1):
		if buffs[i]["id"] == id:
			buffs.remove_at(i)
			Game.mark_dirty()


## Segundos desde o último dano recebido (Concentração do Mago).
func time_since_damaged() -> float:
	return _last_damaged_t


## Pode pagar este custo de mana (com Sobrecarga Arcana, também com vida)?
func can_pay_mana(v: float) -> bool:
	if god:
		return true
	var need := v * (1.0 + Game.m("mana_cost_pct"))
	if mana + 0.01 >= need:
		return true
	var ov: Dictionary = res._passive("arcane_overload") if res else {}
	if ov.is_empty():
		return false
	var hpm := float(ov.get("hp_per_mana", 2.0))
	if Game.m("overload_hp_per_mana_set") > 0.0:
		hpm = Game.m("overload_hp_per_mana_set")
	if Game.m("flag_overload_blood_magic") > 0.0:
		hpm = 1.0
	return hp - (need - mana) * hpm > max_hp() * float(ov.get("min_hp_pct", 0.1))


func has_buff(id: String) -> bool:
	for b in buffs:
		if b["id"] == id:
			return true
	return false


# =============================================================== entrada
## Olhar com o mouse (4.1). O jogador fica dentro do SubViewport de baixa resolução, que não recebe
## eventos de entrada: main.gd repassa para cá o movimento do mouse que chega à janela.
## screen_relative não muda com o tamanho da janela nem com a escala da interface.
func mouse_look(mm: InputEventMouseMotion) -> void:
	if dead or not input_enabled or not Game.playing:
		return
	# só com o cursor preso (sem tela, nos testes, não há cursor para prender)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
		return
	var sens := float(Settings.g("controls", "mouse_sens", 2.0)) * DB.cfgf("player.mouse_look_rad", 0.0013)
	if combat and combat.aiming_zoom():
		sens *= 0.6
	var d := Vector2(-mm.screen_relative.x, -mm.screen_relative.y * (-1.0 if Settings.gb("controls", "invert_y") else 1.0)) * sens
	if Settings.gb("controls", "mouse_smoothing"):
		_look_pending += d
	else:
		_look(d.x, d.y)


## Suavização do mouse (4.1, desligada por padrão): o giro acumulado entra aos poucos, quadro a quadro.
func _process(delta: float) -> void:
	if _look_pending == Vector2.ZERO:
		return
	if dead or not Game.playing:
		_look_pending = Vector2.ZERO
		return
	var step := _look_pending * (1.0 - exp(-DB.cfgf("player.mouse_smoothing_rate", 20.0) * delta))
	if _look_pending.length() < 0.0005:
		step = _look_pending
	_look_pending -= step
	_look(step.x, step.y)


func _look(dyaw: float, dpitch: float) -> void:
	if statuses.has("stun") or statuses.has("freeze"):
		return
	rotation.y += dyaw
	pitch = clamp(pitch + dpitch, -deg_to_rad(DB.cfgf("player.pitch_limit_deg", 85)), deg_to_rad(DB.cfgf("player.pitch_limit_deg", 85)))
	head.rotation.x = pitch


func _read_actions() -> void:
	if Input.is_action_just_pressed("pause"):
		Events.open_screen.emit("pause", {})
		return
	if Input.is_action_just_pressed("inventory"):
		Events.open_screen.emit("inventory", {})
		return
	if Input.is_action_just_pressed("skills"):
		Events.open_screen.emit("skills", {})
		return
	if Input.is_action_just_pressed("character"):
		Events.open_screen.emit("character", {})
		return
	if Input.is_action_just_pressed("map"):
		Events.open_screen.emit("map", {})
		return
	if Input.is_action_just_pressed("journal"):
		Events.open_screen.emit("journal", {})
		return
	if Input.is_action_just_pressed("quick_save"):
		if in_combat():
			Events.notify.emit(T.t("save.no_combat"), "bad")
		else:
			SaveSys.save("auto")
	if Input.is_action_just_pressed("interact"):
		_interact_pressed()
	if Input.is_action_pressed("interact") and interact_target and interact_target.data.has("hold"):
		hold_interact_t += get_physics_process_delta_time()
		if hold_interact_t >= Interactions.hold_time(interact_target):
			hold_interact_t = 0.0
			Interactions.run(interact_target, self)
	else:
		hold_interact_t = 0.0
	for i in range(4):
		if Input.is_action_just_pressed("belt_%d" % (i + 1)):
			belt_index = i
			use_belt(i)
	if Input.is_action_just_pressed("belt_next"):
		belt_index = (belt_index + 1) % 4
	if Input.is_action_just_pressed("belt_prev"):
		belt_index = (belt_index + 3) % 4
	if Input.is_action_just_pressed("belt_use"):
		use_belt(belt_index)
	if Input.is_action_just_pressed("torch"):
		toggle_torch()
	if Input.is_action_just_pressed("swap_weapons"):
		combat.swap_weapons()
	if Input.is_action_just_pressed("lock_on") and Settings.gb("controls", "lock_on"):
		_toggle_lock()
	if Input.is_action_just_pressed("crouch"):
		crouching = not crouching
	if Input.is_action_just_pressed("throw_stone"):
		combat.throw_secondary()


func _interact_pressed() -> void:
	if interact_target and is_instance_valid(interact_target) and interact_target.enabled:
		if interact_target.data.has("hold"):
			return
		Interactions.run(interact_target, self)


# =============================================================== física
func _physics_process(delta: float) -> void:
	if not Game.playing:
		return
	if dead:
		velocity.x = 0
		velocity.z = 0
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	last_combat_t += delta
	_tick_vitals(delta)
	if not input_enabled:
		_camera_fx(delta, Vector2.ZERO)
		return
	_read_actions()
	if not Game.playing:
		return
	if noclip:
		_noclip(delta)
		return
	if mantle_t >= 0.0:
		_update_mantle(delta)
		return
	var incap := statuses.incapacitated() or stagger_t > 0.0
	var input := Vector2.ZERO
	if not incap:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if look.length() > 0.05:
			_look(-look.x * float(Settings.g("controls", "pad_sens_x", 2.5)) * delta * 1.6, -look.y * float(Settings.g("controls", "pad_sens_y", 2.0)) * delta * 1.6)
	if Input.is_action_pressed("crouch_hold"):
		crouching = true
	elif Input.is_action_just_released("crouch_hold"):
		crouching = false
	_lock_on_update(delta)
	_update_swim()
	var on_floor := is_on_floor()
	if on_floor:
		coyote = DB.cfgf("player.coyote_time", 0.12)
		if not was_on_floor:
			_on_land()
	else:
		coyote -= delta
		if was_on_floor:
			fall_top = global_position.y
		fall_top = max(fall_top, global_position.y)
	was_on_floor = on_floor
	# esquiva
	if dodge_t > 0.0:
		dodge_t -= delta
		dodge_iframes -= delta
		var k: float = clamp(dodge_t / DB.cfgf("player.dodge.duration", 0.5), 0.0, 1.0)
		velocity.x = dodge_dir.x * dodge_speed * (0.4 + k)
		velocity.z = dodge_dir.z * dodge_speed * (0.4 + k)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		_camera_fx(delta, input)
		return
	# movimento controlado por habilidade (Investida, Salto para Trás, Dança das Lâminas...)
	if abil and abil.move_override(delta):
		move_and_slide()
		_camera_fx(delta, input)
		return
	var want_sprint := Input.is_action_pressed("sprint") and input.y < -0.1 and not crouching and exhausted_t <= 0.0
	if Settings.gb("controls", "toggle_sprint"):
		if Input.is_action_just_pressed("sprint"):
			sprinting = not sprinting
		want_sprint = sprinting and input.length() > 0.1 and exhausted_t <= 0.0
	sprinting = want_sprint and stamina > 1.0 and not combat.blocking and not combat.aiming
	if sprinting:
		crouching = false
	# salto e esquiva (Espaço: com direção = esquiva, sem direção = pulo; esquema alternativo usa Alt)
	var alt_dodge := str(Settings.g("controls", "dodge_scheme", "space")) == "alt"
	if Input.is_action_just_pressed("dodge") and not incap:
		if alt_dodge or input.length() > 0.2:
			if (alt_dodge or input.length() > 0.2) and _try_dodge(input):
				return
	if Input.is_action_just_pressed("jump") and not incap and (alt_dodge or input.length() <= 0.2):
		jump_buffer = 0.15
	jump_buffer -= delta
	if jump_buffer > 0.0 and coyote > 0.0 and not swimming:
		if _use_stamina(DB.cfgf("stamina.jump", 10)):
			velocity.y = sqrt(2.0 * GRAVITY * DB.cfgf("player.jump_height", 1.1))
			coyote = 0.0
			jump_buffer = 0.0
			crouching = false
			Audio.play("jump", global_position, -8.0)
		jump_buffer = 0.0
	# escalar borda
	if not on_floor and Input.is_action_pressed("move_forward") and velocity.y < 2.0:
		_try_mantle()
	# velocidade alvo
	var spd := DB.cfgf("player.walk_speed", 3.5)
	if sprinting:
		spd = DB.cfgf("player.sprint_speed", 6.0) * (1.0 + Game.m("sprint_speed_pct"))
	elif crouching:
		spd = DB.cfgf("player.crouch_speed", 1.8)
	if input.y > 0.1:
		spd *= DB.cfgf("player.back_mult", 0.7)
	elif absf(input.x) > absf(input.y):
		spd *= DB.cfgf("player.strafe_mult", 0.85)
	spd *= float(Game.stats.get("move_speed", 1.0))
	if not in_combat():
		spd *= 1.0 + Game.m("ooc_speed_pct")
	spd *= combat.move_mult()
	if abil:
		spd *= abil.move_mult()
	spd *= statuses.move_mult()
	if using_item != "":
		spd *= float(DB.raw.get("consumables", {}).get("move_mult_while_using", 0.5))
	if swimming:
		spd = min(spd, 2.2)
	if levitating:
		spd *= 0.15
	var basis := global_transform.basis
	var dir := (basis.x * input.x + basis.z * input.y)
	dir.y = 0
	if dir.length() > 1.0:
		dir = dir.normalized()
	var target_v := dir * spd
	var accel: float = spd / max(DB.cfgf("player.accel_time", 0.15), 0.01)
	if dir.length() < 0.05:
		accel = spd / max(DB.cfgf("player.decel_time", 0.1), 0.01) + 10.0
	if not on_floor and not swimming:
		accel *= DB.cfgf("player.air_control", 0.3)
	var hv := Vector2(velocity.x, velocity.z).move_toward(Vector2(target_v.x, target_v.z), accel * delta)
	velocity.x = hv.x
	velocity.z = hv.y
	if swimming:
		var wl: float = Game.world.terrain.water_level if Game.world and Game.world.get("terrain") else -100.0
		var depth := wl - global_position.y
		var want_vy: float = clamp(depth - 1.1, -1.0, 1.5) * 3.0
		# mergulho: Agachar afunda; soltar volta à superfície
		if crouching:
			want_vy = -DB.cfgf("player.dive_speed", 1.6)
		velocity.y = lerp(velocity.y, want_vy, delta * 3.0)
	elif levitating:
		velocity.y = lerp(velocity.y, 1.2 if statuses.time_left("levitate") > 1.0 else -2.0, delta * 2.0)
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# custo de correr
	if sprinting and Vector2(velocity.x, velocity.z).length() > 1.0:
		_use_stamina(DB.cfgf("stamina.sprint_per_s", 8) * (1.0 + Game.m("sprint_cost_pct")) * delta, true)
	# cabeça (agachar)
	var eye_h := DB.cfgf("player.eye_height_crouch", 1.05) if crouching else DB.cfgf("player.eye_height", 1.7)
	head.position.y = lerp(head.position.y, eye_h, clamp(delta * 10.0, 0.0, 1.0))
	_update_interaction()
	_footsteps(delta)
	_camera_fx(delta, input)


func _noclip(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (cam.global_transform.basis.x * input.x + cam.global_transform.basis.z * input.y)
	if Input.is_action_pressed("jump"):
		dir.y += 1.0
	if Input.is_action_pressed("crouch_hold"):
		dir.y -= 1.0
	global_position += dir * (30.0 if Input.is_action_pressed("sprint") else 12.0) * delta
	velocity = Vector3.ZERO
	_update_interaction()


func _try_dodge(input: Vector2) -> bool:
	if swimming or statuses.has("rooted") or not is_on_floor():
		return false
	if abil and abil.blocks_dodge():
		return false
	var free := abil != null and Game.m("free_dodge_s") > 0.0 and abil.free_dodge_t <= 0.0
	if stamina < 5.0 and not free:
		return false
	if free:
		abil.free_dodge()
	elif not _use_stamina(DB.cfgf("stamina.dodge", 20)):
		return false
	var load := str(Game.stats.get("load", "light"))
	var key := "light"
	if load == "heavy" or load == "overloaded":
		key = "heavy"
	elif load == "medium":
		key = "medium"
	var d: Array = DB.cfg("player.dodge." + key, [4.0, 0.35])
	var dur := DB.cfgf("player.dodge.duration", 0.5)
	var basis := global_transform.basis
	var dir := (basis.x * input.x + basis.z * input.y)
	if dir.length() < 0.1:
		dir = basis.z
	dodge_dir = Vector3(dir.x, 0, dir.z).normalized()
	dodge_speed = float(d[0]) / dur * 1.1
	dodge_t = dur
	dodge_iframes = float(d[1]) + Game.m("dodge_iframes_s")
	if arts:
		arts.on_dodge(global_position)
	combat.cancel_for_dodge()
	vm.play_dodge()
	Audio.play("dodge", global_position, -6.0)
	head.position.y -= DB.cfgf("player.dodge.camera_drop", 0.2)
	tilt = deg_to_rad(DB.cfgf("player.dodge.tilt_deg", 6)) * (-signf(input.x) if absf(input.x) > 0.1 else 0.0)
	return true


func _try_mantle() -> void:
	var fwd := forward_flat()
	var space := get_world_3d().direct_space_state
	var chest := global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(chest, chest + fwd * 0.7, 1)
	if space.intersect_ray(q).is_empty():
		return
	var top := global_position + Vector3(0, DB.cfgf("player.ledge_grab_height", 1.8) + 0.3, 0)
	var q2 := PhysicsRayQueryParameters3D.create(top, top + fwd * 0.8, 1)
	if not space.intersect_ray(q2).is_empty():
		return
	var down_from := top + fwd * 0.7
	var q3 := PhysicsRayQueryParameters3D.create(down_from, down_from + Vector3(0, -2.2, 0), 1)
	var r3 := space.intersect_ray(q3)
	if r3.is_empty():
		return
	var to_p := (r3["position"] as Vector3) + Vector3(0, 0.05, 0)
	# a cordilheira da borda do mapa não se escala
	if Game.world and Game.world.has_method("climb_blocked") and Game.world.climb_blocked(to_p):
		return
	mantle_from = global_position
	mantle_to = to_p
	mantle_t = 0.0
	velocity = Vector3.ZERO
	Audio.play("climb", global_position, -6.0)


func _update_mantle(delta: float) -> void:
	mantle_t += delta / DB.cfgf("player.ledge_climb_time", 0.6)
	var k: float = clamp(mantle_t, 0.0, 1.0)
	var mid := Vector3(mantle_from.x, mantle_to.y + 0.2, mantle_from.z)
	global_position = mantle_from.lerp(mid, min(1.0, k * 2.0)) if k < 0.5 else mid.lerp(mantle_to, (k - 0.5) * 2.0)
	if mantle_t >= 1.0:
		mantle_t = -1.0
		fall_top = global_position.y


func _on_land() -> void:
	var fall := fall_top - global_position.y
	var safe := DB.cfgf("player.fall_safe_m", 4)
	if fall > safe and not swimming:
		var pct := (fall - safe) * DB.cfgf("player.fall_pct_per_m", 0.08)
		if fall >= DB.cfgf("player.fall_death_m", 12):
			pct = 1.5
		if Input.is_action_pressed("dodge"):
			pct *= DB.cfgf("player.landing_roll_mult", 0.5)
		if abil and abil.seismic_armed(fall):
			pct = 0.0
		if pct > 0.0:
			environment_damage(max_hp() * pct, "fall", true)
			shake(0.3, 0.3)
	if fall > 1.5:
		Audio.play("land", global_position, -4.0)
		head.position.y -= min(0.25, fall * 0.04)
	fall_top = global_position.y


func _update_swim() -> void:
	var wl := -100.0
	if Game.world and Game.world.get("terrain"):
		wl = Game.world.terrain.water_level
	var was := swimming
	swimming = global_position.y < wl - 1.0
	if swimming and not was:
		Audio.play("splash", global_position)
		FX.burst(global_position + Vector3(0, 1, 0), "water", 16)
		statuses.apply("wet", 12.0)
		crouching = false
		if torch_on:
			toggle_torch()
	if global_position.y < wl - 0.2:
		statuses.apply("wet", DB.cfgf("status.wet.duration_after", 10))
		statuses.active.erase("burn")


func _use_stamina(v: float, continuous: bool = false) -> bool:
	if god:
		return true
	if not continuous and stamina < v * 0.5:
		Events.notify.emit(T.t("combat.no_stamina"), "bad")
		return false
	stamina -= v
	stamina_wait = 0.6 if not continuous else 0.3
	if stamina <= 0.0:
		stamina = 0.0
		exhausted_t = DB.cfgf("stamina.exhausted_s", 1.5)
		sprinting = false
	return true


func use_stamina(v: float) -> bool:
	return _use_stamina(v)


func use_mana(v: float) -> bool:
	if god:
		return true
	v *= 1.0 + Game.m("mana_cost_pct")
	if mana + 0.01 < v:
		# Sobrecarga Arcana do Mago: paga com vida (2 de vida por mana)
		var ov: Dictionary = res._passive("arcane_overload") if res else {}
		if not ov.is_empty():
			var hpm := float(ov.get("hp_per_mana", 2.0))
			if Game.m("overload_hp_per_mana_set") > 0.0:
				hpm = Game.m("overload_hp_per_mana_set")
			if Game.m("flag_overload_blood_magic") > 0.0:
				hpm = 1.0
			var need := (v - mana) * hpm
			if hp - need > max_hp() * float(ov.get("min_hp_pct", 0.1)):
				hp -= need
				mana = 0.0
				FX.burst(aim_point(), "shadow", 8)
				return true
		Events.notify.emit(T.t("combat.no_mana"), "bad")
		return false
	mana -= v
	return true


# =============================================================== vitais
func _tick_vitals(delta: float) -> void:
	var dot := statuses.tick(delta)
	if dot > 0.0 and not god:
		hp -= dot
		if hp <= 0.0:
			_die()
			return
	if invuln_t > 0.0:
		invuln_t -= delta
	if stagger_t > 0.0:
		stagger_t -= delta
	if exhausted_t > 0.0:
		exhausted_t -= delta
	if noise_t > 0.0:
		noise_t -= delta
	if stealth_bonus_t > 0.0:
		stealth_bonus_t -= delta
	if macula_immune_t > 0.0:
		macula_immune_t -= delta
	if last_breath_cd > 0.0:
		last_breath_cd -= delta
	if absorb_t > 0.0:
		absorb_t -= delta
		if absorb_t <= 0.0:
			absorb = 0.0
	levitating = statuses.has("levitate")
	stamina_wait -= delta
	if stamina_wait <= 0.0 and exhausted_t <= 0.0 and not (combat and combat.blocking) and not sprinting:
		stamina = min(max_stamina(), stamina + float(Game.stats.get("stamina_regen", 30.0)) * delta)
	var regen := float(Game.stats.get("mana_regen", 1.5))
	if not in_combat():
		regen *= DB.cfgf("derived.mana_regen.out_of_combat_mult", 2)
	mana = min(max_mana(), mana + regen * delta)
	_last_damaged_t += delta
	# vida fora de combate (5.3): 1% por segundo até 30%, após 6 s sem dano (o Coração do Ogro impede)
	if not in_combat() and _last_damaged_t >= DB.cfgf("derived.hp_regen_out_of_combat.delay_s", 6) and Game.m("no_ooc_regen") <= 0.0:
		var cap := max_hp() * DB.cfgf("derived.hp_regen_out_of_combat.cap_pct", 30) / 100.0
		if hp < cap:
			hp = min(cap, hp + max_hp() * DB.cfgf("derived.hp_regen_out_of_combat.per_second_pct", 1) / 100.0 * delta)
	_tick_breath(delta)
	# cura ao longo do tempo (poções, comida, Frasco)
	for i in range(heal_over.size() - 1, -1, -1):
		var ho: Dictionary = heal_over[i]
		var step: float = min(delta, float(ho["t"]))
		heal(float(ho["rate"]) * step)
		ho["t"] = float(ho["t"]) - step
		if float(ho["t"]) <= 0.0:
			heal_over.remove_at(i)
	# Luz Interior do Clérigo e regeneração de talentos
	if res and res.cls == "cleric" and in_combat() and res.value > 50.0:
		var il: Dictionary = res._passive("inner_light")
		if not il.is_empty():
			heal(max_hp() * float(il.get("heal_pct_s", 0.01)) * delta)
	if Game.m("regen_pct_s") > 0.0:
		heal(max_hp() * Game.m("regen_pct_s") * delta)
	if Game.m("combat_hp_drain_pct") > 0.0 and in_combat():
		hp = max(1.0, hp - max_hp() * Game.m("combat_hp_drain_pct") * delta)
	# postura do jogador
	posture_wait -= delta
	if posture_wait <= 0.0:
		posture = min(float(Game.stats.get("posture_max", 20.0)), posture + DB.cfgf("posture.regen_per_s", 10) * delta)
	# buffs
	var changed := false
	for i in range(buffs.size() - 1, -1, -1):
		buffs[i]["t"] = float(buffs[i]["t"]) - delta
		if float(buffs[i]["t"]) <= 0.0:
			buffs.remove_at(i)
			changed = true
	if changed:
		Game.mark_dirty()
	# recurso de classe
	if res:
		res.tick(delta, self)
	# uso de item
	if using_item != "":
		use_t -= delta
		if use_t <= 0.0:
			_finish_use()
	# tocha
	if torch_on:
		torch_t -= delta
		torch_light.light_energy = 1.2 + sin(Time.get_ticks_msec() * 0.013) * 0.12
		if torch_t <= 0.0:
			if Game.inv.remove("torch", 1):
				torch_t = float(DB.consumables.get("torch", {}).get("effect", {}).get("burn_s", 300))
			else:
				toggle_torch()
	# Mácula: queima da brasa perto das Lanternas
	_regen_tick += delta
	if _regen_tick >= 0.25:
		_regen_tick = 0.0
		var m := macula()
		if m > 0.0 and Game.world and Game.world.has_method("in_lantern_light") and Game.world.in_lantern_light(global_position):
			var mult := 1.0 + Game.m("macula_decay_pct")
			if res and res.cls == "cleric":
				mult *= float(res._passive("lit_ember").get("macula_decay_mult", 1.5))
			add_macula(-DB.cfgf("macula.ember_burn_per_s", 1.0) * mult * 0.25, true)
		# Mácula Domada do Necromante: absorve 1 a cada 10 s até o limite
		var stage := _macula_stage()
		if stage != _last_stage:
			if stage > _last_stage:
				Events.notify.emit(T.t("macula.stage_%d" % stage), "bad")
				Audio.play("whisper", global_position)
			_last_stage = stage
			Game.mark_dirty()
	if hp > max_hp():
		hp = max_hp()


## Fôlego: debaixo d'água ele acaba em 20 s; depois, afogamento (10% da vida por segundo).
## A Lágrima da Afogada deixa respirar sem limite.
func underwater() -> bool:
	if Game.world == null or Game.world.get("terrain") == null:
		return false
	return eye().y < float(Game.world.terrain.water_level) - 0.05


func _tick_breath(delta: float) -> void:
	if underwater() and Game.m("water_breathing") <= 0.0 and not god:
		breath = maxf(0.0, breath - delta / maxf(DB.cfgf("player.breath_s", 20), 1.0))
		if breath <= 0.0:
			_drown_t += delta
			if _drown_t >= 1.0:
				_drown_t = 0.0
				environment_damage(max_hp() * DB.cfgf("player.drown_pct_per_s", 0.1), "drown", true)
	else:
		breath = minf(1.0, breath + delta / 2.5)
		_drown_t = 0.0


func heal(v: float) -> void:
	if dead or v <= 0.0:
		return
	v *= 1.0 + Game.m("healing_received_pct")
	if statuses.has("poison"):
		v *= DB.cfgf("status.poison.healing_mult", 0.5)
	if res and res.id == "faith" and res.threshold():
		v *= 1.1
	hp = min(max_hp(), hp + v)


func heal_full() -> void:
	hp = max_hp()
	mana = max_mana()
	stamina = max_stamina()
	statuses.clear()


func add_macula(v: float, natural: bool = false) -> void:
	if dead:
		return
	var m := macula()
	if v > 0.0:
		if macula_immune_t > 0.0 or god:
			return
		v *= 1.0 - float(Game.stats.get("macula_res", 0.0))
	m = clamp(m + v, minf(Game.m("macula_floor"), DB.cfgf("macula.max", 100)), DB.cfgf("macula.max", 100))
	Game.state["player"]["macula"] = m
	if not natural and v > 1.0:
		Events.status_applied.emit(self, "macula")


func environment_damage(amount: float, kind: String, ignore_def: bool = false) -> void:
	if dead or god or amount <= 0.0:
		return
	var a := amount
	if not ignore_def and kind == "fire":
		a *= 1.0 - float(Game.stats.get("resist", {}).get("fire", 0.0))
	hp -= a
	_hurt_flash = 0.4
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("low_hp_pulse", 1.0)
	if hp <= 0.0:
		_die()


func teleport(p: Vector3) -> void:
	global_position = p
	velocity = Vector3.ZERO
	fall_top = p.y


## Onde fica o Eco de Brasa: no vazio da Fenda não dá para buscar, então fica no último chão firme.
func echo_spot() -> Vector3:
	var safe: Variant = Game.world.get("last_safe") if Game.world else null
	if global_position.y < -20.0 and safe is Vector3 and safe != Vector3.ZERO:
		return safe
	return global_position


func push(v: Vector3) -> void:
	velocity += v
	if v.y > 0.0:
		velocity.y = v.y


# =============================================================== receber dano
func take_hit(h: Dictionary) -> float:
	if dead or str(h.get("faction", "")) == "player":
		return 0.0
	var src: Node = h.get("source", null)
	if god or invuln_t > 0.0:
		return 0.0
	if dodge_iframes > 0.0 and not h.get("dot", false):
		if res and res.id == "combo":
			res.gain("perfect_dodge")
		return 0.0
	last_combat_t = 0.0
	var t0: String = Hits.split_type(str(h.get("type", "impact")))[0]
	var raw := float(h.get("amount", 0.0))
	var mult := float(h.get("mult", 1.0)) * statuses.damage_taken_mult()
	if src and src.get("family") != null:
		mult *= 1.0 + Game.m("dmg_taken_from_" + str(src.family) + "_pct")
	if abil:
		mult *= abil.damage_taken_mult()
	# bloqueio e aparar (9.5)
	var blocked := false
	if combat.blocking and not h.get("unblockable", false) and not h.get("dot", false) and _from_front(h):
		if combat.parry_window_open() and str(h.get("kind", "melee")) == "melee" and src and src.has_method("on_parried"):
			src.on_parried(self)
			combat.on_parry()
			return 0.0
		var red := combat.block_reduction()
		var cost := raw * DB.cfgf("block.stamina_mult", 1.5) * (1.0 - combat.block_stability() / 100.0) * (1.0 + Game.m("block_stamina_pct"))
		if stamina >= cost:
			stamina -= cost
			stamina_wait = 0.8
			mult *= 1.0 - red
			blocked = true
			combat.on_blocked(raw)
			if res and res.id == "fury" and raw > max_hp() * 0.1:
				res.gain("block_heavy")
			if Game.m("block_reflect_pct") > 0.0 and src and src.has_method("take_hit"):
				src.take_hit(Hits.player_hit("pf", Game.m("block_reflect_pct") * 100.0, "impact", {"kind": "reflect"}))
		else:
			stamina = 0.0
			exhausted_t = DB.cfgf("stamina.exhausted_s", 1.5)
			stagger_t = DB.cfgf("block.guard_break_s", 1.2)
			combat.guard_broken()
			Events.notify.emit(T.t("combat.guard_broken"), "bad")
	var defn := float(Game.stats.get("defense", 0.0))
	if t0 in Stats.PHYS:
		defn *= float(Game.stats.get("phys_defense_mult", 1.0))
	var resist: Dictionary = Game.stats.get("resist", {})
	var var_r: Array = DB.cfg("damage.variance", [0.95, 1.05])
	var amount := 0.0
	if h.get("true_dot", false):
		amount = raw * mult
	else:
		amount = Stats.final_damage(raw, t0, int(h.get("level", 1)), defn, float(resist.get(t0, 0.0)), mult, randf_range(float(var_r[0]), float(var_r[1])))
	# passivas: Pele Curtida do Guerreiro
	if res and res.cls == "warrior" and t0 in Stats.PHYS:
		var counts: Dictionary = Game.mods.get("_armor_type_counts", {})
		if int(counts.get("chain", 0)) + int(counts.get("plate", 0)) >= 3:
			amount *= 0.9
	# escudos de absorção
	if absorb > 0.0 and amount > 0.0:
		var absorbable := amount
		# o Escudo da Fé segura só metade de um golpe imbloqueável
		if h.get("unblockable", false) and abil and abil.shield_src == "faith":
			absorbable = amount * float(DB.abilities.get("cleric_faith_shield", {}).get("params", {}).get("unblockable_absorb", 0.5))
		var used: float = min(absorb, absorbable)
		absorb -= used
		amount -= used
		if absorb_reflect > 0.0 and src and src.has_method("take_hit"):
			src.take_hit({"amount": used * absorb_reflect, "type": "light", "level": Game.level(), "source": self, "faction": "player", "mult": 1.0, "posture": 0.0, "kind": "reflect", "dot": true, "true_dot": true})
		if absorb <= 0.0 and abil:
			abil.on_shield_broken()
	if combat.grimoire_shield_active() and _from_front(h) and amount > 0.0:
		amount = combat.absorb_with_grimoire(amount)
	if res and res.cls == "mage" and mana > max_mana() * 0.2 and amount > 0.0:
		var ms: Dictionary = res._passive("mana_shield")
		var ms_pct := Game.m("mana_shield_set") if Game.m("mana_shield_set") > 0.0 else float(ms.get("absorb_pct", 0.1))
		var part := amount * ms_pct
		if mana >= part:
			mana -= part
			amount -= part
	# Sombra dos Mortos (Necromante): um servo próximo recebe parte do dano
	if abil and amount > 0.0:
		amount = abil.share_with_minions(amount)
	# morte evitada: Último Fôlego (Guerreiro)
	if hp - amount <= 0.0 and res and res.cls == "warrior" and last_breath_cd <= 0.0:
		var lb: Dictionary = res._passive("last_breath")
		last_breath_cd = Game.m("last_breath_cd_set") if Game.m("last_breath_cd_set") > 0.0 else float(lb.get("cooldown", 120))
		hp = 1.0
		if Game.m("flag_last_breath_heal") > 0.0:
			hp = max(1.0, max_hp() * 0.25)
		invuln_t = float(lb.get("invuln_s", 1.5))
		res.add(float(lb.get("fury", 50)))
		Events.notify.emit(T.t("combat.last_breath"), "good")
		FX.flash_light(aim_point(), Color("#B8242A"), 6.0, 0.6)
		return 0.0
	hp -= amount
	_last_damaged_t = 0.0
	var cc_immune: bool = abil != null and abil.cc_immune()
	if amount > 0.0 and not h.get("dot", false):
		Game.inv.damage_durability("armor", DB.cfgf("durability.armor_hit", 0.3))
	# postura
	if not h.get("dot", false):
		var pm := abil.posture_taken_mult() if abil else 1.0
		posture -= float(h.get("posture", 10.0)) * (0.5 if blocked else 1.0) * pm
		posture_wait = DB.cfgf("posture.regen_delay_s", 3)
		if posture <= 0.0 and cc_immune:
			posture = 1.0
		if posture <= 0.0 and not blocked:
			posture = float(Game.stats.get("posture_max", 20.0))
			stagger_t = DB.cfgf("posture.player_stagger_s", 0.8)
			combat.interrupt()
	# estados
	var bu: Dictionary = h.get("buildup", {})
	var sres := float(Game.stats.get("status_res", 0.0))
	for s in bu.keys():
		statuses.add(s, float(bu[s]) * (0.5 if blocked else 1.0), sres + float(resist.get(statuses._status_res_type(s) if statuses.has_method("_status_res_type") else s, 0.0)) * 0.5)
	var kd_immune: bool = Game.m("immune_knockdown") > 0.0 or (Game.m("immune_goblin_knockdown") > 0.0 and src != null and is_instance_valid(src) and str(src.get("family")) == "goblin")
	if h.has("applies") and not blocked:
		var ap: Array = h["applies"]
		if not (cc_immune and str(ap[0]) in ["stun", "knockdown", "fear", "rooted", "freeze"]) and not (kd_immune and str(ap[0]) == "knockdown"):
			statuses.apply(str(ap[0]), float(ap[1]))
	if h.has("slow"):
		var sl: Array = h["slow"]
		statuses.apply("slow", float(sl[1]), float(sl[0]))
	if h.has("stun") and not blocked and not cc_immune:
		statuses.apply("stun", float(h["stun"]))
		combat.interrupt()
	if h.has("knockdown") and not blocked and not cc_immune and not kd_immune:
		statuses.apply("knockdown", float(h["knockdown"]))
		combat.interrupt()
	if h.has("macula") and float(h["macula"]) > 0.0:
		add_macula(float(h["macula"]) * (0.5 if blocked else 1.0))
	if h.has("knockback") and not cc_immune:
		var kb: Vector3 = h.get("dir", -forward_flat())
		kb.y = 0
		push(kb.normalized() * float(h["knockback"]) * (1.5 if blocked else 3.0) + Vector3(0, 2.0, 0))
	# reação
	var heavy := amount > max_hp() * 0.15
	var sh: Array = DB.cfg("player.shake.hurt_heavy" if heavy else "player.shake.hurt_light", [0.1, 0.15])
	shake(float(sh[0]), float(sh[1]))
	_hurt_flash = 0.5 if heavy else 0.3
	if not blocked:
		vm.play_hit()
		Audio.play("player_hurt", global_position, -2.0, randf_range(0.95, 1.05))
	if res:
		if res.id == "fury" and amount >= max_hp() * float(res.def.get("gains", {}).get("damaged_min_pct", 0.05)):
			res.gain("damaged")
		if res.id == "focus" and str(h.get("kind", "")) == "melee":
			res.lose("melee_damaged")
		if res.id == "combo" and heavy:
			res.lose("heavy_damage")
	Events.player_damaged.emit({"attacker": src, "amount": amount, "type": t0, "blocked": blocked, "dir": h.get("dir", Vector3.ZERO), "pos": h.get("pos", global_position)})
	if src and src is Node3D:
		_indicate_damage(src as Node3D)
	if hp <= 0.0:
		_die()
	return amount


func _from_front(h: Dictionary) -> bool:
	var src: Node = h.get("source", null)
	var from: Vector3 = h.get("pos", global_position) - Vector3(h.get("dir", Vector3.ZERO)) * 3.0
	if src and is_instance_valid(src) and src is Node3D:
		from = (src as Node3D).global_position
	var to := from - global_position
	to.y = 0
	if to.length() < 0.01:
		return true
	return rad_to_deg(look_dir().slide(Vector3.UP).normalized().angle_to(to.normalized())) <= DB.cfgf("block.arc_deg", 120) * 0.5


func _indicate_damage(src: Node3D) -> void:
	if Game.main and Game.main.has_method("damage_indicator"):
		Game.main.damage_indicator(src.global_position)


func apply_dot(amount: float, _kind: String) -> void:
	if god:
		return
	hp -= amount
	if hp <= 0.0:
		_die()


# =============================================================== morte
func _die() -> void:
	if dead:
		return
	if god:
		hp = 1.0
		return
	# Intercessão (Clérigo) e Rei dos Mortos (Necromante)
	if abil and abil.prevent_death():
		return
	# Reviver (artefatos e talentos)
	var rv := Game.m("revive_pct")
	if rv > 0.0 and not revive_used:
		revive_used = true
		hp = max_hp() * rv
		invuln_t = 2.0
		Events.notify.emit(T.t("combat.revived"), "good")
		FX.flash_light(aim_point(), Color("#FFD070"), 8.0, 1.0)
		if Game.m("revive_burst") > 0.0:
			_revive_burst()
		return
	dead = true
	hp = 0.0
	combat.interrupt()
	Audio.play("player_death", global_position)
	Audio.stinger("death")
	var tw := create_tween()
	tw.tween_property(head, "position:y", 0.3, 1.2)
	tw.parallel().tween_property(head, "rotation:z", 0.9, 1.2)
	Game.on_player_death(echo_spot())
	for m in minions:
		if is_instance_valid(m):
			m.die(null, true)
	minions.clear()
	get_tree().create_timer(1.4).timeout.connect(func(): Events.open_screen.emit("death", {}))


## Brasa Primordial (nível 3+): explosão de fogo de 6 m ao renascer.
func _revive_burst() -> void:
	FX.burst(global_position + Vector3(0, 0.8, 0), "fire", 30, 0.14, 7.0)
	FX.ring(global_position + Vector3(0, 0.2, 0), 6.0, Color("#E06020"), 0.6)
	Audio.play("explosion", global_position)
	var h := Hits.player_hit("pf", 250.0, "fire", {"kind": "aoe", "posture": 40.0, "buildup": {"burn": 60.0}})
	for a in Hits.actors_in(global_position, 6.0, "player"):
		var hh: Dictionary = h.duplicate(true)
		hh["pos"] = a.global_position + Vector3(0, 1.0, 0)
		hh["dir"] = (a.global_position - global_position).normalized()
		Hits.deliver(a, hh)


func on_parry_success(_enemy: Node) -> void:
	pass


# =============================================================== combate e eventos
func _on_enemy_killed(e: Node, killer: Node) -> void:
	if not is_instance_valid(e):
		return
	var by_me: bool = killer == self or (killer != null and killer.get("minion_owner") == self)
	if res:
		match res.id:
			"fury":
				if by_me:
					res.gain("kill")
			"souls":
				var near: bool = e.global_position.distance_to(global_position) <= float(res.def.get("gains", {}).get("near_m", 10))
				if e.has_method("is_boss") and e.is_boss():
					res.add(float(res.def.get("gains", {}).get("kill_boss", 5)))
				elif e.get("is_elite"):
					res.add(float(res.def.get("gains", {}).get("kill_elite", 2)))
				elif near or by_me:
					res.add(float(res.def.get("gains", {}).get("kill_near", 1)))
			"faith":
				if by_me and (str(e.get("family")) in ["undead", "corrupted"] or e.get("maculate") == true):
					res.gain("kill_undead")
	if by_me:
		if Game.m("heal_on_kill_pct") > 0.0:
			heal(max_hp() * Game.m("heal_on_kill_pct"))
		var stats_kills: Dictionary = Game.state["stats"]["kills"]
		var key := str(e.get("enemy_id"))
		if e is Boss and str((e as Boss).boss_id) != "":
			key = str((e as Boss).boss_id)
		stats_kills[key] = int(stats_kills.get(key, 0)) + 1
		if abil:
			abil.on_kill(e)


func on_minion_died(m: Node) -> void:
	minions.erase(m)
	if res and res.id == "souls":
		res.gain("minion_death")


func _on_equipment_changed() -> void:
	Game.recompute()
	vm.refresh()
	combat.refresh()
	body.rebuild()


# =============================================================== câmera
func shake(amount: float, t: float) -> void:
	var s := float(Settings.g("camera", "shake", 1.0))
	if Settings.gb("accessibility", "reduce_effects"):
		s *= 0.3
	shake_amt = max(shake_amt, amount * s)
	shake_t = max(shake_t, t)


func hitstop(t: float) -> void:
	if t <= 0.0 or Settings.gb("accessibility", "reduce_effects"):
		return
	Engine.time_scale = 0.05
	var tm := get_tree().create_timer(t, true, false, true)
	tm.timeout.connect(func(): Engine.time_scale = 1.0 if not (abil and abil.slowmo_active()) else abil.slowmo_scale())


func _camera_fx(delta: float, input: Vector2) -> void:
	var spd := Vector2(velocity.x, velocity.z).length()
	var bob_cfg: Array = DB.cfg("player.head_bob.walk", [0.03, 1.8])
	if sprinting:
		bob_cfg = DB.cfg("player.head_bob.sprint", [0.06, 2.6])
	elif crouching:
		bob_cfg = DB.cfg("player.head_bob.crouch", [0.015, 1.4])
	var bob_mult := float(Settings.g("camera", "head_bob", 1.0))
	if is_on_floor() and spd > 0.5:
		bob_t += delta * float(bob_cfg[1]) * TAU * (spd / 4.0)
	var by: float = sin(bob_t) * float(bob_cfg[0]) * bob_mult * clamp(spd / 3.5, 0.0, 1.0)
	var bx: float = cos(bob_t * 0.5) * float(bob_cfg[0]) * 0.6 * bob_mult * clamp(spd / 3.5, 0.0, 1.0)
	var sx := 0.0
	var sy := 0.0
	if shake_t > 0.0:
		shake_t -= delta
		sx = randf_range(-1, 1) * shake_amt * 0.5
		sy = randf_range(-1, 1) * shake_amt * 0.5
		if shake_t <= 0.0:
			shake_amt = 0.0
	cam.position = Vector3(bx + sx * 0.3, by + sy * 0.3, 0)
	var want_tilt := 0.0
	if Settings.gb("camera", "strafe_tilt"):
		want_tilt = -input.x * deg_to_rad(DB.cfgf("player.strafe_tilt_deg", 2))
	tilt = lerp(tilt, want_tilt, clamp(delta * 8.0, 0.0, 1.0))
	cam.rotation = Vector3(sy * 0.05, sx * 0.05, tilt)
	fov_target_extra = 0.0
	if sprinting and spd > 4.0:
		fov_target_extra += 5.0
	fov_target_extra += combat.fov_offset() + (abil.fov_offset() if abil else 0.0)
	fov_extra = lerp(fov_extra, fov_target_extra, clamp(delta * 8.0, 0.0, 1.0))
	cam.fov = clamp(float(Settings.g("camera", "fov", 90.0)) + fov_extra, 40.0, 120.0)
	if _hurt_flash > 0.0:
		_hurt_flash -= delta
	if Game.main and Game.main.has_method("set_hud_fx"):
		Game.main.set_hud_fx(_hurt_flash, hp / max(max_hp(), 1.0))


func _footsteps(delta: float) -> void:
	if not is_on_floor() or swimming:
		return
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd < 0.6:
		return
	_footstep -= delta * spd
	if _footstep <= 0.0:
		_footstep = 2.2
		var surf := "dirt"
		if Game.world and Game.world.get("terrain"):
			surf = Game.world.terrain.surface_at(global_position.x, global_position.z)
		Audio.play("step_" + surf, global_position, -14.0 if crouching else (-6.0 if sprinting else -10.0), randf_range(0.9, 1.1))


# =============================================================== interação
func _update_interaction() -> void:
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var to := from + look_dir() * (DB.cfgf("player.interact_distance", 2.5) + 0.6)
	var q := PhysicsRayQueryParameters3D.create(from, to, Interactable.LAYER | 1)
	q.exclude = [get_rid()]
	var r := space.intersect_ray(q)
	var found: Interactable = null
	if not r.is_empty() and r["collider"] is Interactable:
		found = r["collider"]
	if found == null:
		# tolerância: objeto interagível mais próximo à frente
		var best := 1.6
		for n in get_tree().get_nodes_in_group("interactable"):
			if not is_instance_valid(n) or not (n is Interactable) or not n.enabled:
				continue
			var it: Interactable = n
			var d := it.global_position.distance_to(global_position)
			if d < best + it.radius and look_dir().slide(Vector3.UP).normalized().dot((it.global_position - global_position).slide(Vector3.UP).normalized()) > 0.6:
				best = d
				found = it
	interact_target = found if found and found.enabled else null
	var txt := ""
	if interact_target:
		txt = interact_target.prompt()
		if interact_target.data.has("hold") and hold_interact_t > 0.0:
			txt += " (%d%%)" % int(hold_interact_t / Interactions.hold_time(interact_target) * 100.0)
	else:
		_sense_tick -= get_physics_process_delta_time()
		if _sense_tick <= 0.0:
			_sense_tick = 0.15
			var sp: Array = combat.special_target()
			_special_prompt = ""
			if not sp.is_empty():
				_special_prompt = T.t("combat.prompt_" + str(sp[1]), [InputSetup.binding_text("attack")])
		txt = _special_prompt
	if txt != _prompt:
		_prompt = txt
		Events.interact_prompt.emit(txt)


# =============================================================== cinto, tocha
func use_belt(i: int) -> void:
	var belt: Array = Game.inv.belt()
	if i >= belt.size():
		return
	var id := str(belt[i])
	if id == "":
		return
	use_item(id)


func use_item(id: String) -> bool:
	if using_item != "" or dead:
		return false
	var cdef: Dictionary = DB.consumables.get(id, {})
	if cdef.is_empty():
		return false
	if id == "vigil_flask":
		if int(Game.state["flask"]["charges"]) <= 0:
			Events.notify.emit(T.t("item.flask_empty"), "bad")
			Audio.ui("ui_error")
			return false
	elif not Game.inv.has(id):
		Events.notify.emit(T.t("item.none_left", [DB.item_name(id)]), "bad")
		return false
	if cdef.has("requires_artifact") and not Game.state["artifacts"]["owned"].has(str(cdef["requires_artifact"])):
		Events.notify.emit(T.t("item.requires_artifact"), "bad")
		return false
	var cat := str(cdef.get("category", ""))
	if cat == "ammo":
		combat.select_ammo(id)
		return true
	if cat == "bomb":
		combat.throw_bomb(id)
		return true
	if id == "torch":
		toggle_torch()
		return true
	using_item = id
	use_t = float(cdef.get("use_time", 1.0))
	vm.play_use(id)
	Audio.play("drink" if cat in ["healing", "mana", "flask", "tonic", "elixir", "purify", "cure"] else "eat", global_position, -4.0)
	return true


func _finish_use() -> void:
	var id := using_item
	using_item = ""
	var cdef: Dictionary = DB.consumables.get(id, {})
	var e: Dictionary = cdef.get("effect", {})
	if id == "vigil_flask":
		Game.state["flask"]["charges"] = int(Game.state["flask"]["charges"]) - 1
		var gst: Dictionary = Game.state.get("stats", {})
		gst["flask_used"] = int(gst.get("flask_used", 0)) + 1
	elif not Game.inv.remove(id, 1):
		return
	var cat := str(cdef.get("category", ""))
	var pot := 1.0 + Game.m("healing_items_pct")
	if cat == "healing":
		pot += Game.m("potion_heal_pct")          # "Poções curam 30% menos" (Estômago de Grok)
	elif cat == "food" and Game.m("food_heal_mult") > 0.0:
		pot *= Game.m("food_heal_mult")           # "Comida cura o dobro"
	if e.has("heal_pct"):
		var hp_amt := max_hp() * (float(e["heal_pct"]) + float(Game.state["flask"].get("potency", 0)) * (float(cdef.get("potency_step", 0.05)) if id == "vigil_flask" else 0.0))
		_heal_over(hp_amt * pot, float(e.get("over_s", 0.0)))
	if e.has("heal"):
		_heal_over(float(e["heal"]) * pot, float(e.get("over_s", 0.0)))
	if e.has("mana"):
		mana = min(max_mana(), mana + float(e["mana"]) * (1.0 + Game.m("healing_items_pct")))
	if id == "vigil_flask" and Game.m("flask_restore") > 0.0:
		# Frasco de Sangue Antigo: o Frasco também devolve mana e stamina
		mana = min(max_mana(), mana + Game.m("flask_restore"))
		stamina = min(max_stamina(), stamina + Game.m("flask_restore"))
	if cat == "food" and (Game.m("food_str_pct") > 0.0 or Game.m("food_vit_pct") > 0.0):
		add_buff("grok_stomach", {"str_mult": Game.m("food_str_pct"), "vit_mult": Game.m("food_vit_pct")}, 60.0)
	if e.has("stamina"):
		stamina = min(max_stamina(), stamina + float(e["stamina"]))
	if e.has("cure"):
		statuses.cleanse([str(e["cure"])])
	if e.has("immune"):
		var im := str(e["immune"])
		statuses.immune.append(im)
		get_tree().create_timer(float(e.get("immune_s", 30))).timeout.connect(func(): statuses.immune.erase(im))
	if e.has("macula"):
		add_macula(float(e["macula"]))
	if e.has("macula_immune_s"):
		macula_immune_t = float(e["macula_immune_s"])
	if e.has("buff"):
		var st := {str(e["buff"]).replace("phys_dmg_pct", "phys_dmg_pct").replace("str_pct", "str_mult"): float(e.get("value", 0.1))}
		if e.has("buff2"):
			st[str(e["buff2"])] = float(e.get("value2", 0.0))
		var group := str(cdef.get("group", id))
		var dur := float(e.get("duration", 60)) * (1.0 + Game.m("consumable_buff_duration_pct"))
		if str(e["buff"]) == "night_vision" and Game.main and Game.main.has_method("fx"):
			Game.main.fx("night_vision", dur)
		add_buff(group, st, dur)
	if e.has("weapon_add"):
		var st2 := {str(e["weapon_add"]): float(e.get("value", 15))}
		add_buff("weapon_oil", st2, float(e.get("duration", 120)))
	if e.has("respec"):
		Game.respec()
	if e.has("skill_point"):
		Game.add_tome()
	if e.has("flask_charge"):
		var fl: Dictionary = Game.state["flask"]
		fl["max"] = min(int(DB.consumables.get("vigil_flask", {}).get("max_charges", 8)), int(fl["max"]) + 1)
		fl["charges"] = Game.flask_max()
		Events.notify.emit(T.t("item.flask_upgraded", [int(fl["max"])]), "good")
	if e.has("flask_potency"):
		var fl2: Dictionary = Game.state["flask"]
		fl2["potency"] = min(int(DB.consumables.get("vigil_flask", {}).get("max_upgrades", 5)), int(fl2.get("potency", 0)) + 1)
		Events.notify.emit(T.t("item.flask_potency"), "good")
	if e.has("repair"):
		Game.inv.damage_durability("all", -float(e["repair"]))
		Events.notify.emit(T.t("item.repaired"), "good")
	if e.has("lure_s"):
		noise_event(global_position + look_dir() * 6.0, float(e.get("radius", 25)))
	Events.inventory_changed.emit()


func _heal_over(amount: float, t: float) -> void:
	if t <= 0.05:
		heal(amount)
	else:
		heal_over.append({"rate": amount / t, "t": t})
	FX.burst(aim_point(), "heal", 10, 0.06, 1.5)


func toggle_torch() -> void:
	if torch_on:
		torch_on = false
		torch_light.visible = false
		vm.set_torch(false)
		return
	if swimming:
		return
	if not Game.inv.has("torch"):
		Events.notify.emit(T.t("item.no_torch"), "bad")
		return
	if not combat.can_hold_torch():
		Events.notify.emit(T.t("item.torch_hands"), "bad")
		return
	if torch_t <= 0.0:
		Game.inv.remove("torch", 1)
		torch_t = float(DB.consumables.get("torch", {}).get("effect", {}).get("burn_s", 300))
	torch_on = true
	torch_light.visible = true
	vm.set_torch(true)
	Audio.play("fire_ignite", global_position, -6.0)


# =============================================================== trava de alvo
func _toggle_lock() -> void:
	if lock_target:
		lock_target = null
		return
	var best: Node3D = null
	var bs := -1.0
	for e in Hits.hostiles_of("player"):
		var to: Vector3 = e.global_position - global_position
		if to.length() > 22.0:
			continue
		var dot := look_dir().dot(to.normalized())
		if dot > 0.75 and dot > bs and Hits.los(eye(), e.aim_point(), [get_rid()]):
			bs = dot
			best = e
	lock_target = best


func _lock_on_update(delta: float) -> void:
	if lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_alive() or lock_target.global_position.distance_to(global_position) > 28.0:
		lock_target = null
		return
	var aim: Vector3 = lock_target.aim_point()
	var to := aim - eye()
	var want_yaw := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, clamp(delta * 8.0, 0.0, 1.0))
	var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	pitch = lerp(pitch, want_pitch, clamp(delta * 6.0, 0.0, 1.0))
	head.rotation.x = pitch


## Assistência de mira leve para controle (Opções: assistência de mira).
func aim_assist_dir(dir: Vector3, max_d: float) -> Vector3:
	var amt := float(Settings.g("controls", "aim_assist", 0.4))
	if amt <= 0.0 or Input.get_connected_joypads().is_empty():
		return dir
	var best: Node3D = null
	var bs := 0.97
	for e in Hits.hostiles_of("player"):
		var to: Vector3 = (e.aim_point() - eye())
		if to.length() > max_d:
			continue
		var d := dir.dot(to.normalized())
		if d > bs:
			bs = d
			best = e
	if best:
		return dir.lerp((best.aim_point() - eye()).normalized(), amt * 0.5).normalized()
	return dir
