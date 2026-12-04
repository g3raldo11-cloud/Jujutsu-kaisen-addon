## Poderes e preços de artefatos que agem ao longo do tempo (seção 12). Os bônus simples
## (dano, vida, velocidade...) entram direto nos modificadores; aqui ficam os que precisam de lógica:
## - Vela que Não Apaga: luz própria e queimadura de Afogados dentro dela.
## - Sino de Santa Aurélia: toque periódico que atordoa mortos-vivos e corrompidos (e alerta inimigos).
## - Seda da Mãe-Tecelã: teia deixada pela esquiva.
## - Grilhão Partido: imunidade a Lentidão, Imobilização e Derrubada.
## - Coroa do Rei Afogado e Fragmento da Fenda: Mácula mínima e Mácula constante.
## - Crânio Falante: aviso de ataque pelas costas.
## - Brasa Primordial: o renascer volta a valer a cada descanso.
## - Frasco de Sangue Antigo: cargas do Frasco limitadas ao novo máximo.
class_name ArtifactPowers
extends Node3D

const WEB_COOLDOWN := 4.0
const WEB_RADIUS := 1.2
const WEB_LIFETIME := 8.0
const BELL_STUN_S := 2.0
const WARN_RANGE := 7.0

var pl: Node3D
var own_light: OmniLight3D
var light_radius := 0.0
var warn_marks: Array = []        # [{ang, t}] lidos pelo HUD
var _bell_t := 0.0
var _burn_t := 0.0
var _web_cd := 0.0
var _scan_t := 0.0
var _immune_added: Array = []
var _warned := {}                 # id da instância do inimigo -> true durante a preparação do golpe


func _ready() -> void:
	pl = get_parent() as Node3D
	own_light = OmniLight3D.new()
	own_light.name = "OwnLight"
	own_light.light_color = Color("#FFE2A8")
	own_light.light_energy = 1.1
	own_light.shadow_enabled = false
	own_light.position = Vector3(0, 2.0, 0)
	own_light.visible = false
	add_child(own_light)
	Events.lantern_rested.connect(_on_rested)
	Events.stats_changed.connect(_sync)
	_sync.call_deferred()


## Reaplica o que depende dos modificadores (chamado quando os atributos mudam).
func _sync() -> void:
	if pl == null or not is_instance_valid(pl):
		return
	light_radius = Game.m("own_light_m")
	own_light.visible = light_radius > 0.0
	own_light.omni_range = maxf(light_radius, 1.0)
	_sync_immunities()
	# o Frasco não guarda mais cargas que o máximo atual (Frasco de Sangue Antigo)
	if Game.state.has("flask"):
		var fl: Dictionary = Game.state["flask"]
		fl["charges"] = mini(int(fl["charges"]), Game.flask_max())


func _sync_immunities() -> void:
	var want: Array = []
	if Game.m("immune_slow_root") > 0.0:
		want.append_array(["slow", "rooted"])
	if Game.m("immune_knockdown") > 0.0:
		want.append("knockdown")
	var st: StatusSet = pl.get("statuses")
	if st == null:
		return
	for s in _immune_added:
		if not s in want:
			st.immune.erase(s)
	for s in want:
		if not s in st.immune:
			st.immune.append(s)
		if st.has(s):
			st.active.erase(s)
	_immune_added = want


func has_own_light() -> bool:
	return light_radius > 0.0


func _on_rested(_lid: String) -> void:
	# Brasa Primordial: "uma vez por descanso"
	pl.set("revive_used", false)
	_bell_t = 0.0


func _process(delta: float) -> void:
	if pl == null or not is_instance_valid(pl) or not Game.in_game or pl.get("dead"):
		return
	if own_light.visible:
		own_light.light_energy = 1.05 + sin(Time.get_ticks_msec() * 0.004) * 0.06
	if _web_cd > 0.0:
		_web_cd -= delta
	_tick_macula(delta)
	_tick_bell(delta)
	_tick_light_burn(delta)
	_tick_backstab(delta)
	for m in warn_marks:
		m["t"] = float(m["t"]) - delta
	warn_marks = warn_marks.filter(_mark_alive)


func _mark_alive(m: Dictionary) -> bool:
	return float(m["t"]) > 0.0


# --------------------------------------------------------------- Mácula
func _tick_macula(delta: float) -> void:
	var always := Game.m("macula_per_s_always")
	var floor_v := Game.m("macula_floor")
	if always <= 0.0 and floor_v <= 0.0:
		return
	var p: Dictionary = Game.state["player"]
	var m := float(p.get("macula", 0.0))
	var mx := DB.cfgf("macula.max", 100)
	if always > 0.0 and not pl.get("god") and float(pl.get("macula_immune_t")) <= 0.0:
		m += always * delta
	if m < floor_v:
		m = floor_v
	p["macula"] = clampf(m, 0.0, mx)


# --------------------------------------------------------------- Sino de Santa Aurélia
func _tick_bell(delta: float) -> void:
	var interval := Game.m("bell_interval")
	if interval <= 0.0:
		_bell_t = 0.0
		return
	_bell_t += delta
	if _bell_t < interval:
		return
	_bell_t = 0.0
	var pos: Vector3 = pl.global_position
	var r := Game.m("bell_radius", 10.0)
	Audio.play("bell", pos, -2.0)
	FX.ring(pos + Vector3(0, 0.2, 0), r, Color("#F2D27A"), 0.8)
	FX.flash_light(pos + Vector3(0, 2.0, 0), Color("#F2D27A"), r, 0.5)
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.get("dead") or str(e.get("faction")) != "enemy":
			continue
		var d: float = (e as Node3D).global_position.distance_to(pos)
		var holy_target: bool = str(e.get("family")) in ["undead", "corrupted"] or e.get("maculate") == true
		if d <= r and holy_target and e.get("statuses"):
			e.statuses.apply("stun", BELL_STUN_S)
			FX.burst((e as Node3D).global_position + Vector3(0, 1.2, 0), "light", 8, 0.06, 2.0)
		# preço: cada toque alerta os inimigos em volta
		var alert_r := Game.m("bell_alerts_m")
		if alert_r > 0.0 and d <= alert_r and e.has_method("alert"):
			e.alert(pl, false)


# --------------------------------------------------------------- Vela que Não Apaga
func _tick_light_burn(delta: float) -> void:
	var burn := Game.m("light_burns_drowned")
	if burn <= 0.0 or light_radius <= 0.0:
		return
	_burn_t += delta
	if _burn_t < 1.0:
		return
	_burn_t = 0.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.get("dead") or str(e.get("enemy_id")) != "drowned":
			continue
		var ep: Vector3 = (e as Node3D).global_position
		if ep.distance_to(pl.global_position) <= light_radius and e.has_method("take_hit"):
			e.take_hit({"amount": burn, "type": "fire", "level": Game.level(), "source": pl, "faction": "player",
				"mult": 1.0, "posture": 0.0, "kind": "aoe", "dot": true, "true_dot": true, "no_flinch": true, "pos": ep + Vector3(0, 1.0, 0)})
			FX.burst(ep + Vector3(0, 1.0, 0), "fire", 4, 0.05, 1.5)


# --------------------------------------------------------------- Seda da Mãe-Tecelã
## Chamado pelo jogador ao começar uma esquiva.
func on_dodge(from_pos: Vector3) -> void:
	var s := Game.m("dodge_web_s")
	if s <= 0.0 or _web_cd > 0.0:
		return
	_web_cd = WEB_COOLDOWN
	var poison := Game.m("web_poison") > 0.0
	AreaEffect.create("web", from_pos, {"faction": "player", "radius": WEB_RADIUS, "duration": WEB_LIFETIME,
		"trigger_radius": WEB_RADIUS, "once": true, "on_trigger": _web_trap.bind(s, poison)})


func _web_trap(_fx: Node, victim: Object, s: float, poison: bool) -> void:
	if victim == null or not is_instance_valid(victim) or victim.get("statuses") == null:
		return
	victim.statuses.apply("rooted", s)
	if poison:
		victim.statuses.apply("poison", DB.cfgf("status.poison.duration", 10))
	if victim is Node3D:
		FX.burst((victim as Node3D).global_position + Vector3(0, 0.6, 0), "bone", 10, 0.06, 1.5)


# --------------------------------------------------------------- Crânio Falante
func _tick_backstab(delta: float) -> void:
	if Game.m("backstab_warning") <= 0.0:
		return
	_scan_t -= delta
	if _scan_t > 0.0:
		return
	_scan_t = 0.05
	var look: Vector3 = pl.look_dir() if pl.has_method("look_dir") else -pl.global_transform.basis.z
	var fwd := Vector3(look.x, 0, look.z).normalized()
	var seen := {}
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or e.get("dead") or str(e.get("faction")) != "enemy":
			continue
		var key: int = e.get_instance_id()
		if str(e.get("atk_phase")) != "windup" or e.get("target") != pl:
			continue
		seen[key] = true
		if _warned.has(key):
			continue
		var to: Vector3 = (e as Node3D).global_position - pl.global_position
		to.y = 0.0
		if to.length() > WARN_RANGE or to.length() < 0.01:
			continue
		# "pelas costas": fora do campo de visão frontal (mais de 100° do olhar)
		if rad_to_deg(fwd.angle_to(to.normalized())) < 100.0:
			continue
		_warned[key] = true
		warn_marks.append({"ang": atan2(to.x, -to.z), "t": 1.0})
		if warn_marks.size() > 4:
			warn_marks.pop_front()
		Audio.play("whisper", pl.global_position, -4.0, 1.3)
	for k in _warned.keys():
		if not seen.has(k):
			_warned.erase(k)
