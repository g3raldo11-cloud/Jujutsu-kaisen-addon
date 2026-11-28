extends Node

var saida := "/tmp/fotos"
var erros := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		saida = args[0]
	DirAccess.make_dir_recursive_absolute(saida)
	_testar_problemas()
	await _rodar()


func _testar_problemas() -> void:
	var gens := ["aritmetica", "geometria", "algebra", "logica", "tales", "pitagoras", "euclides", "arquimedes",
		"hipatia", "brahmagupta", "alkhwarizmi", "fibonacci", "ada", "gauss"]
	var falhas := 0
	for g in gens:
		for d in range(1, 11):
			for k in 40:
				var p := Problemas.gerar(g, d)
				var ok: bool = typeof(p.resposta) == TYPE_INT and str(p.texto) != "" and p.opcoes.size() == 4
				ok = ok and p.opcoes.has(p.resposta)
				var unicos := {}
				for o in p.opcoes:
					unicos[o] = true
				ok = ok and unicos.size() == 4
				if not ok:
					falhas += 1
					if falhas < 10:
						print("FALHA problema ", g, " d=", d, " ", p)
	print("TESTE problemas: ", gens.size() * 400, " gerados, falhas = ", falhas)
	for g in gens:
		var p := Problemas.gerar(g, 5)
		print("  [", g, "] ", p.texto, "  => ", p.resposta)


func _ir(caminho: String) -> void:
	get_tree().change_scene_to_file(caminho)
	await get_tree().process_frame
	await get_tree().process_frame


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(saida.path_join(nome + ".png"))
	print("foto: ", nome)


func _rodar() -> void:
	await _ir("res://cenas/titulo.tscn")
	await _esperar(1.5)
	await _foto("01_titulo")
	Jogo.novo_jogo()
	Jogo.mensagens = []
	Jogo.sala_atual = "laboratorio"
	await _ir("res://cenas/mundo.tscn")
	await _esperar(1.0)
	await _foto("02_laboratorio")
	var mundo = get_tree().current_scene
	mundo._abrir_maquina()
	await _esperar(0.6)
	await _foto("03_maquina_do_tempo")
	for sid in ["grecia", "alexandria", "bagda", "pisa", "seculo19"]:
		Jogo.sala_atual = sid
		Jogo.mensagens = []
		Jogo.tile_retorno = Vector2i(-1, -1)
		await _ir("res://cenas/mundo.tscn")
		await _esperar(0.9)
		await _foto("04_sala_" + sid)
	mundo = get_tree().current_scene
	mundo._interagir_npc("ada")
	await _esperar(0.6)
	await _foto("05_dialogo_ada")
	mundo._abrir_album()
	await _esperar(0.5)
	await _foto("06_album")
	mundo._balao("Você", "Olá, matemáticos!", mundo.jogador, Color("e0832f"))
	mundo._fechar_janela()
	await _esperar(0.5)
	await _foto("07_balao")
	# ---- batalha completa contra Pitágoras
	Jogo.sala_atual = "grecia"
	Jogo.inimigo_atual = "pitagoras"
	await _ir("res://cenas/batalha.tscn")
	var b = get_tree().current_scene
	var fotos_feitas := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		await get_tree().process_frame
		if not is_instance_valid(b) or get_tree().current_scene != b:
			break
		var tempo := (Time.get_ticks_msec() - t0) / 1000.0
		if tempo > 1.6 and not fotos_feitas.has("intro"):
			fotos_feitas["intro"] = true
			await _foto("08_batalha_intro")
		if b._esperando_avanco:
			b._esperando_avanco = false
		if b._problema_ativo:
			if not fotos_feitas.has("problema"):
				fotos_feitas["problema"] = true
				await _esperar(0.4)
				await _foto("10_problema")
			if not fotos_feitas.has("erro_defesa") and b.popup and str(b.popup.get_child(0).get_child(0).get_child(0).text).begins_with("DEFESA"):
				fotos_feitas["erro_defesa"] = true
				b._responder("99999")
				await _esperar(0.5)
				await _foto("12_erro_explicacao")
				continue
			b._responder(str(b._problema.resposta))
			await _esperar(0.25)
			if not fotos_feitas.has("acerto"):
				fotos_feitas["acerto"] = true
				await _foto("11_acerto")
		elif b.menu.visible and b.menu.get_child_count() > 0:
			if b.texto.text == "O que você vai fazer?":
				if not fotos_feitas.has("menu"):
					fotos_feitas["menu"] = true
					await _foto("09_menu")
				b.escolha.emit("lutar")
			elif b.texto.text.begins_with("Escolha um golpe"):
				if not fotos_feitas.has("golpes"):
					fotos_feitas["golpes"] = true
					await _foto("09b_golpes")
				b.escolha.emit("equacao_explosiva")
		if b.efeitos and b.efeitos.get_child_count() > 0 and not fotos_feitas.has("impacto"):
			fotos_feitas["impacto"] = true
			await _esperar(0.35)
			await _foto("13_impacto")
	print("Derrotados depois da batalha: ", Jogo.derrotados, "  nivel=", Jogo.nivel, " xp=", Jogo.xp, " hp=", Jogo.hp)
	await _esperar(1.5)
	await _foto("14_depois_da_batalha")
	# ---- derrota de propósito contra Gauss (responde tudo errado)
	Jogo.inimigo_atual = "gauss"
	await _ir("res://cenas/batalha.tscn")
	b = get_tree().current_scene
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
		if not is_instance_valid(b) or get_tree().current_scene != b:
			break
		if b._esperando_avanco:
			b._esperando_avanco = false
		if b._problema_ativo:
			b._responder("-777")
		elif b.menu.visible and b.menu.get_child_count() > 0:
			if b.texto.text == "O que você vai fazer?":
				b.escolha.emit("lutar")
			elif b.texto.text.begins_with("Escolha um golpe"):
				b.escolha.emit("soma_de_gauss" if false else Jogo.golpe_do_tipo("geometria"))
	await _esperar(1.5)
	print("Depois da derrota: sala=", Jogo.sala_atual, " hp=", Jogo.hp, "/", Jogo.hp_max())
	await _foto("15_depois_da_derrota")
	# ---- viagem pela máquina do tempo
	var mundo2 = get_tree().current_scene
	Jogo.mensagens = []
	if mundo2.has_method("_viajar"):
		mundo2._viajar("grecia")
		await _esperar(2.5)
		print("Depois da viagem: sala=", Jogo.sala_atual, " cena=", get_tree().current_scene.name)
		await _foto("16_viagem")
	print("FIM DO TESTE")
	get_tree().quit()
