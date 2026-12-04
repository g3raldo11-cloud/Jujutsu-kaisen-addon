## Capturas do mapa grande: cordilheira da borda, vale das saídas, acampamentos e o mapa da tela.
##   xvfb-run -a godot --path . res://tests/world_shots.tscn -- dir=<pasta> [only=w07,w08]
## Termina com "SHOTS_DONE".
extends Node

const VIEWS := [
	# [região, posição x, z, olhando para x, z, subir o olhar (rad), nome]
	["hanged_woods", 120.0, 60.0, 220.0, 60.0, 0.12, "w01_bosque_cordilheira"],
	["hanged_woods", 0.0, 140.0, 0.0, 200.0, 0.05, "w02_bosque_vale_saida"],
	["hanged_woods", 112.0, 96.0, 138.0, 112.0, -0.05, "w03_bosque_acampamento"],
	["hanged_woods", -118.0, 40.0, -140.0, 52.0, -0.05, "w04_bosque_covil"],
	["greenmire_marsh", -108.0, -110.0, -132.0, -128.0, -0.05, "w05_pantano_acampamento"],
	["gorthak_fortress", 150.0, 90.0, 150.0, 0.0, 0.1, "w06_gorthak_muralha"],
	["the_rift", 0.0, 150.0, 0.0, 60.0, -0.1, "w07_fenda_ilhas"],
	["the_rift", -84.0, 116.4, -126.0, 124.0, -0.05, "w08_fenda_acampamento"],
	["black_iron_mines", -108.0, 128.0, -128.0, 142.0, -0.05, "w09_minas_acampamento"],
	["brumavale", -124.0, -54.0, -136.0, -60.0, -0.1, "w10_brumavale_marco"],
	["saint_aurelia_ruins", 150.0, 30.0, 230.0, 30.0, 0.2, "w12_ruinas_cordilheira"],
	["gorthak_fortress", 60.0, 165.0, 64.0, 230.0, 0.15, "w13_gorthak_vale_saida"],
]

var main: Node
var dir := "user://shots"
var only: PackedStringArray = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.substr(4)
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
	Achievements.persist = false
	main = load("res://main.tscn").instantiate()
	add_child(main)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _loaded(rid: String) -> bool:
	return not main.loading and Game.player != null and is_instance_valid(Game.player) and Game.region_id() == rid and Game.world != null


func _until(cond: Callable, max_frames: int) -> bool:
	for i in range(max_frames):
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(shot_name + ".png"))
	print("captura ", shot_name)


func _run() -> void:
	await _frames(10)
	main.start_new_game("warrior", "Teste", "bearer", {})
	await _until(_loaded.bind("brumavale"), 6000)
	for v in VIEWS:
		if not only.is_empty() and not str(v[6]).substr(0, 3) in only:
			continue
		var rid: String = v[0]
		if Game.region_id() != rid:
			Game.travel(rid, "default")
			await _frames(2)
			await _until(_loaded.bind(rid), 9000)
		var pl: Player = Game.player
		pl.god = true
		Game.w()["time"] = 11.0
		var w: Region = Game.world
		pl.teleport(w.ground(v[1], v[2]) + Vector3(0, 0.3, 0))
		var d := Vector2(float(v[3]) - float(v[1]), float(v[4]) - float(v[2]))
		pl.rotation.y = atan2(-d.x, -d.y)
		pl._look(0.0, float(v[5]) - pl.pitch)
		await _frames(240)
		await _shot(str(v[6]))
	if not only.is_empty() and not "w11" in only:
		print("SHOTS_DONE")
		get_tree().quit()
		return
	# mapa da tela, todo revelado
	Game.travel("hanged_woods", "default")
	await _frames(2)
	await _until(_loaded.bind("hanged_woods"), 9000)
	Debug.run("reveal")
	MapScreen.clear_cache()
	main.screens.open("map", {})
	await _frames(20)
	await _shot("w11_mapa")
	print("SHOTS_DONE")
	get_tree().quit()
