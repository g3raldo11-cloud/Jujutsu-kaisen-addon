class_name Player
extends CharacterBody3D
## PlayerController (seção 4): câmera em primeira pessoa, movimentação, esquiva,
## salto, subida de bordas, dano de queda, furtividade, interação, cinto de itens,
## tocha, trava de alvo e recepção de golpes (bloqueio/aparar ficam no WarriorKit).

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_ENEMY := 4
const LAYER_HURTBOX := 8
const LAYER_INTERACT := 16
const LAYER_TRIGGER := 32

enum Move { NORMAL, DODGE, CLIMB, KNOCKED, DEAD, SCRIPTED }

var head: Node3D
var rig: Node3D
var camera: Camera3D
var vm: Viewmodel
var kit: WarriorKit
var edges_mat: ShaderMaterial
var torch_light: OmniLight3D
var col_shape: CollisionShape3D
var capsule: CapsuleShape3D
var status: StatusEffects
var _body_root: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _chest_ember: MeshInstance3D

# Valores de combate
var hp := 100.0
var mana := 50.0
var stamina := 100.0
var fury := 0.0
var posture := 30.0
var macula := 0.0

var move_state: int = Move.NORMAL
var crouching := false
var _crouch_toggle := false
var running := false
var dead := false
var exhausted_t := 0.0
var stamina_delay := 0.0
var hp_regen_delay := 0.0
var posture_delay := 0.0
var fury_idle_t := 0.0
var invuln_t := 0.0
var stagger_t := 0.0
var knocked_t := 0.0
var last_breath_cd := 0.0
var speed_mult := 1.0              ## definido pelo WarriorKit a cada quadro
var override_velocity := Vector3.ZERO
var override_active := false
var buffs: Dictionary = {}         ## id -> {"left", "total", "data"}
var using_item: Dictionary = {}
var torch_on := false
var lock_target: Node = null
var interact_kind := ""
var interact_target: Object = null
var recent_damage_dirs: Array = []  ## para os indicadores de direção do HUD

var _yaw := 0.0
var _pitch := 0.0
var _eye_height := 1.7
var _coyote := 0.0
var _fall_start_y := 0.0
var _was_on_floor := true
var _landing_roll_window := 0.0
var _space_hold := -1.0
var _dodge_buffer := 0.0
var _dodge_buffer_input := Vector2.ZERO
var _dodge_t := 0.0
var _dodge_dir := Vector3.ZERO
var _dodge_dist := 4.0
var _dodge_iframes := 0.35
var _dodge_tilt := 0.0
var _dodge_lower := 0.0
var _last_dodge_time := -10.0
var _climb_t := 0.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _push := Vector3.ZERO
var _bob_phase := 0.0
var _bob_amount := 0.0
var _last_bob_sin := 0.0
var _shake_t := 0.0
var _shake_dur := 0.1
var _shake_int := 0.0
var _strafe_tilt := 0.0
var _fov_offset := 0.0
var cam_extra := Vector3.ZERO      ## deslocamento extra da câmera pedido por habilidades
var cam_extra_roll := 0.0
var _block_recoil := 0.0
var _heal_over_time: Array = []
var _lock_lost_t := 0.0
var _stone_cd := 0.0
var _bark_cd := 0.0
var _death_t := 0.0
var _time := 0.0
var _look_delta := Vector2.ZERO
var _low_hp_bark_done := false
var _breath_player: AudioStreamPlayer

# Valores do balance_config cacheados
var _walk := 3.5
var _run := 6.0
var _crouch_speed := 1.8
var _gravity := 18.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = LAYER_PLAYER
	collision_mask = LAYER_WORLD | LAYER_ENEMY
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.35
	_walk = Balance.num("movimento.andar", 3.5)
	_run = Balance.num("movimento.correr", 6.0)
	_crouch_speed = Balance.num("movimento.agachado", 1.8)
	_gravity = Balance.num("movimento.gravidade", 18.0)
	_eye_height = Balance.num("movimento.altura_olhos", 1.7)
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	col_shape = CollisionShape3D.new()
	col_shape.shape = capsule
	col_shape.position = Vector3(0, 0.9, 0)
	add_child(col_shape)
	head = Node3D.new()
	head.position = Vector3(0, _eye_height, 0)
	add_child(head)
	rig = Node3D.new()
	head.add_child(rig)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = float(Settings.get_value("fov", 90.0))
	camera.near = 0.05
	camera.far = 450.0
	camera.current = true
	rig.add_child(camera)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	edges_mat = ShaderMaterial.new()
	edges_mat.shader = load("res://shaders/post_edges.gdshader")
	edges_mat.render_priority = -10
	quad.material_override = edges_mat
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = Vector3(0, 0, -0.5)
	camera.add_child(quad)
	torch_light = OmniLight3D.new()
	torch_light.light_color = Mat.TORCH
	torch_light.light_energy = 1.3
	torch_light.omni_range = 8.0
	torch_light.shadow_enabled = false
	torch_light.position = Vector3(-0.45, -0.25, -0.5)
	torch_light.visible = false
	rig.add_child(torch_light)
	_build_body()
	status = StatusEffects.new(self)
	vm = Viewmodel.new()
	add_child(vm)
	kit = WarriorKit.new()
	kit.player = self
	add_child(kit)
	Events.level_up.connect(_on_level_up)
	Settings.changed.connect(_on_settings_changed)
	refresh_equipment()
	full_restore()


# ---------------------------------------------------------------- corpo
## Pernas e peito visíveis ao olhar para baixo; corpo inteiro só para sombra (2.9).
func _build_body() -> void:
	_body_root = Node3D.new()
	add_child(_body_root)
	var mat := Mat.character()
	var leather := Color("5A4030")
	var wool := Color("4A4A52")
	var boot := Color("3B2A20")
	# Peito (gibão) com a Brasa sob a pele
	var tk := MeshKit.new()
	tk.box(Transform3D(Basis(), Vector3(0, 1.18, 0.06)), Vector3(0.42, 0.52, 0.24), leather)
	tk.box(Transform3D(Basis(), Vector3(0, 0.9, 0.06)), Vector3(0.40, 0.08, 0.25), Color("2A1E17"))
	var torso := Mat.instance(tk.build(), mat, false)
	_body_root.add_child(torso)
	_chest_ember = MeshInstance3D.new()
	var ek := MeshKit.new()
	ek.sphere(Transform3D(Basis.from_scale(Vector3(1, 1, 0.35)), Vector3.ZERO), 0.05, 4, 8, Mat.EMBER, 1.0)
	_chest_ember.mesh = ek.build()
	_chest_ember.material_override = Mat.character()
	_chest_ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chest_ember.position = Vector3(0.0, 1.3, -0.065)
	_body_root.add_child(_chest_ember)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.12 * side, 0.92, 0.04)
		_body_root.add_child(leg)
		var lk := MeshKit.new()
		lk.limb(Vector3(0, 0, 0), Vector3(0, -0.45, -0.02), 0.085, 0.07, 8, wool)
		lk.limb(Vector3(0, -0.45, -0.02), Vector3(0, -0.8, 0.0), 0.07, 0.06, 8, wool)
		lk.box(Transform3D(Basis(), Vector3(0, -0.84, -0.06)), Vector3(0.13, 0.12, 0.27), boot)
		leg.add_child(Mat.instance(lk.build(), mat, false))
		if side < 0:
			_leg_l = leg
		else:
			_leg_r = leg
	# Corpo inteiro que só projeta sombra
	var sk := MeshKit.new()
	sk.sphere(Transform3D(Basis(), Vector3(0, 1.66, 0.02)), 0.13, 5, 8, Color.WHITE)
	sk.box(Transform3D(Basis(), Vector3(0, 1.2, 0.04)), Vector3(0.44, 0.56, 0.26), Color.WHITE)
	sk.limb(Vector3(-0.27, 1.42, 0.02), Vector3(-0.32, 0.95, -0.1), 0.06, 0.05, 6, Color.WHITE)
	sk.limb(Vector3(0.27, 1.42, 0.02), Vector3(0.32, 0.95, -0.15), 0.06, 0.05, 6, Color.WHITE)
	sk.limb(Vector3(-0.12, 0.92, 0.04), Vector3(-0.12, 0.05, 0.02), 0.08, 0.06, 6, Color.WHITE)
	sk.limb(Vector3(0.12, 0.92, 0.04), Vector3(0.12, 0.05, 0.02), 0.08, 0.06, 6, Color.WHITE)
	var shadow := Mat.instance(sk.build(), Mat.environment(0.0), true)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_body_root.add_child(shadow)


# ---------------------------------------------------------------- acesso
func get_camera() -> Camera3D:
	return camera


func stats() -> Stats:
	return Game.pdata.stats


func max_hp() -> float:
	var m := stats().max_hp()
	return m


func max_stamina() -> float:
	return stats().max_stamina()


func max_mana() -> float:
	return stats().max_mana()


func max_posture() -> float:
	var p := stats().max_posture()
	if has_buff("war_cry"):
		p *= 1.0 + float(DataDB.get_ability("warrior_war_cry").get("postura_bonus", 0.2))
	return p


func eye_position() -> Vector3:
	return camera.global_position


func chest_position() -> Vector3:
	return global_position + Vector3.UP * (_eye_height - 0.45)


func forward_flat() -> Vector3:
	var f := -global_basis.z
	f.y = 0.0
	return f.normalized()


func look_dir() -> Vector3:
	return -camera.global_basis.z


func is_invulnerable() -> bool:
	if Game.debug_god or dead:
		return true
	if invuln_t > 0.0:
		return true
	if move_state == Move.DODGE and _dodge_t < _dodge_iframes:
		return true
	return kit.is_invulnerable()


func is_exhausted() -> bool:
	return exhausted_t > 0.0


func is_moving_fast() -> bool:
	return running or kit.is_attacking()


func dodge_elapsed() -> float:
	return _dodge_t if move_state == Move.DODGE else 99.0


func can_control() -> bool:
	return not dead and Game.state == Game.State.PLAYING and not Game.any_menu_open() and move_state != Move.SCRIPTED


func can_act() -> bool:
	return can_control() and move_state == Move.NORMAL and stagger_t <= 0.0 and knocked_t <= 0.0 and using_item.is_empty()


func load_class() -> String:
	return stats().load_class()


# ---------------------------------------------------------------- recursos
func has_stamina(amount: float) -> bool:
	return stamina >= minf(amount, 1.0) and exhausted_t <= 0.0


func spend_stamina(amount: float) -> void:
	if Game.debug_god:
		return
	stamina = maxf(stamina - amount, 0.0)
	stamina_delay = Balance.num("derivados.regen_stamina.atraso_s", 0.8)
	if stamina <= 0.0 and exhausted_t <= 0.0:
		exhausted_t = Balance.num("stamina.exausto_s", 1.5)
		Audio.play("breath_exhausted", -4.0)


func add_stamina(amount: float) -> void:
	stamina = minf(stamina + amount, max_stamina())


func add_fury(amount: float) -> void:
	if has_buff("blood_fury"):
		return  # 6.7.5: a Fúria não acumula durante o efeito
	var before := fury
	fury = clampf(fury + amount, 0.0, Balance.num("furia.maximo", 100))
	fury_idle_t = 0.0
	if before < 100.0 and fury >= 100.0:
		Audio.play("fury_full", -6.0)


func heal(amount: float) -> void:
	if dead:
		return
	hp = minf(hp + amount, max_hp())


func heal_over_time(total: float, duration: float) -> void:
	_heal_over_time.append({"rate": total / maxf(duration, 0.01), "left": duration})


func full_restore() -> void:
	hp = max_hp()
	stamina = max_stamina()
	mana = max_mana()
	posture = max_posture()
	exhausted_t = 0.0
	status.clear()
	_heal_over_time.clear()


func add_buff(id: String, duration: float, data: Dictionary = {}) -> void:
	buffs[id] = {"left": duration, "total": duration, "data": data}


func has_buff(id: String) -> bool:
	return buffs.has(id)


func buff_data(id: String) -> Dictionary:
	return buffs[id]["data"] if buffs.has(id) else {}


func remove_buff(id: String) -> void:
	buffs.erase(id)


## Soma dos bônus de dano físico ativos (Grito de Guerra, tônicos...).
func physical_damage_bonus() -> float:
	var b := 0.0
	for id in buffs.keys():
		b += float(buffs[id]["data"].get("dano_bonus", 0.0))
	return b


func status_max_hp() -> float:
	return max_hp()


func status_resist() -> float:
	return stats().status_resist()


func is_boss() -> bool:
	return false


func _status_damage(amount: float, _type: String) -> void:
	if Game.debug_god or dead:
		return
	hp -= amount
	hp_regen_delay = Balance.num("derivados.regen_vida_fora_combate.atraso_s", 6)
	if hp <= 0.0:
		_try_survive_or_die()


func _status_triggered(type: String) -> void:
	if type == "queimadura":
		Audio.play("burn_ignite", -2.0)


# ---------------------------------------------------------------- entrada
func _unhandled_input(event: InputEvent) -> void:
	if not can_control():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := float(Settings.get_value("mouse_sens", 2.0)) * 0.025
		var inv := -1.0 if Settings.get_value("invert_y", false) else 1.0
		var lock_damp := 0.35 if lock_target else 1.0
		_yaw -= deg_to_rad(event.relative.x * sens) * lock_damp
		_pitch -= deg_to_rad(event.relative.y * sens) * inv * lock_damp
		_pitch = clampf(_pitch, deg_to_rad(-85.0), deg_to_rad(85.0))
		_look_delta += event.relative
	elif event.is_action_pressed("crouch_toggle"):
		_crouch_toggle = not _crouch_toggle
	elif event.is_action_pressed("belt_1"):
		use_belt_slot(0)
	elif event.is_action_pressed("belt_2"):
		use_belt_slot(1)
	elif event.is_action_pressed("belt_3"):
		use_belt_slot(2)
	elif event.is_action_pressed("belt_4"):
		use_belt_slot(3)
	elif event.is_action_pressed("belt_next"):
		Game.pdata.belt_selected = (Game.pdata.belt_selected + 1) % 4
	elif event.is_action_pressed("belt_prev"):
		Game.pdata.belt_selected = (Game.pdata.belt_selected + 3) % 4
	elif event.is_action_pressed("torch"):
		toggle_torch()
	elif event.is_action_pressed("throw_stone"):
		throw_stone()
	elif event.is_action_pressed("lock_on"):
		toggle_lock()
	elif event.is_action_pressed("interact"):
		do_interact()
	elif event.is_action_pressed("swap_weapons"):
		Events.notify.emit(tr("NOTIFY_NOT_IN_PROTOTYPE"), Mat.TEXT2)
	elif event.is_action_pressed("pad_a") and not Input.is_action_pressed("pad_lb"):
		if interact_target:
			do_interact()
		else:
			_try_jump()
	elif event.is_action_pressed("pad_x") and not Input.is_action_pressed("pad_lb"):
		use_belt_slot(Game.pdata.belt_selected)
	elif event.is_action_pressed("pad_y") and not Input.is_action_pressed("pad_lb"):
		toggle_torch()


func _input_vector() -> Vector2:
	if not can_control():
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


# ---------------------------------------------------------------- ciclo principal
func _physics_process(delta: float) -> void:
	_time += delta
	if Game.state != Game.State.PLAYING and not dead:
		return
	_tick(delta)
	match move_state:
		Move.DEAD:
			_process_dead(delta)
			_update_camera(delta)
			return
		Move.CLIMB:
			_process_climb(delta)
		Move.DODGE:
			_process_dodge(delta)
		Move.KNOCKED:
			_process_knocked(delta)
		Move.SCRIPTED:
			velocity = Vector3.ZERO
		_:
			_process_normal(delta)
	_update_fall(delta)
	_update_interaction()
	_update_lock(delta)
	_update_camera(delta)
	_update_body(delta)


func _tick(delta: float) -> void:
	var in_combat := Game.in_combat()
	status.update(delta)
	invuln_t = maxf(invuln_t - delta, 0.0)
	stagger_t = maxf(stagger_t - delta, 0.0)
	last_breath_cd = maxf(last_breath_cd - delta, 0.0)
	_stone_cd = maxf(_stone_cd - delta, 0.0)
	_bark_cd = maxf(_bark_cd - delta, 0.0)
	_dodge_buffer = maxf(_dodge_buffer - delta, 0.0)
	_block_recoil = move_toward(_block_recoil, 0.0, delta * 12.0)
	if exhausted_t > 0.0:
		exhausted_t -= delta
	# Stamina: 30 + 0,5 × RES por segundo após 0,8 s sem gastar (com penalidade de carga).
	if stamina_delay > 0.0:
		stamina_delay -= delta
	elif stamina < max_stamina() and not kit.blocks_stamina_regen():
		var rate := stats().stamina_regen()
		match load_class():
			"media": rate *= 0.9
			"pesada": rate *= 0.75
		add_stamina(rate * delta)
	mana = minf(mana + stats().mana_regen(in_combat) * delta, max_mana())
	# Vida fora de combate: 1%/s até 30% da vida máxima, após 6 s sem dano.
	hp_regen_delay = maxf(hp_regen_delay - delta, 0.0)
	if not in_combat and hp_regen_delay <= 0.0 and not dead:
		var limit := max_hp() * Balance.num("derivados.regen_vida_fora_combate.limite_pct", 30) / 100.0
		if hp < limit:
			hp = minf(hp + max_hp() * Balance.num("derivados.regen_vida_fora_combate.por_segundo_pct", 1) / 100.0 * delta, limit)
	# Cura ao longo do tempo (poções, pão, Frasco)
	for i in range(_heal_over_time.size() - 1, -1, -1):
		var h: Dictionary = _heal_over_time[i]
		var step := minf(delta, float(h["left"]))
		heal(float(h["rate"]) * step)
		h["left"] = float(h["left"]) - delta
		if h["left"] <= 0.0:
			_heal_over_time.remove_at(i)
	# Postura: regenera 10/s após 3 s sem receber dano de Postura.
	posture_delay = maxf(posture_delay - delta, 0.0)
	if posture_delay <= 0.0:
		posture = minf(posture + Balance.num("postura_jogador.regen_por_s", 10) * delta, max_posture())
	# Fúria: após 5 s fora de combate perde 3/s.
	fury_idle_t += delta
	if not in_combat and fury_idle_t > Balance.num("furia.decaimento_atraso_s", 5) and fury > 0.0 and not has_buff("blood_fury"):
		fury = maxf(fury - Balance.num("furia.decaimento_por_s", 3) * delta, 0.0)
	# Buffs
	for id in buffs.keys():
		buffs[id]["left"] = float(buffs[id]["left"]) - delta
		if buffs[id]["left"] <= 0.0:
			buffs.erase(id)
			kit.on_buff_expired(id)
	_update_item_use(delta)
	# Vida baixa: fala curta (6.12), no máximo uma a cada 8 s.
	if hp < max_hp() * 0.25 and not dead:
		if not _low_hp_bark_done:
			_low_hp_bark_done = true
			bark("BARK_LOW_HP")
	elif hp > max_hp() * 0.4:
		_low_hp_bark_done = false
	# Respiração ofegante enquanto exausto
	torch_light.light_energy = 1.3 * (1.0 + sin(_time * TAU * 4.0) * 0.03 + sin(_time * 17.0) * 0.015)


func _process_normal(delta: float) -> void:
	var input := _input_vector()
	var want_crouch := _crouch_toggle or (can_control() and Input.is_action_pressed("crouch_hold"))
	if want_crouch and not crouching:
		crouching = true
	elif not want_crouch and crouching and _can_stand():
		crouching = false
	if crouching:
		_crouch_toggle = _crouch_toggle and want_crouch
	var sprint := can_control() and Input.is_action_pressed("sprint")
	running = sprint and input.y < -0.2 and not crouching and exhausted_t <= 0.0 and stamina > 0.0 \
			and is_on_floor() and kit.allows_running() and load_class() != "sobrecarregado"
	if running:
		spend_stamina(Balance.num("stamina.correr_por_s", 8) * delta)
	var base := _walk
	if crouching:
		base = _crouch_speed
	elif running:
		base = _run
	var dir_mult := 1.0
	if input.y > 0.1:
		dir_mult = Balance.num("movimento.tras_mult", 0.7)
	elif absf(input.x) > absf(input.y):
		dir_mult = Balance.num("movimento.lado_mult", 0.85)
	var load_mult := 1.0
	match load_class():
		"pesada": load_mult = 0.9
		"sobrecarregado": load_mult = 0.6
	var target_speed := base * dir_mult * load_mult * speed_mult
	if not using_item.is_empty():
		target_speed *= Balance.num("movimento.usando_item_mult", 0.5)
	if stagger_t > 0.0:
		target_speed = 0.0
	var wish := global_basis * Vector3(input.x, 0.0, input.y)
	wish.y = 0.0
	if wish.length() > 1.0:
		wish = wish.normalized()
	wish *= target_speed
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if override_active:
		hv = override_velocity
	else:
		var accel := _run / Balance.num("movimento.aceleracao_s", 0.15)
		var decel := _run / Balance.num("movimento.desaceleracao_s", 0.1)
		if is_on_floor():
			hv = hv.move_toward(wish, (accel if wish.length() > 0.01 else decel) * delta)
		elif wish.length() > 0.01:
			hv = hv.move_toward(wish, accel * Balance.num("movimento.controle_ar", 0.3) * delta)
	hv += _push
	_push = _push.move_toward(Vector3.ZERO, 14.0 * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		_coyote = Balance.num("movimento.coyote_s", 0.12)
	else:
		_coyote -= delta
	if not (override_active and kit.override_ignores_gravity()):
		velocity.y -= _gravity * delta
	_handle_jump_dodge(input, delta)
	move_and_slide()
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = 0.0


func _can_stand() -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.3
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.92, 0))
	q.collision_mask = LAYER_WORLD
	q.exclude = [get_rid()]
	return space.intersect_shape(q, 1).is_empty()


# ---------------------------------------------------------------- salto, esquiva e bordas
func _handle_jump_dodge(input: Vector2, delta: float) -> void:
	if not can_control():
		return
	if _dodge_buffer > 0.0:
		if _try_start_dodge(_dodge_buffer_input):
			_dodge_buffer = 0.0
	var pad_lb := Input.is_action_pressed("pad_lb")
	if Input.is_action_just_pressed("pad_b") and not pad_lb:
		_request_dodge(input)
	if String(Settings.get_value("dodge_scheme", "space")) == "alt":
		if Input.is_action_just_pressed("dodge_alt"):
			_request_dodge(input)
		if Input.is_action_just_pressed("jump"):
			if not _try_ledge_climb():
				_try_jump()
		return
	# Esquema padrão (4.4 / 4.7): toque no Espaço esquiva; segurar parado salta.
	if Input.is_action_just_pressed("dodge"):
		if (input.y < -0.3 or not is_on_floor()) and _try_ledge_climb():
			return
		if not is_on_floor() and _coyote <= 0.0:
			_landing_roll_window = 0.35
			return
		if input.length() > 0.15:
			_request_dodge(input)
		else:
			_space_hold = 0.0
	if _space_hold >= 0.0:
		if Input.is_action_pressed("dodge"):
			_space_hold += delta
			if _space_hold >= 0.18:
				_space_hold = -1.0
				if not _try_ledge_climb():
					_try_jump()
		else:
			_space_hold = -1.0
			_request_dodge(Vector2.ZERO)


func _try_jump() -> void:
	if not can_act():
		return
	if not (is_on_floor() or _coyote > 0.0):
		return
	if crouching:
		if _can_stand():
			crouching = false
			_crouch_toggle = false
		return
	if not has_stamina(1.0) or not kit.allows_jump():
		return
	spend_stamina(Balance.num("stamina.salto", 10))
	velocity.y = sqrt(2.0 * _gravity * Balance.num("movimento.altura_salto", 1.1))
	_coyote = 0.0
	Audio.play("jump", -6.0)


func _request_dodge(input: Vector2) -> void:
	if not _try_start_dodge(input):
		_dodge_buffer = Balance.num("esquiva.buffer_s", 0.2)
		_dodge_buffer_input = input


func _try_start_dodge(input: Vector2) -> bool:
	if not can_control() or move_state != Move.NORMAL or stagger_t > 0.0:
		return false
	if not is_on_floor() and _coyote <= 0.0:
		return false
	if exhausted_t > 0.0 or stamina < 1.0 or load_class() == "sobrecarregado":
		return false
	if not using_item.is_empty() or not kit.can_dodge():
		return false
	var local := Vector3(input.x, 0.0, input.y)
	if local.length() < 0.15:
		local = Vector3(0, 0, 1)  # sem direção: para trás
	local = local.normalized()
	_dodge_dir = (global_basis * local)
	_dodge_dir.y = 0.0
	_dodge_dir = _dodge_dir.normalized()
	var lc := load_class()
	var key := "leve" if lc == "leve" else ("media" if lc == "media" else "pesada")
	_dodge_dist = Balance.num("esquiva.%s.distancia" % key, 4.0)
	_dodge_iframes = Balance.num("esquiva.%s.invulneravel_s" % key, 0.35) * Balance.diff("janela_mult", 1.0)
	spend_stamina(Balance.num("stamina.esquiva", 20))
	kit.on_dodge()
	move_state = Move.DODGE
	_dodge_t = 0.0
	crouching = false
	_crouch_toggle = false
	_dodge_tilt = -6.0 * signf(local.x) if absf(local.x) > 0.2 else 0.0
	Audio.play("dodge", -3.0)
	# Rolar duas vezes seguidas apaga a Queimadura (9.7).
	if _time - _last_dodge_time < 1.4 and status.is_active("queimadura"):
		status.cure("queimadura")
	_last_dodge_time = _time
	return true


func _process_dodge(delta: float) -> void:
	_dodge_t += delta
	var move_time := 0.4
	var hv := Vector3.ZERO
	if _dodge_t < move_time:
		hv = _dodge_dir * (2.0 * _dodge_dist / move_time) * (1.0 - _dodge_t / move_time)
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y -= _gravity * delta
	move_and_slide()
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = 0.0
	_dodge_lower = 0.2 * sin(clampf(_dodge_t / 0.5, 0.0, 1.0) * PI)
	if _dodge_t >= Balance.num("esquiva.duracao_s", 0.5):
		move_state = Move.NORMAL
		_dodge_lower = 0.0


## Sobe automaticamente em bordas de até 1,8 m se estiver olhando para elas (4.3).
func _try_ledge_climb() -> bool:
	if not can_control() or move_state != Move.NORMAL or not using_item.is_empty():
		return false
	var space := get_world_3d().direct_space_state
	var fwd := forward_flat()
	var feet := global_position
	var hit_wall := false
	for h in [0.5, 1.0, 1.5]:
		var q := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * h, feet + Vector3.UP * h + fwd * 0.85, LAYER_WORLD)
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			hit_wall = true
			break
	if not hit_wall:
		return false
	var max_h := Balance.num("movimento.borda_max_m", 1.8)
	var from := feet + fwd * 0.7 + Vector3.UP * (max_h + 0.4)
	var q2 := PhysicsRayQueryParameters3D.create(from, feet + fwd * 0.7 + Vector3.UP * 0.35, LAYER_WORLD)
	q2.exclude = [get_rid()]
	var top := space.intersect_ray(q2)
	if top.is_empty():
		return false
	var h := float(top.position.y - feet.y)
	if h < 0.45 or h > max_h or top.normal.y < 0.7:
		return false
	var dest: Vector3 = top.position + fwd * 0.25 + Vector3.UP * 0.05
	var sq := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.3
	s.height = 1.1
	sq.shape = s
	sq.transform = Transform3D(Basis(), dest + Vector3.UP * 0.62)
	sq.collision_mask = LAYER_WORLD
	sq.exclude = [get_rid()]
	if not space.intersect_shape(sq, 1).is_empty():
		return false
	move_state = Move.CLIMB
	_climb_t = 0.0
	_climb_from = global_position
	_climb_to = dest
	velocity = Vector3.ZERO
	crouching = false
	kit.cancel_all()
	vm.pose("climb_up", 0.18)
	vm.pose("climb_push", 0.32, false)
	vm.pose(vm._offhand_idle(), 0.2, false)
	Audio.play("climb", -4.0)
	return true


func _process_climb(delta: float) -> void:
	var dur := Balance.num("movimento.subir_borda_s", 0.6)
	_climb_t += delta
	var k := clampf(_climb_t / dur, 0.0, 1.0)
	var up_k := clampf(k / 0.65, 0.0, 1.0)
	var fwd_k := clampf((k - 0.5) / 0.5, 0.0, 1.0)
	var p := _climb_from
	p.y = lerpf(_climb_from.y, _climb_to.y, ease(up_k, 0.6))
	var flat := _climb_from.lerp(_climb_to, ease(fwd_k, 0.5))
	p.x = flat.x
	p.z = flat.z
	global_position = p
	velocity = Vector3.ZERO
	if k >= 1.0:
		move_state = Move.NORMAL
		_was_on_floor = true
		_fall_start_y = global_position.y


func _process_knocked(delta: float) -> void:
	knocked_t -= delta
	_push = _push.move_toward(Vector3.ZERO, 10.0 * delta)
	velocity.x = _push.x
	velocity.z = _push.z
	velocity.y -= _gravity * delta
	move_and_slide()
	if knocked_t <= 0.0:
		move_state = Move.NORMAL
		vm.pose(vm._offhand_idle(), 0.35)


# ---------------------------------------------------------------- queda
func _update_fall(delta: float) -> void:
	var on_floor := is_on_floor()
	if move_state == Move.CLIMB:
		_was_on_floor = true
		_fall_start_y = global_position.y
		return
	if not on_floor:
		if _was_on_floor:
			_fall_start_y = global_position.y
		else:
			_fall_start_y = maxf(_fall_start_y, global_position.y)
		_landing_roll_window = maxf(_landing_roll_window - delta, 0.0)
	elif not _was_on_floor:
		_on_landed(_fall_start_y - global_position.y)
	_was_on_floor = on_floor


func _on_landed(dist: float) -> void:
	if dist > 1.2:
		Audio.play("land", -4.0 + minf(dist, 6.0))
		add_shake(clampf(dist * 0.03, 0.03, 0.25), 0.15)
	if kit.on_landed(dist):
		return  # Golpe Sísmico após queda: sem dano de queda
	var safe := Balance.num("movimento.queda_sem_dano_m", 4.0)
	if dist <= safe or dead:
		return
	var info := DamageInfo.new()
	info.damage_type = "queda"
	info.ignore_defense = true
	info.no_variation = true
	info.blockable = false
	info.parryable = false
	if dist >= Balance.num("movimento.queda_morte_m", 12.0):
		info.base = max_hp() * 10.0
	else:
		info.base = max_hp() * (dist - safe) * Balance.num("movimento.queda_dano_pct_por_m", 8.0) / 100.0
		if _landing_roll_window > 0.0:
			info.base *= 0.5  # rolamento de aterrissagem
			Audio.play("dodge", -3.0)
			_dodge_tilt = 8.0
	_apply_damage(info)


# ---------------------------------------------------------------- golpes recebidos
## Fluxo do golpe (9.13) do lado do jogador. Retorna "dodged", "parried", "blocked" ou "hit".
func receive_hit(info: DamageInfo) -> String:
	if dead:
		return "ignored"
	if is_invulnerable():
		return "dodged"
	var src_pos := global_position - info.direction
	if info.source and is_instance_valid(info.source) and info.source is Node3D:
		src_pos = (info.source as Node3D).global_position
	var to_src := src_pos - global_position
	to_src.y = 0.0
	var facing := forward_flat()
	var in_front := to_src.length() < 0.01 or rad_to_deg(facing.angle_to(to_src.normalized())) <= Balance.num("bloqueio.angulo_graus", 120) * 0.5
	var defense: String = kit.try_defend(info, in_front)
	if defense == "parried":
		return "parried"
	_register_damage_dir(src_pos)
	if defense == "blocked":
		return "blocked"
	_apply_damage(info)
	return "hit"


## Aplica dano já depois de bloqueio/aparar (também usado para dano bloqueado parcial).
func _apply_damage(info: DamageInfo, blocked_mult: float = 1.0) -> void:
	if dead:
		return
	if Game.debug_god:
		return
	var defense := stats().armor_defense()
	if info.damage_type == "queda":
		info.final_amount = info.base
	else:
		Balance.compute_damage(info, defense, {})
	var amount := info.final_amount * blocked_mult
	# Couro Curtido (6.3): −10% de dano físico com 3+ peças de malha ou placas.
	if info.is_physical() and stats().heavy_armor_pieces() >= int(Balance.num("passivas_guerreiro.couro_curtido_pecas", 3)):
		amount *= 1.0 - Balance.num("passivas_guerreiro.couro_curtido_reducao", 0.1)
	if has_buff("war_cry"):
		amount *= 1.0 - float(buff_data("war_cry").get("reducao_dano", 0.0))
	info.final_amount = amount
	hp -= amount
	hp_regen_delay = Balance.num("derivados.regen_vida_fora_combate.atraso_s", 6)
	for k in info.buildups.keys():
		status.add(String(k), float(info.buildups[k]) * blocked_mult)
	# Fúria ao receber dano relevante (≥5% da vida máxima)
	if amount >= max_hp() * Balance.num("furia.dano_recebido_min_pct", 5) / 100.0:
		add_fury(Balance.num("furia.por_dano_recebido", 8))
	var heavy := info.is_heavy or amount >= max_hp() * 0.15
	var sh: Array = Balance.get_value("tremor.dano_pesado" if heavy else "tremor.dano_leve", [0.1, 0.15])
	add_shake(float(sh[0]), float(sh[1]))
	if info.damage_type != "queda":
		Audio.play("player_hurt_heavy" if heavy else "player_hurt", -2.0)
	Events.damage_taken.emit(info)
	if heavy:
		Events.screen_flash.emit(Color(0.55, 0.05, 0.05), 0.2)
		if not using_item.is_empty():
			_cancel_item_use()
	if hp <= 0.0:
		_try_survive_or_die()
		return
	# Postura do jogador
	if info.posture > 0.0 and blocked_mult >= 1.0 and not kit.is_cc_immune():
		damage_posture(info.posture, info)
	if info.knockdown and not kit.is_cc_immune():
		knock_down(info.push)
	elif info.push.length() > 0.01 and not kit.is_cc_immune():
		_push += info.push


func damage_posture(amount: float, info: DamageInfo = null) -> void:
	var mult := 0.5 if kit.is_charging() else 1.0  # Investida: Postura dobrada
	posture -= amount * mult
	posture_delay = Balance.num("postura_jogador.regen_atraso_s", 3)
	if posture <= 0.0:
		posture = max_posture() * 0.5
		if info and info.is_heavy:
			knock_down(info.push)
		else:
			stagger(Balance.num("postura_jogador.cambaleio_s", 0.8))


func stagger(duration: float) -> void:
	if kit.is_cc_immune():
		return
	stagger_t = maxf(stagger_t, duration)
	kit.cancel_all()
	vm.pose("guard_break", 0.12)
	vm.pose(vm._offhand_idle(), 0.4, false)


## Derrubada (ogros): 1,5 s no chão com a câmera caída (9.4).
func knock_down(push: Vector3 = Vector3.ZERO) -> void:
	if kit.is_cc_immune() or dead:
		return
	kit.cancel_all()
	if not using_item.is_empty():
		_cancel_item_use()
	move_state = Move.KNOCKED
	knocked_t = Balance.num("postura_jogador.derrubada_s", 1.5)
	_push = push
	vm.pose("knocked", 0.2)
	Audio.play("body_fall", -2.0)


func _register_damage_dir(src_pos: Vector3) -> void:
	recent_damage_dirs.append({"pos": src_pos, "t": 1.0})


func _try_survive_or_die() -> void:
	if dead:
		return
	# Último Fôlego (6.3): uma vez a cada 120 s, um dano fatal deixa com 1 de vida.
	if last_breath_cd <= 0.0 and Game.pdata.stats.class_id == "guerreiro":
		hp = 1.0
		last_breath_cd = Balance.num("passivas_guerreiro.ultimo_folego_recarga_s", 120)
		invuln_t = Balance.num("passivas_guerreiro.ultimo_folego_invulneravel_s", 1.5)
		add_fury(Balance.num("passivas_guerreiro.ultimo_folego_furia", 50))
		Events.screen_flash.emit(Color.WHITE, 0.1)
		Audio.play("heartbeat_strong", 0.0, 0.0)
		Events.notify.emit(tr("HUD_LAST_BREATH"), Mat.BLOOD.lightened(0.3))
		return
	die()


func die() -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	move_state = Move.DEAD
	_death_t = 0.0
	kit.cancel_all()
	kit.on_death()
	lock_target = null
	using_item = {}
	running = false
	Game.state = Game.State.DEAD
	Audio.play("player_death", 0.0, 0.0)
	Audio.set_music_state("death")
	Audio.one_shot_music("music_death", -2.0)
	Events.player_died.emit()


func _process_dead(delta: float) -> void:
	_death_t += delta
	velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
	velocity.y -= _gravity * delta
	move_and_slide()


## Volta à vida numa Lanterna (5.10).
func respawn_at(pos: Vector3, yaw_deg: float) -> void:
	dead = false
	move_state = Move.NORMAL
	global_position = pos
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	_yaw = deg_to_rad(yaw_deg)
	_pitch = 0.0
	_fall_start_y = pos.y
	_was_on_floor = true
	fury = 0.0
	buffs.clear()
	kit.reset()
	full_restore()
	stagger_t = 0.0
	knocked_t = 0.0
	invuln_t = 1.0
	_death_t = 0.0
	recent_damage_dirs.clear()
	Game.state = Game.State.PLAYING
	vm.pose(vm._offhand_idle(), 0.3)
	Events.player_respawned.emit()


func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_fall_start_y = pos.y
	_was_on_floor = true


# ---------------------------------------------------------------- interação (4.6)
func _update_interaction() -> void:
	interact_kind = ""
	interact_target = null
	if not can_control() or move_state != Move.NORMAL:
		return
	var eye := eye_position()
	var look := look_dir()
	# 1) Finalização e assassinato têm prioridade.
	if Game.pdata.has_weapon:
		for e in AIDirector.enemies:
			if not is_instance_valid(e) or not e.is_alive():
				continue
			var to_e: Vector3 = e.global_position - global_position
			var d := to_e.length()
			if d > 3.2:
				continue
			var flat := Vector3(to_e.x, 0, to_e.z).normalized()
			if forward_flat().dot(flat) < 0.55:
				continue
			if e.can_be_finished() and d <= e.reach_radius() + 2.2:
				interact_kind = "finish"
				interact_target = e
				return
			if e.can_be_assassinated(self) and d <= e.reach_radius() + 1.4:
				interact_kind = "assassinate"
				interact_target = e
				return
	# 2) Objetos interativos (raio de 2,5 m).
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, eye + look * 2.5, LAYER_INTERACT | LAYER_WORLD)
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and hit.collider is Interactable and hit.collider.is_available():
		interact_kind = "object"
		interact_target = hit.collider
		return
	var best: Interactable = null
	var best_score := 0.0
	for it in get_tree().get_nodes_in_group("interactable"):
		if not (it is Interactable) or not it.is_available():
			continue
		var to_it: Vector3 = it.global_position - eye
		var dist := to_it.length()
		if dist > it.radius + 0.4:
			continue
		var dot := look.dot(to_it.normalized())
		if dot < 0.6:
			continue
		var score := dot - dist * 0.1
		if score > best_score:
			best_score = score
			best = it
	if best:
		interact_kind = "object"
		interact_target = best


func interact_prompt() -> String:
	var key := Settings.key_label("interact")
	match interact_kind:
		"finish":
			return tr("PROMPT_INTERACT") % [key, tr("ACT_FINISH")]
		"assassinate":
			return tr("PROMPT_INTERACT") % [key, tr("ACT_ASSASSINATE")]
		"object":
			if interact_target and is_instance_valid(interact_target):
				return tr("PROMPT_INTERACT") % [key, interact_target.prompt_text()]
	return ""


func do_interact() -> void:
	if not can_act() or interact_target == null or not is_instance_valid(interact_target):
		return
	match interact_kind:
		"finish":
			kit.do_finisher(interact_target)
		"assassinate":
			kit.do_assassinate(interact_target)
		"object":
			interact_target.interact(self)


# ---------------------------------------------------------------- cinto (12.1)
func use_belt_slot(i: int) -> void:
	if not can_act() or not kit.can_use_item():
		return
	var belt: Array = Game.pdata.belt
	if i < 0 or i >= belt.size():
		return
	Game.pdata.belt_selected = i
	var id := String(belt[i])
	if id == "tocha":
		toggle_torch()
		return
	if Game.pdata.item_count(id) <= 0:
		Events.notify.emit(tr("NOTIFY_ITEM_EMPTY") % DataDB.item_name(id), Mat.TEXT2)
		Audio.play("ui_error", -6.0, 0.0, "UI")
		return
	var item := DataDB.get_item(id)
	using_item = {"id": id, "t": 0.0, "dur": float(item.get("uso_s", 1.0))}
	kit.cancel_all()
	vm.show_flask(true)
	vm.pose("drink_low", 0.15)
	vm.pose("drink_up", 0.3, false)
	Audio.play("eat" if String(item.get("subtipo", "")) == "comida" else "drink", -3.0)


func _update_item_use(delta: float) -> void:
	if using_item.is_empty():
		return
	using_item["t"] = float(using_item["t"]) + delta
	if float(using_item["t"]) >= float(using_item["dur"]):
		var id := String(using_item["id"])
		var item := DataDB.get_item(id)
		using_item = {}
		vm.show_flask(false)
		vm.pose(vm._offhand_idle(), 0.25)
		if id == "frasco_vigilante":
			if Game.pdata.flask_charges <= 0:
				return
			Game.pdata.flask_charges -= 1
			heal_over_time(max_hp() * float(item.get("cura_pct_vida", 35)) / 100.0, float(item.get("duracao_cura_s", 1.5)))
		else:
			if not Game.pdata.remove_item(id, 1):
				return
			heal_over_time(float(item.get("cura", 0)), float(item.get("duracao_cura_s", 1.0)))
		add_buff("regen", float(item.get("duracao_cura_s", 1.0)), {})
		Audio.play("heal", -6.0)


func _cancel_item_use() -> void:
	using_item = {}
	vm.show_flask(false)
	vm.pose(vm._offhand_idle(), 0.2)
	Events.notify.emit(tr("NOTIFY_INTERRUPTED"), Mat.TEXT2)


# ---------------------------------------------------------------- tocha e pedra
func toggle_torch() -> void:
	if not can_act() and not torch_on:
		return
	if Game.pdata.item_count("tocha") <= 0:
		return
	torch_on = not torch_on
	torch_light.visible = torch_on
	vm.set_offhand("torch" if torch_on else "shield")
	kit.on_offhand_changed()
	Audio.play("torch_on" if torch_on else "torch_off", -4.0)
	Events.notify.emit(tr("NOTIFY_TORCH_ON") if torch_on else tr("NOTIFY_TORCH_OFF"), Mat.TEXT2)


## Pedra de distração (4.5): faz barulho onde cair e atrai os inimigos.
func throw_stone() -> void:
	if not can_act() or _stone_cd > 0.0:
		return
	_stone_cd = 1.0
	var p := Projectile.new()
	p.kind = "pedra"
	p.owner_node = self
	p.velocity = look_dir() * 15.0 + Vector3.UP * 2.5
	p.gravity = 12.0
	Game.world.add_child(p)
	p.global_position = eye_position() + look_dir() * 0.5 + Vector3.DOWN * 0.1
	vm.pose("throw_back", 0.1, true)
	vm.pose("throw_fwd", 0.12, false)
	vm.pose(vm._offhand_idle(), 0.25, false)
	Audio.play("throw", -6.0)


# ---------------------------------------------------------------- trava de alvo (4.9)
func toggle_lock() -> void:
	if lock_target:
		lock_target = null
		return
	var best: Node = null
	var best_dot := 0.82
	var eye := eye_position()
	var look := look_dir()
	for e in AIDirector.enemies:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		var to_e: Vector3 = e.chest_position() - eye
		if to_e.length() > 25.0:
			continue
		var dot := look.dot(to_e.normalized())
		if dot > best_dot and _has_los(e.chest_position()):
			best_dot = dot
			best = e
	lock_target = best


func _has_los(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye_position(), p, LAYER_WORLD)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _update_lock(delta: float) -> void:
	if lock_target == null:
		return
	if not is_instance_valid(lock_target) or not lock_target.is_alive():
		lock_target = null
		return
	var target: Vector3 = lock_target.chest_position()
	var to_t := target - eye_position()
	if to_t.length() > 30.0:
		lock_target = null
		return
	if _has_los(target):
		_lock_lost_t = 0.0
	else:
		_lock_lost_t += delta
		if _lock_lost_t > 2.0:
			lock_target = null
			return
	var want_yaw := atan2(-to_t.x, -to_t.z)
	var want_pitch := atan2(to_t.y, Vector2(to_t.x, to_t.z).length())
	_yaw = lerp_angle(_yaw, want_yaw, clampf(delta * 8.0, 0.0, 1.0))
	_pitch = lerpf(_pitch, clampf(want_pitch, -0.6, 0.6), clampf(delta * 6.0, 0.0, 1.0))


# ---------------------------------------------------------------- câmera (4.1 / 2.13)
func add_shake(intensity: float, duration: float) -> void:
	var remaining := _shake_int * (_shake_t / maxf(_shake_dur, 0.001))
	if intensity >= remaining:
		_shake_int = intensity
		_shake_dur = maxf(duration, 0.01)
		_shake_t = _shake_dur


func set_fov_offset(v: float) -> void:
	_fov_offset = v


func block_recoil(amount: float) -> void:
	_block_recoil = maxf(_block_recoil, amount)
	vm.set_recoil(amount)


func _update_camera(delta: float) -> void:
	# Controle (analógico direito)
	if can_control():
		var pad := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if pad.length() > 0.0:
			var rate := deg_to_rad(120.0) * float(Settings.get_value("pad_sens", 2.5)) / 2.5
			var inv := -1.0 if Settings.get_value("invert_y", false) else 1.0
			_yaw -= pad.x * rate * delta
			_pitch = clampf(_pitch - pad.y * rate * delta * inv, deg_to_rad(-85.0), deg_to_rad(85.0))
			_look_delta += pad * 8.0
	rotation.y = _yaw
	head.rotation.x = _pitch
	vm.add_look_delta(_look_delta)
	_look_delta = Vector2.ZERO
	# Altura dos olhos: 1,70 m em pé e 1,05 m agachado
	var eye_target := Balance.num("movimento.altura_olhos_agachado", 1.05) if crouching else Balance.num("movimento.altura_olhos", 1.7)
	_eye_height = lerpf(_eye_height, eye_target, clampf(delta * 10.0, 0.0, 1.0))
	head.position.y = _eye_height
	capsule.height = lerpf(capsule.height, 1.15 if crouching else 1.8, clampf(delta * 12.0, 0.0, 1.0))
	col_shape.position.y = capsule.height * 0.5
	# Balanço da cabeça
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var moving := is_on_floor() and hspeed > 0.6 and move_state == Move.NORMAL
	var freq := 1.8
	var amp := 0.03
	if running:
		freq = 2.6
		amp = 0.06
	elif crouching:
		freq = 1.4
		amp = 0.015
	if moving:
		_bob_phase += delta * freq
		_bob_amount = lerpf(_bob_amount, 1.0, clampf(delta * 8.0, 0.0, 1.0))
	else:
		_bob_amount = lerpf(_bob_amount, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	var bob_scale := float(Settings.get_value("head_bob", 1.0))
	var s := sin(_bob_phase * TAU)
	var bob_y := s * amp * _bob_amount * bob_scale
	var bob_x := cos(_bob_phase * PI) * amp * 0.5 * _bob_amount * bob_scale
	if moving and ((_last_bob_sin > 0.0 and s <= 0.0) or (_last_bob_sin < 0.0 and s >= 0.0)):
		_footstep()
	_last_bob_sin = s
	# Inclinação ao andar de lado (2°) e na esquiva (6°, volta em 0,25 s)
	var local_v := global_basis.inverse() * velocity
	var tilt_on := 1.0 if Settings.get_value("tilt", true) else 0.0
	_strafe_tilt = lerpf(_strafe_tilt, -clampf(local_v.x / _walk, -1.0, 1.0) * 2.0 * tilt_on, clampf(delta * 8.0, 0.0, 1.0))
	if move_state != Move.DODGE:
		_dodge_tilt = move_toward(_dodge_tilt, 0.0, delta * 24.0)
	# Tremor de câmera
	var shake_rot := Vector3.ZERO
	var shake_pos := Vector3.ZERO
	if _shake_t > 0.0:
		_shake_t -= delta
		var k := clampf(_shake_t / _shake_dur, 0.0, 1.0)
		var amt := _shake_int * k * float(Settings.get_value("shake", 1.0))
		var t := _time * 37.0
		shake_rot = Vector3(sin(t * 1.3) + sin(t * 2.9) * 0.5, sin(t * 1.7 + 1.0) + sin(t * 3.3) * 0.4, sin(t * 2.1 + 2.0)) * amt * 3.5
		shake_pos = Vector3(sin(t * 2.3), sin(t * 1.9 + 0.5), 0.0) * amt * 0.05
	# Câmera de morte: cai para o lado em 2 s
	var death_roll := 0.0
	var death_drop := 0.0
	if move_state == Move.DEAD:
		var dk := clampf(_death_t / 2.0, 0.0, 1.0)
		death_roll = ease(dk, 0.4) * 78.0
		death_drop = ease(dk, 0.5) * (_eye_height - 0.25)
	var knocked_drop := 0.0
	var knocked_roll := 0.0
	if move_state == Move.KNOCKED:
		knocked_drop = (_eye_height - 0.35) * clampf(knocked_t / 0.3, 0.0, 1.0)
		knocked_roll = 25.0 * clampf(knocked_t / 0.3, 0.0, 1.0)
	rig.position = Vector3(bob_x, bob_y - _dodge_lower - death_drop - knocked_drop, 0.0) + shake_pos + cam_extra
	rig.rotation_degrees = Vector3(shake_rot.x + _block_recoil * 3.0, shake_rot.y, _strafe_tilt + _dodge_tilt + shake_rot.z + death_roll + knocked_roll + cam_extra_roll)
	var base_fov := float(Settings.get_value("fov", 90.0))
	camera.fov = lerpf(camera.fov, base_fov + _fov_offset, clampf(delta * 10.0, 0.0, 1.0))
	vm.set_bob(Vector3(bob_x * 0.6, bob_y * 0.7 - _dodge_lower * 0.3, 0.0))
	vm.set_tremble(1.0 if exhausted_t > 0.0 else 0.0)
	# Indicadores de dano somem com o tempo
	for i in range(recent_damage_dirs.size() - 1, -1, -1):
		recent_damage_dirs[i]["t"] = float(recent_damage_dirs[i]["t"]) - delta
		if recent_damage_dirs[i]["t"] <= 0.0:
			recent_damage_dirs.remove_at(i)


func _footstep() -> void:
	var vol := -14.0 if crouching else (-6.0 if running else -9.0)
	Audio.play("footstep_dirt", vol, 0.08)
	if crouching:
		return
	var radius := Balance.num("furtividade.audicao.correr" if running else "furtividade.audicao.andar", 6)
	Events.noise.emit(global_position, radius, self)


func _update_body(delta: float) -> void:
	var swing := sin(_bob_phase * PI) * 0.5 * _bob_amount
	if _leg_l:
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
	var crouch_k := clampf((1.7 - _eye_height) / 0.65, 0.0, 1.0)
	_body_root.position.y = -crouch_k * 0.62
	_body_root.scale.y = 1.0
	_chest_ember.set_instance_shader_parameter("glow_boost", 0.4 + sin(_time * 2.2) * 0.4)


# ---------------------------------------------------------------- eventos
var _last_level_fx := -10.0


func _on_level_up(_lv: int) -> void:
	full_restore()
	# Vários níveis de uma vez (console de depuração): um efeito só.
	if _time - _last_level_fx < 0.5:
		return
	_last_level_fx = _time
	VFX.ember_column(global_position)
	Audio.play("level_up", 0.0, 0.0, "SFX", true)
	bark("BARK_LEVEL_UP")


func bark(key: String) -> void:
	if _bark_cd > 0.0 or not Settings.get_value("barks", true):
		return
	_bark_cd = 8.0
	Events.subtitle.emit("\"%s\"" % tr(key))


func refresh_equipment() -> void:
	var armed := Game.pdata.has_weapon
	vm.set_weapon_visible(armed)
	vm.set_offhand("torch" if torch_on else "shield")
	if armed:
		vm.pose(vm._offhand_idle(), 0.3)


func _on_settings_changed() -> void:
	camera.fov = float(Settings.get_value("fov", 90.0))


## Fator de visibilidade para a percepção dos inimigos (4.5).
func visibility_factor() -> float:
	var f := Balance.num("furtividade.em_pe", 1.0)
	if crouching:
		f = Balance.num("furtividade.agachado", 0.5)
	elif running:
		f = Balance.num("furtividade.correndo", 2.5)
	var w = Game.world
	if torch_on or (w and w.has_method("is_lit") and w.is_lit(global_position)):
		f *= Balance.num("furtividade.iluminado", 2.0)
	if stats().heavy_armor_pieces() >= 3:
		f *= Balance.num("furtividade.armadura_pesada", 1.3)
	if Game.is_night():
		f *= Balance.num("furtividade.noite", 0.7)
	if w and w.has_method("fog_is_dense") and w.fog_is_dense():
		f *= Balance.num("furtividade.neblina_densa", 0.8)
	if w and w.has_method("in_vegetation") and w.in_vegetation(global_position):
		f *= Balance.num("furtividade.vegetacao", 0.4)
	return f
