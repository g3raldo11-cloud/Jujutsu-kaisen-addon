extends Node
## AIDirector: coordena os inimigos (9.12 e 14.1).
## - Fichas de ataque: no máximo 2 atacando corpo a corpo (1 no Peregrino, 3 no Mártir)
##   e no máximo 2 atirando ao mesmo tempo.
## - Alarmes de acampamento, cerco em arco e estado de combate do jogador.

var enemies: Array = []
var _melee_holders: Array = []
var _ranged_holders: Array = []


func register(enemy: Node) -> void:
	if not enemies.has(enemy):
		enemies.append(enemy)


func unregister(enemy: Node) -> void:
	enemies.erase(enemy)
	release_token(enemy)


func clear() -> void:
	enemies.clear()
	_melee_holders.clear()
	_ranged_holders.clear()


func _clean() -> void:
	_melee_holders = _melee_holders.filter(func(e): return is_instance_valid(e) and e.is_alive())
	_ranged_holders = _ranged_holders.filter(func(e): return is_instance_valid(e) and e.is_alive())


## Pede uma ficha de ataque. kind: "melee" ou "ranged".
func request_token(enemy: Node, kind: String) -> bool:
	_clean()
	var holders: Array = _melee_holders if kind == "melee" else _ranged_holders
	if holders.has(enemy):
		return true
	var limit := Balance.melee_tokens() if kind == "melee" else int(Balance.num("fichas_ataque.distancia", 2))
	if holders.size() >= limit:
		return false
	holders.append(enemy)
	return true


func release_token(enemy: Node) -> void:
	_melee_holders.erase(enemy)
	_ranged_holders.erase(enemy)


func has_token(enemy: Node) -> bool:
	return _melee_holders.has(enemy) or _ranged_holders.has(enemy)


## Ângulo (em radianos, ao redor do jogador) que este inimigo deve ocupar no cerco.
func surround_angle(enemy: Node) -> float:
	var group: Array = []
	for e in enemies:
		if is_instance_valid(e) and e.is_alive() and e.is_engaged() and e.get("family") == "goblin":
			group.append(e)
	var idx := group.find(enemy)
	if idx < 0 or group.size() <= 1:
		return 0.0
	# Distribui em arco de 220° voltado para o lado de onde os goblins vieram.
	var spread := deg_to_rad(220.0)
	return -spread * 0.5 + spread * float(idx) / float(group.size() - 1)


func player_in_combat() -> bool:
	for e in enemies:
		if is_instance_valid(e) and e.is_alive() and e.is_engaged():
			return true
	return false


func engaged_enemies() -> Array:
	return enemies.filter(func(e): return is_instance_valid(e) and e.is_alive() and e.is_engaged())


## Maior nível de detecção (0..1) entre os inimigos e se algum já detectou o jogador.
func max_detection() -> Dictionary:
	var best := 0.0
	var alerted := false
	for e in enemies:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		best = maxf(best, float(e.get("detection")))
		if e.is_engaged():
			alerted = true
	return {"value": best, "alerted": alerted}


func raise_alarm(camp_id: String, position: Vector3) -> void:
	Events.alarm_raised.emit(camp_id, position)
	Events.noise.emit(position, Balance.num("furtividade.audicao.sino", 30), null)


## Goblins do mesmo grupo podem entrar em Medo quando o líder morre (14.1).
func notify_leader_death(group_id: String) -> void:
	for e in enemies:
		if is_instance_valid(e) and e.is_alive() and e.get("group_id") == group_id and e.get("family") == "goblin":
			if randf() < 0.4:
				e.apply_fear(3.0)
