extends SceneTree
## Teste de fumaça das telas: joga a demo inteira sozinho (sem tela) e confere que chega ao final.
## Rode:  godot --headless --script res://ferramentas/teste_fumaca.gd
## Passa por: menu -> palco -> escolhas -> mapa -> bilhete -> reação -> efeitos -> salvar/carregar -> CG -> final.

var _passos := 0
var _salvou := false
var _carregou := false
var _inicio := 0


func _initialize() -> void:
	print("== Teste de fumaça ==")
	_inicio = Time.get_ticks_msec()
	change_scene_to_file("res://cenas/menu_principal.tscn")
	_rodar.call_deferred()


func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _rodar() -> void:
	await _esperar(1.0)
	_ok(current_scene != null and current_scene.name == "MenuPrincipal", "menu principal abriu")
	var roteiro: Node = root.get_node("Roteiro")
	roteiro.iniciar_demo()
	await _esperar(1.5)
	_ok(current_scene != null and current_scene.name == "Palco", "palco abriu na demo")
	while Time.get_ticks_msec() - _inicio < 120000:
		await _esperar(0.12)
		var cena := current_scene
		if cena == null:
			continue
		if cena.name == "TelaDeFinal":
			_ok(true, "chegou na tela de final (%d passos)" % _passos)
			_ok(_salvou and _carregou, "salvou e carregou no meio da demo")
			print("TUDO CERTO")
			quit(0)
			return
		if cena.name != "Palco":
			continue
		_passos += 1
		var espera: String = cena.get("_esperando")
		match espera:
			"fala":
				if _passos == 12 and not _salvou:
					roteiro.salvar(1)
					_salvou = true
					print("  salvei no slot 1")
				elif _passos == 14 and _salvou and not _carregou:
					_carregou = roteiro.carregar(1)
					print("  carreguei o slot 1: %s" % _carregou)
					await _esperar(1.0)
					continue
				cena.call("_avancar")
			"escolha":
				var botoes: Array = (cena.get("_escolhas") as Node).get_children()
				if not botoes.is_empty():
					(botoes[0] as Button).pressed.emit()
			"mapa":
				for filho in cena.get_children():
					if filho.has_signal("escolhido"):
						filho.emit_signal("escolhido", "floricultura")
						print("  mapa: floricultura")
						break
			"bilhete":
				for filho in cena.get_children():
					if filho.has_signal("concluido"):
						var caixa: Node = filho.get("_botoes")
						var botoes_b: Array = caixa.get_children()
						if not botoes_b.is_empty():
							(botoes_b[0] as Button).pressed.emit()
						break
			"cg":
				cena.emit_signal("_cg_fechado")
	printerr("FALHOU: tempo esgotado (cena atual: %s, passos %d)" % [current_scene.name if current_scene else "?", _passos])
	quit(1)


func _ok(condicao: bool, texto: String) -> void:
	if condicao:
		print("  ok: " + texto)
	else:
		printerr("  FALHOU: " + texto)
		quit(1)
