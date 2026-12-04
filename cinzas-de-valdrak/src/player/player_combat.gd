## Combate do jogador (seções 6.6, 7.6, 8.6, 8A.5, 8B.5, 8C.5 e 9): ataques leves em combo e pesados
## carregados, bloqueio, aparar, golpe de escudo, chute, arco (tensão, queda, tiro na cabeça, tipos de
## flecha, respiração contida), besta (recarga), magias básicas (Míssil Arcano, Rajada Carregada, Raio
## Divino, Esfera de Luz, Estilhaço de Osso, Sopro Sombrio), mão secundária (grimório, orbe, guarda
## cruzada, comando dos servos), facas, pedras, bombas, finalizações e assassinatos.
## Todo golpe do jogador passa por deliver(), que soma os bônus contra o alvo e aplica os efeitos.
class_name PlayerCombat
extends Node

var pl: Player
var cls := ""
var basic: Dictionary = {}
var main_it: Dictionary = {}
var off_it: Dictionary = {}
var wdef: Dictionary = {}
var odef: Dictionary = {}
var wtype := ""
var otype := ""
var cat := "unarmed"
var style := "melee"            # melee, bow, crossbow, mage, cleric_staff, necro
var profile: Dictionary = {}
# corpo a corpo
var phase := ""                 # windup, active, recovery
var phase_t := 0.0
var swing: Dictionary = {}
var swing_hits: Array = []
var combo_i := 0
var combo_t := 0.0
var queued: Dictionary = {}
var holding := false
var hold_t := 0.0
var charging_heavy := false
# defesa
var blocking := false
var block_t := 0.0
var block_lock := 0.0
var block_toggle := false
var parried_now := false
# distância
var aiming := false
var draw_t := 0.0
var held_breath := false
var sway := Vector2.ZERO
var _sway_clock := 0.0
var fire_cd := 0.0
var _missile_n := 0          # disparos de Míssil Arcano (bônus de conjunto: 1 extra a cada 5)
var reload_t := 0.0
var loaded := true
var ammo := ""
var charging_spell := false
var spell_charge := 0.0
# outros
var recent_attack_t := 99.0
var parry_next := 0.0
var grimoire_on := false
var command_t := -1.0
var marker: MeshInstance3D
var busy_t := 0.0
var free_spell_t := 0.0
var next_hit_bonus := 0.0       # Passo das Sombras (Ladino)
var next_hit_t := 0.0
var first_hit_mult := 1.0       # Cortina de Fumaça (Ladino)
var _wall_clang := false


func _ready() -> void:
	pl = get_parent() as Player
	marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 0.05
	marker.mesh = cm
	marker.material_override = Shaders.glow_mat(Color("#7FBF5A"), 2.0)
	marker.visible = false
	marker.top_level = true
	add_child(marker)
	refresh()


## Relê o equipamento ativo e define o estilo de ataque.
func refresh() -> void:
	cls = str(Game.state["player"]["class_id"])
	basic = DB.classes.get(cls, {}).get("basic_attacks", {})
	main_it = Game.inv.active_main()
	off_it = Game.inv.active_off()
	wdef = ItemGen.def_of(main_it) if not main_it.is_empty() else {}
	odef = ItemGen.def_of(off_it) if not off_it.is_empty() else {}
	wtype = str(main_it.get("type", ""))
	otype = str(off_it.get("type", ""))
	cat = "unarmed" if main_it.is_empty() else ItemGen.weapon_category(main_it)
	match cat:
		"bow":
			style = "bow"
		"crossbow":
			style = "crossbow"
		"staff", "wand":
			style = {"mage": "mage", "cleric": "cleric_staff", "necromancer": "necro"}.get(cls, "melee")
		_:
			style = "melee"
	var profiles: Dictionary = DB.raw.get("weapons", {}).get("speed_profiles", {})
	profile = profiles.get(str(wdef.get("speed", "medium")), {"windup": 0.15, "active": 0.12, "recovery": 0.25, "heavy_scale": 1.0})
	if cat == "unarmed":
		profile = profiles.get("fast", profile)
	if style in ["bow", "crossbow"]:
		_validate_ammo()
	_cancel_all()


# =============================================================== consultas
func move_mult() -> float:
	var m := 1.0
	if blocking:
		m *= DB.cfgf("player.block_move_mult", 0.5)
		if _offhand_mode() == "shield":
			m *= 1.0 - float(odef.get("block_speed_penalty", 0.0))
	if aiming:
		m *= DB.cfgf("player.aim_bow_move_mult", 0.6)
	if charging_spell or charging_heavy:
		m *= DB.cfgf("player.charge_spell_move_mult", 0.7)
	if phase == "active":
		m *= 0.8
	return m


func fov_offset() -> float:
	var z: Dictionary = DB.cfg("player.aim_zoom", {})
	if aiming and style == "bow" and draw_t >= _draw_time():
		return float(z.get("bow_held_breath", -15)) if held_breath else float(z.get("bow_full", -8))
	if charging_spell:
		return float(z.get("spell_charge", -4)) * clamp(spell_charge, 0.0, 1.0)
	if style == "crossbow" and Input.is_action_pressed("block"):
		return float(z.get("bow_full", -8))
	return 0.0


func aiming_zoom() -> bool:
	return fov_offset() < -1.0


func can_hold_torch() -> bool:
	return true


func is_busy() -> bool:
	return busy_t > 0.0 or phase in ["windup", "active"]


func main_power_kind() -> String:
	match cls:
		"archer":
			return "pd"
		"mage", "necromancer":
			return "pm"
		"cleric":
			return "pf_pm"
	return "pf"


# =============================================================== laço
func _physics_process(delta: float) -> void:
	if pl == null or not Game.playing:
		return
	recent_attack_t += delta
	fire_cd = max(0.0, fire_cd - delta)
	block_lock = max(0.0, block_lock - delta)
	free_spell_t = max(0.0, free_spell_t - delta)
	if next_hit_t > 0.0:
		next_hit_t -= delta
		if next_hit_t <= 0.0:
			next_hit_bonus = 0.0
	combo_t -= delta
	if combo_t <= 0.0:
		combo_i = 0
	if pl.dead:
		_cancel_all()
		return
	_update_reload(delta)
	_update_phase(delta)
	_update_grimoire(delta)
	if busy_t > 0.0:
		busy_t -= delta
		return
	var can_act: bool = pl.input_enabled and not pl.statuses.incapacitated() and pl.stagger_t <= 0.0 and pl.dodge_t <= 0.0 and pl.mantle_t < 0.0 and pl.using_item == "" and not pl.swimming and not pl.noclip
	if pl.abil and pl.abil.blocks_basic():
		can_act = false
	if not can_act:
		if blocking:
			_set_block(false)
		if aiming or charging_spell or charging_heavy or holding:
			_cancel_charge()
		marker.visible = false
		return
	if Input.is_action_just_pressed("reload"):
		_reload_pressed()
	_input_offhand(delta)
	_input_attack(delta)


func _update_phase(delta: float) -> void:
	if phase == "":
		return
	phase_t -= delta
	if phase == "active":
		_sweep()
	if phase == "recovery" and not queued.is_empty() and phase_t < float(swing.get("recovery", 0.3)) * 0.55:
		var q := queued
		queued = {}
		phase = ""
		_start_swing(q)
		return
	if phase_t > 0.0:
		return
	match phase:
		"windup":
			phase = "active"
			phase_t = float(swing.get("active", 0.1))
			_wall_clang = false
			Audio.play("swing_heavy" if swing.get("heavy", false) else "swing", pl.global_position, -4.0, randf_range(0.9, 1.1))
			_sweep()
		"active":
			phase = "recovery"
			phase_t = float(swing.get("recovery", 0.25))
			_after_swing()
		"recovery":
			phase = ""
			swing = {}
			if not queued.is_empty():
				var q2 := queued
				queued = {}
				_start_swing(q2)


# =============================================================== entrada de ataque
func _input_attack(delta: float) -> void:
	var pressed := Input.is_action_just_pressed("attack")
	var held := Input.is_action_pressed("attack")
	var released := Input.is_action_just_released("attack")
	match style:
		"bow":
			_bow_input(delta, pressed, held, released)
		"crossbow":
			_crossbow_input(pressed)
		"mage", "cleric_staff", "necro":
			_caster_input(delta, pressed, held, released)
		_:
			_melee_input(delta, pressed, held, released)


func _melee_input(delta: float, pressed: bool, held: bool, released: bool) -> void:
	var hmin := DB.cfgf("player.heavy_attack.charge_min", 0.4)
	var hmax := DB.cfgf("player.heavy_attack.charge_max", 1.0)
	if pressed:
		var sp := special_target()
		if not sp.is_empty() and str(sp[1]) == "assassinate":
			do_special()
			return
		if blocking and _offhand_mode() == "shield":
			_shield_bash()
			return
		holding = true
		hold_t = 0.0
	if not holding:
		return
	if held:
		hold_t += delta
		if hold_t >= hmin * 0.6 and not charging_heavy and phase in ["", "recovery"]:
			if phase == "recovery":
				phase = ""
				swing = {}
			charging_heavy = true
			pl.vm.play_charge(true)
	if released or not held:
		holding = false
		if charging_heavy:
			charging_heavy = false
			pl.vm.play_charge(false)
			var k: float = clamp((hold_t - hmin) / max(hmax - hmin, 0.05), 0.0, 1.0)
			_request_swing(_build_swing(true, k))
		else:
			_request_swing(_build_swing(false, 0.0))


func _request_swing(sw: Dictionary) -> void:
	if sw.is_empty():
		return
	if phase == "":
		_start_swing(sw)
	else:
		queued = sw


## Conjunto de golpes da arma atual (dados de classes.json, basic_attacks).
func _moveset() -> Dictionary:
	var ms: Dictionary = {}
	match cls:
		"warrior":
			if wtype in ["greatsword", "waraxe", "warhammer"]:
				ms = basic.get("two_handed", {})
			else:
				ms = basic.get(wtype, {})
		"archer":
			ms = basic.get("dagger", {})
		"rogue":
			ms = basic.get("dual", {})
		"cleric":
			if wtype in ["mace", "warhammer"]:
				ms = basic.get("mace", {})
	if cat == "unarmed":
		ms = {"light": [1.0, 1.0], "heavy": [1.3, 1.6], "light_anims": ["jab", "jab_left"], "heavy_anim": "kick", "kick": true}
	if ms.is_empty():
		ms = {"light": [1.0, 1.15], "heavy": [1.5, 2.2], "light_anims": ["diag", "diag_rev"], "heavy_anim": "vertical"}
	return ms


func _dual() -> bool:
	return not off_it.is_empty() and str(off_it.get("kind", "")) == "weapon"


func _build_swing(heavy: bool, k: float) -> Dictionary:
	var ms := _moveset()
	var spd := float(Game.stats.get("attack_speed", 1.0))
	if pl.exhausted_t > 0.0 or pl.stamina <= 0.5:
		spd *= 1.0 - DB.cfgf("stamina.exhausted_attack_slow", 0.3)
	var pmult := float(ms.get("posture_mult", wdef.get("posture_mult", 1.0)))
	var reach := float(wdef.get("reach", 1.4)) + 0.2
	var sw := {"heavy": heavy, "power": "pf", "type": str(wdef.get("damage_type", "impact")), "reach": reach,
		"angle": 80.0, "max_targets": int(wdef.get("max_targets", 1)), "extra": {}}
	if sw["type"] == "magic":
		sw["type"] = "impact"
	if cat == "unarmed":
		sw["type"] = "impact"
		sw["reach"] = 1.4
	var cost := 0.0
	var anims: Array = ms.get("light_anims", ["diag"])
	if heavy:
		var hv: Array = ms.get("heavy", [1.5, 2.2])
		sw["pct"] = lerp(float(hv[0]), float(hv[1]), k) * 100.0
		sw["anim"] = str(ms.get("heavy_anim", "vertical"))
		cost = float(ms.get("heavy_stamina", wdef.get("stamina_heavy", 25)))
		var mt := 1.0
		if cls == "warrior" and pl.res:
			mt += float(pl.res._passive("military_training").get("heavy_posture_pct", 0.0))
		sw["posture"] = DB.cfgf("posture.heavy", 25) * pmult * mt
		sw["windup"] = 0.08
		sw["active"] = DB.cfgf("player.heavy_attack.strike", 0.15)
		sw["recovery"] = DB.cfgf("player.heavy_attack.recovery", 0.45) * float(profile.get("heavy_scale", 1.0)) / spd
		sw["angle"] = 70.0 if str(sw["anim"]) in ["vertical", "overhead", "thrust", "double_thrust"] else 110.0
		if ms.has("heavy_bleed"):
			sw["extra"]["buildup"] = {"bleed": float(ms["heavy_bleed"])}
		if ms.has("heavy_push"):
			sw["extra"]["knockback"] = float(ms["heavy_push"])
		if ms.get("heavy_knockdown_goblin", false):
			sw["knockdown_goblin"] = true
		if ms.has("heavy_vs_stunned"):
			sw["extra"]["vs_stunned"] = float(ms["heavy_vs_stunned"])
		if ms.has("heavy_wave_m"):
			sw["wave"] = [float(ms["heavy_wave_m"]), float(ms.get("heavy_wave_light", 0.4))]
		if ms.get("kick", false):
			sw["extra"]["knockback"] = 2.0
			sw["type"] = "impact"
			sw["pct"] = 60.0
			cost = 15.0
	else:
		var lt: Array = ms.get("light", [1.0])
		var i := combo_i % lt.size()
		sw["pct"] = float(lt[i]) * 100.0
		sw["anim"] = str(anims[i % anims.size()])
		var ls: Variant = ms.get("light_stamina", ms.get("stamina", wdef.get("stamina_light", 12)))
		if typeof(ls) == TYPE_ARRAY:
			cost = float((ls as Array)[i % (ls as Array).size()])
		else:
			cost = float(ls)
		sw["posture"] = DB.cfgf("posture.light", 10) * pmult
		sw["windup"] = float(profile.get("windup", 0.15)) / spd
		sw["active"] = float(profile.get("active", 0.12))
		sw["recovery"] = float(profile.get("recovery", 0.25)) / spd
		if str(sw["anim"]) in ["horiz", "horiz_rev", "cross"]:
			sw["angle"] = 110.0
		sw["combo_i"] = i
		if i == lt.size() - 1:
			sw["finisher"] = true
	if pl.abil:
		cost *= pl.abil.attack_stamina_mult()
	sw["cost"] = cost
	if cls == "rogue" and _dual():
		sw["hand"] = "left" if str(sw["anim"]) in ["left"] else "right"
	return sw


func _start_swing(sw: Dictionary) -> void:
	if pl.stamina <= 0.5 and float(sw.get("cost", 0.0)) > 0.0:
		Events.notify.emit(T.t("combat.no_stamina"), "bad")
		return
	pl._use_stamina(float(sw.get("cost", 0.0)), true)
	swing = sw
	swing_hits = []
	phase = "windup"
	phase_t = float(sw.get("windup", 0.15))
	recent_attack_t = 0.0
	pl.last_combat_t = min(pl.last_combat_t, 3.0)
	if not sw.get("heavy", false):
		combo_i += 1
		combo_t = float(sw.get("recovery", 0.25)) + float(sw.get("windup", 0.15)) + 0.6
	else:
		combo_i = 0
	pl.vm.play_swing(str(sw.get("anim", "diag")), float(sw["windup"]), float(sw["active"]), float(sw["recovery"]), bool(sw.get("heavy", false)), str(sw.get("hand", "right")))


## Durante a fase ativa: quem estiver no arco do golpe é atingido (cada alvo uma vez).
func _sweep() -> void:
	if swing.is_empty():
		return
	var dir := pl.look_dir()
	var reach := float(swing.get("reach", 2.0))
	var targets: Array = Hits.cone(pl.global_position, dir, reach, float(swing.get("angle", 80.0)), "player")
	for t in targets:
		if swing_hits.size() >= int(swing.get("max_targets", 1)):
			break
		if t in swing_hits:
			continue
		var ty: float = t.global_position.y
		var th := float(t.get("height")) if t.get("height") != null else 1.8
		# alcance vertical: a mira precisa estar mais ou menos na altura do alvo
		var aim_y := pl.eye().y + dir.y * reach
		if aim_y < ty - 1.0 or aim_y > ty + th + 1.0:
			continue
		swing_hits.append(t)
		_melee_hit(t)
	if not swing.has("_broke"):
		swing["_broke"] = true
		var p := pl.eye() + dir * reach * 0.8
		Hits.hit_breakables(p, 0.6, Hits.player_hit("pf", float(swing.get("pct", 100.0)), str(swing.get("type", "impact")), {"kind": "melee"}))
	if swing_hits.is_empty() and not _wall_clang:
		var q := PhysicsRayQueryParameters3D.create(pl.eye(), pl.eye() + dir * (reach - 0.2), 1)
		q.exclude = [pl.get_rid()]
		var r := pl.get_world_3d().direct_space_state.intersect_ray(q)
		if not r.is_empty() and not (r["collider"] is Destroyable):
			_wall_clang = true
			FX.burst(r["position"], "spark", 6, 0.05, 2.0)
			Audio.play("hit_stone", r["position"], -6.0)
			pl.shake(0.05, 0.08)


func _melee_hit(t: Node) -> void:
	var sw := swing
	var heavy: bool = sw.get("heavy", false)
	var extra: Dictionary = (sw.get("extra", {}) as Dictionary).duplicate(true)
	extra["kind"] = "melee"
	extra["posture"] = float(sw.get("posture", 10.0))
	extra["dir"] = pl.look_dir()
	extra["heavy"] = heavy
	var bu: Dictionary = extra.get("buildup", {})
	_weapon_buildup(bu)
	if not bu.is_empty():
		extra["buildup"] = bu
	if heavy and sw.get("knockdown_goblin", false) and str(t.get("family")) == "goblin":
		extra["knockdown"] = DB.cfgf("posture.player_knockdown_s", 1.5)
	var h := Hits.player_hit("pf", float(sw.get("pct", 100.0)), str(sw.get("type", "impact")), extra)
	if not heavy and pl.res and pl.res.id == "fury":
		h["mult"] = float(h["mult"]) * (1.0 + pl.res.threshold_v("light_dmg_pct"))
	h["pos"] = _contact_point(t)
	if t.has_method("weak_mult_at"):
		var wk: Array = t.weak_mult_at(h["pos"], h)
		h["weak"] = 1.0 + (float(wk[0]) - 1.0) * 0.5
		h["zone"] = wk[1]
	var dealt := deliver(t, h)
	_extra_packets(t, h, dealt)
	var hs := "heavy" if heavy else "light"
	if h.get("crit", false) or float(h.get("weak", 1.0)) > 1.0:
		hs = "crit_weak"
	pl.hitstop(DB.cfgf("player.hitstop." + hs, 0.04))
	var shk: Array = DB.cfg("player.shake.heavy_hit" if heavy else "player.shake.light_hit", [0.05, 0.1])
	pl.shake(float(shk[0]), float(shk[1]))
	pl.vm.recoil(0.6 if heavy else 0.35)
	Game.inv.damage_durability("weapon", DB.cfgf("durability.weapon_hit", 0.2))
	if pl.res:
		match pl.res.id:
			"fury":
				pl.res.gain("heavy_hit" if heavy else "hit")
			"combo":
				if not heavy:
					pl.res.gain("light_hit", {"target": t})
			"faith":
				pl.res.gain("mace_hit" if wtype in ["mace", "warhammer"] else "melee_hit")


## Efeitos depois do golpe ativo: onda de luz do Clérigo no pesado.
func _after_swing() -> void:
	if swing.has("wave"):
		var wv: Array = swing["wave"]
		var dir := pl.forward_flat()
		var origin := pl.global_position + dir * 0.8
		FX.telegraph_rect(origin, dir, float(wv[0]) + 0.5, 1.6, 0.25)
		FX.burst(origin + dir * 1.2 + Vector3(0, 0.3, 0), "light", 14, 0.1, 3.0)
		for t in Hits.strip(origin, dir, float(wv[0]) + 0.5, 1.6, "player"):
			var h := Hits.player_hit("pf", float(swing.get("pct", 150.0)) * float(wv[1]), "light", {"kind": "melee", "posture": 5.0})
			h["pos"] = t.aim_point()
			deliver(t, h)


func _contact_point(t: Node) -> Vector3:
	var c: Vector3 = t.aim_point() if t.has_method("aim_point") else (t as Node3D).global_position
	var o := pl.eye()
	var d := pl.look_dir()
	var p: Vector3 = o + d * max(0.0, (c - o).dot(d))
	var base: Vector3 = (t as Node3D).global_position
	var th := float(t.get("height")) if t.get("height") != null else 1.8
	var r := float(t.get("radius")) if t.get("radius") != null else 0.4
	var off := Vector2(p.x - base.x, p.z - base.z).limit_length(r)
	return Vector3(base.x + off.x, clamp(p.y, base.y + 0.15, base.y + th), base.z + off.y)


## Acúmulos de estado da arma: sangramento da arma, afixos, óleos e talentos.
func _weapon_buildup(bu: Dictionary) -> void:
	var b := float(wdef.get("bleed_buildup", 0.0)) + Game.m("bleed_buildup")
	if b > 0.0:
		bu["bleed"] = float(bu.get("bleed", 0.0)) + b
	var p := Game.m("poison_buildup")
	if p > 0.0:
		bu["poison"] = float(bu.get("poison", 0.0)) + p
	if Game.m("melee_light_burn") > 0.0:
		bu["burn"] = float(bu.get("burn", 0.0)) + Game.m("melee_light_burn")
	_scale_buildup(bu)


func _scale_buildup(bu: Dictionary) -> void:
	for s in bu.keys():
		var k := Game.m(str(s) + "_buildup_pct")
		if k != 0.0:
			bu[s] = float(bu[s]) * (1.0 + k)


## Dano elemental extra da arma (afixos "add_*", óleos) e Dano Sagrado do Clérigo.
func _extra_packets(t: Node, h: Dictionary, dealt: float) -> void:
	if not is_instance_valid(t) or not t.has_method("is_alive") or not t.is_alive():
		return
	for typ in ["fire", "ice", "light", "lightning", "shadow"]:
		var v := Game.m("add_" + typ)
		if v <= 0.0:
			continue
		var bu := {}
		if typ == "fire":
			bu["burn"] = 6.0
		elif typ == "ice":
			bu["freeze"] = 6.0
		t.take_hit({"amount": v, "type": typ, "level": Game.level(), "source": pl, "faction": "player",
			"mult": 1.0 + Hits.damage_bonus([typ, typ], "melee"), "posture": 0.0, "kind": "melee_add", "no_flinch": true,
			"pos": h.get("pos", t.aim_point()), "buildup": bu})
		if not t.is_alive():
			return
	if cls == "cleric" and dealt > 0.0:
		var fam := str(t.get("family"))
		if fam in ["undead", "corrupted"] or t.get("maculate") == true:
			t.take_hit({"amount": dealt * 0.2, "type": "light", "level": Game.level(), "source": pl, "faction": "player",
				"mult": 1.0, "posture": 0.0, "kind": "melee_add", "no_flinch": true, "dot": true, "true_dot": true, "pos": h.get("pos", t.aim_point())})


# =============================================================== entrega do golpe
## Aplica um golpe do jogador ao alvo com os bônus contra ele e dispara os efeitos ao acertar.
func deliver(t: Object, h: Dictionary) -> float:
	if t == null or not is_instance_valid(t):
		return 0.0
	var tb := Hits.target_bonus(t, h)
	if parry_next > 0.0 and str(h.get("kind", "")) == "melee":
		tb += parry_next
		parry_next = 0.0
	if next_hit_bonus > 0.0 and str(h.get("kind", "")) in ["melee", "ranged"]:
		tb += next_hit_bonus
		next_hit_bonus = 0.0
	var mult := float(h.get("mult", 1.0)) * (1.0 + tb)
	if first_hit_mult > 1.0 and not h.get("dot", false):
		mult *= first_hit_mult
		first_hit_mult = 1.0
	h["mult"] = mult
	var st: Variant = t.get("statuses")
	if Hits.split_type(str(h.get("type", "")))[0] == "lightning" and Game.m("frozen_lightning_crit") > 0.0 and st is StatusSet and (st as StatusSet).has("freeze"):
		h["crit"] = true
	var was_alive: bool = t.is_alive() if t.has_method("is_alive") else true
	var was_stunned: bool = st is StatusSet and ((st as StatusSet).has("stun") or (st as StatusSet).has("broken"))
	var dealt: float = t.take_hit(h)
	if not h.get("dot", false):
		recent_attack_t = 0.0
		pl.last_combat_t = 0.0
	if dealt > 0.0:
		_on_damage(t, h, dealt)
	if was_alive and t.has_method("is_alive") and not t.is_alive():
		_on_kill(t, h, was_stunned)
	return dealt


func _on_damage(t: Object, h: Dictionary, dealt: float) -> void:
	var stats: Dictionary = Game.state["stats"]
	stats["max_damage"] = max(float(stats.get("max_damage", 0)), dealt)
	var t0: String = Hits.split_type(str(h.get("type", "")))[0]
	var ls := Game.m("lifesteal")
	if pl.abil:
		ls += pl.abil.lifesteal_bonus()
	if t0 == "shadow":
		ls += Game.m("shadow_lifesteal")
	if str(h.get("ability", "")) == "arcane_missile":
		ls += Game.m("missile_lifesteal")
	if ls > 0.0 and not h.get("dot", false):
		pl.heal(dealt * ls)
	var kind := str(h.get("kind", ""))
	var st: Variant = t.get("statuses")
	if st is StatusSet:
		var ss: StatusSet = st
		# Lâmina Envenenada (Ladino)
		if Game.m("poison_proc_chance") > 0.0 and kind == "melee" and randf() < Game.m("poison_proc_chance"):
			ss.add("poison", 30.0)
		# Choque do orbe e da Tempestade Interior (Mago)
		if t0 == "lightning" and cls == "mage":
			var ch := ItemGen.offhand_value(off_it, "values") if otype == "orb" else 0.0
			if randf() < ch:
				var stun_s := 1.0 if randf() < Game.m("shock_stun_chance") else 0.3
				ss.apply("stun", stun_s)
				FX.lightning((t as Node3D).global_position + Vector3(0, 2.2, 0), (t as Node3D).global_position + Vector3(0, 0.5, 0))
		# Contágio (Necromante): o Veneno se espalha
		var bu: Dictionary = h.get("buildup", {})
		if bu.has("poison") and Game.m("poison_spread") > 0.0 and t is Node3D:
			for o in Hits.actors_in((t as Node3D).global_position, 3.0, "player"):
				if o != t and o.get("statuses"):
					o.statuses.add("poison", float(bu["poison"]) * Game.m("poison_spread"))
	# Sorte de Ladrão
	if Game.m("steal_chance") > 0.0 and kind == "melee" and t is Node and not (t as Node).has_meta("stolen") and randf() < Game.m("steal_chance"):
		(t as Node).set_meta("stolen", true)
		var loot: Array = (t.get("def") as Dictionary).get("loot", []) if t.get("def") is Dictionary else []
		if not loot.is_empty():
			var l: Dictionary = loot[randi() % loot.size()]
			Game.inv.add(str(l.get("item", "")), 1)
		else:
			Game.inv.add_gold(randi_range(3, 12))
		Events.notify.emit(T.t("combat.stolen"), "loot")
	if pl.res:
		match pl.res.id:
			"focus":
				if kind == "ranged":
					pl.res.gain("arrow_hit")
					if h.get("crit", false) or float(h.get("weak", 1.0)) > 1.0:
						pl.res.gain("crit_or_weak")
			"souls":
				if str(h.get("ability", "")) == "bone_shard":
					var chance := float(basic.get("bone_shard", {}).get("soul_chance", 0.1)) * (1.0 + Game.m("soul_chance_pct"))
					if randf() < chance:
						pl.res.add(1)
	if pl.abil:
		pl.abil.on_hit(t, h, dealt)


func _on_kill(t: Object, h: Dictionary, was_stunned: bool) -> void:
	var t0: String = Hits.split_type(str(h.get("type", "")))[0]
	if pl.res:
		if pl.res.id == "focus" and str(h.get("zone", "")) == "head" and str(h.get("kind", "")) == "ranged":
			pl.res.gain("headshot_kill")
		if pl.res.id == "fury" and was_stunned and Game.m("stunned_kill_fury") > 0.0:
			pl.res.add(Game.m("stunned_kill_fury"))
	if pl.abil:
		pl.abil.on_kill_by_hit(t, h, t0)


# =============================================================== bloqueio e mão secundária
## O que o botão direito faz com o equipamento atual.
func _offhand_mode() -> String:
	match style:
		"bow", "crossbow":
			return "aim"
		"necro":
			return "command"
		"mage":
			if otype == "grimoire":
				return "grimoire"
			if otype == "orb":
				return "orb"
			return "weapon"
		"cleric_staff":
			return "weapon"
	if cls == "rogue" and cat != "unarmed":
		return "cross"
	if odef.has("block_reduction") and not pl.torch_on:
		return "shield"
	return "weapon"


func _input_offhand(delta: float) -> void:
	var mode := _offhand_mode()
	var want := Input.is_action_pressed("block")
	if Settings.gb("controls", "toggle_block") and mode in ["shield", "cross", "weapon", "grimoire"]:
		if Input.is_action_just_pressed("block"):
			block_toggle = not block_toggle
		want = block_toggle
	match mode:
		"orb":
			if Input.is_action_just_pressed("block"):
				_orb_spark()
			return
		"command":
			_command_input(delta)
			return
		"aim":
			held_breath = want and aiming and draw_t >= _draw_time() and pl.stamina > 1.0
			if held_breath:
				pl._use_stamina(DB.cfgf("stamina.held_breath_per_s", 12) * (1.0 + Game.m("held_breath_cost_pct")) * delta, true)
			return
		"grimoire":
			grimoire_on = want and pl.mana > 1.0 and phase == "" and not charging_spell
			pl.vm.play_block(grimoire_on)
			return
	if want and not blocking and block_lock <= 0.0 and phase in ["", "recovery"] and not aiming and not charging_heavy:
		if phase == "recovery":
			phase = ""
			swing = {}
		_set_block(true)
	elif not want and blocking:
		if block_t < parry_window() and not parried_now:
			block_lock = DB.cfgf("block.parry_fail_lockout_s", 0.3)
		_set_block(false)
	if blocking:
		block_t += delta


func _set_block(on: bool) -> void:
	blocking = on
	block_t = 0.0
	parried_now = false
	pl.vm.play_block(on)
	if on:
		Audio.play("block_raise", pl.global_position, -10.0)


func parry_window() -> float:
	var w := DB.cfgf("block.parry_window_s", 0.15)
	match _offhand_mode():
		"shield":
			w = float(odef.get("parry_window", w))
		"cross":
			w = float(basic.get("cross_guard", {}).get("parry_window", 0.2))
		"weapon":
			w = 0.1
	return w * Game.difficulty_v("window_mult", 1.0)


func parry_window_open() -> bool:
	return blocking and block_t <= parry_window()


func block_reduction(t0: String = "slash") -> float:
	var phys := t0 in Stats.PHYS
	match _offhand_mode():
		"shield":
			var r := float(odef.get("block_reduction", 0.9))
			return r if phys else r * 0.6
		"cross":
			return float(basic.get("cross_guard", {}).get("block", 0.5))
	return DB.cfgf("stamina.weapon_block_reduction", 0.4) * (1.0 if phys else 0.5)


func block_stability() -> float:
	match _offhand_mode():
		"shield":
			return ItemGen.offhand_value(off_it, "stability")
		"cross":
			return 30.0
	return DB.cfgf("stamina.weapon_block_stability", 20)


func on_parry() -> void:
	parried_now = true
	pl.vm.play_parry()
	Audio.play("parry", pl.global_position, 0.0, randf_range(1.0, 1.1))
	pl.hitstop(DB.cfgf("player.hitstop.parry", 0.12))
	FX.flash_light(pl.eye() + pl.look_dir(), Color.WHITE, 4.0, 0.12)
	if Game.main and Game.main.has_method("fx"):
		Game.main.fx("flash_white", 0.12)
	parry_next = Game.m("parry_next_hit_pct")
	if pl.res:
		match pl.res.id:
			"faith":
				pl.res.gain("parry")
				pl.heal(pl.max_hp() * float(basic.get("shield", {}).get("parry_heal_pct", 0.03)))
			"combo":
				pl.res.add(float(basic.get("cross_guard", {}).get("parry_combo", 2)))
	# bônus de 4 peças do conjunto (armors.json): "Aparar restaura 10% da vida máxima"
	if Game.m("flag_parry_heal") > 0.0:
		pl.heal(pl.max_hp() * 0.10)


func on_blocked(raw: float) -> void:
	pl.vm.play_block_hit()
	Audio.play("block_hit", pl.global_position, -2.0, randf_range(0.9, 1.1))
	FX.burst(pl.eye() + pl.look_dir() * 0.8, "spark", 8, 0.06, 2.5)
	pl.shake(0.06, 0.1)
	if _offhand_mode() == "shield":
		Game.inv.damage_durability("shield", DB.cfgf("durability.shield_block", 0.5))
	else:
		Game.inv.damage_durability("weapon", DB.cfgf("durability.weapon_block", 1.0))
	if raw > pl.max_hp() * 0.25:
		pl.hitstop(0.05)


func guard_broken() -> void:
	_set_block(false)
	block_lock = DB.cfgf("block.guard_break_s", 1.2)
	pl.vm.play_guard_break()
	Audio.play("guard_break", pl.global_position)


func grimoire_shield_active() -> bool:
	return grimoire_on and pl.mana > 0.0


func absorb_with_grimoire(amount: float) -> float:
	var cap := float(basic.get("grimoire_shield", {}).get("absorb_pm_pct", 30)) / 100.0 * Hits.power("pm")
	var used: float = min(amount, cap)
	FX.burst(pl.eye() + pl.look_dir() * 0.7, "shadow", 8, 0.06, 2.0)
	Audio.play("shadow_absorb", pl.global_position, -4.0)
	return amount - used


func _update_grimoire(delta: float) -> void:
	if not grimoire_on:
		return
	var cost := float(basic.get("grimoire_shield", {}).get("mana_per_s", 15)) * delta
	if pl.mana < cost:
		grimoire_on = false
		pl.vm.play_block(false)
		return
	pl.mana -= cost


func _orb_spark() -> void:
	if fire_cd > 0.0:
		return
	var os: Dictionary = basic.get("orb_spark", {})
	if not _pay_mana(float(os.get("mana", 5))):
		return
	var dir := pl.aim_assist_dir(pl.look_dir(), 40.0)
	var h := Hits.player_hit("pm", float(os.get("dmg_pct", 25)), "lightning", {"kind": "spell", "posture": 4.0, "ability": "orb_spark"})
	Projectile.spawn("spark", _muzzle(true), dir, 60.0, h, {"faction": "player", "range": 35.0, "exclude": [pl.get_rid()]})
	pl.vm.play_cast("spark", true)
	Audio.play("zap", pl.global_position, -6.0)
	fire_cd = 0.3
	recent_attack_t = 0.0


## Comando dos Servos (Necromante): segurar mostra o marcador; soltar envia; toque chama de volta.
func _command_input(delta: float) -> void:
	if Input.is_action_just_pressed("block"):
		command_t = 0.0
	if command_t >= 0.0 and Input.is_action_pressed("block"):
		command_t += delta
		var hit := _aim_hit(30.0, 1 | 4)
		if command_t > 0.2 and not hit.is_empty():
			marker.visible = true
			marker.global_position = hit["position"] + Vector3(0, 0.05, 0)
	if command_t >= 0.0 and Input.is_action_just_released("block"):
		marker.visible = false
		var delay: float = max(0.0, 0.4 + Game.m("minion_command_delay"))
		if command_t < 0.2:
			pl.minion_command = null
			for m in pl.minions:
				if is_instance_valid(m) and m.has_method("recall"):
					m.recall(delay)
			Events.notify.emit(T.t("combat.minions_recall"), "info")
		else:
			var hit2 := _aim_hit(30.0, 1 | 4)
			if not hit2.is_empty():
				var col: Object = hit2["collider"]
				if col and col.is_in_group("enemy") and col.has_method("is_alive"):
					pl.minion_command = col as Node3D
					for m in pl.minions:
						if is_instance_valid(m) and m.has_method("order_attack"):
							m.order_attack(col, delay)
					Events.notify.emit(T.t("combat.minions_attack"), "info")
				else:
					pl.minion_command = null
					for m in pl.minions:
						if is_instance_valid(m) and m.has_method("order_move"):
							m.order_move(hit2["position"], delay)
		command_t = -1.0


func _aim_hit(dist: float, mask: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(pl.eye(), pl.eye() + pl.look_dir() * dist, mask)
	q.exclude = [pl.get_rid()]
	return pl.get_world_3d().direct_space_state.intersect_ray(q)


# =============================================================== golpe de escudo
func _shield_bash() -> void:
	var sb: Dictionary = DB.classes.get("warrior", {}).get("basic_attacks", {}).get("shield_bash", {})
	var cost := float(sb.get("stamina", 15))
	if pl.stamina < 1.0:
		Events.notify.emit(T.t("combat.no_stamina"), "bad")
		return
	pl._use_stamina(cost, true)
	busy_t = 0.45
	pl.vm.play_bash()
	Audio.play("shield_bash", pl.global_position, -2.0)
	recent_attack_t = 0.0
	for t in Hits.cone(pl.global_position, pl.look_dir(), 1.9, 80.0, "player"):
		var h := Hits.player_hit("pf", float(sb.get("dmg", 0.5)) * 100.0, "impact", {"kind": "melee", "posture": DB.cfgf("posture.light", 10) * 1.5, "knockback": float(sb.get("push", 2.0)), "dir": pl.forward_flat()})
		h["pos"] = t.aim_point()
		deliver(t, h)
		pl.hitstop(0.05)
		break


func _staff_strike() -> void:
	var ss: Dictionary = basic.get("staff_strike", {"dmg_pct": 60, "push": 2, "stamina": 12, "range": 1.5})
	var sw := {"heavy": false, "power": "pf", "type": "impact", "reach": float(ss.get("range", 1.5)) + 0.4, "angle": 90.0,
		"max_targets": 1, "pct": float(ss.get("dmg_pct", 60)), "anim": "staff_strike", "cost": float(ss.get("stamina", 12)),
		"posture": DB.cfgf("posture.light", 10) * 1.2, "windup": 0.12, "active": 0.1, "recovery": 0.3,
		"extra": {"knockback": float(ss.get("push", 2))}}
	if phase == "":
		_start_swing(sw)


# =============================================================== arco
func _draw_time() -> float:
	return float(wdef.get("draw_time", 1.0))


func _bow_input(delta: float, pressed: bool, held: bool, released: bool) -> void:
	var bd: Dictionary = basic.get("bow", {})
	var full := _draw_time()
	var min_draw := float(bd.get("min_draw", 0.2))
	if pressed and fire_cd <= 0.0 and not aiming:
		if not _has_ammo():
			Events.notify.emit(T.t("combat.no_arrows"), "bad")
			Audio.ui("ui_error")
			return
		aiming = true
		draw_t = 0.0
		Audio.play("bow_draw", pl.global_position, -6.0)
	if not aiming:
		sway = sway.lerp(Vector2.ZERO, clamp(delta * 6.0, 0.0, 1.0))
		return
	if held:
		var spd := float(Game.stats.get("draw_speed", 1.0))
		if pl.res and pl.res.id == "focus":
			spd *= 1.0 + pl.res.threshold_v("draw_speed_pct")
		if pl.abil and pl.abil.falcon_active():
			draw_t = max(draw_t, full)
		draw_t += delta * spd
		var over := draw_t - full - DB.cfgf("stamina.bow_hold_after_s", 2.0)
		if over > 0.0 and not held_breath and not (pl.abil and pl.abil.falcon_active()):
			pl._use_stamina(DB.cfgf("stamina.bow_hold_per_s", 8) * delta, true)
		_update_sway(delta, max(over, 0.0))
		pl.vm.set_draw(clamp(draw_t / full, 0.0, 1.0))
	if released or not held:
		if draw_t >= min_draw:
			_fire_arrow(clamp((draw_t - min_draw) / max(full - min_draw, 0.05), 0.0, 1.0), draw_t >= full)
		else:
			pl.vm.set_draw(0.0)
		aiming = false
		held_breath = false


func _update_sway(delta: float, over: float) -> void:
	_sway_clock += delta
	var amp: float = 0.004 + min(over * 0.01, 0.04)
	if pl.stamina <= 1.0:
		amp += 0.02
	if pl.res and pl.res.id == "focus" and pl.res.threshold():
		amp *= float(pl.res.def.get("threshold", {}).get("sway_mult", 0.5))
	if held_breath or (pl.abil and pl.abil.falcon_active()):
		amp = 0.0004
	var target: Vector2 = Vector2(sin(_sway_clock * 1.7), sin(_sway_clock * 2.3 + 1.0)) * amp
	sway = sway.lerp(target, clamp(delta * 8.0, 0.0, 1.0))


func _fire_arrow(k: float, full_shot: bool, ability_extra: Dictionary = {}) -> void:
	var bd: Dictionary = basic.get("bow", {})
	var e: Dictionary = DB.consumables.get(ammo, {}).get("effect", {})
	var pct: float = lerp(float(bd.get("min_dmg", 0.4)), 1.0, k) * 100.0 * float(e.get("dmg_mult", 1.0))
	var spd: float = lerp(float(bd.get("min_speed", 40)), float(bd.get("full_speed", 70)), k)
	var typ := str(e.get("damage_type", "pierce"))
	var extra := {"kind": "ranged", "posture": DB.cfgf("posture.light", 10) * float(wdef.get("posture_mult", 0.6)), "ability": "arrow"}
	if full_shot:
		extra["crit_bonus"] = float(bd.get("full_crit_bonus", 0.1))
	var bu := {}
	for s in ["bleed", "burn", "poison", "freeze"]:
		if e.has(s):
			bu[s] = float(e[s])
	_scale_buildup(bu)
	if not bu.is_empty():
		extra["buildup"] = bu
	if e.has("posture"):
		extra["posture_abs"] = float(e["posture"])
	if e.get("interrupt", false):
		extra["stun"] = 0.4
	if e.has("undead_bonus"):
		extra["undead_bonus"] = float(e["undead_bonus"])
	for kk in ability_extra.keys():
		extra[kk] = ability_extra[kk]
	var h := Hits.player_hit("pd", pct, typ, extra)
	var dir := pl.aim_assist_dir(pl.look_dir(), 60.0)
	var g := float(bd.get("gravity", 9.8)) * (0.6 if full_shot else 1.0)
	if Game.m("no_projectile_drop") > 0.0:
		g = 0.0
	var opts := {"faction": "player", "gravity": g, "range": float(wdef.get("reach", 50.0)), "exclude": [pl.get_rid()]}
	var rec: Dictionary = {}
	for p in DB.classes.get("archer", {}).get("passives", []):
		if str(p.get("id", "")) == "recover_arrows":
			rec = p
	if cls == "archer" and ammo in rec.get("types", []):
		opts["recover_item"] = ammo
		opts["recover_chance"] = float(rec.get("chance", 0.6))
	if e.has("explode_radius"):
		opts["radius"] = float(e["explode_radius"])
		h["amount"] = float(h["amount"]) * float(e.get("explode_pct", 100)) / 100.0
	var falcon: bool = pl.abil != null and pl.abil.falcon_active()
	if not falcon:
		Game.inv.remove(ammo, 1)
	var p2 := Projectile.spawn("arrow", _muzzle(false), dir, spd, h, opts)
	if pl.abil:
		pl.abil.on_arrow_fired(p2)
	Audio.play("bow_release", pl.global_position, -2.0, randf_range(0.95, 1.05))
	pl.vm.play_bow_release()
	fire_cd = 0.12
	recent_attack_t = 0.0
	pl.noise_t = 0.4
	pl.noise_r = float(e.get("noise", 4.0))
	if not _has_ammo():
		_validate_ammo()


func _has_ammo() -> bool:
	if pl.abil and pl.abil.falcon_active():
		return true
	return ammo != "" and Game.inv.has(ammo)


func _validate_ammo() -> void:
	var kind := "crossbow" if style == "crossbow" else "bow"
	var list: Array = Game.inv.ammo_types(kind)
	if ammo != "" and ammo in list:
		return
	var pref := "bolt_common" if kind == "crossbow" else "arrow_common"
	ammo = pref if pref in list else (str(list[0]) if not list.is_empty() else "")


func select_ammo(id: String) -> void:
	var is_bolt := id.begins_with("bolt")
	if id == "throwing_knife":
		throw_secondary()
		return
	if (style == "crossbow") != is_bolt:
		Events.notify.emit(T.t("combat.wrong_ammo"), "bad")
		return
	ammo = id
	Events.notify.emit(T.t("combat.ammo_selected", [DB.item_name(id)]), "info")


func cycle_ammo() -> void:
	var kind := "crossbow" if style == "crossbow" else "bow"
	var list: Array = Game.inv.ammo_types(kind)
	if list.is_empty():
		Events.notify.emit(T.t("combat.no_arrows"), "bad")
		return
	var i := list.find(ammo)
	ammo = str(list[(i + 1) % list.size()])
	Events.notify.emit(T.t("combat.ammo_selected", [DB.item_name(ammo)]), "info")
	Audio.ui("ui_page")


# =============================================================== besta
func _crossbow_input(pressed: bool) -> void:
	if not pressed or fire_cd > 0.0:
		return
	if not loaded:
		if reload_t <= 0.0:
			_start_reload()
		return
	if not _has_ammo():
		Events.notify.emit(T.t("combat.no_bolts"), "bad")
		return
	var cb: Dictionary = DB.classes.get("archer", {}).get("basic_attacks", {}).get("crossbow", {})
	var e: Dictionary = DB.consumables.get(ammo, {}).get("effect", {})
	var h := Hits.player_hit("pd", 100.0 * float(e.get("dmg_mult", 1.0)), str(e.get("damage_type", "pierce")), {"kind": "ranged", "posture": DB.cfgf("posture.light", 10) * float(wdef.get("posture_mult", 1.2)), "pierce_shields": true, "ability": "bolt"})
	var dir := pl.aim_assist_dir(pl.look_dir(), 60.0)
	var g := 4.0 if Game.m("no_projectile_drop") <= 0.0 else 0.0
	Projectile.spawn("bolt", _muzzle(false), dir, float(cb.get("speed", 80)), h, {"faction": "player", "gravity": g, "range": float(wdef.get("reach", 60.0)), "pierce": int(e.get("pierce", 0)), "exclude": [pl.get_rid()]})
	if not (pl.abil and pl.abil.falcon_active()):
		Game.inv.remove(ammo, 1)
	loaded = false
	fire_cd = 0.2
	recent_attack_t = 0.0
	pl.vm.play_bow_release()
	pl.shake(0.08, 0.1)
	Audio.play("crossbow_fire", pl.global_position, -2.0)
	get_tree().create_timer(0.3).timeout.connect(_start_reload)


func _start_reload() -> void:
	if style != "crossbow" or loaded or reload_t > 0.0:
		return
	_validate_ammo()
	if not _has_ammo():
		return
	var cb: Dictionary = DB.classes.get("archer", {}).get("basic_attacks", {}).get("crossbow", {})
	reload_t = float(wdef.get("reload_time", cb.get("reload", 1.6))) / float(Game.stats.get("draw_speed", 1.0))
	pl.vm.play_reload(reload_t)
	Audio.play("crossbow_reload", pl.global_position, -6.0)


func _update_reload(delta: float) -> void:
	if reload_t <= 0.0:
		return
	reload_t -= delta
	if reload_t <= 0.0:
		reload_t = 0.0
		loaded = true


func _reload_pressed() -> void:
	match style:
		"crossbow":
			_start_reload()
		"bow":
			cycle_ammo()
		"necro":
			if pl.abil:
				pl.abil.cycle_pact_mode()


# =============================================================== conjuradores
func _caster_input(delta: float, pressed: bool, held: bool, released: bool) -> void:
	if pressed:
		if cat in ["staff", "wand"] and _enemy_in_front(1.7):
			_staff_strike()
			return
		var sp := special_target()
		if not sp.is_empty() and str(sp[1]) == "assassinate":
			do_special()
			return
		holding = true
		hold_t = 0.0
		charging_spell = false
		spell_charge = 0.0
	if not holding:
		return
	var heavy_def := _heavy_spell_def()
	var max_c := float(heavy_def.get("max_charge", 1.2))
	if held:
		hold_t += delta
		if hold_t > 0.25 and not charging_spell:
			charging_spell = true
			pl.vm.play_cast("charge", true)
			Audio.play("spell_charge", pl.global_position, -8.0)
		if charging_spell:
			spell_charge = min(spell_charge + delta / max_c, 1.0)
			pl.vm.set_charge(spell_charge)
	if released or not held:
		holding = false
		if charging_spell:
			charging_spell = false
			pl.vm.set_charge(0.0)
			_cast_heavy(spell_charge)
		else:
			_cast_light()


func _heavy_spell_def() -> Dictionary:
	match style:
		"mage":
			return basic.get("charged_blast", {})
		"cleric_staff":
			var fs: Dictionary = basic.get("faith_staff", {})
			return {"max_charge": 1.0, "dmg_min_pct": fs.get("orb_min_pct", 80), "dmg_max_pct": fs.get("orb_max_pct", 160), "mana": fs.get("orb_mana", 10)}
		"necro":
			var sb: Dictionary = basic.get("shadow_breath", {})
			return {"max_charge": 1.0, "dmg_min_pct": sb.get("min_pct", 80), "dmg_max_pct": sb.get("max_pct", 160), "mana": sb.get("mana", 10)}
	return {}


func _cast_light() -> void:
	if fire_cd > 0.0:
		return
	var dir := pl.aim_assist_dir(pl.look_dir(), 40.0)
	match style:
		"mage":
			var am: Dictionary = basic.get("arcane_missile", {})
			var rate := float(am.get("rate_wand" if cat == "wand" else "rate_staff", 2.0))
			fire_cd = 1.0 / rate / float(Game.stats.get("attack_speed", 1.0))
			var h := Hits.player_hit("pm", float(am.get("dmg_pct", 40)), str(am.get("type", "shadow")), {"kind": "spell", "posture": 4.0, "ability": "arcane_missile"})
			Projectile.spawn("missile", _muzzle(true), dir, float(am.get("speed", 40)), h, {"faction": "player", "range": float(am.get("range", 30)), "exclude": [pl.get_rid()], "color": "#8A4AB8"})
			_missile_n += 1
			if Game.m("flag_arcane_extra_missile") > 0.0 and _missile_n % 5 == 0:
				var d2 := dir.rotated(Vector3.UP, 0.06)
				Projectile.spawn("missile", _muzzle(true), d2, float(am.get("speed", 40)), h.duplicate(), {"faction": "player", "range": float(am.get("range", 30)), "exclude": [pl.get_rid()], "color": "#8A4AB8"})
			pl.vm.play_cast("missile", false)
			Audio.play("missile", pl.global_position, -6.0, randf_range(0.95, 1.1))
		"cleric_staff":
			var fs: Dictionary = basic.get("faith_staff", {})
			fire_cd = 1.0 / float(fs.get("rate", 1.5)) / float(Game.stats.get("attack_speed", 1.0))
			var reach := float(fs.get("ray_range", 20))
			var end := pl.eye() + dir * reach
			var q := PhysicsRayQueryParameters3D.create(pl.eye(), end, 1 | 4)
			q.exclude = [pl.get_rid()]
			var r := pl.get_world_3d().direct_space_state.intersect_ray(q)
			if not r.is_empty():
				end = r["position"]
				var col: Object = r["collider"]
				if col and col.has_method("take_hit") and str(col.get("faction")) != "player":
					var h2 := Hits.player_hit("pm", float(fs.get("ray_dmg_pct", 35)), "light", {"kind": "spell", "posture": 4.0, "ability": "divine_ray"})
					h2["pos"] = end
					if col.has_method("weak_mult_at"):
						var wk: Array = col.weak_mult_at(end, h2)
						h2["weak"] = float(wk[0])
						h2["zone"] = wk[1]
					deliver(col, h2)
			FX.beam(_muzzle(true), end, Color("#F2D27A"), 0.12, 0.05)
			FX.burst(end, "light", 6, 0.06, 2.0)
			pl.vm.play_cast("ray", false)
			Audio.play("holy_ray", pl.global_position, -6.0)
		"necro":
			var bs: Dictionary = basic.get("bone_shard", {})
			fire_cd = 1.0 / float(bs.get("rate", 2.0)) / float(Game.stats.get("attack_speed", 1.0))
			var h3 := Hits.player_hit("pm", float(bs.get("dmg_pct", 35)), str(bs.get("type", "pierce_shadow")), {"kind": "spell", "posture": 5.0, "ability": "bone_shard"})
			Projectile.spawn("bone", _muzzle(true), dir, float(bs.get("speed", 35)), h3, {"faction": "player", "range": float(bs.get("range", 30)), "exclude": [pl.get_rid()]})
			pl.vm.play_cast("shard", false)
			Audio.play("bone_creak", pl.global_position, -6.0, randf_range(0.95, 1.1))
	recent_attack_t = 0.0
	pl.noise_t = 0.3
	pl.noise_r = 6.0


func _cast_heavy(k: float) -> void:
	var hd := _heavy_spell_def()
	var cost := float(hd.get("mana", 10))
	if not _pay_mana(cost):
		return
	var pct: float = lerp(float(hd.get("dmg_min_pct", 80)), float(hd.get("dmg_max_pct", 180)), k)
	var dir := pl.aim_assist_dir(pl.look_dir(), 40.0)
	match style:
		"mage":
			var h := Hits.player_hit("pm", pct, str(hd.get("type", "shadow")), {"kind": "spell", "posture": 10.0 + 15.0 * k, "ability": "charged_blast"})
			var pierce := int(hd.get("pierce_full", 1)) if k >= 0.99 else 0
			Projectile.spawn("shadow", _muzzle(true), dir, 45.0, h, {"faction": "player", "range": 35.0, "pierce": pierce, "exclude": [pl.get_rid()], "color": "#B060F0"})
			pl.vm.play_cast("blast", false)
			Audio.play("blast", pl.global_position, -2.0)
			pl.shake(0.05 + 0.1 * k, 0.15)
		"cleric_staff":
			var h2 := Hits.player_hit("pm", pct, "light", {"kind": "spell", "posture": 10.0 + 15.0 * k, "ability": "light_sphere"})
			Projectile.spawn("holy", _muzzle(true), dir, 32.0, h2, {"faction": "player", "range": 30.0, "radius": 1.5 + k, "exclude": [pl.get_rid()]})
			pl.vm.play_cast("blast", false)
			Audio.play("holy_orb", pl.global_position, -2.0)
		"necro":
			var sb: Dictionary = basic.get("shadow_breath", {})
			var reach := float(sb.get("cone_m", 6))
			FX.telegraph_cone(pl.global_position, pl.forward_flat(), reach, 50.0, 0.25)
			for i in 3:
				FX.burst(pl.eye() + dir * (1.5 + i * 1.5), "shadow", 10, 0.12, 3.0)
			for t in Hits.cone(pl.global_position, dir, reach, 50.0, "player"):
				var h3 := Hits.player_hit("pm", pct, "shadow", {"kind": "spell", "posture": 8.0, "ability": "shadow_breath", "applies": ["ruin", float(sb.get("ruin_s", 4)), DB.cfgf("damage.ruin_bonus", 0.2)]})
				h3["pos"] = t.aim_point()
				deliver(t, h3)
			pl.vm.play_cast("breath", false)
			Audio.play("shadow_breath", pl.global_position, -2.0)
	recent_attack_t = 0.0
	fire_cd = 0.3


## Paga mana (o próximo feitiço sai de graça após o Passo Sombrio grau 5).
func _pay_mana(cost: float) -> bool:
	if free_spell_t > 0.0:
		free_spell_t = 0.0
		return true
	return pl.use_mana(cost)


func _enemy_in_front(dist: float) -> bool:
	return not Hits.cone(pl.global_position, pl.look_dir(), dist, 70.0, "player").is_empty()


## Origem dos projéteis: perto da mão (direita para armas, esquerda para a mão secundária).
func _muzzle(spell: bool) -> Vector3:
	var b := pl.cam.global_transform.basis
	var p := pl.eye() + pl.look_dir() * 0.6 - b.y * 0.12
	if spell:
		p += b.x * 0.12
	return p


# =============================================================== arremessos
## Tecla G: facas de arremesso (Ladino) ou pedra para distrair.
func throw_secondary() -> void:
	if busy_t > 0.0 or pl.dead:
		return
	var dir := pl.aim_assist_dir(pl.look_dir(), 30.0)
	if Game.inv.has("throwing_knife"):
		var tk: Dictionary = DB.classes.get("rogue", {}).get("basic_attacks", {}).get("throwing_knives", {})
		var pwr := "pd" if Hits.power("pd") > Hits.power("pf") else "pf"
		var extra := {"kind": "ranged", "posture": 5.0, "ability": "knife", "dir": dir}
		if Game.m("knife_root_s") > 0.0:
			extra["applies"] = ["rooted", Game.m("knife_root_s")]
		var h := Hits.player_hit(pwr, float(tk.get("dmg_pct", 25)) * (1.0 + 0.15 * Game.m("knife_bonus")), "pierce", extra)
		Projectile.spawn("knife", _muzzle(false), dir, float(tk.get("speed", 45)), h, {"faction": "player", "gravity": 6.0, "range": float(tk.get("range", 25)), "recover_item": "throwing_knife", "recover_chance": float(tk.get("recover", 0.5)), "exclude": [pl.get_rid()]})
		Game.inv.remove("throwing_knife", 1)
		Audio.play("knife_throw", pl.global_position, -4.0)
	else:
		var hs := {"amount": 1.0, "type": "impact", "level": Game.level(), "source": pl, "faction": "player", "mult": 1.0, "posture": 2.0, "kind": "ranged"}
		var stone_r := DB.cfgf("stealth.stone_noise_m", 10)
		Projectile.spawn("junk", _muzzle(false), (dir + Vector3(0, 0.15, 0)).normalized(), 18.0, hs, {"faction": "player", "gravity": 14.0, "range": 30.0, "stick": false, "mask": 1, "exclude": [pl.get_rid()],
			"on_end": func(pos: Vector3, _c: Object):
				pl.noise_event(pos, stone_r)
				Audio.play("stone_land", pos)
				})
		Audio.play("throw", pl.global_position, -6.0)
	pl.vm.play_throw()
	busy_t = 0.35
	recent_attack_t = 0.0


## Bombas do cinto: arremesso em arco.
func throw_bomb(id: String) -> void:
	if busy_t > 0.0 or not Game.inv.has(id):
		return
	var e: Dictionary = DB.consumables.get(id, {}).get("effect", {})
	var dir := (pl.look_dir() + Vector3(0, 0.25, 0)).normalized()
	var r := float(e.get("radius", 3))
	var opts := {"faction": "player", "gravity": 14.0, "range": 40.0, "stick": false, "exclude": [pl.get_rid()]}
	var h := {}
	if e.has("damage"):
		var dt := str(e.get("damage_type", "fire"))
		var bu := {}
		for s in ["burn", "bleed", "freeze", "poison"]:
			if e.has(s):
				bu[s] = float(e[s])
		h = {"amount": float(e["damage"]) * (1.0 + 0.03 * (Game.level() - 1)), "type": dt, "level": Game.level(), "source": pl, "faction": "player",
			"mult": 1.0 + Hits.damage_bonus([dt, dt], "aoe"), "posture": 20.0, "kind": "aoe", "buildup": bu}
		opts["radius"] = r
	else:
		h = {"amount": 0.0, "type": "impact", "level": Game.level(), "source": pl, "faction": "player", "mult": 1.0, "posture": 0.0, "kind": "aoe"}
		opts["mask"] = 1
		if e.has("smoke_s"):
			var dur := float(e["smoke_s"])
			opts["on_end"] = func(pos: Vector3, _c: Object):
				AreaEffect.create("smoke", Hits.ground_at(pos), {"faction": "player", "radius": r, "duration": dur, "on_tick": _smoke_tick})
				Audio.play("smoke_puff", pos)
		elif e.has("oil_pool_s"):
			var dur2 := float(e["oil_pool_s"])
			opts["on_end"] = func(pos: Vector3, _c: Object):
				AreaEffect.create("slippery", Hits.ground_at(pos), {"faction": "player", "radius": r, "duration": dur2, "slow": 0.3, "data": {"oil": true}})
				Audio.play("splash", pos, -4.0)
	Projectile.spawn("bomb", _muzzle(false), dir, 16.0, h, opts)
	Game.inv.remove(id, 1)
	pl.vm.play_throw()
	Audio.play("throw", pl.global_position, -4.0)
	busy_t = 0.4


## Fumaça: inimigos dentro perdem o alvo e ficam cegos.
func _smoke_tick(ae: Node3D, _dt: float) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.is_alive() and e.global_position.distance_to(ae.global_position) < float(ae.get("radius")):
			e.statuses.apply("blind", 0.6)
			if e.get("target") == pl and not e.is_boss():
				e.target = null
				e.ai_state = "search"
	if pl.global_position.distance_to(ae.global_position) < float(ae.get("radius")):
		pl.stealth_bonus_t = max(pl.stealth_bonus_t, 0.5)


# =============================================================== finalizações e assassinatos
## Inimigo à frente que pode ser finalizado ou assassinado: [inimigo, "finish"|"assassinate"] ou [].
func special_target() -> Array:
	var can_assassinate := style in ["melee", "mage", "cleric_staff", "necro"]
	var best: Array = []
	var bd := 2.8
	var fwd := pl.look_dir().slide(Vector3.UP).normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or not e.is_alive() or e.get("hidden"):
			continue
		var to: Vector3 = e.global_position - pl.global_position
		to.y = 0
		var d := to.length() - float(e.radius)
		if d > bd or absf(e.global_position.y - pl.global_position.y) > 2.0:
			continue
		if fwd.dot(to.normalized()) < 0.55:
			continue
		var kind := ""
		if e.is_broken() or (e.statuses.has("stun") and e.hp < e.max_hp() * 0.1):
			kind = "finish"
		elif can_assassinate and not e.is_boss() and e.ai_state in ["idle", "eating", "suspicious", "return"] and _behind(e):
			if e.is_heavy() and not (e.eating or e.is_broken()):
				continue
			kind = "assassinate"
		if kind != "":
			bd = d
			best = [e, kind]
	return best


func _behind(e: Node3D) -> bool:
	var to := pl.global_position - e.global_position
	to.y = 0
	return to.length() > 0.05 and (e.forward() as Vector3).angle_to(to) > deg_to_rad(110)


func do_special() -> bool:
	var sp := special_target()
	if sp.is_empty():
		return false
	var e: Node3D = sp[0]
	var kind := str(sp[1])
	_cancel_all()
	busy_t = 1.1
	pl.invuln_t = 1.3
	var to := e.global_position - pl.global_position
	pl.rotation.y = atan2(-to.x, -to.z)
	e.statuses.apply("stun", 1.2)
	pl.vm.play_finisher(kind)
	Audio.play("finisher_windup", pl.global_position, -4.0)
	get_tree().create_timer(0.45).timeout.connect(_special_strike.bind(e, kind))
	return true


func _special_strike(e: Node3D, kind: String) -> void:
	if not is_instance_valid(e) or not e.is_alive():
		return
	var amount := 0.0
	var pwr := Hits.power(main_power_kind()) * DB.cfgf("damage.finisher_power_pct", 400) / 100.0
	if kind == "assassinate":
		if e.is_heavy():
			amount = e.max_hp() * DB.cfgf("damage.assassinate_ogre_pct_hp", 0.3)
		elif e.is_elite:
			amount = max(pwr * 2.0, e.max_hp() * 0.5)
		else:
			amount = e.hp + 10.0
		Game.state["stats"]["assassinations"] = int(Game.state["stats"].get("assassinations", 0)) + 1
		if Game.m("assassinate_invis_s") > 0.0:
			pl.stealth_bonus_t = Game.m("assassinate_invis_s")
	else:
		amount = pwr
		if not e.is_heavy() and not e.is_boss() and not e.is_elite:
			amount = max(amount, e.hp + 10.0)
	var h := {"amount": amount, "type": "pierce", "level": Game.level(), "source": pl, "faction": "player", "mult": 1.0,
		"posture": 0.0, "kind": "finisher", "dot": true, "true_dot": true, "pos": e.aim_point(), "ability": kind}
	deliver(e, h)
	FX.burst(e.aim_point(), "blood" if str(e.family) != "undead" else "bone", 28, 0.12, 4.0)
	Audio.play("finisher", e.global_position)
	pl.hitstop(0.12)
	pl.shake(0.25, 0.25)
	if pl.res:
		match pl.res.id:
			"fury", "focus", "faith":
				pl.res.gain("finisher")
	if cls == "mage":
		pl.mana = min(pl.max_mana(), pl.mana + 20.0)


# =============================================================== cancelamentos
func _cancel_charge() -> void:
	holding = false
	if charging_heavy:
		pl.vm.play_charge(false)
	charging_heavy = false
	charging_spell = false
	spell_charge = 0.0
	if aiming:
		pl.vm.set_draw(0.0)
	aiming = false
	held_breath = false
	draw_t = 0.0
	pl.vm.set_charge(0.0)


func _cancel_all() -> void:
	_cancel_charge()
	phase = ""
	swing = {}
	queued = {}
	if blocking:
		_set_block(false)
	grimoire_on = false
	if marker:
		marker.visible = false


func cancel_for_dodge() -> void:
	_cancel_all()


func interrupt() -> void:
	_cancel_all()
	pl.vm.play_hit()


func swap_weapons() -> void:
	if is_busy():
		return
	Game.inv.swap_sets()
	Audio.play("unsheath", pl.global_position, -4.0)
	Events.notify.emit(T.t("combat.weapons_swapped"), "info")
