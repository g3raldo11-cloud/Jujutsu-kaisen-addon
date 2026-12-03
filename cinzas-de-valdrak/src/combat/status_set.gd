## Estados de combate de um ator (seção 9.4): acúmulo até o limiar (100) e efeitos ativos.
## Sangramento, Queimadura, Veneno, Congelamento, Molhado, Atordoado, Medo, Lentidão, Cegueira,
## Preso, Ruína (vulnerável), Derrubado e Provocação. Usado pelo jogador, inimigos e servos.
class_name StatusSet
extends RefCounted

const BUILDUP_KINDS := ["bleed", "burn", "poison", "freeze"]

var actor: Object                  # dono (precisa de max_hp(), is_boss(), family)
var buildup := {}                  # tipo -> valor acumulado
var _quiet := {}                   # tipo -> tempo sem novo acúmulo
var active := {}                   # tipo -> segundos restantes
var power := {}                    # tipo -> intensidade (lentidão, dano por segundo...)
var immune: Array = []


func _init(owner_actor: Object = null) -> void:
	actor = owner_actor


func has(s: String) -> bool:
	return active.has(s) and float(active[s]) > 0.0


func time_left(s: String) -> float:
	return float(active.get(s, 0.0))


func clear() -> void:
	buildup.clear()
	active.clear()
	power.clear()


func cleanse(kinds: Array) -> void:
	for k in kinds:
		active.erase(k)
		buildup.erase(k)


## Aplica um estado diretamente (sem acúmulo). Retorna true se aplicou.
func apply(s: String, seconds: float, p: float = 0.0) -> bool:
	if s in immune or seconds <= 0.0:
		return false
	if actor and actor.has_method("is_boss") and actor.is_boss():
		if s in ["fear", "knockdown"]:
			return false
		if s in ["stun", "freeze", "rooted"]:
			seconds = min(seconds, DB.cfgf("status.freeze.boss", 1.0))
	if s == "freeze" and has("wet"):
		seconds *= 1.2
	active[s] = max(float(active.get(s, 0.0)), seconds)
	if p != 0.0:
		power[s] = max(float(power.get(s, 0.0)), p) if p > 0.0 else p
	if s == "burn":
		active.erase("wet")
	Events.status_applied.emit(actor, s)
	return true


## Acúmulo (seção 9.4). resist reduz o valor. Ao chegar a 100, o estado dispara.
func add(s: String, amount: float, resist: float = 0.0) -> bool:
	if s in immune or amount <= 0.0:
		return false
	if not s in BUILDUP_KINDS:
		return apply(s, amount)
	var mult: float = 1.0 - clamp(resist, -0.5, 0.95)
	if has("wet"):
		if s == "freeze":
			mult *= DB.cfgf("status.wet.freeze_buildup_mult", 1.5)
		elif s == "burn":
			mult *= DB.cfgf("status.wet.burn_buildup_mult", 0.5)
	if has(s):
		# já ativo: renova a duração
		active[s] = max(float(active[s]), _duration(s) * 0.5)
		return false
	buildup[s] = float(buildup.get(s, 0.0)) + amount * mult
	_quiet[s] = 0.0
	if float(buildup[s]) >= DB.cfgf("status.threshold", 100):
		buildup[s] = 0.0
		_trigger(s)
		return true
	return false


func _duration(s: String) -> float:
	match s:
		"bleed":
			return DB.cfgf("status.bleed.dot_s", 5)
		"burn":
			return DB.cfgf("status.burn.duration", 4)
		"poison":
			return DB.cfgf("status.poison.duration", 10)
		"freeze":
			var fam := str(actor.get("family")) if actor else ""
			if actor and actor.has_method("is_boss") and actor.is_boss():
				return DB.cfgf("status.freeze.boss", 1.0)
			var bonus := 0.0
			if actor and str(actor.get("faction")) != "player":
				bonus = Game.m("freeze_duration_s")
			if fam == "ogre":
				return DB.cfgf("status.freeze.ogre", 1.5) + bonus
			return DB.cfgf("status.freeze.duration", 2.5) + bonus
	return 3.0


func _trigger(s: String) -> void:
	apply(s, _duration(s))
	if s == "bleed" and actor and actor.has_method("max_hp"):
		var burst: float = actor.max_hp() * DB.cfgf("status.bleed.burst_pct", 0.15)
		if actor.has_method("is_boss") and actor.is_boss():
			burst = min(burst, DB.cfgf("status.bleed.boss_cap", 400))
		if actor.has_method("apply_dot"):
			actor.apply_dot(burst, "bleed")
	if s == "burn" and actor and actor.has_method("on_burn_panic"):
		actor.on_burn_panic(DB.cfgf("status.burn.panic_s", 1.5))


## Avança o tempo. Retorna o dano contínuo deste quadro (já em pontos de vida).
func tick(delta: float) -> float:
	var dmg := 0.0
	var decay: float = DB.cfgf("status.decay_per_s", 10)
	var wait: float = DB.cfgf("status.decay_delay_s", 2)
	for k in buildup.keys():
		_quiet[k] = float(_quiet.get(k, 0.0)) + delta
		if float(_quiet[k]) > wait:
			buildup[k] = max(0.0, float(buildup[k]) - decay * delta)
	var mhp := 100.0
	if actor and actor.has_method("max_hp"):
		mhp = actor.max_hp()
	for k in active.keys():
		active[k] = float(active[k]) - delta
		match k:
			"bleed":
				dmg += mhp * DB.cfgf("status.bleed.dot_pct", 0.05) / DB.cfgf("status.bleed.dot_s", 5) * delta
			"burn":
				dmg += mhp * DB.cfgf("status.burn.pct_per_s", 0.04) * delta
			"poison":
				dmg += mhp * DB.cfgf("status.poison.pct_per_s", 0.02) * delta
			"dot":
				dmg += float(power.get("dot", 0.0)) * delta
		if float(active[k]) <= 0.0:
			active.erase(k)
			power.erase(k)
	if actor and actor.has_method("is_boss") and actor.is_boss():
		dmg = min(dmg, 400.0 * delta)
	return dmg


## Multiplicador de velocidade de movimento pelos estados ativos.
func move_mult() -> float:
	if has("freeze") or has("rooted") or has("stun") or has("knockdown"):
		return 0.0
	var m := 1.0
	if has("slow"):
		m *= 1.0 - clamp(float(power.get("slow", 0.3)), 0.0, 0.9)
	if has("chill"):
		m *= 0.7
	return m


func incapacitated() -> bool:
	return has("freeze") or has("stun") or has("knockdown") or has("levitate")


func damage_taken_mult() -> float:
	var m := 1.0
	if has("ruin"):
		m *= 1.0 + float(power.get("ruin", 0.25))
	if has("knockdown"):
		m *= 1.25
	if has("cracked"):
		m *= 1.0 + absf(float(power.get("cracked", 0.2)))
	return m


func list_for_ui() -> Array:
	var out: Array = []
	for k in active.keys():
		out.append([k, float(active[k])])
	for k in buildup.keys():
		if float(buildup[k]) > 1.0 and not active.has(k):
			out.append([k + "_build", float(buildup[k]) / DB.cfgf("status.threshold", 100)])
	return out
