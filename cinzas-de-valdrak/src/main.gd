## Nó principal (main.tscn). Monta a vista em pixels (PixelView), o HUD, o gerenciador de telas e a
## camada de transições e carregamento; começa no menu principal. Cria e troca regiões (viagem,
## Lanternas, saves), cria o jogador, aplica os efeitos de tela (Mácula, pouca vida, golpe recebido,
## Fúria de Sangue, Olho do Falcão, escuridão de chefe, clarões, visão noturna) e cuida de morte,
## renascer na Lanterna, Novo Jogo+, finais e do modo "Brasa Única". Também registra estatísticas
## (inimigos vistos), repõe comerciantes e contratos ao descansar e tira capturas de tela (F12).
extends Node

const TIP_PREFIX := "loading.tip."

var view: PixelView
var hud: HUD
var screens: ScreenManager
var hud_layer: CanvasLayer
var fx_layer: CanvasLayer
var fade_rect: ColorRect
var load_panel: Control
var load_title: Label
var load_tip: Label
var load_dots: Label
var loading := false
var region: Region = null
var _fx := {"fury": 0.0, "falcon": 0.0, "dark": 0.0, "holy": 0.0}
var _fx_target := {"fury": 0.0, "falcon": 0.0, "dark": 0.0, "holy": 0.0}
var _flash_white := 0.0
var _hurt := 0.0
var _hp_ratio := 1.0
var _pulse := 0.0
var _night_vision := 0.0
var _tips: Array = []
var _load_t := 0.0


func _ready() -> void:
	Game.main = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)
	RenderingServer.set_default_clear_color(Color("#120E12"))
	view = PixelView.new()
	view.name = "PixelView"
	view.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(view)
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUDLayer"
	hud_layer.layer = 1
	add_child(hud_layer)
	hud = HUD.new()
	hud.name = "HUD"
	hud.view = view
	hud.visible = false
	hud_layer.add_child(hud)
	screens = ScreenManager.new()
	screens.name = "Screens"
	add_child(screens)
	hud.screens = screens
	fx_layer = CanvasLayer.new()
	fx_layer.name = "FXLayer"
	fx_layer.layer = 8
	add_child(fx_layer)
	_build_loading()
	fade_rect = ColorRect.new()
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0, 0, 0, 0)
	fx_layer.add_child(fade_rect)
	for k in T.table.keys():
		if str(k).begins_with(TIP_PREFIX):
			_tips.append(str(k))
	Events.enemy_alerted.connect(_on_enemy_alerted)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.lantern_rested.connect(_on_rested)
	Events.player_respawned.connect(func(): _fx_target["dark"] = 0.0)
	_to_menu()


# =============================================================== menu e partidas
func _to_menu() -> void:
	Game.in_game = false
	Game.playing = false
	_unload_region()
	hud.visible = false
	_reset_fx()
	screens.clear()
	get_tree().paused = false
	screens.open("main_menu")
	Audio.set_theme("menu")


## Chamado pela tela de Novo Jogo (3.1–3.3).
func start_new_game(class_id: String, pname: String, difficulty: String, appearance: Dictionary, one_ember: Variant = false, slot: int = 0) -> void:
	SaveSys.slot = maxi(0, slot)
	Game.new_game(class_id, pname, difficulty, appearance)
	if bool(one_ember):
		Game.state["one_ember"] = 1
		Game.state["hardcore"] = true
	screens.clear()
	await load_region(str(Game.w()["region"]), str(Game.w()["spawn"]))
	SaveSys.autosave()


func load_game(s: int, kind: String) -> void:
	if loading:
		return
	screens.clear()
	Game.playing = false
	_unload_region()
	if not SaveSys.load_save(s, kind):
		_to_menu()
		return
	if bool(Game.state.get("dead_forever", false)):
		Events.notify.emit(T.t("save.dead_forever"), "bad")
		_to_menu()
		return
	screens.clear()
	var w := Game.w()
	await load_region(str(w.get("region", "brumavale")), str(w.get("spawn", "default")), false)


func quit_to_menu() -> void:
	_to_menu()


func quit_game() -> void:
	if Game.in_game and not loading and Game.player != null and is_instance_valid(Game.player) and not Game.player.dead:
		SaveSys.autosave()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## Morte (5.10): volta à última Lanterna em que descansou (ou a Brumavale).
func respawn() -> void:
	screens.clear()
	var w := Game.w()
	var lid := str(w.get("last_lantern", ""))
	var rid := str(w.get("last_lantern_region", ""))
	var spawn := "lantern:" + lid
	if lid == "" or rid == "" or not DB.regions.has(rid):
		rid = "brumavale"
		spawn = "default"
	w["pos"] = null
	_reset_fx()
	await load_region(rid, spawn, false)
	if Game.player != null and is_instance_valid(Game.player):
		Game.player.heal_full()
	Game.state["flask"]["charges"] = Game.flask_max()
	Events.player_respawned.emit()
	SaveSys.autosave()


## "Brasa Única" (20.x): a morte apaga a partida.
func end_one_ember() -> void:
	SaveSys.delete_slot(SaveSys.slot)
	Game.state = {}
	_to_menu()


func after_ng_plus() -> void:
	Game.w()["pos"] = null
	await load_region("brumavale", "default", false)
	SaveSys.autosave()


## Depois do final, o mundo continua aberto para terminar missões e segredos.
func after_ending() -> void:
	if Game.world == null:
		await load_region(str(Game.w().get("region", "brumavale")), "default", false)
	SaveSys.autosave()


# =============================================================== regiões
## Carrega uma região (viagem entre áreas, Lanterna, save). Usa a posição salva quando houver.
func load_region(rid: String, spawn: String = "default", autosave: bool = true) -> void:
	if loading:
		return
	if not DB.regions.has(rid):
		push_warning("região desconhecida: " + rid)
		rid = "brumavale"
		spawn = "default"
	loading = true
	Game.playing = false
	await _show_loading(rid)
	_unload_region()
	await get_tree().process_frame
	var r := Region.new()
	region = r
	view.world_vp.add_child(r)
	await r.build(rid, view)
	Game.world = r
	var w := Game.w()
	w["region"] = rid
	w["spawn"] = spawn
	var pl := Player.new()
	pl.name = "Player"
	r.add_child(pl)
	var pos: Variant = w.get("pos")
	if pos is Array and (pos as Array).size() >= 3:
		pl.teleport(r.above_ground(Vector3(float(pos[0]), float(pos[1]), float(pos[2]))))
		pl.rotation.y = float(w.get("yaw", 0.0))
	else:
		var sp := r.spawn_point(spawn)
		pl.teleport(sp)
		var center := Vector3(0, sp.y, 0)
		if sp.distance_to(center) > 4.0:
			pl.rotation.y = atan2(sp.x - center.x, sp.z - center.z)
	w["pos"] = null
	view.attach_camera(pl.cam)
	Audio.set_theme(str(r.data.get("env", {}).get("music", rid)))
	hud.visible = true
	Events.region_entered.emit(rid)
	await get_tree().process_frame
	await get_tree().process_frame
	await _hide_loading()
	loading = false
	if autosave:
		SaveSys.autosave()


func _unload_region() -> void:
	if region != null and is_instance_valid(region):
		if region.get_parent() != null:
			region.get_parent().remove_child(region)
		region.queue_free()
	region = null
	Game.world = null
	Game.player = null
	view.main_camera = null


# =============================================================== carregamento e transições
func _build_loading() -> void:
	load_panel = Control.new()
	load_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	load_panel.visible = false
	load_panel.theme = UI.theme()
	fx_layer.add_child(load_panel)
	var bg := Widgets.MenuBackdrop.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_panel.add_child(bg)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_panel.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.position = Vector2(-220, -96)
	box.size = Vector2(440, 80)
	box.add_theme_constant_override("separation", 4)
	load_panel.add_child(box)
	load_title = UI.outlined(UI.title(box, "", 24), 3)
	load_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_tip = UI.outlined(UI.wrap_label(box, "", UI.BODY, UI.TEXT2, 440))
	load_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	load_dots = UI.outlined(UI.label(box, "", UI.SMALL, UI.EMBER, "small"))
	load_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _show_loading(rid: String) -> void:
	load_title.text = T.field("region", DB.regions.get(rid, {}), "name")
	load_tip.text = T.t(str(_tips[randi() % _tips.size()])) if _tips.size() > 0 else ""
	load_panel.modulate.a = 0.0
	load_panel.visible = true
	var tw := create_tween()
	tw.tween_property(load_panel, "modulate:a", 1.0, 0.25)
	await tw.finished


func _hide_loading() -> void:
	var tw := create_tween()
	tw.tween_property(load_panel, "modulate:a", 0.0, 0.35)
	await tw.finished
	load_panel.visible = false


## Escurece e clareia a tela (descansar, esperar, entrar em portas).
func fade(t: float = 0.6) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, t * 0.4)
	tw.tween_interval(t * 0.2)
	tw.tween_property(fade_rect, "color:a", 0.0, t * 0.4)


# =============================================================== efeitos de tela
## Efeitos pedidos pelo jogo: blood_fury, falcon, dark, holy (0..1), flash_white (intensidade),
## low_hp_pulse (pulso ao tomar dano) e night_vision (duração em segundos).
func fx(fx_name: String, value: Variant) -> void:
	match fx_name:
		"blood_fury":
			_fx_target["fury"] = float(value)
		"falcon":
			_fx_target["falcon"] = float(value)
		"dark":
			_fx_target["dark"] = float(value)
		"holy":
			_fx_target["holy"] = float(value)
		"flash_white":
			_flash_white = maxf(_flash_white, float(value))
		"low_hp_pulse":
			_pulse = 1.0
		"night_vision":
			_night_vision = maxf(_night_vision, float(value))
		_:
			view.fx(fx_name, value)


func set_hud_fx(hurt_flash: float, hp_ratio: float) -> void:
	_hurt = maxf(0.0, hurt_flash)
	_hp_ratio = clampf(hp_ratio, 0.0, 1.0)


func damage_indicator(from_pos: Vector3) -> void:
	hud.damage_indicator(from_pos)


func thumbnail() -> Image:
	return view.thumbnail()


func _reset_fx() -> void:
	for k in _fx.keys():
		_fx[k] = 0.0
		_fx_target[k] = 0.0
	_flash_white = 0.0
	_hurt = 0.0
	_hp_ratio = 1.0
	_pulse = 0.0
	_night_vision = 0.0
	if view:
		for k in ["fury", "falcon", "dark", "holy", "flash", "low_hp", "macula", "fade"]:
			view.fx(k, 0.0)


func _process(delta: float) -> void:
	if load_panel.visible:
		_load_t += delta
		load_dots.text = T.t("loading.text") + ".".repeat(int(_load_t * 3.0) % 4)
	if not Game.in_game or view == null:
		return
	var reduce := Settings.gb("accessibility", "reduce_effects")
	for k in _fx.keys():
		_fx[k] = move_toward(float(_fx[k]), float(_fx_target[k]), delta * 2.0)
		view.fx(k, float(_fx[k]))
	# Mácula: distorção a partir de 50
	var mac := float(Game.state.get("player", {}).get("macula", 0.0))
	view.fx("macula", clampf(mac / 100.0, 0.0, 1.0))
	# pouca vida (abaixo de 30%) com pulso ao tomar dano
	_pulse = maxf(0.0, _pulse - delta * 2.5)
	var low := 0.0
	if _hp_ratio < 0.3 and Game.player != null:
		low = (0.3 - _hp_ratio) / 0.3 * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.006))
	view.fx("low_hp", clampf(low + _pulse * 0.25 * (0.4 if reduce else 1.0), 0.0, 1.0))
	# clarões: branco (habilidades) ou vermelho (golpe recebido)
	_flash_white = maxf(0.0, _flash_white - delta * 1.6)
	if _flash_white > 0.0:
		view.fx("flash_color", Color(1, 0.97, 0.9, 1))
		view.fx("flash", _flash_white * (0.4 if reduce else 1.0))
	elif _hurt > 0.0:
		view.fx("flash_color", Color(0.75, 0.05, 0.05, 1))
		view.fx("flash", clampf(_hurt, 0.0, 0.4) * (0.15 if reduce else 0.35))
	else:
		view.fx("flash", 0.0)
	# visão noturna (Tônico de Olhos de Coruja)
	if _night_vision > 0.0:
		_night_vision = maxf(0.0, _night_vision - delta)
		view.fx("brightness", Settings.gf("graphics", "brightness") * (1.0 + 0.6 * minf(_night_vision, 1.0)))
		if _night_vision <= 0.0:
			view.fx("brightness", Settings.gf("graphics", "brightness"))


# =============================================================== registros
func _enemy_key(e: Node) -> String:
	if e is Boss and str((e as Boss).boss_id) != "":
		return str((e as Boss).boss_id)
	return str(e.get("enemy_id"))


func _mark_seen(e: Node) -> void:
	if not Game.in_game or e == null or not is_instance_valid(e):
		return
	var st: Dictionary = Game.state.get("stats", {})
	if not st.has("seen"):
		st["seen"] = {}
	var key := _enemy_key(e)
	if key != "" and key != "<null>":
		st["seen"][key] = true


func _on_enemy_alerted(e: Node) -> void:
	_mark_seen(e)


func _on_enemy_killed(e: Node, _killer: Node) -> void:
	_mark_seen(e)


## Descansar repõe os comerciantes e renova as ofertas do Quadro de Contratos (16.4).
func _on_rested(_lid: String) -> void:
	Shop.restock_all()
	Game.state["bounty_offers_day"] = -1


# =============================================================== teclas globais
## O mundo é desenhado num SubViewport que não recebe eventos de entrada: o movimento do mouse que
## chega à janela vai daqui para o jogador (teclado e controle são lidos direto do Input).
func _input(e: InputEvent) -> void:
	var pl := Game.player as Player
	if e is InputEventMouseMotion and pl != null and is_instance_valid(pl):
		pl.mouse_look(e as InputEventMouseMotion)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("screenshot") and not e.is_echo():
		_screenshot()
		get_viewport().set_input_as_handled()


func _screenshot() -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var p := "user://screenshots/valdrak_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	img.save_png(p)
	Events.notify.emit(T.t("ui.screenshot", [ProjectSettings.globalize_path(p)]), "info")
