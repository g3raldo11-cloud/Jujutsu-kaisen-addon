class_name Tutorial
extends Node
## Tutorial integrado (Apêndice B): dicas curtas de 6 s que aparecem só quando são
## relevantes, abertura na vala comum e a sequência de objetivos da fatia vertical.

var world: Node
var _intro_t := -1.0
var _look_accum := 0.0
var _last_yaw := 0.0
var _combat_hint_t := -1.0
var _hp_hint_done := false


func setup(w: Node) -> void:
	world = w
	Events.enemy_alerted.connect(_on_enemy_alerted)
	Events.level_up.connect(func(_l): show_hint("HINT_ATTRIBUTES"))
	Events.parry_success.connect(func(_e): show_hint("HINT_PARRY"))
	Events.lantern_lit.connect(_on_lantern_lit)


func show_hint(key: String) -> void:
	if Game.pdata == null or Game.pdata.hints_shown.has(key):
		return
	Game.pdata.hints_shown.append(key)
	if Settings.get_value("hints", true):
		Events.hint.emit(key)


## Abertura: tela preta, chuva e corvos, "Esse aqui ainda respira?", câmera abrindo devagar.
func start_intro() -> void:
	_intro_t = 0.0
	var p: Player = Game.player
	p.move_state = Player.Move.SCRIPTED
	p._pitch = deg_to_rad(70.0)
	p.cam_extra = Vector3(0, -1.15, 0)
	p.cam_extra_roll = 18.0
	Events.screen_flash.emit(Color.BLACK, 4.5)
	Audio.play("crow", -4.0, 0.0)
	Events.subtitle.emit(tr("INTRO_VOICE"))


func _process(delta: float) -> void:
	var p: Player = Game.player
	if p == null or Game.pdata == null:
		return
	if _intro_t >= 0.0:
		_intro_t += delta
		var k := clampf((_intro_t - 2.5) / 3.0, 0.0, 1.0)
		var e := ease(k, -2.0)
		p.cam_extra = Vector3(0, lerpf(-1.15, 0.0, e), 0)
		p.cam_extra_roll = lerpf(18.0, 0.0, e)
		if _intro_t < 5.5:
			p._pitch = lerpf(deg_to_rad(70.0), deg_to_rad(10.0), e)
		if _intro_t >= 5.5:
			_intro_t = -1.0
			p.move_state = Player.Move.NORMAL
			p.cam_extra = Vector3.ZERO
			p.cam_extra_roll = 0.0
			Game.pdata.intro_done = true
			show_hint("HINT_LOOK")
		return
	# Olhar ao redor -> dica de movimento
	if not Game.pdata.hints_shown.has("HINT_MOVE") and Game.pdata.hints_shown.has("HINT_LOOK"):
		_look_accum += absf(wrapf(p.rotation.y - _last_yaw, -PI, PI))
		_last_yaw = p.rotation.y
		if _look_accum > 1.5:
			show_hint("HINT_MOVE")
	# Zonas de dica definidas em data/world_bosque.json
	for d in DataDB.world.get("dicas", []):
		var key := String(d["chave"])
		if Game.pdata.hints_shown.has(key):
			continue
		var pos := Vector2(float(d["pos"][0]), float(d["pos"][1]))
		if Vector2(p.global_position.x, p.global_position.z).distance_to(pos) <= float(d["raio"]):
			if key == "HINT_ASSASSINATE" and not Game.pdata.has_weapon:
				continue
			show_hint(key)
	# Sequência de dicas de combate
	if _combat_hint_t >= 0.0:
		_combat_hint_t += delta
		if _combat_hint_t > 6.5 and not Game.pdata.hints_shown.has("HINT_DODGE"):
			show_hint("HINT_DODGE")
		elif _combat_hint_t > 13.0 and not Game.pdata.hints_shown.has("HINT_BLOCK"):
			show_hint("HINT_BLOCK")
			_combat_hint_t = -1.0
	if not _hp_hint_done and p.hp < p.max_hp() * 0.5:
		_hp_hint_done = true
		show_hint("HINT_BELT")
	if Game.is_night() and not Game.pdata.hints_shown.has("HINT_TORCH"):
		show_hint("HINT_TORCH")
	_update_objective(p)


func _on_enemy_alerted(_e: Node) -> void:
	if Game.pdata and Game.pdata.has_weapon and not Game.pdata.hints_shown.has("HINT_ATTACK"):
		show_hint("HINT_ATTACK")
		_combat_hint_t = 0.0


func _on_lantern_lit(_l: Node) -> void:
	if Game.pdata.objective == "OBJ_LANTERN":
		Game.set_objective("OBJ_CAMP")


func _update_objective(p: Player) -> void:
	var pos := Vector2(p.global_position.x, p.global_position.z)
	match Game.pdata.objective:
		"OBJ_WAKE":
			var ditch: Array = DataDB.world["vala_comum"]["pos"]
			if p.global_position.y > Game.terrain_height(float(ditch[0]), float(ditch[1])) + 0.9 and p.is_on_floor():
				Game.set_objective("OBJ_WEAPON")
				show_hint("HINT_INTERACT")
		"OBJ_CAMP":
			var c: Array = DataDB.world["acampamento"]["centro"]
			if pos.distance_to(Vector2(float(c[0]), float(c[1]))) < 32.0:
				Game.set_objective("OBJ_OGRE")
		"OBJ_MOTHER_TREE":
			var m: Array = DataDB.world["marcos"]["arvore_mae"]
			if pos.distance_to(Vector2(float(m[0]), float(m[1]))) < 18.0:
				Game.set_objective("OBJ_DONE")
