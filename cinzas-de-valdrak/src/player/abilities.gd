## As 30 habilidades de classe (seções 6.7, 7.7, 8.7, 8A.6, 8B.6, 8C.6 e Apêndice A7), 5 por classe,
## com graus 1–5 (abilities.json: params + graus acumulados + modificadores dos graus 3 e 5), custos,
## recargas (com redução por INT e talentos), cargas, mira no chão (segurar e soltar), carga, canalização
## e as supremas. Também cuida das passivas e talentos ligados às habilidades: Mártir, Intercessão,
## Rei dos Mortos, Sombra dos Mortos, Mácula Domada, esquiva grátis, velocidade ao matar e câmera lenta.
class_name Abilities
extends Node

const KEYS := ["ability_1", "ability_2", "ability_3", "ability_4", "ability_5"]
const BLOCKING := ["charge", "seismic", "whirl", "fireball", "draw", "leap", "twin", "fatal", "dance", "judgment"]
const PACT_MODES := ["heal", "explode", "barrier"]

## Isca do Passo de Sombra (Grau 3): atrai inimigos por alguns segundos.
class Decoy:
	extends CharacterBody3D
	var faction := "player"
	var radius := 0.4
	var t := 2.0
	var family := "human"

	func is_alive() -> bool:
		return t > 0.0

	func is_boss() -> bool:
		return false

	func is_heavy() -> bool:
		return false

	func max_hp() -> float:
		return 1.0

	func aim_point() -> Vector3:
		return global_position + Vector3(0, 1.1, 0)

	func take_hit(_h: Dictionary) -> float:
		FX.burst(global_position + Vector3(0, 1, 0), "shadow", 4, 0.06, 1.5)
		return 0.0

	func _physics_process(delta: float) -> void:
		t -= delta
		if t <= 0.0:
			FX.burst(global_position + Vector3(0, 1, 0), "shadow", 14, 0.1, 2.0)
			queue_free()


var pl: Player
var cls := ""
var slots: Array = []                # ids das 5 habilidades, na ordem dos espaços
var cd := {}                         # id -> recarga restante (s)
var cd_max := {}                     # id -> recarga total da última ativação
var charges := {}                    # id -> cargas disponíveis
var act: Dictionary = {}             # ação em andamento
var aim_id := ""                     # habilidade de área sendo mirada (segurando a tecla)
var aim_pos := Vector3.ZERO
var aim_ok := true
var aim_marker: MeshInstance3D
var _msg_t := 0.0
# Guerreiro
var fury_t := 0.0
var fury_ext := 0.0
# Mago
var fire_reset_t := 0.0
# Arqueiro
var falcon_t := 0.0
var falcon_ext := 0.0
var falcon_marks := {}               # instance_id -> [alvo, flechas cravadas]
var traps: Array = []
var slowmo_t := 0.0
var slowmo_v := 1.0
# Ladino
var smoke_area: AreaEffect = null
var dance_kills := 0
# Clérigo
var shield_src := ""
var shield_fx: AreaEffect = null
var sanctuary_t := 0.0
# Necromante
var pact_mode := 0
var army: Array = []
var army_ext := 0.0
var plague_areas: Array = []
# passivas e talentos
var martyr_cd := 0.0
var intercession_cd := 0.0
var king_cd := 0.0
var tamed_acc := 0.0
var free_dodge_t := 0.0
var pad_sel := 0                     # habilidade escolhida no controle (LB troca, RB usa)


func _ready() -> void:
	pl = get_parent() as Player
	cls = str(Game.state["player"]["class_id"])
	var mine: Array = []
	for aid in DB.abilities.keys():
		var a: Dictionary = DB.abilities[aid]
		if str(a.get("class", "")) == cls:
			mine.append(a)
	mine.sort_custom(func(x, y): return int(x.get("slot", 0)) < int(y.get("slot", 0)))
	for a in mine:
		slots.append(str(a["id"]))
		cd[str(a["id"])] = 0.0
		charges[str(a["id"])] = 1
	aim_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.04
	cm.radial_segments = 24
	aim_marker.mesh = cm
	aim_marker.material_override = Shaders.glow_mat(Color("#F2D27A"), 2.0).duplicate()
	aim_marker.top_level = true
	aim_marker.visible = false
	add_child(aim_marker)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.player_damaged.connect(_on_player_damaged)


# =============================================================== dados
## Parâmetros da habilidade no grau atual: params + graus 1..grau (os valores mais altos substituem)
## e a lista de modificadores já liberados.
func data(aid: String) -> Dictionary:
	var a: Dictionary = DB.abilities.get(aid, {})
	var r := Game.ability_rank(aid)
	var d: Dictionary = (a.get("params", {}) as Dictionary).duplicate(true)
	d["cooldown"] = float(a.get("cooldown", 0.0))
	var mods: Array = []
	var ranks: Array = a.get("ranks", [])
	for i in range(min(max(r, 1), ranks.size())):
		var rk: Dictionary = ranks[i]
		for k in rk.keys():
			if k == "mod":
				mods.append(str(rk[k]))
			else:
				d[k] = rk[k]
	d["mods"] = mods
	d["rank"] = r
	d["id"] = aid
	return d


func _mod(d: Dictionary, m: String) -> bool:
	return (d.get("mods", []) as Array).has(m)


func f(d: Dictionary, k: String, fallback: float = 0.0) -> float:
	return float(d.get(k, fallback))


func cooldown_of(aid: String, d: Dictionary) -> float:
	var c := f(d, "cooldown")
	match aid:
		"mage_frost_nova":
			c += Game.m("frost_nova_cd")
		"archer_jaw_trap":
			c += Game.m("jaw_trap_cd")
		"rogue_shadow_stride":
			c += Game.m("shadow_stride_cd")
		"cleric_sacred_hammer":
			c += Game.m("sacred_hammer_cd")
	c *= 1.0 - float(Game.stats.get("cdr", 0.0))
	return max(c, 0.0)


func max_charges(d: Dictionary) -> int:
	return int(d.get("charges", 1))


func is_ready(aid: String) -> bool:
	return int(charges.get(aid, 1)) > 0 and (float(cd.get(aid, 0.0)) <= 0.0 or max_charges(data(aid)) > 1)


## Informação para o HUD: uma entrada por espaço.
func hud_info() -> Array:
	var out: Array = []
	for i in range(slots.size()):
		var aid: String = slots[i]
		var a: Dictionary = DB.abilities.get(aid, {})
		var d := data(aid)
		out.append({
			"id": aid, "key": str(a.get("key", "")), "name": T.field("ability", a, "name"), "rank": Game.ability_rank(aid),
			"cd": float(cd.get(aid, 0.0)), "cd_max": float(cd_max.get(aid, 1.0)), "charges": int(charges.get(aid, 1)),
			"max_charges": max_charges(d), "active": str(act.get("id", "")) == aid or aim_id == aid,
			"ultimate": bool(a.get("ultimate", false)), "cost_ok": _cost_error(aid, a, d) == "",
		})
	return out


func pact_mode_name() -> String:
	return T.t("ability.pact_mode." + str(PACT_MODES[pact_mode]))


# =============================================================== laço
func _physics_process(delta: float) -> void:
	_tick(delta)
	if pl == null or not Game.playing:
		return
	if pl.dead:
		if not act.is_empty():
			_end_act(false)
		_cancel_aim()
		return
	if not act.is_empty():
		_update_act(delta)
	if aim_id != "":
		_update_aim()
	_read_input()


func _tick(delta: float) -> void:
	_msg_t -= delta
	for aid in cd.keys():
		if float(cd[aid]) > 0.0:
			cd[aid] = float(cd[aid]) - delta
			if float(cd[aid]) <= 0.0:
				cd[aid] = 0.0
				var mc := max_charges(data(aid))
				if int(charges.get(aid, 1)) < mc:
					charges[aid] = int(charges.get(aid, 0)) + 1
					if int(charges[aid]) < mc:
						cd[aid] = cooldown_of(aid, data(aid))
						cd_max[aid] = cd[aid]
	if fury_t > 0.0:
		fury_t -= delta
		if fury_t <= 0.0:
			_end_fury()
	if falcon_t > 0.0:
		falcon_t -= delta
		if falcon_t <= 0.0:
			_end_falcon()
	if slowmo_t > 0.0:
		slowmo_t -= delta
	Hits.world_time = 1.0
	if falcon_t > 0.0:
		Hits.world_time = f(data("archer_falcon_eye"), "world_speed", 0.3)
	elif slowmo_t > 0.0:
		Hits.world_time = slowmo_v
	fire_reset_t = max(0.0, fire_reset_t - delta)
	martyr_cd = max(0.0, martyr_cd - delta)
	intercession_cd = max(0.0, intercession_cd - delta)
	king_cd = max(0.0, king_cd - delta)
	free_dodge_t = max(0.0, free_dodge_t - delta)
	if sanctuary_t > 0.0:
		sanctuary_t -= delta
		pl.statuses.cleanse(["poison", "burn"])
	if shield_fx and is_instance_valid(shield_fx) and (pl.absorb <= 0.0 or pl.absorb_t <= 0.0):
		shield_fx.end()
		shield_fx = null
	# Mácula Domada (Necromante): +1 a cada 10 s com servos ativos, até o limite
	if cls == "necromancer" and pl and not pl.dead:
		var alive := 0
		for m in pl.minions:
			if is_instance_valid(m) and m.is_alive():
				alive += 1
		if alive > 0:
			tamed_acc += delta
			var tm: Dictionary = pl.res._passive("tamed_macula") if pl.res else {}
			if tamed_acc >= 10.0:
				tamed_acc = 0.0
				var cap: float = max(float(tm.get("cap", 30)), Game.m("tamed_macula_cap"))
				if pl.macula() < cap:
					pl.add_macula(min(float(tm.get("per_10s", 1)), cap - pl.macula()), true)
		else:
			tamed_acc = 0.0
	for i in range(traps.size() - 1, -1, -1):
		if not is_instance_valid(traps[i]) or (traps[i] as AreaEffect).ended:
			traps.remove_at(i)
	for i in range(plague_areas.size() - 1, -1, -1):
		if not is_instance_valid(plague_areas[i]) or (plague_areas[i] as AreaEffect).ended:
			plague_areas.remove_at(i)
	for i in range(army.size() - 1, -1, -1):
		if not is_instance_valid(army[i]) or not army[i].is_alive():
			army.remove_at(i)


func _can_input() -> bool:
	if not pl.input_enabled or pl.noclip or pl.mantle_t >= 0.0 or pl.using_item != "":
		return false
	if pl.statuses.incapacitated() or pl.stagger_t > 0.0:
		return false
	return true


func _read_input() -> void:
	for i in range(min(slots.size(), KEYS.size())):
		var key: String = KEYS[i]
		var aid: String = slots[i]
		if Input.is_action_just_pressed(key):
			if _can_input():
				_press(aid)
		elif Input.is_action_just_released(key):
			_release(aid)
	if slots.is_empty():
		return
	# controle: LB escolhe a habilidade, RB usa (segurar para mirar ou canalizar)
	if Input.is_action_just_pressed("ability_wheel"):
		pad_sel = (pad_sel + 1) % slots.size()
		var a: Dictionary = DB.abilities.get(slots[pad_sel], {})
		Events.notify.emit(T.field("ability", a, "name"), "info")
		Audio.ui("ui_move")
	if Input.is_action_just_pressed("ability_use"):
		if _can_input():
			_press(slots[pad_sel])
	elif Input.is_action_just_released("ability_use"):
		_release(slots[pad_sel])


## A tecla da habilidade (ou o RB do controle, se ela estiver escolhida) continua pressionada?
func _held(aid: String) -> bool:
	var i := slots.find(aid)
	if i < 0:
		return false
	if i < KEYS.size() and Input.is_action_pressed(KEYS[i]):
		return true
	return i == pad_sel and Input.is_action_pressed("ability_use")


func _say(key: String, args: Array = []) -> void:
	if _msg_t > 0.0:
		return
	_msg_t = 0.8
	Events.notify.emit(T.t(key, args), "bad")
	Audio.ui("ui_error")


# =============================================================== custos
## Retorna "" se pode pagar, senão a chave da mensagem de erro.
func _cost_error(aid: String, a: Dictionary, d: Dictionary) -> String:
	if Game.ability_rank(aid) <= 0:
		return "ability.locked"
	if pl.god:
		return ""
	var c: Dictionary = a.get("cost", {})
	if c.has("stamina") and pl.stamina < float(c["stamina"]) * 0.5:
		return "combat.no_stamina"
	if c.has("stamina_per_s") and pl.stamina < 5.0:
		return "combat.no_stamina"
	if c.has("mana") and pl.combat.free_spell_t <= 0.0 and not pl.can_pay_mana(float(c["mana"])):
		return "combat.no_mana"
	if c.has("hp_current_pct") and pl.hp < pl.max_hp() * f(d, "min_hp_pct", 0.15):
		return "ability.low_hp"
	if c.has("resource") and aid != "necro_raise_servant":
		var need := float(c["resource"])
		if c.get("requires_full", false):
			need = pl.res.max_v
		if pl.res.value + 0.01 < need:
			return "ability.no_resource"
	if c.has("combo_min") and pl.res.value + 0.01 < float(c["combo_min"]):
		return "ability.no_combo"
	if c.has("combo") and pl.res.value + 0.01 < float(c["combo"]):
		return "ability.no_combo"
	if c.has("arrows") and falcon_t <= 0.0:
		if pl.combat.ammo == "" or Game.inv.count(pl.combat.ammo) < int(c["arrows"]):
			return "combat.no_arrows"
	if c.has("minions"):
		var n := 0
		for m in pl.minions:
			if is_instance_valid(m) and m.is_alive():
				n += 1
		if n < int(c["minions"]):
			return "ability.no_minions"
	if str(a.get("needs", "")) == "bow" and pl.combat.style != "bow":
		return "ability.needs_bow"
	return ""


## Desconta os custos (exceto os que a própria habilidade trata).
func _pay(aid: String, a: Dictionary, d: Dictionary, skip: Array = []) -> bool:
	if pl.god:
		return true
	var c: Dictionary = a.get("cost", {})
	if c.has("mana") and not "mana" in skip:
		var mc := float(c["mana"])
		if aid == "mage_fireball" and d.get("_charged", false):
			mc = float(c.get("mana_charged", mc))
		if pl.combat.free_spell_t > 0.0 and cls == "mage":
			pl.combat.free_spell_t = 0.0
		elif not pl.use_mana(mc):
			return false
	if c.has("stamina") and not "stamina" in skip:
		pl.stamina = max(0.0, pl.stamina - float(c["stamina"]))
		pl.stamina_wait = 0.6
	if c.has("hp_current_pct"):
		pl.hp = max(1.0, pl.hp - pl.hp * float(c["hp_current_pct"]))
	if c.has("resource") and not "resource" in skip:
		if c.get("requires_full", false):
			pl.res.value = 0.0
		else:
			pl.res.spend(float(c["resource"]))
	if c.has("combo") and not "combo" in skip:
		pl.res.spend(float(c["combo"]))
	if c.has("arrows") and falcon_t <= 0.0 and not "arrows" in skip:
		Game.inv.remove(pl.combat.ammo, int(c["arrows"]))
	return true


func _start_cd(aid: String, d: Dictionary) -> void:
	var c := cooldown_of(aid, d)
	if aid == "mage_fireball" and fire_reset_t > 0.0:
		c = 0.0
	if c <= 0.0:
		return
	var mc := max_charges(d)
	if mc > 1:
		charges[aid] = max(0, int(charges.get(aid, mc)) - 1)
		if float(cd.get(aid, 0.0)) <= 0.0:
			cd[aid] = c
			cd_max[aid] = c
	else:
		cd[aid] = c
		cd_max[aid] = c
		charges[aid] = 0
	if int(charges.get(aid, 0)) <= 0 or mc <= 1:
		charges[aid] = 0 if mc <= 1 else charges[aid]


## Dá todas as cargas de volta (Grau 5 do Tiro Perfurante, Dança das Lâminas...).
func reset_cd(aid: String) -> void:
	cd[aid] = 0.0
	charges[aid] = max_charges(data(aid))


func _in_safe() -> bool:
	return Game.world != null and is_instance_valid(Game.world) and Game.world.has_method("in_safe_zone") and Game.world.in_safe_zone(pl.global_position)


# =============================================================== entrada das habilidades
func _press(aid: String) -> void:
	if not act.is_empty():
		return
	if aim_id != "" and aim_id != aid:
		_cancel_aim()
	var a: Dictionary = DB.abilities.get(aid, {})
	var d := data(aid)
	var err := _cost_error(aid, a, d)
	if err != "":
		_say(err)
		return
	var ready := int(charges.get(aid, 1)) > 0 if max_charges(d) > 1 else float(cd.get(aid, 0.0)) <= 0.0
	if aid == "mage_fireball" and fire_reset_t > 0.0:
		ready = true
	if not ready:
		_say("ability.cooldown", [ceil(float(cd.get(aid, 0.0)))])
		return
	if a.get("ultimate", false) and aid in ["warrior_blood_fury", "cleric_white_flame_judgment", "necro_army_of_dead"] and _in_safe():
		_say("ability.not_here")
		return
	if a.get("targeted", false):
		aim_id = aid
		aim_marker.visible = true
		var r := f(d, "radius", 4.0)
		aim_marker.scale = Vector3(r, 1, r)
		_update_aim()
		return
	match aid:
		"mage_fireball":
			act = {"kind": "fireball", "id": aid, "t": 0.0, "d": d}
			pl.vm.play_cast("charge", false)
			Audio.play("fire_cast", pl.global_position, -10.0, 0.8)
			return
		"warrior_steel_whirlwind":
			_start_whirl(aid, d)
			return
		"archer_piercing_shot":
			act = {"kind": "draw", "id": aid, "t": 0.0, "d": d}
			Audio.play("bow_draw", pl.global_position, -4.0)
			if falcon_t > 0.0:
				act["t"] = 99.0
			return
	_try_cast(aid, a, d)


func _release(aid: String) -> void:
	if aim_id == aid:
		var d := data(aid)
		var pos := aim_pos
		var ok := aim_ok
		_cancel_aim()
		if not ok:
			_say("ability.blocked_ceiling")
			return
		var a: Dictionary = DB.abilities.get(aid, {})
		d["_pos"] = pos
		_try_cast(aid, a, d)
		return
	if str(act.get("id", "")) == aid:
		match str(act.get("kind", "")):
			"fireball":
				_release_fireball()
			"whirl":
				_end_act(true)


func _try_cast(aid: String, a: Dictionary, d: Dictionary) -> bool:
	var ok := false
	match aid:
		"warrior_brutal_charge":
			ok = _cast_brutal_charge(d)
		"warrior_war_cry":
			ok = _cast_war_cry(d)
		"warrior_seismic_slam":
			ok = _cast_seismic(d)
		"warrior_blood_fury":
			ok = _cast_blood_fury(d)
		"mage_frost_nova":
			ok = _cast_frost_nova(d)
		"mage_chain_lightning":
			ok = _cast_chain_lightning(d)
		"mage_shadow_step":
			ok = _cast_shadow_step(d)
		"mage_void_rift":
			ok = _cast_void_rift(d)
		"archer_arrow_rain":
			ok = _cast_arrow_rain(d)
		"archer_jaw_trap":
			ok = _cast_jaw_trap(d)
		"archer_back_leap":
			ok = _cast_back_leap(d)
		"archer_falcon_eye":
			ok = _cast_falcon_eye(d)
		"rogue_twin_blade":
			ok = _cast_twin_blade(d)
		"rogue_smoke_screen":
			ok = _cast_smoke_screen(d)
		"rogue_fatal_cut":
			ok = _cast_fatal_cut(d)
		"rogue_shadow_stride":
			ok = _cast_shadow_stride(d)
		"rogue_blade_dance":
			ok = _cast_blade_dance(d)
		"cleric_sacred_hammer":
			ok = _cast_sacred_hammer(d)
		"cleric_ember_blessing":
			ok = _cast_ember_blessing(d)
		"cleric_pillar_of_light":
			ok = _cast_pillar(d)
		"cleric_faith_shield":
			ok = _cast_faith_shield(d)
		"cleric_white_flame_judgment":
			ok = _cast_judgment(d)
		"necro_bone_spear":
			ok = _cast_bone_spear(d)
		"necro_raise_servant":
			ok = _cast_raise_servant(d)
		"necro_plague_cloud":
			ok = _cast_plague(d)
		"necro_macabre_pact":
			ok = _cast_pact(d)
		"necro_army_of_dead":
			ok = _cast_army(d)
	if not ok:
		return false
	var skip: Array = d.get("_skip", [])
	_pay(aid, a, d, skip)
	if not bool(a.get("channel", false)):
		_start_cd(aid, d)
	_after_cast(aid, a)
	return true


func _after_cast(aid: String, a: Dictionary) -> void:
	Events.ability_used.emit(aid)
	pl.combat.recent_attack_t = 0.0
	pl.noise_t = 0.6
	pl.noise_r = max(pl.noise_r, 12.0)
	if a.get("ultimate", false):
		Audio.stinger("ultimate")
	if Game.state["stats"].has("abilities_used"):
		Game.state["stats"]["abilities_used"] = int(Game.state["stats"]["abilities_used"]) + 1


# =============================================================== mira no chão
func _update_aim() -> void:
	var d := data(aim_id)
	var rng := f(d, "range", f(d, "throw_range", 25.0))
	aim_pos = aim_ground(rng)
	aim_ok = true
	if aim_id == "archer_arrow_rain":
		var up := PhysicsRayQueryParameters3D.create(aim_pos + Vector3(0, 0.5, 0), aim_pos + Vector3(0, f(d, "min_ceiling", 6.0) + 0.5, 0), 1)
		aim_ok = pl.get_world_3d().direct_space_state.intersect_ray(up).is_empty()
	aim_marker.global_position = aim_pos + Vector3(0, 0.06, 0)
	var r := f(d, "radius", 4.0)
	aim_marker.scale = Vector3(r, 1, r)
	(aim_marker.material_override as ShaderMaterial).set_shader_parameter("color", Color("#F2D27A") if aim_ok else Color("#D03020"))


func _cancel_aim() -> void:
	aim_id = ""
	if aim_marker:
		aim_marker.visible = false


## Ponto do chão na mira, limitado ao alcance.
func aim_ground(max_d: float) -> Vector3:
	var from := pl.eye()
	var dir := pl.look_dir()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_d, 1 | 4)
	q.exclude = [pl.get_rid()]
	var r := pl.get_world_3d().direct_space_state.intersect_ray(q)
	var p: Vector3 = from + dir * max_d
	if not r.is_empty():
		p = r["position"]
	var flat := Vector3(p.x - pl.global_position.x, 0, p.z - pl.global_position.z)
	if flat.length() > max_d:
		flat = flat.normalized() * max_d
		p = pl.global_position + flat
	var g := Hits.ground_at(p)
	if r.is_empty() or absf(g.y - p.y) < 2.5:
		return g
	return p


## Inimigo mais próximo do centro da mira (respeita a trava de alvo).
func aim_target(max_d: float, cone_deg: float = 14.0) -> Node3D:
	if pl.lock_target and is_instance_valid(pl.lock_target) and pl.lock_target.has_method("is_alive") and pl.lock_target.is_alive():
		if pl.lock_target.global_position.distance_to(pl.global_position) <= max_d + 1.0:
			return pl.lock_target
	var best: Node3D = null
	var best_s := 1e9
	var eye := pl.eye()
	var look := pl.look_dir()
	for e in Hits.hostiles_of("player"):
		if e.get("hidden") == true:
			continue
		var ap: Vector3 = e.aim_point() if e.has_method("aim_point") else e.global_position + Vector3(0, 1, 0)
		var to := ap - eye
		var dist := to.length()
		var rr: float = float(e.get("radius")) if e.get("radius") != null else 0.5
		if dist > max_d + rr:
			continue
		var ang := rad_to_deg(look.angle_to(to))
		if ang > cone_deg * 0.5 + rad_to_deg(atan2(rr + 0.3, max(dist, 0.5))):
			continue
		if not Hits.los(eye, ap, [pl.get_rid()]):
			continue
		var s := ang * 2.0 + dist * 0.15
		if s < best_s:
			best_s = s
			best = e
	return best


func _ph(pwr: String, pct: float, typ: String, extra: Dictionary) -> Dictionary:
	return Hits.player_hit(pwr, pct, typ, extra)


func _deliver(t: Object, h: Dictionary, from: Vector3) -> float:
	var hh := h.duplicate(true)
	if t is Node3D:
		var tn := t as Node3D
		hh["pos"] = tn.aim_point() if tn.has_method("aim_point") else tn.global_position + Vector3(0, 1, 0)
		var dv := tn.global_position - from
		dv.y = 0
		hh["dir"] = dv.normalized() if dv.length() > 0.01 else pl.forward_flat()
	return Hits.deliver(t, hh)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Ponto de chegada sem atravessar paredes (teleportes e saltos).
func _clear_point(from: Vector3, dir: Vector3, dist: float) -> Vector3:
	var a := from + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(a, a + dir * dist, 1)
	q.exclude = [pl.get_rid()]
	var r := pl.get_world_3d().direct_space_state.intersect_ray(q)
	var p := from + dir * dist
	if not r.is_empty():
		p = from + dir * max(0.0, from.distance_to(r["position"] - Vector3(0, 1.0, 0)) - 0.6)
	var g := Hits.ground_at(p)
	if p.y < g.y + 0.05 or absf(p.y - g.y) < 1.2:
		p.y = g.y + 0.05
	return p


func _face_towards(p: Vector3) -> void:
	var to := p - pl.global_position
	to.y = 0
	if to.length() > 0.05:
		pl.rotation.y = atan2(-to.x, -to.z)


func _slowmo(v: float, t: float) -> void:
	slowmo_v = v
	slowmo_t = max(slowmo_t, t)


# =============================================================== ações em andamento
func _update_act(delta: float) -> void:
	act["t"] = float(act.get("t", 0.0)) + delta
	var d: Dictionary = act.get("d", {})
	match str(act.get("kind", "")):
		"fireball":
			var k: float = clamp(float(act["t"]) * (1.0 + Game.m("fireball_charge_speed")) / f(d, "charge_s", 1.0), 0.0, 1.0)
			pl.vm.set_charge(k)
			if not _held(str(act["id"])):
				_release_fireball()
		"draw":
			var full := f(d, "charge_s", 0.6)
			pl.vm.set_draw(clamp(float(act["t"]) / full, 0.0, 1.0))
			if float(act["t"]) >= full:
				_fire_piercing(d)
				_end_act(false)
		"whirl":
			_update_whirl(delta, d)
		"seismic":
			act["top"] = max(float(act.get("top", pl.global_position.y)), pl.global_position.y)
			if (float(act["t"]) > 0.15 and pl.is_on_floor()) or float(act["t"]) > 2.5 or pl.swimming:
				var fall: float = float(act.get("top", pl.global_position.y)) - pl.global_position.y
				_seismic_slam(d, fall)
				_end_act(false)
		"twin":
			_update_twin(d)
		"dance":
			_update_dance(d)
		"judgment":
			if float(act["t"]) >= float(act.get("ch", 3.0)):
				_judgment_blast(d)
				_end_act(false)
			elif int(act["t"] * 10.0) % 3 == 0:
				FX.burst(pl.global_position + Vector3(randf_range(-1, 1), randf_range(0.2, 2.4), randf_range(-1, 1)), "light", 3, 0.08, 1.5)
		"charge", "leap", "fatal":
			if float(act["t"]) > float(act.get("max_t", 1.0)) + 0.3:
				_end_act(false)


func _end_act(start_cd: bool) -> void:
	var kind := str(act.get("kind", ""))
	var aid := str(act.get("id", ""))
	if kind == "twin" or kind == "dance":
		pl.collision_mask = 1 | 4
	if kind == "whirl":
		pl.vm.play_ability("whirl_end")
	if kind in ["fireball", "draw"]:
		pl.vm.set_charge(0.0)
		pl.vm.set_draw(0.0)
	var d: Dictionary = act.get("d", {})
	act = {}
	if start_cd and aid != "":
		_start_cd(aid, d)


## Movimento controlado por habilidade. Retorna true se a habilidade definiu a velocidade.
func move_override(delta: float) -> bool:
	if act.is_empty():
		return false
	match str(act.get("kind", "")):
		"charge":
			return _move_charge(delta)
		"leap", "fatal":
			var dir: Vector3 = act["dir"]
			var spd := float(act["speed"])
			pl.velocity.x = dir.x * spd
			pl.velocity.z = dir.z * spd
			pl.velocity.y -= Player.GRAVITY * delta
			if float(act["t"]) >= float(act.get("max_t", 0.35)):
				var kd := str(act["kind"])
				_end_act(false)
				if kd == "fatal":
					pl.velocity.x *= 0.2
					pl.velocity.z *= 0.2
			return true
		"twin":
			if float(act["t"]) < float(act.get("dash_t", 0.15)):
				var dir2: Vector3 = act["dir"]
				pl.velocity = Vector3(dir2.x * float(act["speed"]), 0.0 if not pl.is_on_floor() else pl.velocity.y, dir2.z * float(act["speed"]))
			else:
				pl.velocity.x = move_toward(pl.velocity.x, 0.0, 40.0 * delta)
				pl.velocity.z = move_toward(pl.velocity.z, 0.0, 40.0 * delta)
				pl.velocity.y -= Player.GRAVITY * delta
			return true
		"dance", "judgment":
			pl.velocity = Vector3(0, min(pl.velocity.y, 0.0) - Player.GRAVITY * delta, 0)
			return true
	return false


func move_mult() -> float:
	var m := 1.0
	match str(act.get("kind", "")):
		"whirl":
			m *= f(act.get("d", {}), "move_mult", 0.6)
		"fireball":
			m *= 0.7
		"draw":
			m *= 0.6
	if falcon_t > 0.0:
		m *= f(data("archer_falcon_eye"), "player_speed", 0.7) / max(Hits.world_time, 0.3) * 0.3 + 0.7 * 0.0
	return m


func blocks_dodge() -> bool:
	return str(act.get("kind", "")) in ["dance", "judgment", "charge", "leap", "fatal", "twin", "seismic"]


func blocks_basic() -> bool:
	return aim_id != "" or (not act.is_empty() and str(act.get("kind", "")) in BLOCKING)


func fov_offset() -> float:
	if str(act.get("kind", "")) == "charge":
		return f(act.get("d", {}), "fov_boost", 10.0)
	if falcon_t > 0.0:
		return -6.0
	return 0.0


func slowmo_active() -> bool:
	return false


func slowmo_scale() -> float:
	return 1.0


# =============================================================== GUERREIRO
func _cast_brutal_charge(d: Dictionary) -> bool:
	var dist := f(d, "distance", 8.0) + Game.m("charge_range")
	var dur := f(d, "duration", 0.5)
	act = {"kind": "charge", "id": d["id"], "d": d, "dir": pl.forward_flat(), "left": dist, "speed": dist / dur, "t": 0.0, "max_t": dur + 0.1, "hit": [], "pierced": 0}
	pl.vm.play_ability("charge")
	pl.combat._cancel_all()
	Audio.play("swing_heavy", pl.global_position, -2.0, 0.7)
	return true


func _move_charge(delta: float) -> bool:
	var d: Dictionary = act["d"]
	var dir: Vector3 = act["dir"]
	var spd := float(act["speed"])
	pl.velocity = Vector3(dir.x * spd, min(pl.velocity.y, 0.0) if pl.is_on_floor() else 0.0, dir.z * spd)
	if int(float(act["t"]) * 30.0) % 3 == 0:
		FX.burst(pl.global_position + Vector3(0, 0.2, 0), "dust", 3, 0.1, 1.5)
	var hit: Array = act["hit"]
	for e in Hits.actors_in(pl.global_position + dir * 0.9, 0.9, "player"):
		if e in hit:
			continue
		hit.append(e)
		var goblin: bool = str(e.get("family")) == "goblin" and not e.is_heavy()
		var piercing: bool = _mod(d, "pierce_goblins") and goblin and int(act["pierced"]) < int(f(d, "pierce", 3))
		_charge_hit(e, d, dir)
		if piercing:
			act["pierced"] = int(act["pierced"]) + 1
			continue
		pl.velocity = Vector3.ZERO
		_end_act(false)
		return true
	act["left"] = float(act["left"]) - spd * delta
	if float(act["left"]) <= 0.0 or float(act["t"]) >= float(act["max_t"]) or (float(act["t"]) > 0.08 and pl.is_on_wall()):
		_end_act(false)
	return true


func _charge_hit(e: Node3D, d: Dictionary, dir: Vector3) -> void:
	var stun := f(d, "stun_s", 1.0)
	var ap: Vector3 = e.global_position + Vector3(0, 1.0, 0)
	if not Hits.los(ap, ap + dir * 2.0, [e.get_rid()] if e is CollisionObject3D else []):
		stun *= f(d, "wall_stun_mult", 2.0)
	var h := _ph("pf", f(d, "dmg_pct", 140), "impact", {"kind": "melee", "posture": 30.0 * (1.0 + Game.m("charge_posture_pct")), "stun": stun, "knockback": f(d, "knockback", 3.0), "ability": "brutal_charge"})
	_deliver(e, h, pl.global_position)
	if _mod(d, "stamina_refund_ogre_push"):
		pl.stamina = min(pl.max_stamina(), pl.stamina + f(d, "stamina_refund", 20))
		if e.has_method("is_heavy") and e.is_heavy() and e.has_method("push"):
			e.push(dir * f(d, "ogre_push", 1.0) * 4.0)
	if pl.res:
		pl.res.gain("hit")
	pl.shake(0.25, 0.25)
	pl.hitstop(0.06)
	FX.burst(ap, "dust", 14, 0.12, 4.0)
	Audio.play("hit_stone", ap, 0.0, 0.8)


func _cast_war_cry(d: Dictionary) -> bool:
	var r := f(d, "radius", 8.0) + Game.m("warcry_radius")
	if pl.res:
		pl.res.add(f(d, "fury", 30))
	var st := {"phys_dmg_pct": f(d, "dmg_buff", 0.15), "posture_pct": f(d, "posture_pct", 0.2)}
	if _mod(d, "damage_reduction"):
		st["dmg_taken_pct"] = -f(d, "dr", 0.1)
	pl.add_buff("war_cry", st, f(d, "duration", 8))
	if _mod(d, "heal_wider_fear"):
		pl.heal(pl.max_hp() * f(d, "heal_pct", 0.1))
	var fear_hp := f(d, "fear_hp_pct", 0.5)
	for e in Hits.actors_in(pl.global_position, r, "player"):
		if str(e.get("family")) == "goblin" and not e.is_boss() and float(e.hp) < e.max_hp() * fear_hp:
			e.fear(f(d, "fear_s", 3), pl)
		elif e.has_method("taunt"):
			e.taunt(pl, f(d, "taunt_s", 4))
	FX.ring(pl.global_position, r, Color("#B8242A"), 0.5)
	FX.burst(pl.aim_point(), "blood", 10, 0.08, 3.0)
	FX.flash_light(pl.aim_point(), Color("#B8242A"), r, 0.3)
	Audio.play("boss_roar", pl.global_position, -6.0, 1.35)
	pl.shake(0.15, 0.3)
	pl.vm.play_ability("roar")
	pl.noise_event(pl.global_position, 30.0)
	return true


func _cast_seismic(d: Dictionary) -> bool:
	if pl.swimming:
		_say("ability.not_here")
		return false
	act = {"kind": "seismic", "id": d["id"], "d": d, "t": 0.0, "top": pl.global_position.y}
	if pl.is_on_floor():
		pl.velocity.y = sqrt(2.0 * Player.GRAVITY * f(d, "jump_height", 1.5))
	else:
		pl.velocity.y = min(pl.velocity.y, -16.0)
		act["top"] = pl.fall_top
	pl.invuln_t = max(pl.invuln_t, f(d, "invuln_s", 0.2))
	pl.vm.play_ability("slam_up")
	Audio.play("swing_heavy", pl.global_position, -2.0, 0.6)
	return true


## Chamado ao aterrissar de uma queda: o Golpe Sísmico de Grau 5 anula o dano de queda.
func seismic_armed(fall: float) -> bool:
	if str(act.get("kind", "")) == "seismic":
		act["top"] = max(float(act.get("top", 0.0)), pl.global_position.y + fall)
		return _mod(act["d"], "fall_double")
	return false


func _seismic_slam(d: Dictionary, fall: float) -> void:
	var pos := pl.global_position
	var r := f(d, "radius", 5.0)
	var pct := f(d, "dmg_pct", 180)
	if _mod(d, "fall_double") and fall >= f(d, "fall_m", 3.0):
		pct *= 2.0
		Events.notify.emit(T.t("ability.seismic_double"), "good")
	var kd := f(d, "knockdown_s", 1.5) + Game.m("seismic_knockdown_s")
	var h := _ph("pf", pct, "impact", {"kind": "aoe", "posture_abs": f(d, "posture_damage", 40), "knockdown": kd, "ability": "seismic_slam"})
	for e in Hits.actors_in(pos, r, "player"):
		_deliver(e, h, pos)
	Hits.hit_breakables(pos, r, h)
	if _mod(d, "cracks_slow"):
		AreaEffect.create("cracks", pos, {"faction": "player", "radius": r, "duration": f(d, "slow_s", 3), "slow": f(d, "slow", 0.3)})
	FX.ring(pos, r, Color("#8A7A60"), 0.45)
	FX.burst(pos + Vector3(0, 0.3, 0), "stone", 30, 0.14, 7.0)
	FX.burst(pos + Vector3(0, 0.2, 0), "dust", 26, 0.16, 5.0)
	Audio.play("rock_fall", pos, 2.0, 0.8)
	Audio.play("explosion", pos, -6.0, 0.6)
	pl.shake(0.45, 0.4)
	pl.hitstop(0.05)
	pl.vm.play_ability("slam")
	pl.noise_event(pos, 30.0)
	if pl.res:
		pl.res.gain("heavy_hit")


func _start_whirl(aid: String, d: Dictionary) -> void:
	var a: Dictionary = DB.abilities.get(aid, {})
	_pay(aid, a, d)
	act = {"kind": "whirl", "id": aid, "d": d, "t": 0.0, "tick": 0.0}
	pl.vm.play_ability("whirl")
	Events.ability_used.emit(aid)
	Audio.play("swing_heavy", pl.global_position, -2.0)


func _update_whirl(delta: float, d: Dictionary) -> void:
	var aid := str(act["id"])
	var free := Game.m("whirlwind_free_in_fury") > 0.0 and fury_t > 0.0
	if not free and not pl.god:
		pl.stamina -= float(DB.abilities.get(aid, {}).get("cost", {}).get("stamina_per_s", 15)) * delta
		pl.stamina_wait = 0.4
		if pl.stamina <= 0.0:
			pl.stamina = 0.0
			pl.exhausted_t = DB.cfgf("stamina.exhausted_s", 1.5)
			Events.notify.emit(T.t("combat.exhausted"), "bad")
			_end_act(true)
			return
	var two := not pl.combat.main_it.is_empty() and ItemGen.is_two_handed(pl.combat.main_it)
	var r := f(d, "radius", 3.0) + (f(d, "two_handed_radius", 1.0) if two else 0.0)
	var hps: float = max(1.0, f(d, "hits_per_s", 4.0) + (f(d, "two_handed_hits", -1.0) if two else 0.0))
	act["tick"] = float(act["tick"]) - delta
	if float(act["tick"]) <= 0.0:
		act["tick"] = 1.0 / hps
		var pos := pl.global_position
		var hits := 0
		for e in Hits.actors_in(pos, r, "player"):
			var h := _ph("pf", f(d, "dmg_pct", 45), "slash", {"kind": "melee", "posture": 5.0, "buildup": {"bleed": f(d, "bleed", 8)}, "ability": "steel_whirlwind"})
			_deliver(e, h, pos)
			hits += 1
			if _mod(d, "pull") and e.has_method("push") and _flat(e.global_position, pos) > 1.2:
				var pv: Vector3 = pos - e.global_position
				pv.y = 0
				e.push(pv.normalized() * 2.0)
		if hits > 0:
			if _mod(d, "stamina_per_hit"):
				pl.stamina = min(pl.max_stamina(), pl.stamina + f(d, "stamina_per_hit", 2) * hits)
			if pl.res:
				pl.res.gain("hit")
			Audio.play("hit_flesh", pos, -6.0, randf_range(0.9, 1.1))
		Audio.play("swing_light", pos, -8.0, randf_range(0.9, 1.2))
		FX.ring(pos + Vector3(0, 0.8, 0), r, Color("#C8C8D0"), 0.15)
	if not _held(aid) or float(act["t"]) >= f(d, "max_s", 3.0):
		_end_act(true)


func _cast_blood_fury(d: Dictionary) -> bool:
	fury_t = f(d, "duration", 12)
	fury_ext = 0.0
	if pl.res:
		pl.res.locked = true
	pl.statuses.cleanse(["stun", "knockdown", "fear", "slow", "rooted"])
	Game.mark_dirty()
	FX.burst(pl.aim_point(), "blood", 24, 0.1, 4.0)
	FX.flash_light(pl.aim_point(), Color("#B8242A"), 8.0, 0.6)
	Audio.play("heartbeat", pl.global_position, 0.0)
	Audio.play("boss_roar", pl.global_position, -4.0, 1.2)
	pl.shake(0.25, 0.4)
	pl.vm.play_ability("roar")
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("blood_fury", 1.0)
	return true


func _end_fury() -> void:
	fury_t = 0.0
	if pl.res:
		pl.res.locked = false
	Game.mark_dirty()
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("blood_fury", 0.0)
	var d := data("warrior_blood_fury")
	if _mod(d, "blood_burst"):
		var pos := pl.global_position
		var r := f(d, "burst_radius", 5.0)
		for e in Hits.actors_in(pos, r, "player"):
			_deliver(e, _ph("pf", f(d, "burst_pct", 250), "slash", {"kind": "aoe", "posture": 30.0, "buildup": {"bleed": 30.0}, "ability": "blood_burst"}), pos)
		FX.ring(pos, r, Color("#B8242A"), 0.4)
		FX.burst(pos + Vector3(0, 1, 0), "blood", 40, 0.12, 6.0)
		Audio.play("explosion", pos, -4.0, 0.7)
		pl.shake(0.3, 0.3)
	else:
		pl.add_buff("fury_after", {"move_speed_pct": -f(d, "after_slow", 0.2)}, f(d, "after_slow_s", 2.0))


func cc_immune() -> bool:
	return fury_t > 0.0


func attack_stamina_mult() -> float:
	return f(data("warrior_blood_fury"), "attack_stamina_mult", 0.5) if fury_t > 0.0 else 1.0


func lifesteal_bonus() -> float:
	if fury_t > 0.0:
		return f(data("warrior_blood_fury"), "lifesteal", 0.15) + Game.m("blood_fury_lifesteal")
	return 0.0


# =============================================================== MAGO
func _release_fireball() -> void:
	var d: Dictionary = act["d"]
	var aid := str(act["id"])
	var k: float = clamp(float(act["t"]) * (1.0 + Game.m("fireball_charge_speed")) / f(d, "charge_s", 1.0), 0.0, 1.0)
	_end_act(false)
	var charged := k >= 0.999
	d["_charged"] = charged
	var a: Dictionary = DB.abilities.get(aid, {})
	if charged and not pl.god and pl.combat.free_spell_t <= 0.0 and not pl.can_pay_mana(float(a.get("cost", {}).get("mana_charged", 30))):
		d["_charged"] = false
		charged = false
	if not _pay(aid, a, d):
		return
	var pct := f(d, "dmg_pct", 130) * (1.0 + (f(d, "charge_dmg", 0.6) if charged else 0.0))
	var r := f(d, "radius", 3.0) + (f(d, "charge_radius", 1.0) if charged else 0.0)
	var h := _ph("pm", pct, "fire", {"kind": "spell", "posture": 20.0 if charged else 12.0, "buildup": {"burn": f(d, "burn", 35)}, "ability": "fireball"})
	var dir := pl.aim_assist_dir(pl.look_dir(), 30.0)
	var ground := _mod(d, "burning_ground")
	var split := _mod(d, "split_three") and charged
	var opts := {"faction": "player", "range": f(d, "range", 40), "radius": r, "drop_after": f(d, "drop_after", 25), "exclude": [pl.get_rid()]}
	opts["on_end"] = func(pos: Vector3, _c: Object):
		if ground:
			var tick := 0.5
			AreaEffect.create("burning_ground", pos, {"faction": "player", "radius": r, "duration": f(d, "ground_s", 3) + Game.m("burning_ground_s"), "tick": tick,
				"hit": _ph("pm", f(d, "ground_pct", 20) * tick, "fire", {"kind": "aoe", "posture": 0.0, "ability": "burning_ground"}), "buildup": {"burn": 10.0}})
		if split:
			for i in 3:
				var ang := TAU * float(i) / 3.0 + randf() * 0.5
				var sd := Vector3(cos(ang), 0.55, sin(ang)).normalized()
				var h2 := h.duplicate(true)
				h2["amount"] = float(h["amount"]) * f(d, "split_mult", 0.5)
				Projectile.spawn("fireball", pos + Vector3(0, 0.6, 0), sd, 12.0, h2, {"faction": "player", "range": 12.0, "radius": 1.6, "gravity": 14.0, "exclude": [pl.get_rid()]})
	Projectile.spawn("fireball", pl.combat._muzzle(true), dir, f(d, "speed", 35), h, opts)
	_start_cd(aid, d)
	_after_cast(aid, a)
	pl.vm.play_cast("fireball", false)
	Audio.play("fire_cast", pl.global_position, -2.0, 0.9 if charged else 1.05)
	pl.shake(0.08 if charged else 0.04, 0.15)


func _cast_frost_nova(d: Dictionary) -> bool:
	var pos := pl.global_position
	var r := f(d, "radius", 6.0)
	for e in Hits.actors_in(pos, r, "player"):
		var fz := f(d, "freeze", 60)
		var st: Variant = e.get("statuses")
		if st is StatusSet and (st as StatusSet).has("wet"):
			fz *= 1.5
		var h := _ph("pm", f(d, "dmg_pct", 90), "ice", {"kind": "aoe", "posture": 15.0, "buildup": {"freeze": fz}, "ability": "frost_nova"})
		if _mod(d, "shatter") and str(e.get("family")) == "goblin" and st is StatusSet:
			(st as StatusSet).apply("freeze", DB.cfgf("status.freeze.duration", 2.5) + Game.m("freeze_duration_s"))
		_deliver(e, h, pos)
	# apaga o fogo
	for ae in get_tree().get_nodes_in_group("area_effect"):
		if is_instance_valid(ae) and ae is AreaEffect and (ae as AreaEffect).kind in ["fire", "burning_ground", "arena_fire"]:
			if _flat(ae.global_position, pos) < r + (ae as AreaEffect).radius * 0.5:
				(ae as AreaEffect).end()
	pl.statuses.active.erase("burn")
	if _mod(d, "slippery_field"):
		AreaEffect.create("slippery", pos, {"faction": "player", "radius": r, "duration": f(d, "field_s", 4), "slow": 0.35, "tick": 0.5, "on_tick": _slip_tick})
	FX.ring(pos, r, Color("#BFE3F2"), 0.45)
	FX.burst(pos + Vector3(0, 0.5, 0), "ice", 40, 0.12, 6.0)
	FX.flash_light(pos + Vector3(0, 1, 0), Color("#BFE3F2"), r * 1.5, 0.3)
	Audio.play("ice_cast", pos, 0.0)
	Audio.play("freeze", pos, -4.0)
	pl.vm.play_cast("nova", false)
	pl.shake(0.12, 0.2)
	return true


func _slip_tick(ae: AreaEffect, _dt: float) -> void:
	for e in Hits.actors_in(ae.global_position, ae.radius, "player"):
		if not e.is_heavy() and randf() < 0.1 and e.get("statuses") is StatusSet:
			(e.statuses as StatusSet).apply("knockdown", 1.0)


func _cast_chain_lightning(d: Dictionary) -> bool:
	var muzzle: Vector3 = pl.combat._muzzle(true)
	var first := aim_target(f(d, "range", 25), 16.0)
	pl.vm.play_cast("lightning", false)
	Audio.play("lightning", pl.global_position, -2.0)
	if first == null:
		var end := aim_ground(f(d, "miss_range", 15))
		FX.lightning(muzzle, end)
		FX.burst(end, "spark", 10, 0.06, 3.0)
		return true
	var jumps := int(f(d, "jumps", 3)) + int(Game.m("chain_jumps"))
	var st0: Variant = first.get("statuses")
	if st0 is StatusSet and (st0 as StatusSet).has("wet"):
		jumps += int(f(d, "wet_extra_jumps", 1))
	var done: Array = [first]
	var cur: Node3D = first
	var from := muzzle
	var mult := 1.0
	for i in range(jumps + 1):
		var to: Vector3 = cur.aim_point() if cur.has_method("aim_point") else cur.global_position + Vector3(0, 1, 0)
		FX.lightning(from, to)
		FX.flash_light(to, Color("#C8E0FF"), 4.0, 0.1)
		var stun := 0.25
		if i == 0 and _mod(d, "stun_first"):
			stun = f(d, "stun_s", 0.5)
		if randf() < Game.m("shock_stun_chance"):
			stun = max(stun, 1.0)
		var h := _ph("pm", f(d, "dmg_pct", 110) * mult, "lightning", {"kind": "spell", "posture": 8.0, "stun": stun, "ability": "chain_lightning"})
		_deliver(cur, h, from)
		if i > 0 and _mod(d, "mana_per_jump"):
			pl.mana = min(pl.max_mana(), pl.mana + f(d, "mana_per_jump", 3))
		from = to
		var nxt: Node3D = null
		var best := f(d, "jump_range", 8.0)
		for e in Hits.hostiles_of("player"):
			if e in done:
				continue
			var dd: float = e.global_position.distance_to(cur.global_position)
			if dd < best and Hits.los(to, e.global_position + Vector3(0, 1, 0)):
				best = dd
				nxt = e
		if nxt == null:
			break
		done.append(nxt)
		cur = nxt
		mult *= 1.0 - f(d, "falloff", 0.15)
	return true


func _cast_shadow_step(d: Dictionary) -> bool:
	var dist := f(d, "distance", 10)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := pl.forward_flat()
	if input.length() > 0.2:
		var b := pl.global_transform.basis
		dir = b.x * input.x + b.z * input.y
		dir.y = 0
		dir = dir.normalized()
	var origin := pl.global_position
	var dest := _clear_point(origin, dir, dist)
	FX.burst(origin + Vector3(0, 1, 0), "shadow", 24, 0.1, 3.0)
	pl.global_position = dest
	pl.fall_top = dest.y
	pl.invuln_t = max(pl.invuln_t, f(d, "invuln_s", 0.25))
	FX.burst(dest + Vector3(0, 1, 0), "shadow", 18, 0.1, 2.5)
	Audio.play("teleport", dest, -2.0)
	pl.vm.play_cast("step", true)
	# Eco Sombrio
	var pct := f(d, "dmg_pct", 80)
	var er := f(d, "echo_radius", 3.0)
	var blind := f(d, "blind_s", 2.0)
	AreaEffect.create("shadow_pool", origin, {"faction": "player", "radius": er * 0.6, "duration": f(d, "echo_delay", 1.0), "on_end": func(ae: AreaEffect):
		var p := ae.global_position
		for e in Hits.actors_in(p, er, "player"):
			_deliver(e, _ph("pm", pct, "shadow", {"kind": "aoe", "posture": 15.0, "applies": ["blind", blind], "ability": "shadow_echo"}), p)
		FX.burst(p + Vector3(0, 0.8, 0), "shadow", 30, 0.14, 5.0)
		FX.ring(p, er, Color("#8A4AB8"), 0.3)
		Audio.play("shadow_impact", p, -2.0)
	})
	if _mod(d, "free_next_spell"):
		pl.combat.free_spell_t = f(d, "free_window_s", 3.0)
	if Game.m("shadow_step_rift_cdr") > 0.0 and float(cd.get("mage_void_rift", 0.0)) > 0.0:
		cd["mage_void_rift"] = max(0.0, float(cd["mage_void_rift"]) - Game.m("shadow_step_rift_cdr"))
	return true


func _cast_void_rift(d: Dictionary) -> bool:
	var pos := aim_ground(f(d, "range", 30))
	var r := f(d, "radius", 8.0) + Game.m("void_rift_radius")
	var tick := 0.1
	pl.add_macula(f(d, "macula", 15))
	var burst := f(d, "burst_pct", 300)
	var ruin := f(d, "ruin_s", 6)
	var heavy_k := f(d, "heavy_pull_mult", 0.5)
	AreaEffect.create("void_rift", pos, {"faction": "player", "radius": r, "duration": f(d, "duration", 4), "tick": tick,
		"hit": _ph("pm", f(d, "dps_pct", 60) * tick, "shadow", {"kind": "aoe", "posture": 0.5, "ability": "void_rift"}),
		"on_tick": func(ae: AreaEffect, dt: float):
			for e in Hits.actors_in(ae.global_position, ae.radius, "player"):
				var to: Vector3 = ae.global_position - e.global_position
				to.y = 0
				if to.length() < 0.8 or not (e is CharacterBody3D):
					continue
				var k: float = heavy_k if (e.is_heavy() or e.is_boss()) else 1.0
				(e as CharacterBody3D).move_and_collide(to.normalized() * min(to.length() - 0.6, 3.5 * k * dt)),
		"on_end": func(ae: AreaEffect):
			var p := ae.global_position
			for e in Hits.actors_in(p, ae.radius, "player"):
				_deliver(e, _ph("pm", burst, "shadow", {"kind": "aoe", "posture": 30.0, "applies": ["ruin", ruin, DB.cfgf("damage.ruin_bonus", 0.2)], "ability": "void_rift"}), p)
			FX.burst(p + Vector3(0, 1.2, 0), "shadow", 50, 0.16, 8.0)
			FX.ring(p, ae.radius, Color("#8A4AB8"), 0.5)
			FX.flash_light(p + Vector3(0, 1, 0), Color("#8A4AB8"), ae.radius * 2.0, 0.4)
			Audio.play("explosion", p, 0.0, 0.6)
			if is_instance_valid(pl):
				pl.shake(0.3, 0.35)
	})
	Audio.play("shadow_cast", pl.global_position, 0.0, 0.7)
	pl.vm.play_cast("rift", false)
	FX.flash_light(pos + Vector3(0, 1, 0), Color("#8A4AB8"), r, 0.3)
	return true


# =============================================================== ARQUEIRO
func _ammo_effect() -> Dictionary:
	return DB.consumables.get(pl.combat.ammo, {}).get("effect", {})


func _fire_piercing(d: Dictionary) -> void:
	var aid := str(d["id"])
	var a: Dictionary = DB.abilities.get(aid, {})
	if _cost_error(aid, a, d) != "":
		_say(_cost_error(aid, a, d))
		return
	var e := _ammo_effect()
	var bu := {}
	for s in ["bleed", "burn", "poison", "freeze"]:
		if e.has(s):
			bu[s] = float(e[s])
	var extra := {"kind": "ranged", "posture_abs": f(d, "posture", 30), "pierce_shields": true, "ability": "piercing_shot", "crit_bonus": 0.1}
	if not bu.is_empty():
		extra["buildup"] = bu
	var h := _ph("pd", f(d, "dmg_pct", 170) * float(e.get("dmg_mult", 1.0)), str(e.get("damage_type", "pierce")), extra)
	h["first_target"] = true
	if falcon_t > 0.0:
		h["falcon_mark"] = true
	var dir := pl.aim_assist_dir(pl.look_dir(), 60.0)
	Projectile.spawn("arrow", pl.combat._muzzle(false), dir, f(d, "speed", 90), h, {"faction": "player", "gravity": 0.0, "range": f(d, "no_drop_m", 60) + 20.0, "pierce": int(f(d, "targets", 3)) - 1, "exclude": [pl.get_rid()]})
	_pay(aid, a, d)
	_start_cd(aid, d)
	_after_cast(aid, a)
	pl.vm.play_bow_release()
	Audio.play("bow_release", pl.global_position, 0.0, 0.8)
	pl.shake(0.06, 0.12)


func _cast_arrow_rain(d: Dictionary) -> bool:
	var pos: Vector3 = d.get("_pos", aim_ground(f(d, "range", 35)))
	var n := int(f(d, "arrows", 12))
	var r := f(d, "radius", 5.0)
	var typ := "pierce"
	var bu := {}
	if _mod(d, "special_arrows"):
		var e := _ammo_effect()
		typ = str(e.get("damage_type", "pierce"))
		for s in ["bleed", "burn", "poison", "freeze"]:
			if e.has(s):
				bu[s] = float(e[s]) * 0.5
	FX.telegraph_circle(pos, r, f(d, "delay", 0.8), Color(0.86, 0.84, 0.78, 0.3))
	for i in range(n):
		var t := f(d, "delay", 0.8) + f(d, "spread_s", 2.0) * float(i) / float(max(n, 1))
		var giant := _mod(d, "giant_arrow") and i == n - 1
		get_tree().create_timer(t, false).timeout.connect(_rain_arrow.bind(pos, r, d, giant, typ, bu))
	pl.vm.play_ability("rain")
	Audio.play("bow_release", pl.global_position, 0.0, 0.7)
	return true


func _rain_arrow(pos: Vector3, r: float, d: Dictionary, giant: bool, typ: String, bu: Dictionary) -> void:
	if not is_instance_valid(pl):
		return
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * r
	if giant:
		off = Vector2.ZERO
	var gp := Hits.ground_at(pos + Vector3(off.x, 0, off.y))
	var from := gp + Vector3(randf_range(-1.5, 1.5), 18.0, randf_range(-1.5, 1.5))
	var extra := {"kind": "ranged", "posture": 40.0 if giant else 6.0, "slow": [f(d, "slow", 0.25), 2.0], "ability": "arrow_rain"}
	if not bu.is_empty():
		extra["buildup"] = bu.duplicate()
	if giant:
		extra["knockdown"] = 1.5
	var h := _ph("pd", f(d, "giant_pct", 200) if giant else f(d, "per_arrow_pct", 35), typ, extra)
	var p := Projectile.spawn("arrow", from, (gp - from).normalized(), 48.0, h, {"faction": "player", "range": 30.0, "exclude": [pl.get_rid()]})
	if giant:
		p.scale = Vector3(3, 3, 3)
		p.on_end = func(pp: Vector3, _c: Object):
			FX.burst(pp, "dust", 20, 0.12, 4.0)
			Audio.play("hit_stone", pp, 0.0, 0.7)


func _cast_jaw_trap(d: Dictionary) -> bool:
	var pos := aim_ground(f(d, "throw_range", 12))
	var maxn := int(f(d, "max_traps", 2)) + (1 if Game.m("master_trapper") > 0.0 else 0)
	while traps.size() >= maxn and traps.size() > 0:
		var old: Variant = traps.pop_front()
		if is_instance_valid(old):
			(old as AreaEffect).end()
	var h := _ph("pd", f(d, "dmg_pct", 120) * (1.0 + Game.m("trap_dmg_pct")), "slash", {"kind": "aoe", "posture": 20.0, "ability": "jaw_trap"})
	var dat := {"root_s": f(d, "root_s", 3), "heavy_root_s": f(d, "root_s", 3) if Game.m("master_trapper") > 0.0 else f(d, "heavy_root_s", 1.5),
		"bleed": f(d, "bleed", 40), "poison_cloud": _mod(d, "poison_cloud"), "cloud_radius": f(d, "cloud_radius", 3), "cloud_s": f(d, "cloud_s", 4), "invisible": _mod(d, "invisible")}
	var ae := AreaEffect.create("trap", pos, {"faction": "player", "radius": 0.7, "trigger_radius": 1.1, "armed_after": f(d, "arm_s", 1.0), "duration": f(d, "lifetime", 60), "hit": h, "data": dat,
		"on_trigger": func(_ae: AreaEffect, _v: Object):
			if is_instance_valid(pl) and pl.res:
				pl.res.gain("trapped")
	})
	if dat["invisible"] and ae.visual:
		ae.visual.scale = Vector3(0.8, 0.5, 0.8)
		ae.set_meta("invisible", true)
	traps.append(ae)
	var lure := Game.m("trap_lure_radius")
	if lure > 0.0:
		get_tree().create_timer(f(d, "arm_s", 1.0), false).timeout.connect(func():
			if is_instance_valid(ae) and not ae.ended:
				for e in get_tree().get_nodes_in_group("enemy"):
					if is_instance_valid(e) and e.is_alive() and e.has_method("noise_heard"):
						e.noise_heard(ae.global_position, lure)
		)
	pl.vm.play_throw()
	Audio.play("hit_metal", pos, -6.0, 1.3)
	FX.burst(pos + Vector3(0, 0.2, 0), "dust", 6, 0.06, 1.5)
	return true


func _cast_back_leap(d: Dictionary) -> bool:
	var dist := f(d, "distance", 6) + Game.m("back_leap_distance")
	var dir := -pl.forward_flat()
	var start := pl.global_position
	var a := start + Vector3(0, 0.8, 0)
	var q := PhysicsRayQueryParameters3D.create(a, a + dir * dist, 1)
	q.exclude = [pl.get_rid()]
	var rr := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if not rr.is_empty():
		dist = max(0.5, a.distance_to(rr["position"]) - 0.6)
	var dur := 0.35
	act = {"kind": "leap", "id": d["id"], "d": d, "dir": dir, "speed": dist / dur, "t": 0.0, "max_t": dur}
	pl.velocity.y = 4.5
	pl.invuln_t = max(pl.invuln_t, f(d, "invuln_s", 0.35))
	pl.combat._cancel_all()
	# disparo durante o salto
	var e := _ammo_effect()
	var h := _ph("pd", f(d, "dmg_pct", 100) * float(e.get("dmg_mult", 1.0)), str(e.get("damage_type", "pierce")), {"kind": "ranged", "posture": 15.0, "ability": "back_leap_shot", "crit_bonus": 0.1})
	if falcon_t > 0.0:
		h["falcon_mark"] = true
	var aim := pl.aim_assist_dir(pl.look_dir(), 60.0)
	Projectile.spawn("arrow", pl.combat._muzzle(false), aim, 75.0, h, {"faction": "player", "gravity": 4.0, "range": 60.0, "exclude": [pl.get_rid()]})
	pl.vm.play_bow_release()
	Audio.play("bow_release", pl.global_position, -2.0)
	Audio.play("dodge", pl.global_position, -4.0)
	_slowmo(f(d, "slowmo", 0.5), f(d, "slowmo_s", 0.5))
	if _mod(d, "smoke_bomb"):
		AreaEffect.create("smoke", start, {"faction": "player", "radius": 4.0, "duration": 4.0, "tick": 0.25, "on_tick": pl.combat._smoke_tick})
		pl.stealth_bonus_t = max(pl.stealth_bonus_t, f(d, "stealth_s", 2.0))
		Audio.play("poison_cloud", start, -6.0, 1.3)
	return true


func _cast_falcon_eye(d: Dictionary) -> bool:
	falcon_t = f(d, "duration", 8)
	falcon_ext = 0.0
	falcon_marks.clear()
	pl.add_buff("falcon_eye", {"crit_damage": f(d, "crit_dmg", 0.0)}, falcon_t + 30.0)
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("falcon", 1.0)
	Audio.play("heartbeat", pl.global_position, -2.0, 0.7)
	FX.flash_light(pl.aim_point(), Color("#D4A23A"), 6.0, 0.4)
	pl.vm.play_ability("focus")
	return true


func _end_falcon() -> void:
	falcon_t = 0.0
	pl.remove_buff("falcon_eye")
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("falcon", 0.0)
	var d := data("archer_falcon_eye")
	if _mod(d, "arrows_explode"):
		for k in falcon_marks.keys():
			var rec: Array = falcon_marks[k]
			var t: Variant = rec[0]
			if not is_instance_valid(t) or not t.is_alive():
				continue
			var p: Vector3 = t.aim_point()
			for i in int(rec[1]):
				_deliver(t, _ph("pd", f(d, "explode_pct", 60), "fire", {"kind": "aoe", "posture": 8.0, "ability": "falcon_burst"}), p)
			FX.burst(p, "fire", 16 + int(rec[1]) * 4, 0.12, 5.0)
			FX.flash_light(p, Color("#E06020"), 5.0, 0.2)
			Audio.play("explosion", p, -6.0, 1.2)
	falcon_marks.clear()


func falcon_active() -> bool:
	return falcon_t > 0.0


func on_arrow_fired(p: Projectile) -> void:
	if falcon_t > 0.0 and p:
		p.hit["falcon_mark"] = true


# =============================================================== LADINO
func _cast_twin_blade(d: Dictionary) -> bool:
	var dash := f(d, "dash", 3.0)
	var dir := pl.forward_flat()
	var line := Hits.strip(pl.global_position, dir, dash + 1.8, 1.6, "player")
	line.sort_custom(func(x, y): return _flat(x.global_position, pl.global_position) < _flat(y.global_position, pl.global_position))
	var travel := dash
	if not line.is_empty():
		var e0: Node3D = line[0]
		travel = clamp(_flat(e0.global_position, pl.global_position) - float(e0.get("radius")) - 0.9, 0.0, dash)
	pl.dodge_t = 0.0
	pl.dodge_iframes = 0.0
	pl.combat._cancel_all()
	if _mod(d, "long_dash"):
		pl.collision_mask = 1
	act = {"kind": "twin", "id": d["id"], "d": d, "dir": dir, "speed": travel / 0.15, "t": 0.0, "dash_t": 0.15, "step": 0}
	Audio.play("dodge", pl.global_position, -4.0, 1.2)
	return true


func _update_twin(d: Dictionary) -> void:
	var t := float(act["t"])
	var dash_t := float(act["dash_t"])
	var step := int(act["step"])
	var times := [dash_t, dash_t + 0.16, dash_t + 0.34]
	var n := 3 if _mod(d, "third_strike") else 2
	if step < n and t >= float(times[step]):
		act["step"] = step + 1
		if step == 0:
			pl.collision_mask = 1 | 4
		var dir: Vector3 = act["dir"]
		var tg := Hits.strip(pl.global_position - dir * 0.3, dir, 2.6, 1.6, "player")
		tg.sort_custom(func(x, y): return _flat(x.global_position, pl.global_position) < _flat(y.global_position, pl.global_position))
		tg = tg.slice(0, int(f(d, "line_targets", 2)))
		pl.vm.play_swing("right" if step % 2 == 0 else "left", 0.03, 0.06, 0.12, false, "right" if step % 2 == 0 else "left")
		Audio.play("swing_light", pl.global_position, -2.0, 1.1 + step * 0.05)
		for e in tg:
			var pct := f(d, "dmg_pct", 80)
			var extra := {"kind": "melee", "posture": 8.0, "ability": "twin_blade"}
			if step == 0:
				extra["buildup"] = {"bleed": f(d, "bleed", 25)}
			if step == 2:
				var st: Variant = e.get("statuses")
				if not (st is StatusSet and (st as StatusSet).has("bleed")):
					continue
				pct = f(d, "third_pct", 150)
			_deliver(e, _ph("pf", pct, "slash", extra), pl.global_position)
			FX.burst(e.aim_point(), "blood", 6, 0.07, 2.5)
		if not tg.is_empty():
			pl.hitstop(0.03)
			if step == 1 and pl.res:
				pl.res.add(f(d, "combo", 2))
	if t >= float(times[n - 1]) + 0.12:
		_end_act(false)


func _cast_smoke_screen(d: Dictionary) -> bool:
	var r := f(d, "radius", 4.0)
	var dur := f(d, "duration", 5.0) + Game.m("smoke_duration_s")
	var immune: Array = d.get("immune_families", ["hollow_knight", "cultist"])
	var beyond := f(d, "lose_target_beyond", 3.0)
	var cough := _mod(d, "cough")
	var miss := f(d, "miss_chance", 0.2)
	smoke_area = AreaEffect.create("smoke", pl.global_position, {"faction": "player", "radius": r, "duration": dur, "tick": 0.25, "data": {"kill_cd": _mod(d, "kill_cd"), "reduced": false},
		"on_tick": func(ae: AreaEffect, _dt: float):
			for e in get_tree().get_nodes_in_group("enemy"):
				if not is_instance_valid(e) or not e.is_alive():
					continue
				if str(e.get("enemy_id")) in immune or str(e.get("family")) in immune or str(e.get("enemy_id")) == "rift_cultist":
					continue
				var inside: bool = e.global_position.distance_to(ae.global_position) < ae.radius
				if inside and not e.is_boss():
					e.statuses.apply("blind", 0.6)
					if cough:
						e.statuses.apply("cough", 0.6, miss)
				if e.get("target") == pl and (inside or pl.global_position.distance_to(ae.global_position) < ae.radius) and e.global_position.distance_to(pl.global_position) > beyond:
					e.target = null
					if e.has_method("_enter_search"):
						e._enter_search(ae.global_position)
			if is_instance_valid(pl) and pl.global_position.distance_to(ae.global_position) < ae.radius:
				pl.stealth_bonus_t = max(pl.stealth_bonus_t, 0.5)
	})
	pl.stealth_bonus_t = max(pl.stealth_bonus_t, f(d, "stealth_s", 3.0))
	pl.combat.first_hit_mult = f(d, "first_hit_mult", 2.0)
	# chefes perdem o alvo por pouco tempo
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.is_alive() and e.is_boss() and e.get("target") == pl and e.global_position.distance_to(pl.global_position) < 25.0:
			e.target = null
			e.set("taunt_t", 0.0)
			var boss: Node = e
			get_tree().create_timer(f(d, "boss_lose_s", 1.5), false).timeout.connect(func():
				if is_instance_valid(boss) and boss.is_alive() and is_instance_valid(pl):
					boss.target = pl
			)
	FX.burst(pl.global_position + Vector3(0, 0.5, 0), "dust", 30, 0.2, 3.0)
	Audio.play("poison_cloud", pl.global_position, -2.0, 1.4)
	pl.vm.play_throw()
	return true


func _cast_fatal_cut(d: Dictionary) -> bool:
	var rng := f(d, "range", 2.5)
	var cands := Hits.cone(pl.global_position, pl.look_dir(), rng + 0.6, 80.0, "player")
	if cands.is_empty():
		_say("ability.no_target")
		return false
	var tg: Node3D = cands[0]
	var cp := int(pl.res.value) if pl.res else 0
	if pl.res:
		pl.res.value = 0.0
	var pct := f(d, "base_pct", 120) + f(d, "per_point_pct", 60) * cp
	var st: Variant = tg.get("statuses")
	if st is StatusSet and (st as StatusSet).has("bleed"):
		pct *= 1.0 + f(d, "bleeding_bonus", 0.3)
	var ign := f(d, "ignore_def", 0.3)
	if Game.m("fatal_cut_master") > 0.0 and cp >= 5:
		ign = max(ign, 0.5)
	var h := _ph("pf", pct, "pierce", {"kind": "melee", "posture": 25.0, "force_crit": cp >= int(f(d, "crit_at", 5)), "ignore_def": ign, "pierce_shields": _mod(d, "pierce_shields"), "ability": "fatal_cut", "combo_spent": cp})
	var dist := _flat(tg.global_position, pl.global_position)
	if dist > 1.5:
		var dir: Vector3 = tg.global_position - pl.global_position
		dir.y = 0
		act = {"kind": "fatal", "id": d["id"], "d": d, "dir": dir.normalized(), "speed": (dist - 1.2) / 0.12, "t": 0.0, "max_t": 0.12}
		pl.velocity.y = 2.5
	_face_towards(tg.global_position)
	pl.vm.play_swing("cross", 0.02, 0.08, 0.2, true, "right")
	_deliver(tg, h, pl.global_position)
	FX.burst(tg.aim_point() if tg.has_method("aim_point") else tg.global_position, "blood", 18, 0.1, 4.0)
	pl.hitstop(0.08)
	pl.shake(0.15, 0.15)
	Audio.play("swing_heavy", pl.global_position, -2.0, 1.2)
	return true


func _cast_shadow_stride(d: Dictionary) -> bool:
	if pl.statuses.has("rooted"):
		_say("ability.rooted")
		return false
	var origin := pl.global_position
	var tg := aim_target(f(d, "range", 12), 18.0)
	var dest: Vector3
	if tg:
		var fw: Vector3 = tg.forward() if tg.has_method("forward") else -(tg.global_position - origin).normalized()
		fw.y = 0
		fw = fw.normalized()
		var rr: float = float(tg.get("radius")) if tg.get("radius") != null else 0.5
		dest = tg.global_position - fw * (rr + 0.8)
		if (tg.has_method("is_heavy") and tg.is_heavy()) or (tg.has_method("is_boss") and tg.is_boss()):
			dest = tg.global_position + fw.cross(Vector3.UP) * (rr + 1.0)
		var chk := dest + Vector3(0, 1.0, 0)
		if not Hits.los(tg.global_position + Vector3(0, 1.0, 0), chk, [tg.get_rid()] if tg is CollisionObject3D else []):
			var back: Vector3 = origin - tg.global_position
			back.y = 0
			dest = tg.global_position + back.normalized() * (rr + 0.8)
		var g := Hits.ground_at(dest)
		dest.y = max(g.y, tg.global_position.y) + 0.05
	else:
		dest = _clear_point(origin, pl.forward_flat(), f(d, "no_target_m", 6))
	FX.burst(origin + Vector3(0, 1, 0), "shadow", 20, 0.1, 3.0)
	pl.global_position = dest
	pl.velocity = Vector3.ZERO
	pl.fall_top = dest.y
	if tg:
		_face_towards(tg.global_position)
	pl.invuln_t = max(pl.invuln_t, f(d, "invuln_s", 0.3))
	if pl.res:
		pl.res.add(f(d, "combo", 2))
	pl.combat.next_hit_bonus = f(d, "next_hit_pct", 0.4)
	pl.combat.next_hit_t = f(d, "window_s", 2.0)
	FX.burst(dest + Vector3(0, 1, 0), "shadow", 16, 0.1, 2.0)
	Audio.play("teleport", dest, -2.0, 1.2)
	if _mod(d, "decoy"):
		var dc := Decoy.new()
		dc.t = f(d, "decoy_s", 2.0)
		dc.collision_layer = 0
		dc.collision_mask = 0
		FX.root().add_child(dc)
		dc.global_position = origin
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.35
		cap.height = 1.8
		mi.mesh = cap
		mi.position.y = 0.9
		mi.material_override = Shaders.glow_mat(Color("#3A1A4A"), 1.0)
		dc.add_child(mi)
		for e in Hits.actors_in(origin, 10.0, "player"):
			if not e.is_boss() and e.has_method("taunt"):
				e.taunt(dc, dc.t)
	return true


func _cast_blade_dance(d: Dictionary) -> bool:
	var r := f(d, "radius", 8.0)
	var list := Hits.actors_in(pl.global_position, r, "player")
	list.sort_custom(func(x, y): return x.global_position.distance_to(pl.global_position) < y.global_position.distance_to(pl.global_position))
	list = list.slice(0, int(f(d, "targets", 6)))
	if list.is_empty():
		_say("ability.no_target")
		return false
	var dur := f(d, "duration", 3.0)
	dance_kills = 0
	act = {"kind": "dance", "id": d["id"], "d": d, "t": 0.0, "dur": dur, "list": list, "i": 0, "step": dur / float(list.size() + 1), "next": 0.05}
	pl.invuln_t = max(pl.invuln_t, dur + 0.25)
	pl.collision_mask = 1
	pl.combat._cancel_all()
	Audio.play("unsheath", pl.global_position, 0.0, 1.2)
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("flash_white", 0.1)
	return true


func _dance_to(e: Node3D) -> void:
	var rr: float = float(e.get("radius")) if e.get("radius") != null else 0.5
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if side.length() < 0.1:
		side = Vector3.FORWARD
	var p := e.global_position + side * (rr + 0.9)
	p.y = max(Hits.ground_at(p).y, e.global_position.y) + 0.05
	FX.burst(pl.global_position + Vector3(0, 1, 0), "shadow", 10, 0.08, 2.0)
	pl.global_position = p
	pl.fall_top = p.y
	_face_towards(e.global_position)


func _update_dance(d: Dictionary) -> void:
	if float(act["t"]) < float(act["next"]):
		return
	var list: Array = act["list"]
	var i := int(act["i"])
	act["next"] = float(act["next"]) + float(act["step"])
	while i < list.size() and (not is_instance_valid(list[i]) or not list[i].is_alive()):
		i += 1
	if i < list.size():
		var e: Node3D = list[i]
		act["i"] = i + 1
		_dance_to(e)
		var big: bool = e.is_heavy() or e.is_boss()
		for k in int(f(d, "hits_per_jump", 2)):
			var h := _ph("pf", f(d, "dmg_pct", 90) * (f(d, "big_mult", 0.5) if big else 1.0), "slash", {"kind": "melee", "posture": 10.0, "buildup": {"bleed": f(d, "bleed", 15)}, "ability": "blade_dance"})
			_deliver(e, h, pl.global_position)
		pl.vm.play_swing("cross", 0.02, 0.05, 0.1, false, "right")
		Audio.play("swing_light", pl.global_position, -2.0, randf_range(1.0, 1.3))
		FX.burst(e.global_position + Vector3(0, 1, 0), "blood", 10, 0.08, 3.0)
		return
	# golpe final no alvo com menos vida
	var low: Node3D = null
	for e2 in Hits.actors_in(pl.global_position, f(d, "radius", 8.0) + 4.0, "player"):
		if low == null or float(e2.hp) < float(low.get("hp")):
			low = e2
	if low:
		_dance_to(low)
		var h2 := _ph("pf", f(d, "final_pct", 250), "slash", {"kind": "finisher", "posture": 40.0, "force_crit": _mod(d, "crit_final_reset"), "ability": "blade_dance"})
		_deliver(low, h2, pl.global_position)
		pl.hitstop(0.1)
		pl.shake(0.25, 0.25)
		FX.burst(low.global_position + Vector3(0, 1, 0), "blood", 30, 0.12, 5.0)
		Audio.play("swing_heavy", pl.global_position, 0.0, 1.1)
	var aid := str(act["id"])
	_end_act(false)
	if _mod(d, "crit_final_reset") and dance_kills >= int(f(d, "reset_kills", 3)):
		reset_cd(aid)
		Events.notify.emit(T.t("ability.reset"), "good")


# =============================================================== CLÉRIGO
func _cast_sacred_hammer(d: Dictionary) -> bool:
	var dir := pl.aim_assist_dir(pl.look_dir(), 30.0)
	var spd := f(d, "speed", 22)
	var faith := f(d, "faith_per_hit", 6)
	var h := _ph("pf_pm", f(d, "out_pct", 120), "light", {"kind": "spell", "posture": 12.0, "stun": f(d, "stun_s", 0.5), "undead_bonus": f(d, "undead_bonus", 0.5), "ability": "sacred_hammer"})
	var on_hit := func(col: Object, _p: Vector3):
		if col and is_instance_valid(pl) and pl.res:
			pl.res.add(faith)
	Projectile.spawn("hammer", pl.combat._muzzle(false), dir, spd, h, {"faction": "player", "range": f(d, "range", 15), "pierce": int(f(d, "pierce", 0)), "exclude": [pl.get_rid()], "stick": false,
		"on_hit": on_hit, "on_end": _hammer_return.bind(d)})
	pl.vm.play_throw()
	Audio.play("swing_heavy", pl.global_position, -2.0, 1.1)
	return true


func _hammer_return(pos: Vector3, col: Object, d: Dictionary) -> void:
	if not is_instance_valid(pl) or pl.dead:
		return
	var back := pl.aim_point() - pos
	var dist := back.length()
	var spd := f(d, "speed", 22)
	var faith := f(d, "faith_per_hit", 6)
	var h := _ph("pf_pm", f(d, "back_pct", 80), "light", {"kind": "spell", "posture": 8.0, "undead_bonus": f(d, "undead_bonus", 0.5), "ability": "sacred_hammer"})
	var excl: Array = [pl.get_rid()]
	if col is CollisionObject3D:
		excl.append((col as CollisionObject3D).get_rid())
	var burst := _mod(d, "return_burst")
	var br := f(d, "burst_radius", 3.0)
	var blind := f(d, "blind_s", 1.5)
	Projectile.spawn("hammer", pos, back.normalized(), spd, h, {"faction": "player", "range": max(dist - 0.5, 0.5), "pierce": 99, "homing": pl, "homing_turn": 8.0, "exclude": excl, "stick": false, "life": dist / spd + 0.6,
		"on_hit": func(c: Object, _p: Vector3):
			if c and is_instance_valid(pl) and pl.res:
				pl.res.add(faith),
		"on_end": func(p: Vector3, _c: Object):
			if burst:
				for e in Hits.actors_in(p, br, "player"):
					_deliver(e, _ph("pf_pm", f(d, "back_pct", 80) * 0.5, "light", {"kind": "aoe", "posture": 10.0, "applies": ["blind", blind], "ability": "hammer_burst"}), p)
				FX.burst(p, "light", 24, 0.12, 5.0)
				FX.flash_light(p, Color("#FFF2C0"), 6.0, 0.25)
				Audio.play("light_impact", p, -2.0)
	})


func _cast_ember_blessing(d: Dictionary) -> bool:
	if pl.macula() >= DB.cfgf("macula.stage_consumed", 100):
		pl.add_macula(-f(d, "consumed_macula_reduce", 10))
		Events.notify.emit(T.t("ability.blessing_consumed"), "bad")
		return true
	var amount := pl.max_hp() * f(d, "heal_pct", 0.25)
	if _mod(d, "emergency") and pl.hp < pl.max_hp() * f(d, "low_hp", 0.3):
		pl.heal(amount * (1.0 + f(d, "instant_bonus", 0.5)))
	else:
		var over := f(d, "heal_over_s", 4.0)
		pl.heal_over.append({"rate": amount / over, "t": over})
	pl.add_buff("ember_blessing", {"defense_pct": f(d, "def_pct", 0.15), "res_macula": f(d, "macula_res", 0.15)}, f(d, "duration", 10))
	pl.statuses.cleanse(d.get("cleanse", ["poison", "bleed"]))
	if randf() < Game.m("blessing_free_chance"):
		d["_skip"] = ["resource"]
		Events.notify.emit(T.t("ability.blessing_free"), "good")
	FX.burst(pl.aim_point(), "light", 26, 0.1, 3.0)
	FX.flash_light(pl.aim_point(), Color("#F2D27A"), 6.0, 0.5)
	Audio.play("heal", pl.global_position, 0.0)
	Audio.play("light_cast", pl.global_position, -6.0)
	pl.vm.play_cast("bless", true)
	return true


func _cast_pillar(d: Dictionary) -> bool:
	var pos: Vector3 = d.get("_pos", aim_ground(f(d, "range", 25)))
	var r := f(d, "radius", 4.0)
	var delay := f(d, "delay", 0.8)
	FX.telegraph_circle(pos, r, delay, Color(1.0, 0.95, 0.7, 0.35))
	Audio.play("light_cast", pl.global_position, 0.0)
	pl.vm.play_cast("pillar", false)
	get_tree().create_timer(delay, false).timeout.connect(func():
		if not is_instance_valid(pl):
			return
		for e in Hits.actors_in(pos, r, "player"):
			var und: bool = str(e.get("family")) in ["undead", "corrupted"] or e.get("maculate") == true
			_deliver(e, _ph("pm", f(d, "dmg_pct", 150), "light", {"kind": "spell", "posture": 20.0, "undead_bonus": f(d, "undead_bonus", 0.5), "ability": "pillar"}), pos)
			if und and e.has_method("fear"):
				e.fear(f(d, "fear_s", 2.0), pl)
		FX.flash_light(pos + Vector3(0, 2, 0), Color("#FFF2C0"), r * 3.0, 0.35, 3.0)
		Audio.play("light_impact", pos, 0.0)
		var tick := 0.5
		AreaEffect.create("pillar", pos, {"faction": "player", "radius": r, "duration": f(d, "duration", 4) + Game.m("pillar_duration_s"), "tick": tick,
			"hit": _ph("pm", f(d, "tick_pct", 40) * tick, "light", {"kind": "aoe", "posture": 0.0, "undead_bonus": f(d, "undead_bonus", 0.5), "ability": "pillar"}),
			"on_tick": func(ae: AreaEffect, dt: float):
				if is_instance_valid(pl) and _flat(pl.global_position, ae.global_position) < ae.radius:
					if pl.res:
						pl.res.add(f(d, "faith_per_s", 10) * dt)
					if _mod(d, "purify"):
						pl.add_macula(f(d, "macula_per_s", -3) * dt, true)
		})
	)
	return true


func _cast_faith_shield(d: Dictionary) -> bool:
	var e_int := float(Game.stats.get("eff", {}).get("int", 10.0))
	var amount: float = f(d, "absorb", 300) + max(0.0, e_int - 10.0) * f(d, "per_int_above_10", 10)
	pl.absorb = amount
	pl.absorb_t = f(d, "duration", 6)
	pl.absorb_reflect = f(d, "reflect", 0.25)
	shield_src = "faith"
	if shield_fx and is_instance_valid(shield_fx):
		shield_fx.end()
	shield_fx = AreaEffect.create("bubble", pl.global_position, {"faction": "player", "radius": f(d, "radius", 1.4), "duration": pl.absorb_t, "follow": pl, "keep_y": true})
	if Game.m("shield_cleanse_s") > 0.0:
		sanctuary_t = Game.m("shield_cleanse_s")
		pl.statuses.cleanse(["poison", "burn"])
	FX.flash_light(pl.aim_point(), Color("#F2D27A"), 5.0, 0.3)
	Audio.play("buff", pl.global_position, 0.0)
	Audio.play("light_cast", pl.global_position, -6.0, 1.2)
	pl.vm.play_cast("shield", true)
	return true


## Escudo de absorção acabou (Escudo da Fé Grau 5: explosão de luz e cura).
func on_shield_broken() -> void:
	if shield_fx and is_instance_valid(shield_fx):
		shield_fx.end()
		shield_fx = null
	if shield_src == "faith":
		var d := data("cleric_faith_shield")
		if _mod(d, "break_burst"):
			var pos := pl.global_position
			var r := f(d, "burst_radius", 5.0)
			for e in Hits.actors_in(pos, r, "player"):
				_deliver(e, _ph("pm", f(d, "burst_pct", 150), "light", {"kind": "aoe", "posture": 20.0, "ability": "shield_burst"}), pos)
			pl.heal(pl.max_hp() * f(d, "heal_pct", 0.1))
			FX.ring(pos, r, Color("#F2D27A"), 0.4)
			FX.burst(pos + Vector3(0, 1, 0), "light", 30, 0.12, 6.0)
			Audio.play("light_impact", pos, 0.0)
	Audio.play("hit_ice", pl.global_position, -4.0, 1.3)
	shield_src = ""


func _cast_judgment(d: Dictionary) -> bool:
	var ch := f(d, "channel_s", 3.0)
	act = {"kind": "judgment", "id": d["id"], "d": d, "t": 0.0, "ch": ch}
	pl.invuln_t = max(pl.invuln_t, ch + 0.15)
	pl.combat._cancel_all()
	pl.vm.play_cast("judgment", false)
	Audio.play("light_cast", pl.global_position, 0.0, 0.6)
	FX.flash_light(pl.aim_point(), Color("#FFF2C0"), 8.0, ch)
	return true


func _judgment_blast(d: Dictionary) -> void:
	var pos := pl.global_position
	var r := f(d, "radius", 10.0)
	for e in Hits.actors_in(pos, r, "player"):
		var und: bool = str(e.get("family")) in ["undead", "corrupted"] or e.get("maculate") == true
		var boss: bool = e.is_boss()
		var pct := f(d, "dmg_pct", 400) * (f(d, "undead_mult", 1.5) if und else 1.0) * (f(d, "boss_mult", 0.6) if boss else 1.0)
		var extra := {"kind": "aoe", "posture_abs": f(d, "boss_posture", 40) if boss else 30.0, "ability": "judgment"}
		if Game.m("judgment_stun_s") > 0.0:
			extra["stun"] = Game.m("judgment_stun_s")
		_deliver(e, _ph("pm", pct, "light", extra), pos)
		if und and e.has_method("fear"):
			e.fear(f(d, "fear_s", 4.0), pl)
	pl.heal(pl.max_hp() * f(d, "heal_pct", 0.3))
	pl.add_macula(-1000.0, true)
	if _mod(d, "temp_lantern"):
		var hs := f(d, "lantern_heal_s", 0.03)
		AreaEffect.create("lantern", pos, {"faction": "player", "radius": 6.0, "duration": f(d, "lantern_s", 30), "tick": 0.5,
			"on_tick": func(ae: AreaEffect, dt: float):
				if is_instance_valid(pl) and _flat(pl.global_position, ae.global_position) < ae.radius:
					pl.heal(pl.max_hp() * hs * dt)
		})
	FX.ring(pos, r, Color("#FFF2C0"), 0.6)
	FX.burst(pos + Vector3(0, 1.5, 0), "light", 70, 0.16, 10.0)
	FX.flash_light(pos + Vector3(0, 3, 0), Color("#FFF2C0"), r * 2.5, 0.6, 4.0)
	Audio.play("thunder", pos, 0.0, 1.3)
	Audio.play("light_impact", pos, 2.0, 0.7)
	pl.shake(0.4, 0.5)
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("flash_white", 0.35)


# =============================================================== NECROMANTE
func _cast_bone_spear(d: Dictionary) -> bool:
	var dir := pl.aim_assist_dir(pl.look_dir(), 30.0)
	var h := _ph("pm", f(d, "dmg_pct", 130), "pierce_shadow", {"kind": "spell", "posture": 15.0, "buildup": {"poison": f(d, "poison", 20)}, "vs_poisoned": Game.m("spear_vs_poisoned_pct"), "ability": "bone_spear"})
	var stt := {"n": 0}
	var soul_ch := f(d, "soul_chance_poisoned", 0.25) * (1.0 + Game.m("soul_chance_pct"))
	var burst := _mod(d, "third_burst")
	var br := f(d, "burst_radius", 3.0)
	var impale := _mod(d, "impale_pull")
	var pull := f(d, "pull_m", 3.0)
	var imp_s := f(d, "impale_s", 3.0)
	var pct := f(d, "dmg_pct", 130)
	Projectile.spawn("bone", pl.combat._muzzle(true), dir, f(d, "speed", 40), h, {"faction": "player", "range": f(d, "range", 35), "pierce": int(f(d, "pierce", 3)) - 1, "exclude": [pl.get_rid()], "stick": false,
		"on_hit": func(col: Object, p: Vector3):
			if col == null or not is_instance_valid(pl):
				return
			stt["n"] = int(stt["n"]) + 1
			var st: Variant = col.get("statuses")
			if st is StatusSet and (st as StatusSet).has("poison") and randf() < soul_ch and pl.res:
				pl.res.add(1)
			if impale and int(stt["n"]) == 1 and col is Node3D and col.has_method("push"):
				var to: Vector3 = pl.global_position - (col as Node3D).global_position
				to.y = 0
				col.push(to.normalized() * pull * 4.0)
				if st is StatusSet:
					(st as StatusSet).apply("rooted", imp_s)
			if burst and int(stt["n"]) == 3:
				for e in Hits.actors_in(p, br, "player"):
					_deliver(e, _ph("pm", pct * 0.5, "shadow", {"kind": "aoe", "posture": 10.0, "ability": "spear_burst"}), p)
				FX.burst(p, "bone", 20, 0.1, 5.0)
				FX.ring(p, br, Color("#5E7A4A"), 0.3)
				Audio.play("shadow_impact", p, -2.0)
	})
	pl.vm.play_cast("spear", false)
	Audio.play("hit_bone", pl.global_position, -4.0, 0.7)
	Audio.play("shadow_cast", pl.global_position, -6.0, 1.2)
	return true


## Cadáver na mira (Colheita: até 15 s após a morte), para Explodir Cadáver e levantar servos.
func aim_corpse(max_d: float) -> Node3D:
	var hv: Dictionary = pl.res._passive("harvest") if pl.res else {}
	var limit_s := float(hv.get("corpse_s", 15))
	var best: Node3D = null
	var best_s := 1e9
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.is_alive() or e.get("corpse_used") == true or float(e.get("corpse_t")) > limit_s:
			continue
		var to: Vector3 = e.global_position - pl.global_position
		var dist := to.length()
		if dist > max_d:
			continue
		var ang := rad_to_deg(pl.look_dir().slide(Vector3.UP).angle_to(to.slide(Vector3.UP))) if dist > 0.5 else 0.0
		if ang > 30.0 and dist > 2.5:
			continue
		var s := ang + dist * 2.0
		if s < best_s:
			best_s = s
			best = e
	return best


func _use_corpse(c: Node3D) -> void:
	c.set("corpse_used", true)
	var rig: Variant = c.get("rig")
	if rig is Node3D:
		var tw := c.create_tween()
		tw.tween_property(rig, "scale", Vector3(1, 0.01, 1), 0.4)
		tw.tween_callback(c.queue_free)


func minion_stats(kind: String) -> Dictionary:
	var d := data("necro_raise_servant")
	var e_int := float(Game.stats.get("eff", {}).get("int", 10.0))
	var mult := f(d, "mult", 1.0)
	var hp: float = (200.0 + 15.0 * max(0.0, e_int - 10.0)) * mult * (1.0 + Game.m("minion_hp_pct"))
	var dmg := 60.0 * mult * (1.0 + Game.m("minion_dmg_pct"))
	if kind == "skeleton_archer":
		hp *= 0.75
	var taken := (1.0 + f(d, "dmg_taken", 0.0)) * (1.0 + Game.m("minion_dmg_taken_pct"))
	return {"hp": hp, "dmg": dmg, "dmg_taken": taken, "follow_m": f(d, "follow_m", 8)}


func _normal_minions() -> Array:
	var out: Array = []
	for m in pl.minions:
		if is_instance_valid(m) and m.is_alive() and m.get("temporary") != true:
			out.append(m)
	return out


func _cast_raise_servant(d: Dictionary) -> bool:
	var limit := int(f(d, "limit", 3)) + int(Game.m("minion_limit"))
	var normal := _normal_minions()
	var corpse := aim_corpse(12.0)
	var souls: float = pl.res.value if pl.res else 0.0
	var free_corpse := corpse != null and _mod(d, "free_corpse_archer")
	# Explodir Cadáver (Grau 3): sem espaço ou sem Alma, a tecla sobre um cadáver o explode
	if corpse and _mod(d, "corpse_explosion") and (normal.size() >= limit or (souls < 1.0 and not free_corpse)):
		var p := corpse.global_position + Vector3(0, 0.5, 0)
		var r := f(d, "corpse_radius", 3.0)
		for e in Hits.actors_in(p, r, "player"):
			_deliver(e, _ph("pm", f(d, "corpse_explode_pct", 80), "shadow", {"kind": "aoe", "posture": 20.0, "ability": "corpse_explosion"}), p)
		FX.burst(p, "blood", 30, 0.12, 6.0)
		FX.burst(p, "bone", 20, 0.1, 6.0)
		FX.ring(corpse.global_position, r, Color("#5E7A4A"), 0.35)
		Audio.play("explosion", p, -2.0, 0.9)
		_use_corpse(corpse)
		d["_skip"] = ["resource"]
		pl.vm.play_cast("corpse", false)
		return true
	if normal.size() >= limit:
		_say("ability.minion_limit", [limit])
		return false
	if not free_corpse and souls < 1.0 and not pl.god:
		_say("ability.no_resource")
		return false
	if not free_corpse and pl.res and not pl.god:
		pl.res.spend(1.0)
	d["_skip"] = ["resource"]
	var kind := "skeleton_warrior"
	if _mod(d, "free_corpse_archer"):
		var archers := 0
		for m in normal:
			if str(m.get("kind")) == "skeleton_archer":
				archers += 1
		if archers < normal.size() - archers:
			kind = "skeleton_archer"
	var pos := pl.global_position + pl.forward_flat() * 2.0 + pl.forward_flat().cross(Vector3.UP) * randf_range(-1.2, 1.2)
	if corpse:
		pos = corpse.global_position
		_use_corpse(corpse)
	var s := minion_stats(kind)
	var m2 := Minion.summon(pl, kind, pos, float(s["hp"]), float(s["dmg"]), {"dmg_taken": float(s["dmg_taken"]), "follow_m": float(s["follow_m"])})
	pl.minions.append(m2)
	pl.vm.play_cast("raise", false)
	return true


func _cast_plague(d: Dictionary) -> bool:
	var pos: Vector3 = d.get("_pos", aim_ground(f(d, "range", 25)))
	var r := f(d, "radius", 5.0)
	var tick := 0.5
	var follows := _mod(d, "follows")
	var ae := AreaEffect.create("plague", pos, {"faction": "player", "radius": r, "duration": f(d, "duration", 6) + Game.m("plague_duration_s"), "tick": tick,
		"hit": _ph("pm", f(d, "dps_pct", 40) * tick, "poison", {"kind": "aoe", "posture": 0.0, "ability": "plague_cloud"}),
		"buildup": {"poison": f(d, "poison_per_s", 30)}, "data": {"death_burst": _mod(d, "death_burst"), "burst_pct": f(d, "burst_pct", 60), "burst_radius": f(d, "burst_radius", 2.0)},
		"on_tick": func(a: AreaEffect, _dt: float):
			for e in Hits.actors_in(a.global_position, a.radius, "player"):
				if e.get("statuses") is StatusSet:
					(e.statuses as StatusSet).apply("plague", 0.8)
			if follows:
				var best: Node3D = null
				var bd := 14.0
				for e2 in Hits.hostiles_of("player"):
					var dd: float = e2.global_position.distance_to(a.global_position)
					if dd < bd:
						bd = dd
						best = e2
				a.follow = best
	})
	plague_areas.append(ae)
	Audio.play("poison_cloud", pos, 0.0)
	pl.vm.play_cast("plague", false)
	return true


func cycle_pact_mode() -> void:
	pact_mode = (pact_mode + 1) % PACT_MODES.size()
	Events.notify.emit(T.t("ability.pact_mode", [pact_mode_name()]), "info")
	Audio.ui("ui_page")


func _cast_pact(d: Dictionary) -> bool:
	var pool := _normal_minions()
	if pool.is_empty():
		for m in pl.minions:
			if is_instance_valid(m) and m.is_alive():
				pool.append(m)
	if pool.is_empty():
		_say("ability.no_minions")
		return false
	pool.sort_custom(func(x, y): return x.global_position.distance_to(pl.global_position) < y.global_position.distance_to(pl.global_position))
	var m: Node3D = pool[0]
	var kind := str(m.get("kind"))
	var was_temp: bool = m.get("temporary") == true
	var mp := m.global_position
	match PACT_MODES[pact_mode]:
		"heal":
			pl.heal(pl.max_hp() * f(d, "heal_pct", 0.3) * (1.0 + Game.m("pact_heal_pct")))
			pl.mana = min(pl.max_mana(), pl.mana + f(d, "mana", 50))
			FX.beam(mp + Vector3(0, 1, 0), pl.aim_point(), Color("#7FBF5A"), 0.3, 0.06)
			Audio.play("heal", pl.global_position, -2.0)
		"explode":
			var r := f(d, "explode_radius", 4.0)
			for e in Hits.actors_in(mp, r, "player"):
				_deliver(e, _ph("pm", f(d, "explode_pct", 200), "shadow", {"kind": "aoe", "posture": 25.0, "applies": ["ruin", f(d, "ruin_s", 4), DB.cfgf("damage.ruin_bonus", 0.2)], "ability": "pact_explode"}), mp)
			FX.burst(mp + Vector3(0, 1, 0), "shadow", 36, 0.14, 7.0)
			FX.ring(mp, r, Color("#5E7A4A"), 0.4)
			Audio.play("explosion", mp, 0.0, 0.8)
			pl.shake(0.2, 0.25)
		"barrier":
			pl.absorb = f(d, "barrier", 250) * (1.0 + Game.m("pact_barrier_pct"))
			pl.absorb_t = f(d, "barrier_s", 6)
			pl.absorb_reflect = 0.0
			shield_src = "pact"
			if shield_fx and is_instance_valid(shield_fx):
				shield_fx.end()
			shield_fx = AreaEffect.create("bubble", pl.global_position, {"faction": "player", "radius": 1.4, "duration": pl.absorb_t, "follow": pl, "keep_y": true, "color": "#3A4A30"})
			Audio.play("shadow_cast", pl.global_position, -2.0)
	if m.has_method("vanish"):
		m.vanish()
	pl.minions.erase(m)
	if _mod(d, "soul_refund") and pl.res:
		pl.res.add(1)
	if _mod(d, "recreate") and not was_temp:
		get_tree().create_timer(f(d, "recreate_s", 4.0), false).timeout.connect(func():
			if is_instance_valid(pl) and not pl.dead:
				var s := minion_stats(kind)
				var nm := Minion.summon(pl, kind, pl.global_position + pl.forward_flat() * 2.0, float(s["hp"]), float(s["dmg"]), {"dmg_taken": float(s["dmg_taken"]), "follow_m": float(s["follow_m"])})
				pl.minions.append(nm)
		)
	pl.vm.play_cast("pact", true)
	return true


func _cast_army(d: Dictionary) -> bool:
	var n := int(f(d, "skeletons", 8))
	var k := int(f(d, "knights", 2))
	var dur := f(d, "duration", 20) + Game.m("army_duration_s")
	var mult := f(d, "mult", 1.0)
	var ring := f(d, "ring_m", 8.0)
	army_ext = 0.0
	var total := n + k
	for i in range(total):
		var ang := TAU * float(i) / float(total) + randf_range(-0.1, 0.1)
		var p := pl.global_position + Vector3(cos(ang), 0, sin(ang)) * ring * randf_range(0.6, 1.0)
		var knight := i < k
		var hp := (600.0 if knight else 150.0) * mult * (1.0 + Game.m("minion_hp_pct"))
		var dmg := (120.0 if knight else 55.0) * mult * (1.0 + Game.m("minion_dmg_pct"))
		var m := Minion.summon(pl, "dead_knight" if knight else "army_skeleton", p, hp, dmg, {"temporary": true, "lifetime": dur, "attack_speed": 1.0 + f(d, "attack_speed", 0.3),
			"expire_pct": f(d, "expire_pct", 60), "posture": 80.0 if knight else 30.0, "dmg_taken": 1.0 + Game.m("minion_dmg_taken_pct"), "follow_m": 12.0})
		pl.minions.append(m)
		army.append(m)
	FX.ring(pl.global_position, ring, Color("#5E7A4A"), 0.6)
	FX.burst(pl.global_position + Vector3(0, 0.5, 0), "bone", 40, 0.12, 6.0)
	Audio.play("summon", pl.global_position, 2.0, 0.7)
	Audio.play("rock_fall", pl.global_position, -4.0, 0.7)
	pl.shake(0.3, 0.5)
	pl.vm.play_cast("army", false)
	return true


## Sombra dos Mortos: servos próximos recebem parte do dano do Necromante.
func share_with_minions(amount: float) -> float:
	if cls != "necromancer" or amount <= 0.0 or pl.res == null:
		return amount
	var sd: Dictionary = pl.res._passive("shadow_of_dead")
	if sd.is_empty():
		return amount
	var near: Node = null
	var best := 10.0
	for m in pl.minions:
		if is_instance_valid(m) and m.is_alive():
			var dd: float = m.global_position.distance_to(pl.global_position)
			if dd < best:
				best = dd
				near = m
	if near == null:
		return amount
	var part: float = min(amount * float(sd.get("share", 0.2)), float(sd.get("cap", 150)))
	if near.has_method("share_damage"):
		near.share_damage(part)
	return amount - part


# =============================================================== eventos de combate
func damage_taken_mult() -> float:
	return max(0.1, 1.0 + Game.m("dmg_taken_pct"))


## Postura do jogador durante a Investida Brutal é dobrada (sofre metade do dano de postura).
func posture_taken_mult() -> float:
	if str(act.get("kind", "")) == "charge":
		return 1.0 / f(act.get("d", {}), "posture_mult_during", 2.0)
	return 1.0


## Golpe acertou (chamado pelo combate do jogador para todo dano causado).
func on_hit(t: Object, h: Dictionary, _dealt: float) -> void:
	var ab := str(h.get("ability", ""))
	if ab == "piercing_shot":
		var d := data("archer_piercing_shot")
		if h.get("first_target", false) and _mod(d, "armor_crack"):
			var st: Variant = t.get("statuses")
			if st is StatusSet:
				(st as StatusSet).apply("cracked", f(d, "crack_s", 6), absf(f(d, "def_pct", -0.2)))
		if _mod(d, "weakpoint_reset") and float(h.get("weak", 1.0)) > 1.0:
			reset_cd("archer_piercing_shot")
			Events.notify.emit(T.t("ability.reset"), "good")
	if h.get("falcon_mark", false) and t is Node3D:
		var key := (t as Node).get_instance_id()
		if not falcon_marks.has(key):
			falcon_marks[key] = [t, 0]
		falcon_marks[key][1] = int(falcon_marks[key][1]) + 1
	# Fúria acumulada pelas habilidades do Guerreiro
	if cls == "warrior" and ab in ["steel_whirlwind", "seismic_slam", "brutal_charge"] and pl.res:
		pass


## Abate causado por um golpe do jogador.
func on_kill_by_hit(t: Object, h: Dictionary, t0: String) -> void:
	var ab := str(h.get("ability", ""))
	match ab:
		"fatal_cut":
			if _mod(data("rogue_fatal_cut"), "refund_on_kill") and pl.res:
				pl.res.add(float(h.get("combo_spent", 0)))
		"void_rift":
			var d := data("mage_void_rift")
			if _mod(d, "kill_refund"):
				pl.mana = min(pl.max_mana(), pl.mana + f(d, "kill_mana", 10))
				pl.add_macula(f(d, "kill_macula", -5), true)
		"blade_dance":
			dance_kills += 1
	if t0 == "fire" and Game.m("fire_kill_fireball_reset") > 0.0:
		fire_reset_t = Game.m("fire_kill_fireball_reset")
		cd["mage_fireball"] = 0.0
	if falcon_t > 0.0 and str(h.get("zone", "")) == "head":
		var fd := data("archer_falcon_eye")
		if _mod(fd, "headshot_extends"):
			falcon_t += f(fd, "per_kill_s", 1.0)


## Abate do jogador ou dos servos dele.
func on_kill(_e: Node) -> void:
	if fury_t > 0.0:
		var d := data("warrior_blood_fury")
		if _mod(d, "kill_extends") and fury_ext < f(d, "max_extend_s", 6):
			fury_t += f(d, "per_kill_s", 1.0)
			fury_ext += f(d, "per_kill_s", 1.0)
	if Game.m("flag_kill_speed_boost") > 0.0:
		pl.add_buff("kill_speed", {"move_speed_pct": 0.1}, 5.0)


## Qualquer morte de inimigo: explosões de morte (estilhaços, praga, Ceifador, Incendiário),
## fumaça e legião.
func _on_enemy_killed(e: Node, killer: Node) -> void:
	if pl == null or not is_instance_valid(pl) or not is_instance_valid(e) or not (e is Node3D):
		return
	var en := e as Node3D
	var pos := en.global_position + Vector3(0, 0.8, 0)
	var st: Variant = e.get("statuses")
	var ss: StatusSet = st if st is StatusSet else null
	var near_me: bool = en.global_position.distance_to(pl.global_position) < 60.0
	if not near_me:
		return
	# Nova Glacial Grau 5: congelados explodem em estilhaços
	if cls == "mage" and ss and ss.has("freeze"):
		var d := data("mage_frost_nova")
		if Game.ability_rank("mage_frost_nova") > 0 and _mod(d, "shatter"):
			for o in Hits.actors_in(en.global_position, f(d, "shatter_radius", 3.0), "player"):
				_deliver(o, _ph("pm", f(d, "shatter_pct", 60), "ice", {"kind": "aoe", "posture": 10.0, "ability": "shatter"}), pos)
			FX.burst(pos, "ice", 24, 0.1, 6.0)
			Audio.play("hit_ice", pos, 0.0, 0.8)
	# Incendiário: mortos queimando explodem
	if Game.m("burning_death_explosion_pct") > 0.0 and ss and ss.has("burn"):
		for o in Hits.actors_in(en.global_position, 2.0, "player"):
			_deliver(o, _ph("pm", Game.m("burning_death_explosion_pct"), "fire", {"kind": "aoe", "posture": 8.0, "ability": "burning_death"}), pos)
		FX.burst(pos, "fire", 20, 0.12, 5.0)
		Audio.play("fire_impact", pos, -2.0)
	# Ceifador (Necromante): mortos por veneno explodem
	if Game.m("poison_death_burst_pct") > 0.0 and ss and ss.has("poison"):
		for o in Hits.actors_in(en.global_position, 3.0, "player"):
			_deliver(o, _ph("pm", Game.m("poison_death_burst_pct"), "poison", {"kind": "aoe", "posture": 8.0, "buildup": {"poison": 20.0}, "ability": "reaper_burst"}), pos)
		FX.burst(pos, "poison", 24, 0.12, 5.0)
		Audio.play("poison_cloud", pos, -4.0, 1.4)
	# Nuvem de Praga Grau 3
	for a in plague_areas:
		if is_instance_valid(a) and not a.ended and bool(a.data.get("death_burst", false)) and _flat(a.global_position, en.global_position) < a.radius:
			var br := float(a.data.get("burst_radius", 2.0))
			for o in Hits.actors_in(en.global_position, br, "player"):
				_deliver(o, _ph("pm", float(a.data.get("burst_pct", 60)), "poison", {"kind": "aoe", "posture": 5.0, "ability": "plague_burst"}), pos)
			FX.burst(pos, "poison", 20, 0.1, 4.0)
			break
	# Cortina de Fumaça Grau 5: abate dentro da fumaça reduz a recarga para 10 s
	if smoke_area and is_instance_valid(smoke_area) and not smoke_area.ended and bool(smoke_area.data.get("kill_cd", false)) and not bool(smoke_area.data.get("reduced", false)):
		if _flat(smoke_area.global_position, en.global_position) < smoke_area.radius:
			smoke_area.data["reduced"] = true
			var d2 := data("rogue_smoke_screen")
			var full := cooldown_of("rogue_smoke_screen", d2)
			cd["rogue_smoke_screen"] = max(0.0, float(cd.get("rogue_smoke_screen", 0.0)) - (full - f(d2, "kill_cooldown", 10) * (1.0 - float(Game.stats.get("cdr", 0.0)))))
	# Exército dos Mortos Grau 5: abates da legião dão Alma e estendem a duração
	if killer and is_instance_valid(killer) and killer.get("temporary") == true and killer.get("minion_owner") == pl:
		var ad := data("necro_army_of_dead")
		if _mod(ad, "kills_extend"):
			if pl.res:
				pl.res.add(1)
			if army_ext < f(ad, "max_extend_s", 10):
				army_ext += f(ad, "per_kill_s", 1)
				for m in army:
					if is_instance_valid(m) and m.is_alive():
						m.lifetime = float(m.lifetime) + f(ad, "per_kill_s", 1)


func _on_player_damaged(_info: Dictionary) -> void:
	if pl == null or pl.dead:
		return
	# Mártir (Clérigo): abaixo de 25% de vida, +defesa por 6 s (1 vez a cada 60 s)
	if Game.m("martyr_def_pct") > 0.0 and martyr_cd <= 0.0 and pl.hp < pl.max_hp() * 0.25:
		martyr_cd = 60.0
		pl.add_buff("martyr", {"defense_pct": Game.m("martyr_def_pct")}, 6.0)
		Events.notify.emit(T.t("ability.martyr"), "good")
		FX.flash_light(pl.aim_point(), Color("#F2D27A"), 5.0, 0.4)


## Golpe fatal: Intercessão (Clérigo) e Rei dos Mortos (Necromante). Retorna true se evitou a morte.
func prevent_death() -> bool:
	if Game.m("intercession") > 0.0 and intercession_cd <= 0.0:
		intercession_cd = 120.0
		pl.hp = 1.0 + pl.max_hp() * 0.3
		pl.invuln_t = max(pl.invuln_t, 1.0)
		Events.notify.emit(T.t("ability.intercession"), "good")
		FX.flash_light(pl.aim_point(), Color("#FFF2C0"), 8.0, 0.8)
		FX.burst(pl.aim_point(), "light", 30, 0.1, 4.0)
		Audio.play("light_impact", pl.global_position)
		return true
	if Game.m("king_of_dead") > 0.0 and king_cd <= 0.0:
		king_cd = 180.0
		for m in pl.minions.duplicate():
			if is_instance_valid(m) and m.is_alive():
				var mp: Vector3 = m.global_position
				for e in Hits.actors_in(mp, 3.0, "player"):
					_deliver(e, _ph("pm", 60.0, "shadow", {"kind": "aoe", "posture": 15.0, "ability": "king_of_dead"}), mp)
				FX.burst(mp + Vector3(0, 1, 0), "shadow", 24, 0.12, 5.0)
				if m.has_method("vanish"):
					m.vanish()
		pl.minions.clear()
		pl.hp = pl.max_hp() * 0.3
		pl.invuln_t = max(pl.invuln_t, 1.5)
		Events.notify.emit(T.t("ability.king_of_dead"), "good")
		FX.flash_light(pl.aim_point(), Color("#7FBF5A"), 8.0, 0.8)
		Audio.play("summon", pl.global_position, 0.0, 0.6)
		return true
	return false


## Espora Oca: uma esquiva a cada X s não gasta stamina.
func free_dodge() -> bool:
	var s := Game.m("free_dodge_s")
	if s <= 0.0 or free_dodge_t > 0.0:
		return false
	free_dodge_t = s
	return true


## Ao trocar de região ou morrer: limpa ações e efeitos ligados ao mundo.
func reset_world() -> void:
	act = {}
	_cancel_aim()
	traps.clear()
	plague_areas.clear()
	army.clear()
	smoke_area = null
	shield_fx = null
	Hits.world_time = 1.0
