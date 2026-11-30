extends Node
## Game: estado global da sessão e serviços compartilhados (hitstop, XP, menus,
## referências ao jogador, ao mundo e ao HUD).

enum State { MENU, LOADING, PLAYING, DEAD }

var state: int = State.MENU
var pdata: PlayerData = null
var player: Node = null        ## Player (CharacterBody3D)
var world: Node = null         ## GameWorld
var hud: Node = null           ## HUD
var main: Node = null          ## Main (cena raiz)

var _hitstop_until_usec: int = 0
var _menus_open: Array = []
var _in_combat: bool = false
var debug_god: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.damage_dealt.connect(_on_damage_dealt)


func _process(delta: float) -> void:
	# Fim do hitstop em tempo real (Engine.time_scale não afeta o relógio do sistema).
	if _hitstop_until_usec > 0 and Time.get_ticks_usec() >= _hitstop_until_usec:
		_hitstop_until_usec = 0
		Engine.time_scale = Settings.base_time_scale()
	if state == State.PLAYING and pdata and not get_tree().paused:
		pdata.play_time += delta
		var combat := AIDirector.player_in_combat()
		if combat != _in_combat:
			_in_combat = combat
			Events.combat_state_changed.emit(combat)


# ------------------------------------------------------------ sensação de impacto
## Congela o jogo por alguns centésimos de segundo ao acertar (4.11).
func hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	var end := Time.get_ticks_usec() + int(duration * 1000000.0)
	if end > _hitstop_until_usec:
		_hitstop_until_usec = end
	Engine.time_scale = Settings.base_time_scale() * 0.02


func shake(intensity: float, duration: float) -> void:
	if player and player.has_method("add_shake"):
		player.add_shake(intensity, duration)


func in_combat() -> bool:
	return _in_combat


# ------------------------------------------------------------ tempo do mundo
func time_of_day() -> float:
	return pdata.time_of_day if pdata else 12.0


func is_night() -> bool:
	var h := time_of_day()
	return h >= 18.5 or h < 5.0


func terrain_height(x: float, z: float) -> float:
	if world and world.has_method("height_at"):
		return world.height_at(x, z)
	return 0.0


# ------------------------------------------------------------ progressão
func give_xp(amount: int, source: String = "") -> void:
	if amount <= 0 or pdata == null:
		return
	var levels: Array = pdata.stats.add_xp(amount)
	Events.xp_gained.emit(amount, source)
	for lv in levels:
		Events.level_up.emit(int(lv))
	if levels.size() > 0:
		for id in pdata.stats.unlock_abilities_for_level():
			Events.ability_unlocked.emit(String(id))
	Events.stats_changed.emit()


func set_objective(key: String) -> void:
	if pdata == null or pdata.objective == key:
		return
	pdata.objective = key
	Events.objective_changed.emit(key)


func _on_enemy_killed(enemy: Node, _info: DamageInfo) -> void:
	if pdata == null or enemy == null:
		return
	var id := String(enemy.get("enemy_id"))
	pdata.kills[id] = int(pdata.kills.get(id, 0)) + 1


func _on_damage_dealt(info: DamageInfo) -> void:
	if pdata and info and info.source == player:
		pdata.max_damage = maxi(pdata.max_damage, int(info.final_amount))


# ------------------------------------------------------------ menus e pausa
## Menus que pausam o jogo (inventário, personagem, pausa...). 19.4: abrir menu pausa.
func open_menu(menu: Node) -> void:
	if not _menus_open.has(menu):
		_menus_open.append(menu)
	_update_pause()


func close_menu(menu: Node) -> void:
	_menus_open.erase(menu)
	_update_pause()


func any_menu_open() -> bool:
	_menus_open = _menus_open.filter(func(m): return is_instance_valid(m))
	return not _menus_open.is_empty()


func close_all_menus() -> void:
	for m in _menus_open.duplicate():
		if is_instance_valid(m) and m.has_method("close"):
			m.close()
	_menus_open.clear()
	_update_pause()


func _update_pause() -> void:
	var open := any_menu_open()
	if state == State.PLAYING or state == State.DEAD:
		get_tree().paused = open
	capture_mouse(not open and state == State.PLAYING)


func capture_mouse(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func reset_session() -> void:
	_menus_open.clear()
	_hitstop_until_usec = 0
	Engine.time_scale = Settings.base_time_scale()
	get_tree().paused = false
	player = null
	world = null
	_in_combat = false
