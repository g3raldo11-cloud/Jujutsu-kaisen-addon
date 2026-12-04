## Teste de fumaça do jogo rodando: menu → novo jogo em Brumavale → movimento, combate e inimigos →
## poderes de artefato → Frasco, comida e fôlego → telas do jogo → salvar e carregar → conquistas e
## Novo Jogo+ → as sete regiões, de dia e de noite → mapa grande (cordilheira e barreira da borda,
## acampamentos, patrulhas, grupos que surgem longe da vista, missões do quadro e do Marco Antigo)
## → as seis classes. Termina com "SMOKE_DONE falhas=N".
##   godot --headless --fixed-fps 60 --path . res://tests/smoke.tscn
## Com uma tela (xvfb-run, por exemplo), "-- shots dir=<pasta>" também grava capturas.
extends Node

const REGIONS := ["hanged_woods", "greenmire_marsh", "black_iron_mines", "saint_aurelia_ruins", "gorthak_fortress", "the_rift", "brumavale"]
const CLASSES := ["warrior", "mage", "archer", "rogue", "cleric", "necromancer"]
const SCREENS := ["inventory", "character", "skills", "map", "journal", "artifacts", "craft", "flask", "stash", "board", "wait", "save", "load", "options", "pause", "appearance", "credits", "achievements"]

var main: Node
var fails := 0
var shots := false
var shot_dir := "user://shots"
var used: Array = []
var dealt := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "shots":
			shots = true
		elif a.begins_with("dir="):
			shot_dir = a.substr(4)
	Achievements.persist = false      # o teste não grava as conquistas do perfil
	main = load("res://main.tscn").instantiate()
	add_child(main)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _until(cond: Callable, max_frames: int) -> bool:
	for i in range(max_frames):
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _ok(cond: bool, what: String) -> void:
	print(("OK     " if cond else "FALHOU ") + what)
	if not cond:
		fails += 1


func _shot(shot_name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	img.save_png(shot_dir.path_join(shot_name + ".png"))
	print("captura ", shot_name)


func _loaded(rid: String) -> bool:
	return not main.loading and Game.player != null and is_instance_valid(Game.player) and Game.region_id() == rid and Game.world != null


func _run() -> void:
	await _frames(20)
	_ok(main.screens.is_open("main_menu"), "menu principal aberto")
	await _shot("01_menu")
	main.screens.open("new_game")
	await _frames(10)
	await _shot("02_novo_jogo")
	main.screens.clear()
	# ------------------------------------------------------------ novo jogo
	main.start_new_game("warrior", "Teste", "bearer", {})
	_ok(await _until(_loaded.bind("brumavale"), 6000), "novo jogo carregou Brumavale")
	var pl: Player = Game.player
	await _frames(60)
	_ok(main.hud.visible, "HUD visível")
	await _shot("03_brumavale")
	# movimento
	var p0 := pl.global_position
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	await _frames(5)
	_ok(pl.global_position.distance_to(p0) > 0.5, "o jogador anda (%.1f m)" % pl.global_position.distance_to(p0))
	await _test_look(pl)
	# combate contra goblins gerados
	pl.god = true
	print(Debug.run("spawn goblin_raider 1 2"))
	await _frames(30)
	# um barulho (como um golpe no escudo) chama a atenção mesmo de quem está de costas
	pl.noise_event(pl.global_position, 20.0)
	await _frames(240)
	var alerted := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as Enemy
		print("  %s estado=%s atenção=%.2f dist=%.1f" % [en.enemy_id, en.ai_state, en.awareness, en.global_position.distance_to(pl.global_position)])
		if en.ai_state in ["alert", "combat", "flee"]:
			alerted += 1
	_ok(alerted > 0, "goblins viram o jogador (%d)" % alerted)
	for i in range(6):
		Input.action_press("attack")
		await _frames(4)
		Input.action_release("attack")
		await _frames(26)
	await _shot("04_combate")
	print(Debug.run("kill"))
	await _frames(30)
	pl.god = false
	# ------------------------------------------------------------ artefatos
	await _test_artifacts(pl)
	# ------------------------------------------------------------ telas
	for sid in SCREENS:
		var s: Variant = main.screens.open(sid, {})
		await _frames(6)
		_ok(s != null, "tela " + sid)
		if sid in ["inventory", "character", "skills", "map", "journal", "craft", "achievements"]:
			await _shot("05_tela_" + sid)
		main.screens.close_all()
		await _frames(3)
	# ------------------------------------------------------------ salvar e carregar
	var lv := Game.level()
	_ok(SaveSys.save("manual"), "salvar")
	main.load_game(SaveSys.slot, "manual")
	_ok(await _until(_loaded.bind("brumavale"), 6000), "carregar o jogo salvo")
	_ok(Game.level() == lv, "nível preservado no salvamento")
	# ------------------------------------------------------------ conquistas e Novo Jogo+
	await _test_achievements_and_ng()
	_test_craft_set()
	# ------------------------------------------------------------ regiões
	var n := 6
	for rid in REGIONS:
		var t0 := Time.get_ticks_msec()
		Game.travel(rid, "default")
		await _frames(2)
		var ok: bool = await _until(_loaded.bind(rid), 9000)
		_ok(ok, "região " + rid)
		if not ok:
			continue
		# viagem rápida em até 15 s (19.6); com capturas o render é por software e não conta
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		_ok(secs <= 15.0 or shots, "carregamento de %s em %.1f s" % [rid, secs])
		Game.player.god = true
		Game.w()["time"] = 11.0
		await _frames(120)
		await _shot("%02d_%s" % [n, rid])
		Game.w()["time"] = 22.5
		await _frames(120)
		if rid in ["hanged_woods", "greenmire_marsh", "the_rift"]:
			await _shot("%02d_%s_noite" % [n, rid])
		n += 1
		var enemies := get_tree().get_nodes_in_group("enemy").size()
		Game.world._ai_budget(Game.player.global_position)
		var full: int = Game.world.full_ai_count()
		_ok(full <= int(DB.cfgf("enemies.max_full_ai", 20)), "orçamento de IA em %s" % rid)
		print("  inimigos em %s: %d (com IA completa: %d)" % [rid, enemies, full])
	await _test_world()
	# orçamento de partículas (19.6): uma explosão pedida com 2.000 não passa de 300
	var lp := FX.live_particles
	FX.burst(Game.player.global_position + Vector3(0, 1, 0), "spark", 2000)
	_ok(FX.live_particles - lp <= 300 and FX.live_particles <= 5000, "teto de partículas (%d vivas)" % FX.live_particles)
	# ------------------------------------------------------------ as seis classes e suas habilidades
	Events.ability_used.connect(_on_ability_used)
	Events.damage_dealt.connect(_on_damage_dealt)
	for cls in CLASSES:
		await _test_class(cls)
	print("SMOKE_DONE falhas=", fails)
	get_tree().quit(1 if fails > 0 else 0)


## Mapa grande: 448 m de lado, cordilheira alta em toda a borda (menos no vale das saídas), barreira
## invisível na encosta, nada de escalar a montanha, acampamentos com missão (descobrir → limpar →
## queimar o estandarte), patrulhas nas estradas, grupos que surgem longe e somem quando ficam longe,
## missões do quadro e o Marco Antigo de Brumavale.
func _test_world() -> void:
	Game.travel("hanged_woods", "default")
	await _frames(2)
	_ok(await _until(_loaded.bind("hanged_woods"), 9000), "Bosque para o teste do mapa grande")
	var w: Region = Game.world
	var ter: Terrain = w.terrain
	var pl: Player = Game.player
	pl.god = true
	Game.w()["time"] = 11.0
	_ok(is_equal_approx(ter.half, 224.0), "região com 448 m de lado (%.0f m)" % (ter.half * 2.0))
	# cordilheira: alta em toda a volta do mapa
	var low := 0
	var samples := 0
	for i in range(64):
		var t := -ter.half + 4.0 + i * (ter.half * 2.0 - 8.0) / 63.0
		for p in [Vector2(t, -ter.half + 2.0), Vector2(t, ter.half - 2.0), Vector2(-ter.half + 2.0, t), Vector2(ter.half - 2.0, t)]:
			samples += 1
			if ter.height_at(p.x, p.y) < 25.0:
				low += 1
	_ok(low == 0, "borda de montanha alta em toda a volta (%d de %d pontos baixos)" % [low, samples])
	_ok(ter.height_at(0, 186) < ter.height_at(30, 186) - 4.0, "vale na cordilheira atrás da saída (%.1f m contra %.1f m)" % [ter.height_at(0, 186), ter.height_at(30, 186)])
	_ok(w.climb_blocked(Vector3(0, 0, 200)) and not w.climb_blocked(Vector3(0, 0, 100)), "não dá para se agarrar na cordilheira")
	# save de versão antiga com outro relevo: o jogador nunca começa enterrado
	var save_y := ter.height_at(40, 40)
	_ok(w.above_ground(Vector3(40, save_y - 6.0, 40)).y > save_y and is_equal_approx(w.above_ground(Vector3(40, save_y + 3.0, 40)).y, save_y + 3.0), "posição salva abaixo do chão volta para cima dele")
	# morte no vazio: o Eco de Brasa fica no último chão firme, onde dá para buscar
	var keep_safe := w.last_safe
	w.last_safe = w.ground(20, 20) + Vector3(0, 0.3, 0)
	pl.teleport(Vector3(20, -30, 20))
	var spot_void := pl.echo_spot()
	pl.teleport(w.ground(20, 20) + Vector3(0, 0.3, 0))
	_ok(spot_void.is_equal_approx(w.last_safe) and pl.echo_spot().is_equal_approx(pl.global_position), "morrer no vazio deixa o Eco de Brasa no último chão firme")
	w.last_safe = keep_safe
	# barreira invisível: um raio bem acima das montanhas bate nela antes do fim do mapa
	var space := pl.get_world_3d().direct_space_state
	var hits := 0
	for dir in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var from: Vector3 = dir * 150.0 + Vector3(0, 120, 0)
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1))
		if not r.is_empty() and (r["position"] as Vector3).dot(dir) < ter.barrier_half() + 2.0:
			hits += 1
	_ok(hits == 4, "barreira invisível nos 4 lados (%d)" % hits)
	# andar para fora: o jogador para antes do fim do mapa e não cai no vazio
	pl.teleport(w.ground(150, 60) + Vector3(0, 0.5, 0))
	pl.rotation.y = -PI * 0.5
	await _frames(5)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _frames(720)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _frames(10)
	var pp := pl.global_position
	_ok(maxf(absf(pp.x), absf(pp.z)) < ter.barrier_half() + 1.0 and pp.y > -10.0, "o jogador não sai do mapa andando (x=%.0f, y=%.0f)" % [pp.x, pp.y])
	await _shot("15_cordilheira")
	# acampamentos
	_ok(w.camps.size() == 2, "acampamentos no Bosque (%d)" % w.camps.size())
	var cid := "hw_poachers_camp"
	var camp_en: Array = []
	var patrols := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as Enemy
		if en == null or en.dead:
			continue
		if en.quest_tag == "camp:" + cid:
			camp_en.append(en)
		if not en._patrol.is_empty():
			patrols += 1
	_ok(camp_en.size() == 6, "inimigos e chefe no acampamento (%d)" % camp_en.size())
	_ok(patrols > 0, "patrulhas nas estradas (%d inimigos)" % patrols)
	var cp: Vector3 = w.camps[cid]["pos"]
	pl.teleport(w.ground(cp.x + 20.0, cp.z) + Vector3(0, 0.5, 0))
	await _frames(60)
	await _shot("16_acampamento")
	_ok(QuestSys.is_active("sq_camp_poachers") and QuestSys.stage("sq_camp_poachers") == 1, "descobrir o acampamento inicia a missão dele")
	for en in camp_en:
		en.die(pl)
	await _frames(5)
	_ok(not w.camp_active(cid) and QuestSys.stage("sq_camp_poachers") == 2, "limpar o acampamento avança a missão")
	var banner: Interactable = null
	for it in w.interactables:
		if is_instance_valid(it) and it.id == cid + "_banner":
			banner = it
	_ok(banner != null, "estandarte do acampamento")
	if banner:
		Interactions.run(banner, pl)
	await _frames(5)
	_ok(QuestSys.is_done("sq_camp_poachers"), "queimar o estandarte conclui a missão do acampamento")
	# grupos que surgem longe da vista quando há poucos inimigos por perto
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Enemy and not e.dead and e.global_position.distance_to(pl.global_position) < 130.0:
			e.die(null, true)
	await _frames(3)
	var dyn: Array = []
	for i in range(8):
		w._director(pl.global_position)
		await _frames(2)
		for e in get_tree().get_nodes_in_group("enemy"):
			if e is Enemy and not e.dead and bool(e.opts.get("dyn", false)) and not dyn.has(e):
				dyn.append(e)
		if dyn.size() > 0:
			break
	var dmin := 1e9
	for e in dyn:
		dmin = minf(dmin, e.global_position.distance_to(pl.global_position))
	_ok(dyn.size() > 0 and dmin > 55.0, "grupo surge longe do jogador (%d inimigos, o mais perto a %.0f m)" % [dyn.size(), dmin])
	pl.teleport(w.ground(-150, -150) + Vector3(0, 0.5, 0))
	await _frames(3)
	w._ai_budget(pl.global_position)
	await _frames(3)
	var left := 0
	for e in dyn:
		if is_instance_valid(e):
			left += 1
	_ok(left == 0, "grupos soltos somem quando ficam longe (%d restam)" % left)
	# mapa da tela segue o tamanho da região
	MapScreen.clear_cache()
	var tex := MapScreen.map_texture("hanged_woods")
	_ok(tex != null and tex.get_width() == ter.n - 1, "mapa da tela com o tamanho novo (%d px)" % (tex.get_width() if tex else 0))
	# quadro: as missões do quadro aparecem quando a região delas está aberta
	Game.state["quests"]["q_closed_gates"] = {"s": "done", "stage": 0, "p": {}}
	var bs: Variant = main.screens.open("board", {})
	await _frames(6)
	var listed := false
	if bs != null:
		for c in bs.list.get_children():
			for l in c.find_children("*", "Label", true, false):
				if (l as Label).text.begins_with(T.field("quest", DB.quests["sq_board_wolves"], "name")):
					listed = true
	_ok(listed, "missão do quadro oferecida no Quadro de Contratos")
	main.screens.close_all()
	QuestSys.start("sq_board_wolves")
	for i in range(8):
		QuestSys.progress("kill", {"enemy": "maculate_wolf", "tag": ""})
	_ok(QuestSys.is_done("sq_board_wolves"), "missão do quadro concluída ao caçar os lobos")
	# Brumavale: Marco Antigo e as 4 Pedras do Caminho
	Game.travel("brumavale", "default")
	await _frames(2)
	_ok(await _until(_loaded.bind("brumavale"), 9000), "Brumavale para o Marco Antigo")
	w = Game.world
	pl = Game.player
	pl.god = true
	pl.teleport(w.ground(-136, -48) + Vector3(0, 0.5, 0))
	await _frames(60)
	_ok(QuestSys.is_active("sq_waystones") and QuestSys.stage("sq_waystones") == 1, "descobrir o Marco Antigo inicia a missão")
	for it in w.interactables.duplicate():
		if is_instance_valid(it) and it.kind == "pickup" and it.id == "qi_waystone":
			Interactions.run(it, pl)
			await _frames(2)
	_ok(QuestSys.stage("sq_waystones") == 2, "as 4 Pedras do Caminho recolhidas (%d)" % Game.inv.count("qi_waystone"))
	for it in w.interactables:
		if is_instance_valid(it) and it.id == "br_waymark":
			Interactions.run(it, pl)
	await _frames(5)
	_ok(QuestSys.is_done("sq_waystones") and Game.inv.count("qi_waystone") == 0, "as pedras voltam ao Marco Antigo")


## Olhar (4.1): o movimento do mouse entra pela janela, como o que vem do sistema, e gira a câmera
## (o jogador fica dentro do SubViewport do mundo, que não recebe eventos por conta própria); com a
## suavização ligada o giro chega aos poucos; as setas também giram.
func _test_look(pl: Player) -> void:
	var k := float(Settings.g("controls", "mouse_sens", 2.0)) * DB.cfgf("player.mouse_look_rad", 0.0013)
	var yaw0 := pl.rotation.y
	var pitch0 := pl.pitch
	get_tree().root.push_input(_motion(Vector2(-100, -30)))
	await _frames(2)
	var dyaw := angle_difference(yaw0, pl.rotation.y)
	var dpitch := pl.pitch - pitch0
	_ok(absf(dyaw - 100.0 * k) < 0.005 and absf(dpitch - 30.0 * k) < 0.005,
		"o mouse gira a câmera (%.3f e %.3f rad; esperado %.3f e %.3f)" % [dyaw, dpitch, 100.0 * k, 30.0 * k])
	# suavização (sem passar por Settings.set_v, que avisaria a interface e as conquistas)
	var controls: Dictionary = Settings.data["controls"]
	var had: Variant = controls.get("mouse_smoothing")
	controls["mouse_smoothing"] = true
	yaw0 = pl.rotation.y
	get_tree().root.push_input(_motion(Vector2(100, 0)))
	await _frames(1)
	var first := angle_difference(pl.rotation.y, yaw0)
	await _frames(60)
	var total := angle_difference(pl.rotation.y, yaw0)
	if had == null:
		controls.erase("mouse_smoothing")
	else:
		controls["mouse_smoothing"] = had
	_ok(first > 0.0 and first < 100.0 * k * 0.8 and absf(total - 100.0 * k) < 0.005,
		"suavização do mouse (%.3f rad no 1º quadro, %.3f no fim)" % [first, total])
	# setas (evento de tecla de verdade, pelo mapa de controles)
	yaw0 = pl.rotation.y
	Input.parse_input_event(_key(KEY_RIGHT, true))
	Input.flush_buffered_events()
	await _frames(20)
	Input.parse_input_event(_key(KEY_RIGHT, false))
	Input.flush_buffered_events()
	await _frames(2)
	var turned := angle_difference(pl.rotation.y, yaw0)
	_ok(turned > 0.2, "a seta para a direita gira a câmera (%.2f rad)" % turned)


func _motion(rel: Vector2) -> InputEventMouseMotion:
	var mm := InputEventMouseMotion.new()
	mm.relative = rel
	mm.screen_relative = rel
	mm.position = Vector2(320, 180)
	mm.global_position = Vector2(320, 180)
	return mm


func _key(code: Key, pressed: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = pressed
	return e


func _test_artifacts(pl: Player) -> void:
	var all: Array = DB.artifacts.keys()
	for aid in all:
		Game.state["artifacts"]["owned"][aid] = 4
	var set_a := ["art_unquenched_candle", "art_saint_aurelia_bell", "art_weaver_silk", "art_broken_shackle",
		"art_drowned_king_crown", "art_talking_skull", "art_shaman_eye", "art_ancient_blood_flask",
		"art_grok_stomach", "art_primordial_ember", "art_drowned_tear", "art_bishop_mask"]
	Game.state["artifacts"]["equipped"] = set_a.duplicate()
	Game.recompute()
	await _frames(5)
	_ok(pl.arts.light_radius >= 12.0 and pl.in_light(), "Vela: luz própria")
	_ok("slow" in pl.statuses.immune and "rooted" in pl.statuses.immune and "knockdown" in pl.statuses.immune, "Grilhão: imunidades")
	_ok(Game.flask_max() == int(Game.state["flask"]["max"]) - 1, "Frasco de Sangue Antigo: uma carga a menos")
	await _frames(20)
	_ok(float(Game.state["player"]["macula"]) >= 30.0, "Coroa: Mácula mínima 30")
	# Sino: atordoa um morto-vivo por perto
	var fwd := pl.forward_flat()
	var kp := pl.global_position + fwd * 5.0
	kp.y = Game.world.height_at(kp.x, kp.z)
	var knight: Enemy = Game.world.spawn_enemy("hollow_knight", 1, kp)
	await _frames(3)
	pl.arts._bell_t = 99.0
	await _frames(3)
	_ok(knight != null and knight.statuses.has("stun"), "Sino: atordoa mortos-vivos")
	# Crânio Falante: ataque pelas costas
	if knight != null and is_instance_valid(knight):
		knight.global_position = pl.global_position - fwd * 3.0
		knight.atk_phase = "windup"
		knight.target = pl
		pl.arts._scan_t = 0.0
		pl.arts._tick_backstab(0.1)
		_ok(pl.arts.warn_marks.size() > 0, "Crânio: aviso de ataque pelas costas")
		knight.queue_free()
	await _frames(5)
	# Seda: teia na esquiva
	pl.stamina = pl.max_stamina()
	pl.arts._web_cd = 0.0
	await _until(pl.is_on_floor, 120)
	pl._try_dodge(Vector2(1, 0))
	var webs := 0
	for a in get_tree().get_nodes_in_group("area_effect"):
		if str(a.get("kind")) == "web":
			webs += 1
	_ok(webs > 0, "Seda: teia ao esquivar")
	await _frames(40)
	# Estômago de Grok: comida dá FOR
	var str0 := float(Game.stats["attrs"]["str"])
	Game.inv.add("jerky", 2)
	_ok(pl.use_item("jerky"), "comer")
	await _frames(150)
	Game.recompute()
	_ok(float(Game.stats["attrs"]["str"]) > str0, "Estômago de Grok: +FOR depois de comer (%.1f → %.1f)" % [str0, float(Game.stats["attrs"]["str"])])
	# Frasco de Sangue Antigo: mana e stamina
	pl.stamina = 0.0
	Game.state["flask"]["charges"] = 1
	_ok(pl.use_item("vigil_flask"), "beber do Frasco")
	await _frames(90)
	_ok(pl.stamina >= 40.0, "Frasco devolve stamina (%.0f)" % pl.stamina)
	# Lágrima da Afogada e fôlego
	var wl := float(Game.world.terrain.water_level)
	var keep := pl.global_position
	pl.global_position = Vector3(keep.x, wl - 4.0, keep.z)
	pl.breath = 1.0
	pl._tick_breath(1.0)
	_ok(pl.breath >= 0.999, "Lágrima: respira debaixo d'água")
	Game.state["artifacts"]["equipped"].erase("art_drowned_tear")
	Game.recompute()
	pl._tick_breath(1.0)
	_ok(pl.breath < 0.99, "sem a Lágrima o fôlego acaba (%.2f)" % pl.breath)
	pl.global_position = keep
	pl.breath = 1.0
	await _frames(10)
	# Brasa Primordial: renasce, e de novo após descansar
	pl.revive_used = false
	pl.hp = 1.0
	pl._die()
	_ok(not pl.dead and pl.hp > 1.0 and pl.revive_used, "Brasa: renasce ao morrer")
	Events.lantern_rested.emit("")
	_ok(not pl.revive_used, "Brasa: volta a valer após descansar")
	await _frames(30)
	# HUD e mapa com as revelações ligadas
	main.screens.open("map", {})
	await _frames(6)
	main.screens.close_all()
	Game.state["artifacts"]["equipped"] = []
	Game.recompute()
	await _frames(5)
	_ok(pl.statuses.immune.is_empty() and not pl.arts.has_own_light(), "artefatos retirados desfazem os efeitos")
	pl.heal_full()


## Conquistas (sem gravar o arquivo do perfil) e os níveis e o dano dos inimigos no Novo Jogo+.
func _test_achievements_and_ng() -> void:
	Achievements.reset_for_tests()
	_ok(Achievements.list().size() >= 20 and Achievements.unlocked_count() == 0, "conquistas carregadas (%d)" % Achievements.list().size())
	# Grok sem levar dano: com dano não libera, sem dano libera
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar boss_id := \"grok\"\n"
	gs.reload()
	var fake: Node = gs.new()
	Achievements._on_boss_started(fake)
	Achievements._on_player_damaged({"amount": 12.0})
	Achievements._on_boss_defeated("grok")
	_ok(not Achievements.is_unlocked("ach_grok_flawless"), "Grok com dano não libera \"Intocado\"")
	Achievements._on_boss_started(fake)
	Achievements._on_boss_defeated("grok")
	_ok(Achievements.is_unlocked("ach_grok_flawless"), "Grok sem dano libera \"Intocado\"")
	fake.free()
	# melhoria +10 e item lendário
	var it := ItemGen.make_weapon("sword", 2, "rare", 15, false)
	it["upgrade"] = 10
	Game.inv.add(it)
	Events.item_upgraded.emit(it)
	_ok(Achievements.is_unlocked("ach_plus_ten"), "\"Obra-Prima\" com um item +10")
	var leg_ids: Array = DB.legendaries.keys()
	if leg_ids.size() > 0:
		Game.inv.add(ItemGen.make_legendary(str(leg_ids[0]), 2, 15))
		_ok(Achievements.is_unlocked("ach_legendary"), "\"Lenda nas Mãos\" ao pegar um lendário")
	# pergaminho do Túmulo do Guarda-Caça: libera o arco longo de Faixa II antes do nível 3 de costura
	var lb := {"kind": "weapon", "type": "longbow", "slot": ""}
	var sb := {"kind": "weapon", "type": "shortbow", "slot": ""}
	Game.inv.add("scroll_r_longbow_gamekeeper", 1)
	_ok(DB.item_name("scroll_r_longbow_gamekeeper") == "Pergaminho: Arco Longo do Caçador", "nome do pergaminho do Arco Longo do Caçador")
	_ok(Crafting.read_scroll("scroll_r_longbow_gamekeeper") and Crafting.max_tier_for(lb) >= 2 and Crafting.max_tier_for(sb) == Crafting.max_tier("tailoring"), "o pergaminho libera o arco longo de Faixa II")
	_ok(Crafting.recipes_for("tailor", false).filter(func(r): return r.has("blueprint")).is_empty(), "projetos não aparecem na lista de receitas")
	# final com o Guerreiro depois de beber do Frasco (não libera "sem Frasco")
	Achievements._on_ending("last_ember")
	_ok(Achievements.is_unlocked("ach_end_warrior") and "warrior" in Achievements.data["classes_done"], "final com o Guerreiro conta a classe")
	_ok(not Achievements.is_unlocked("ach_no_flask"), "\"Sede de Cinzas\" não libera depois de usar o Frasco (%d usos)" % int(Game.state["stats"].get("flask_used", 0)))
	# Novo Jogo+: níveis de 40 a 60 e +60% de dano
	Game.state["ng_plus"] = 1
	Achievements.check("ng_plus")
	_ok(Achievements.is_unlocked("ach_ng_plus"), "\"Mais uma Vez\" no Novo Jogo+")
	_ok(Game.ng_level(1) == 40 and Game.ng_level(10) == 44 and Game.ng_level(50) == 60, "NG+: níveis 1/10/50 viram %d/%d/%d" % [Game.ng_level(1), Game.ng_level(10), Game.ng_level(50)])
	var pl: Player = Game.player
	var sp := pl.global_position + pl.forward_flat() * 8.0
	sp.y = Game.world.height_at(sp.x, sp.z)
	var e: Enemy = Game.world.spawn_enemy("goblin_raider", Game.ng_level(2), sp)
	var night_m := float(DB.enemies["goblin_raider"].get("night", {}).get("damage_mult", 1.15)) if Game.is_night() else 1.0
	_ok(e != null and absf(e.dmg_mult - 1.6 * night_m) < 0.01 and e.level == 40, "NG+: goblin no nível %d com dano ×%.2f" % [e.level if e else 0, e.dmg_mult if e else 0.0])
	if e != null:
		e.queue_free()
	Game.state["ng_plus"] = 0
	_ok(Game.ng_level(10) == 10, "fora do NG+ o nível não muda")
	await _frames(5)


## Conjunto completo de Faixa I (20.2) pelos projetos de equipamento (13.5): a arma da classe e as 5
## peças de armadura (a capa é acessório), com as profissões no nível 1.
func _test_craft_set() -> void:
	var cls := str(Game.state["player"]["class_id"])
	var eq: Dictionary = DB.classes[cls].get("equipment", {})
	var want_w := str(eq.get("main", ["sword"])[0])
	var want_a := str((eq.get("armor", ["leather"]) as Array).back())
	var need := 0
	var made := 0
	for st in ["forge", "tailor"]:
		for bp in Crafting.gear_blueprints(st):
			if not ((bp["kind"] == "weapon" and bp["type"] == want_w) or (bp["kind"] == "armor" and bp["type"] == want_a)):
				continue
			need += 1
			var c := Crafting.gear_cost(bp, 1)
			for pr in c["materials"]:
				Game.inv.add(str(pr[0]), int(pr[1]))
			Game.inv.add_gold(int(c["gold"]))
			var it := Crafting.craft_gear(bp, 1)
			if not it.is_empty():
				Crafting.finish_gear(it, 0)
				made += 1
	_ok(need == 1 + ItemGen.ARMOR_SLOTS.size() and made == need, "conjunto de Faixa I criado: %s e armadura de %s (%d de %d peças)" % [want_w, want_a, made, need])


func _on_ability_used(aid: String) -> void:
	used.append(aid)


func _on_damage_dealt(info: Dictionary) -> void:
	var a: Variant = info.get("attacker")
	if a == null or not is_instance_valid(a):
		return
	if a == Game.player or (a as Object).get("minion_owner") == Game.player:
		dealt += float(info.get("amount", 0.0))


## Novo jogo com a classe, todas as habilidades no grau 5 e cada uma usada contra goblins.
func _test_class(cls: String) -> void:
	main.start_new_game(cls, "Teste", "bearer", {})
	await _frames(2)
	var ok: bool = await _until(_loaded.bind("brumavale"), 6000)
	_ok(ok and str(Game.state["player"]["class_id"]) == cls, "novo jogo: " + cls)
	if not ok:
		return
	var pl: Player = Game.player
	await _frames(30)
	pl.god = true
	for aid in pl.abil.slots:
		Game.state["player"]["abilities"][aid] = 5
	Game.recompute()
	# leva o jogador para fora da vila (algumas supremas não valem em lugar seguro)
	var far := pl.global_position + pl.forward_flat() * 30.0
	far.y = Game.world.height_at(far.x, far.z) + 0.3
	pl.teleport(far)
	await _frames(20)
	print(Debug.run("spawn goblin_raider 1 3"))
	await _frames(30)
	used.clear()
	dealt = 0.0
	for i in range(pl.abil.slots.size()):
		var aid: String = pl.abil.slots[i]
		pl.abil.cd[aid] = 0.0
		pl.abil.charges[aid] = 2
		if pl.res:
			pl.res.value = pl.res.max_v
		_face_nearest(pl)
		var before := dealt
		Input.action_press("ability_%d" % (i + 1))
		for k in range(40):
			_face_nearest(pl)
			await get_tree().process_frame
		Input.action_release("ability_%d" % (i + 1))
		await _frames(100)
		print("  %s: dano %.0f" % [aid, dealt - before])
	for i in range(4):
		_face_nearest(pl)
		Input.action_press("attack")
		await _frames(5 if cls != "archer" else 50)
		Input.action_release("attack")
		await _frames(30)
	await _shot("20_classe_" + cls)
	_ok(used.size() >= 4, "%s usou %d de 5 habilidades: %s" % [cls, used.size(), ", ".join(used)])
	_ok(dealt > 0.0, "%s causou dano (%.0f)" % [cls, dealt])
	print(Debug.run("kill"))
	await _frames(20)


func _face_nearest(pl: Player) -> void:
	var best: Enemy = null
	var bd := 999.0
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as Enemy
		if en == null or en.dead or en.faction != "enemy":
			continue
		var d := en.global_position.distance_to(pl.global_position)
		if d < bd:
			bd = d
			best = en
	if best == null:
		return
	var to := best.global_position - pl.global_position
	pl.rotation.y = atan2(-to.x, -to.z)
	# mira no peito do alvo
	var d3: Vector3 = best.aim_point() - pl.eye()
	pl.pitch = atan2(d3.y, Vector2(d3.x, d3.z).length())
	pl.head.rotation.x = pl.pitch
