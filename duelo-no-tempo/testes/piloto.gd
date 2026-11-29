extends Node
## Roteiro de teste: percorre as telas, usa as novidades, joga duelos e tira fotos.

var saida := "/tmp/fotos"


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


func _ir(caminho: String) -> void:
	get_tree().change_scene_to_file(caminho)
	await get_tree().process_frame
	await get_tree().process_frame


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(saida.path_join(nome + ".png"))
	print("foto: ", nome)


func _sala(sid: String) -> Node:
	Jogo.sala_atual = sid
	Jogo.mensagens = []
	Jogo.tile_retorno = Vector2i(-1, -1)
	await _ir("res://cenas/mundo.tscn")
	await _esperar(0.8)
	return get_tree().current_scene


func _movel(mundo: Node, id: String) -> Dictionary:
	for info in mundo.moveis_info:
		if info.id == id:
			return info
	return {}


func _rodar() -> void:
	Jogo.apagar_save()
	await _ir("res://cenas/titulo.tscn")
	await _esperar(1.2)
	await _foto("01_titulo")
	Jogo.novo_jogo()
	# ---- laboratório: computador, cama, loja e roupas
	var mundo = await _sala("laboratorio")
	await _foto("02_laboratorio")
	mundo._interagir_movel(_movel(mundo, "computador"))
	await _esperar(0.5)
	await _foto("03_computador")
	mundo._fechar_janela()
	Jogo.ganhar_moedas(200)
	mundo._abrir_loja("roupas")
	await _esperar(0.5)
	await _foto("04_loja_roupas")
	mundo._fechar_janela()
	Jogo.gastar_moedas(150)
	Jogo.roupas.append("realeza_pi")
	Jogo.desbloquear("estilo")
	mundo._vestir("realeza_pi")
	await _esperar(0.8)
	await _foto("05_roupa_nova")
	mundo._fechar_janela()
	# ---- Grécia: banheira do Eureka e matemáticos passeando
	mundo = await _sala("grecia")
	mundo._interagir_movel(_movel(mundo, "banheira"))
	await _esperar(0.35)
	await _foto("06_eureka")
	await _esperar(8.0)
	await _foto("07_grecia_passeio")
	# ---- Pisa: coelhos de Fibonacci
	mundo = await _sala("pisa")
	mundo._interagir_movel(_movel(mundo, "coelheira"))
	await _esperar(3.6)
	await _foto("08_coelhos")
	mundo._abrir_conquistas()
	await _esperar(0.5)
	await _foto("09_conquistas")
	mundo._fechar_janela()
	# ---- duelo contra Pitágoras com combo, Golpe do Tempo e pergunta bônus
	await _duelo("pitagoras", true, "10_pitagoras")
	print("Pitágoras: derrotados=", Jogo.derrotados, " moedas=", Jogo.moedas, " conquistas=", Jogo.conquistas)
	# ---- Gauss (chefe) para ver a fase 2
	await _duelo("gauss", true, "20_gauss")
	print("Gauss: derrotados=", Jogo.derrotados)
	# ---- derrota de propósito contra Tales
	await _duelo("tales", false, "30_derrota")
	print("Depois da derrota: sala=", Jogo.sala_atual, " hp=", Jogo.hp, "/", Jogo.hp_max())
	# ---- desafio relâmpago
	await _ir("res://cenas/desafio.tscn")
	var d = get_tree().current_scene
	await _esperar(3.0)
	for i in 8:
		if i == 5:
			d._responder("-999")
		else:
			d._responder(str(d.prob.resposta))
		await _esperar(0.15)
	await _foto("40_desafio")
	d.tempo = 0.5
	await _esperar(1.5)
	await _foto("41_desafio_fim")
	print("Desafio: pontos=", d.pontos, " recorde=", Jogo.recorde_desafio, " moedas=", Jogo.moedas)
	print("Conquistas: ", Jogo.conquistas)
	print("FIM DO TESTE")
	get_tree().quit()


func _duelo(id: String, acertar: bool, prefixo: String) -> void:
	Jogo.sala_atual = Dados.MATEMATICOS[id].sala
	Jogo.inimigo_atual = id
	await _ir("res://cenas/batalha.tscn")
	var b = get_tree().current_scene
	var fotos := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 150000:
		await get_tree().process_frame
		if not is_instance_valid(b) or get_tree().current_scene != b:
			break
		if b._esperando_avanco:
			b._esperando_avanco = false
		if b.combo >= 3 and not fotos.has("combo"):
			fotos["combo"] = true
			await _foto(prefixo + "_combo")
		if b._fase2 and not fotos.has("fase2"):
			fotos["fase2"] = true
			await _esperar(0.3)
			await _foto(prefixo + "_fase2")
		if not b._botoes_quiz.is_empty():
			if not fotos.has("quiz"):
				fotos["quiz"] = true
				await _foto(prefixo + "_quiz")
			b.escolha.emit(str(Dados.QUIZ[id][1]))
			continue
		if b._problema_ativo:
			if b.popup and is_instance_valid(b.popup) and str(b.popup.get_child(0).get_child(0).get_child(0).text).begins_with("GOLPE DO TEMPO") and not fotos.has("especial"):
				fotos["especial"] = true
				await _esperar(0.3)
				await _foto(prefixo + "_golpe_do_tempo")
			b._responder(str(b._problema.resposta) if acertar else "-777")
		elif b.menu.visible and b.menu.get_child_count() > 0:
			if b.texto.text == "O que você vai fazer?":
				if b._botao_especial.visible:
					b.escolha.emit("especial")
				else:
					b.escolha.emit("lutar")
			elif b.texto.text.begins_with("Escolha um golpe"):
				var m: Dictionary = Dados.MATEMATICOS[id]
				var bom := "aritmetica"
				for k in Dados.VENCE:
					if Dados.VENCE[k] == m.tipo:
						bom = k
				b.escolha.emit(Jogo.golpe_do_tipo(bom))
		if b._balao_inimigo and is_instance_valid(b._balao_inimigo) and not fotos.has("fala"):
			fotos["fala"] = true
			await _esperar(0.3)
			await _foto(prefixo + "_fala")
	await _esperar(1.5)
	await _foto(prefixo + "_fim")
