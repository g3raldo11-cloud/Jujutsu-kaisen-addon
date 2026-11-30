class_name StatusEffects
extends RefCounted
## Efeitos de status com barra de acúmulo (9.7): Sangramento, Queimadura e Veneno.
## O acúmulo cai 10/s após 2 s sem receber mais; ao chegar a 100 o efeito ativa e a barra zera.
## O dono precisa ter: status_max_hp(), status_resist(), _status_damage(valor, tipo),
## _status_triggered(tipo) e is_boss().

const TYPES := ["sangramento", "queimadura", "veneno"]

var owner: Object
var buildup: Dictionary = {}
var since_add: Dictionary = {}
var active: Dictionary = {}      ## tipo -> {"left": s, "dps": valor}


func _init(o: Object) -> void:
	owner = o
	for t in TYPES:
		buildup[t] = 0.0
		since_add[t] = 99.0


## Soma acúmulo. Retorna true se o efeito foi ativado.
func add(type: String, amount: float) -> bool:
	if not buildup.has(type) or amount <= 0.0:
		return false
	var resist: float = owner.status_resist()
	buildup[type] = float(buildup[type]) + amount * (1.0 - resist)
	since_add[type] = 0.0
	if buildup[type] >= 100.0:
		buildup[type] = 0.0
		_trigger(type)
		return true
	return false


func _trigger(type: String) -> void:
	var max_hp: float = owner.status_max_hp()
	match type:
		"sangramento":
			var imm := max_hp * Balance.num("status.sangramento.imediato_pct", 15) / 100.0
			if owner.is_boss():
				imm = minf(imm, Balance.num("status.sangramento.max_chefe", 400))
			owner._status_damage(imm, type)
			var dur := Balance.num("status.sangramento.dot_s", 5)
			active[type] = {"left": dur, "dps": max_hp * Balance.num("status.sangramento.dot_pct", 5) / 100.0 / dur}
		"queimadura":
			active[type] = {"left": Balance.num("status.queimadura.duracao_s", 4), "dps": max_hp * Balance.num("status.queimadura.pct_por_s", 4) / 100.0}
		"veneno":
			active[type] = {"left": Balance.num("status.veneno.duracao_s", 10), "dps": max_hp * Balance.num("status.veneno.pct_por_s", 2) / 100.0}
	owner._status_triggered(type)


func update(delta: float) -> void:
	var delay := Balance.num("status.decaimento_atraso_s", 2)
	var decay := Balance.num("status.decaimento_por_s", 10)
	for t in TYPES:
		since_add[t] = float(since_add[t]) + delta
		if since_add[t] > delay and buildup[t] > 0.0:
			buildup[t] = maxf(0.0, float(buildup[t]) - decay * delta)
	for t in active.keys():
		var a: Dictionary = active[t]
		a["left"] = float(a["left"]) - delta
		owner._status_damage(float(a["dps"]) * delta, t)
		if a["left"] <= 0.0:
			active.erase(t)


func is_active(type: String) -> bool:
	return active.has(type)


func cure(type: String) -> void:
	active.erase(type)
	buildup[type] = 0.0


func clear() -> void:
	active.clear()
	for t in TYPES:
		buildup[t] = 0.0
