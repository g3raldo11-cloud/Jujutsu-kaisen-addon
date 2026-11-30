extends Node
## Robô de testes: joga sozinho por ~45 s exercitando os sistemas principais
## (ataques, bloqueio, esquiva, as 5 habilidades, inimigos, ogro, Lanterna,
## morte e reaparecimento, telas, salvamento) e tira prints se houver vídeo.
## Uso: godot --path . -- --novo-jogo --sem-intro --teste-bot

var t := 0.0
var step := 0
var shots := 0
var _press: Dictionary = {}
var _log: Array = []

const PLAN := [
	[0.3, "setup"], [1.0, "shot"], [1.5, "spawn_goblins"], [2.0, "attack"], [2.6, "attack"], [3.2, "attack"],
	[3.6, "shot"], [4.0, "heavy"], [5.4, "block"], [6.6, "dodge"], [7.2, "ability_1"], [8.4, "ability_2"],
	[9.6, "ability_3"], [10.0, "shot"], [11.0, "ability_4_hold"], [12.0, "shot"], [13.4, "fury"], [13.6, "ability_5"],
	[14.2, "shot"], [15.5, "kill_all"], [16.0, "loot"], [16.5, "tp_camp"], [17.0, "shot_far"], [18.0, "spawn_ogre"],
	[19.0, "shot"], [20.5, "shot"], [22.0, "shot"], [24.0, "kill_all"], [24.5, "tp_lantern"], [25.0, "light_lantern"],
	[27.5, "shot"], [28.0, "rest"], [29.0, "die"], [31.5, "shot"], [32.0, "respawn"], [33.0, "screens"], [35.0, "night"],
	[35.6, "shot_far"], [36.5, "save"], [37.0, "to_menu"], [39.0, "shot"], [39.5, "continue"], [42.0, "shot"], [43.0, "done"],
]


## Roteiro curto só para prints (argumento --teste-visual).
const VISUAL_PLAN := [
	[1.2, "shot"], [3.5, "shot"], [6.5, "shot"], [7.0, "pick_weapon"], [8.2, "shot"], [8.5, "tp_fire"],
	[10.0, "shot"], [10.3, "attack"], [10.45, "shot"], [11.0, "block_hold"], [11.4, "shot"], [12.5, "tp_tower"],
	[13.5, "shot"], [14.0, "tp_camp_view"], [15.5, "shot"], [16.0, "night"], [16.2, "tp_fire"], [17.5, "shot"],
	[17.8, "torch"], [19.0, "shot"], [19.5, "tp_mother"], [21.0, "shot"], [21.5, "done"],
]
## Roteiro de prints das telas (argumento --teste-telas): confere a interface.
const UI_PLAN := [[0.5, "setup"], [1.5, "ui_shots"], [36.0, "die"], [38.5, "shot"], [39.0, "respawn"], [40.0, "to_menu"], [42.5, "shot"], [43.0, "done"]]

var plan: Array = PLAN


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if "--teste-visual" in OS.get_cmdline_user_args():
		plan = VISUAL_PLAN
	elif "--teste-telas" in OS.get_cmdline_user_args():
		plan = UI_PLAN
	print("[bot] iniciando")


func _p() -> Player:
	return Game.player


func _process(delta: float) -> void:
	t += delta
	for a in _press.keys():
		_press[a] -= delta
		if _press[a] <= 0.0:
			Input.action_release(a)
			_press.erase(a)
	while step < plan.size() and t >= float(plan[step][0]):
		var what := String(plan[step][1])
		step += 1
		print("[bot] %.1fs %s" % [t, what])
		_do(what)


func _tap(action: String, hold := 0.08) -> void:
	Input.action_press(action)
	_press[action] = hold


func _do(what: String) -> void:
	var p := _p()
	match what:
		"setup":
			print(DebugConsole.run("arma"))
			print(DebugConsole.run("nivel 20"))
			print(DebugConsole.run("habilidades"))
			print(DebugConsole.run("deus"))
		"spawn_goblins":
			print(DebugConsole.run("spawn goblin_raider 3 2"))
			print(DebugConsole.run("spawn goblin_archer 3 1"))
		"attack":
			_tap("attack")
		"heavy":
			_tap("attack", 1.0)
		"block":
			_tap("block", 1.0)
		"dodge":
			_tap("dodge", 0.05)
		"ability_1":
			_tap("ability_1")
		"ability_2":
			_tap("ability_2")
		"ability_3":
			_tap("ability_3")
		"ability_4_hold":
			_tap("ability_4", 1.2)
		"fury":
			print(DebugConsole.run("furia"))
		"ability_5":
			_tap("ability_5")
		"kill_all":
			print(DebugConsole.run("matar"))
		"loot":
			for n in get_tree().get_nodes_in_group("interactable"):
				if n is Interactable and n.prompt_key == "ACT_LOOT" and n.is_available():
					n.interact(p)
			print("[bot] moedas: %d, itens: %s" % [Game.pdata.coins, str(Game.pdata.inventory)])
		"tp_camp":
			print(DebugConsole.run("tp acampamento"))
			p._yaw = PI
		"spawn_ogre":
			print(DebugConsole.run("spawn ogre_chained 9"))
		"tp_lantern":
			print(DebugConsole.run("tp lanterna_estrada"))
		"light_lantern":
			var lan: VigilLantern = Game.world.lanterns["lanterna_estrada"]
			p.teleport(lan.respawn_point())
			lan.interact_area.interact(p)
		"rest":
			Game.world.rest_at("lanterna_estrada")
			print("[bot] salvo: %s" % str(SaveSystem.has_save()))
		"die":
			print(DebugConsole.run("deus"))
			Game.give_xp(300, "bot")
			p.die()
		"respawn":
			Game.world.respawn_player()
			print("[bot] vivo: %s, eco: %s" % [str(not p.dead), str(Game.pdata.echo)])
		"screens":
			for s in ["character", "skills", "inventory"]:
				Game.main.screens.open_screen(s)
				await get_tree().process_frame
				Game.close_all_menus()
			Events.open_screen.emit("note:nota_bilhete_carroca")
			await get_tree().process_frame
			Game.close_all_menus()
			Events.open_screen.emit("lantern:lanterna_estrada")
			await get_tree().process_frame
			Game.close_all_menus()
			Game.main.screens.pause_menu.open()
			await get_tree().process_frame
			Game.close_all_menus()
		"ui_shots":
			for sc in ["character", "skills", "inventory"]:
				Game.main.screens.open_screen(sc)
				await _frames(4)
				await _screenshot()
				Game.close_all_menus()
			Events.open_screen.emit("note:nota_bilhete_carroca")
			await _frames(4)
			await _screenshot()
			Game.close_all_menus()
			Game.main.screens.pause_menu.open()
			await _frames(4)
			await _screenshot()
			Game.main.screens.options.open()
			await _frames(4)
			await _screenshot()
			Game.close_all_menus()
			Events.level_up.emit(5)
			await get_tree().create_timer(0.8).timeout
			await _screenshot()
		"night":
			print(DebugConsole.run("hora 22"))
		"save":
			print("[bot] salvar: %s" % str(SaveSystem.save_game()))
		"to_menu":
			Game.main.quit_to_menu()
		"continue":
			Game.main.continue_game()
		"pick_weapon":
			for n in get_tree().get_nodes_in_group("interactable"):
				if n is Interactable and n.prompt_key == "ACT_PICK_WEAPON":
					n.interact(p)
		"tp_fire":
			p.teleport(Game.world.teleport_target("fogueira"))
			p._yaw = 0.0
			p._pitch = -0.08
		"block_hold":
			_tap("block", 0.8)
		"tp_tower":
			p.teleport(Game.world.teleport_target("torre"))
			p._yaw = 0.0
			p._pitch = 0.25
		"tp_camp_view":
			p.teleport(Vector3(-8, Game.world.height_at(-8, -26) + 0.2, -26))
			p._yaw = deg_to_rad(-25.0)
			p._pitch = -0.05
			p.crouching = true
		"torch":
			p.toggle_torch()
		"tp_mother":
			p.teleport(Game.world.teleport_target("arvore_mae"))
			p._yaw = deg_to_rad(40.0)
			p._pitch = 0.35
		"shot", "shot_far":
			_screenshot()
		"done":
			print("[bot] fim: nível %d, XP %d, mortes %d" % [Game.pdata.stats.level, Game.pdata.stats.xp, Game.pdata.deaths])
			get_tree().quit()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _screenshot() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://tests/output")
	var path := "res://tests/output/bot_%02d.png" % shots
	img.save_png(path)
	shots += 1
	print("[bot] print salvo: %s" % path)
