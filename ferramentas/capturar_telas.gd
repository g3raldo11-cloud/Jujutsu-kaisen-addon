extends SceneTree
## Tira prints das telas principais jogando a demo sozinho (pra conferir o visual e pro README).
## Precisa de tela de verdade, então rode SEM --headless:
##   godot --path . --script res://ferramentas/capturar_telas.gd -- --saida=/pasta/das/capturas
## Num servidor sem monitor, use uma tela virtual:
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://ferramentas/capturar_telas.gd

const GATILHOS := {
	"Bom diiia": "02_fala",
	"Sova, sova": "04_dois_personagens",
	"Eu vejo": "05_ciumetro",
	"chegou bem na hora": "07_floricultura",
	"Agora testa os efeitos": "11_efeitos",
	"Raspas de lim": "13_ingrediente",
	"meu nome sumiu": "11f_glitch_nomes",
	"chegou tão perto": "11g_close",
}

var _saida := "user://capturas"
var _feitas := {}
var _rodadas_bilhete := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--saida="):
			_saida = arg.trim_prefix("--saida=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_saida))
	change_scene_to_file("res://cenas/menu_principal.tscn")
	_rodar.call_deferred()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _capturar(nome: String) -> void:
	if _feitas.has(nome):
		return
	_feitas[nome] = true
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_width() < 1000:  # base 640x360: dobra sem borrar, como o jogo faz na janela
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	var caminho := ProjectSettings.globalize_path(_saida).path_join(nome + ".png")
	img.save_png(caminho)
	print("  print: " + caminho)


func _rodar() -> void:
	await _esperar(1.2)
	await _capturar("01_menu")
	var roteiro: Node = root.get_node("Roteiro")
	roteiro.iniciar_demo()
	while current_scene == null or current_scene.name != "Palco":
		await process_frame
	await _esperar(0.75)
	await _capturar("01b_vinheta_do_dia")
	var inicio := Time.get_ticks_msec()
	while Time.get_ticks_msec() - inicio < 180000:
		await _esperar(0.1)
		var cena := current_scene
		if cena == null:
			continue
		if cena.name == "TelaDeFinal":
			await _esperar(0.8)
			await _capturar("15_final")
			change_scene_to_file("res://cenas/galeria.tscn")
			await _esperar(0.8)
			await _capturar("16_galeria")
			change_scene_to_file("res://cenas/creditos.tscn")
			await _esperar(4.0)
			await _capturar("17_creditos")
			print("Prints prontos em " + ProjectSettings.globalize_path(_saida))
			quit(0)
			return
		if cena.name != "Palco":
			continue
		match str(cena.get("_esperando")):
			"fala":
				cena.call("_completar")
				var texto := str((cena.get("_fala") as Dictionary).get("texto", ""))
				for trecho in GATILHOS:
					if trecho in texto:
						if GATILHOS[trecho] in ["13_ingrediente", "11g_close", "07_floricultura", "04_dois_personagens"]:
							await _esperar(0.45)
						await _capturar(GATILHOS[trecho])
						if GATILHOS[trecho] == "11_efeitos":
							await _paineis(cena)
				if str((cena.get("_fala") as Dictionary).get("id", "")).begins_with("demo_reacao_"):
					await _esperar(0.4)
					await _capturar("10_reacao")
				cena.call("_avancar")
			"escolha":
				await _esperar(0.3)
				var nome := "03_escolha" if not _feitas.has("03_escolha") else "12_escolha_final"
				await _capturar(nome)
				var botoes: Array = (cena.get("_escolhas") as Node).get_children()
				if not botoes.is_empty():
					(botoes[0] as Button).pressed.emit()
			"mapa":
				await _esperar(0.5)
				await _capturar("06_mapa")
				for filho in cena.get_children():
					if filho.has_signal("escolhido"):
						filho.emit_signal("escolhido", "floricultura")
						break
			"bilhete":
				for filho in cena.get_children():
					if filho.has_signal("concluido"):
						await _esperar(0.4)
						if _rodadas_bilhete == 0:
							await _capturar("08_bilhete")
						elif _rodadas_bilhete == 5:
							await _capturar("09_bilhete_meio")
						var botoes_b: Array = (filho.get("_botoes") as Node).get_children()
						if not botoes_b.is_empty():
							(botoes_b[_rodadas_bilhete % botoes_b.size()] as Button).pressed.emit()
						_rodadas_bilhete += 1
						break
			"cg":
				await _esperar(0.3)
				await _capturar("14_cg")
				cena.emit_signal("_cg_fechado")
	printerr("FALHOU: tempo esgotado")
	quit(1)


func _paineis(cena: Node) -> void:
	cena.call("_abrir_pausa")
	await _esperar(0.3)
	await _capturar("11b_pausa")
	_fechar(cena)
	cena.call("_menu", "Histórico")
	await _esperar(0.3)
	await _capturar("11c_historico")
	_fechar(cena)
	cena.call("_menu", "Opções")
	await _esperar(0.3)
	await _capturar("11d_opcoes")
	_fechar(cena)
	cena.call("_menu", "Salvar")
	await _esperar(0.3)
	await _capturar("11e_salvar")
	_fechar(cena)
	await _esperar(0.2)


func _fechar(cena: Node) -> void:
	var p: Node = cena.get("_overlay")
	if p != null and p.has_method("fechar_painel"):
		p.call("fechar_painel")
