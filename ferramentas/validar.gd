extends SceneTree
## Validador do roteiro (bíblia, seções 7.6, 15 e 16).
## Rode na raiz do projeto:  godot --headless --script res://ferramentas/validar.gd
## (na primeira vez, rode antes:  godot --headless --import)
## Não depende de autoloads: usa DlgParser, DlgEstado, DlgMotor e BilheteLogica diretamente.
## Sai com código 0 se não houver erros e 1 se houver.

const COMANDOS := {
	"bg": [1, 2], "musica": [1, 2], "sfx": [1, 1], "mostrar": [3, 4], "esconder": [1, 1], "tremer": [0, 2],
	"flash": [0, 2], "esperar": [1, 1], "glitch": [0, 3], "mapa": [0, 1], "bilhete": [0, 0], "final": [1, 2],
	"dia": [1, 1], "efeito": [0, 99], "chamar": [1, 1], "voltar": [0, 0], "reacao": [0, 1], "cg": [1, 1],
	"ingrediente": [1, 1],
}
const TERMINAIS: Array[String] = ["final", "voltar", "mapa"]
const POSICOES: Array[String] = ["esquerda", "centro", "direita", "close"]
const ENTRADAS: Array[String] = ["fade", "pulo", "desliza"]
const ALVOS_GLITCH: Array[String] = ["tela", "texto", "nomes", "menu", "ciumetro", "titulo"]
const FUNDOS_ESPECIAIS: Array[String] = ["preto", "branco"]
const ICONES := "♥♪★"
const RAIZES: Array[String] = ["prologo_inicio", "demo_inicio"]
const SISTEMA: Array[String] = ["dia", "rota", "mel", "cida", "geraldo", "stef", "edilaine", "ciume", "flertes_fora",
	"pego_no_flagra", "bilhete_vencedor", "defeito", "usuario", "pontual", "trocadilhos", "pressa", "tem_muda",
	"muda_regada", "nome_espantalho", "lado_bolacha", "mostrar_ciumetro"]
const PREFIXOS_SISTEMA: Array[String] = ["visitas_", "visitou_", "bilhetes_", "achou_ingrediente_", "p_"]

## Metas por bloco (bíblia 15): [nome, falas, escolhas]
const BLOCOS := [["Prólogo", 300, 15], ["Ato 1", 1200, 90], ["Arraiá", 200, 10], ["Ato 2", 1500, 75],
	["Ato 3", 1300, 75], ["Finais", 350, 3], ["Reações e extras", 150, 32]]
const FLAGS_FINAIS := {"mel": "mel_acreditou_no_sonho", "cida": "cida_aprendeu_a_confiar", "geraldo": "assumiu_em_publico",
	"stef": "stef_fez_as_pazes_com_mel", "edilaine": "edilaine_aceitou_cuidado"}

var parser: DlgParser
var erros: Array[String] = []
var avisos: Array[String] = []
var fonte: Font
var palavras: Array = []
var _estado_aux := DlgEstado.new()


func _initialize() -> void:
	print("== Validador de Doki Doki Padaria! ==")
	parser = DlgParser.new()
	parser.carregar_pasta("res://roteiro")
	erros.append_array(parser.erros)
	fonte = load("res://assets/fontes/PixelOperator.ttf") as Font
	var bil := BilheteLogica.new()
	if bil.carregar():
		palavras = bil.palavras
	else:
		erros.append("data/palavras.json: não consegui ler")
	_validar_nos()
	_validar_alcance()
	_validar_flags()
	_contagem()
	_simulacoes()
	print("")
	for a in avisos:
		print("AVISO  " + a)
	for e in erros:
		printerr("ERRO   " + e)
	print("\n%d erro(s), %d aviso(s)." % [erros.size(), avisos.size()])
	quit(0 if erros.is_empty() else 1)


# ================================================================ estrutura

func _onde(ins: Dictionary) -> String:
	return "%s:%d" % [ins.get("arquivo", "?"), int(ins.get("linha", 0))]


func _validar_nos() -> void:
	for id in parser.nos:
		var no: Dictionary = parser.nos[id]
		var lista: Array = no["instrucoes"]
		if lista.is_empty():
			erros.append("%s:%d: nó '%s' vazio" % [no["arquivo"], no["linha"], id])
			continue
		var ultima: Dictionary = lista.back()
		var termina: bool = ultima["cond"] == "" and (ultima["tipo"] == "pulo" or
			(ultima["tipo"] == "cmd" and ultima["nome"] in TERMINAIS))
		if not termina:
			erros.append("%s: o nó '%s' tem que terminar com ->, @final, @voltar ou @mapa" % [_onde(ultima), id])
		for ins in lista:
			_validar_instrucao(ins, id)


func _validar_instrucao(ins: Dictionary, no: String) -> void:
	if ins["cond"] != "":
		_validar_expr(ins["cond"], ins)
	match ins["tipo"]:
		"fala":
			var p: String = ins["personagem"]
			if not Elenco.existe(p):
				erros.append("%s: personagem desconhecido '%s'" % [_onde(ins), p])
			elif ins["emocao"] != "" and not Elenco.emocao_valida(p, ins["emocao"]):
				erros.append("%s: emoção '%s' não existe pra '%s'" % [_onde(ins), ins["emocao"], p])
			_validar_texto(ins["texto"], ins)
		"narracao":
			_validar_texto(ins["texto"], ins)
		"pulo":
			_alvo(ins["alvo"], ins)
		"se":
			_validar_expr(ins["expr"], ins)
			_alvo(ins["alvo"], ins)
		"escolha":
			for op in ins["opcoes"]:
				if (op["efeitos"] as Array).is_empty():
					erros.append("%s: opção sem efeito {...} (toda escolha mexe em alguma variável)" % _onde(op))
				if op["cond"] != "":
					_validar_expr(op["cond"], op)
				if op["alvo"] != "":
					_alvo(op["alvo"], op)
				for ef in op["efeitos"]:
					_validar_expr(ef["expr"], op)
				_validar_texto(op["texto"], op)
				for sub in op["bloco"]:
					_validar_instrucao(sub, no)
		"cmd":
			_validar_comando(ins)


func _validar_comando(ins: Dictionary) -> void:
	var nome: String = ins["nome"]
	var args: Array = ins["args"]
	if not COMANDOS.has(nome):
		erros.append("%s: comando desconhecido @%s" % [_onde(ins), nome])
		return
	var lim: Array = COMANDOS[nome]
	if nome != "efeito" and (args.size() < lim[0] or args.size() > lim[1]):
		erros.append("%s: @%s espera de %d a %d argumento(s), recebeu %d" % [_onde(ins), nome, lim[0], lim[1], args.size()])
		return
	match nome:
		"efeito":
			if not ins.has("efeitos") or (ins["efeitos"] as Array).is_empty():
				erros.append("%s: @efeito sem efeitos" % _onde(ins))
			else:
				for ef in ins["efeitos"]:
					_validar_expr(ef["expr"], ins)
		"bg":
			if not args[0] in FUNDOS_ESPECIAIS:
				_asset("res://assets/fundos/%s.png" % args[0], ins)
		"musica":
			if args[0] != "parar":
				_asset("res://assets/musica/%s.ogg" % args[0], ins)
		"sfx":
			_asset("res://assets/sfx/%s.ogg" % args[0], ins)
		"cg":
			_asset("res://assets/cgs/%s.png" % args[0], ins)
		"mostrar":
			if not Elenco.existe(args[0]):
				erros.append("%s: @mostrar de personagem desconhecido '%s'" % [_onde(ins), args[0]])
			elif not Elenco.emocao_valida(args[0], args[1]):
				erros.append("%s: emoção '%s' não existe pra '%s'" % [_onde(ins), args[1], args[0]])
			elif Elenco.tem_sprite(args[0]):
				_asset(Elenco.caminho_sprite(args[0], args[1]), ins)
			if not args[2] in POSICOES:
				erros.append("%s: posição '%s' inválida (use %s)" % [_onde(ins), args[2], ", ".join(POSICOES)])
			if args.size() > 3 and not args[3] in ENTRADAS:
				erros.append("%s: entrada '%s' inválida (use %s)" % [_onde(ins), args[3], ", ".join(ENTRADAS)])
		"esconder":
			if args[0] != "todos" and not Elenco.existe(args[0]):
				erros.append("%s: @esconder de personagem desconhecido '%s'" % [_onde(ins), args[0]])
		"glitch":
			if not args.is_empty() and not args[0] in ALVOS_GLITCH:
				erros.append("%s: alvo de glitch '%s' inválido" % [_onde(ins), args[0]])
		"esperar", "tremer", "flash":
			for a in args:
				if nome != "flash" and not str(a).is_valid_float():
					erros.append("%s: @%s espera números" % [_onde(ins), nome])
		"final":
			if not str(args[0]).is_valid_int() or int(args[0]) < 0 or int(args[0]) > 7:
				erros.append("%s: @final espera um número de 0 (demo) a 7" % _onde(ins))
		"dia":
			if not str(args[0]).is_valid_int():
				erros.append("%s: @dia espera um número" % _onde(ins))
		"chamar":
			_alvo(args[0], ins)
		"ingrediente":
			if not Elenco.INGREDIENTES.has(args[0]):
				erros.append("%s: ingrediente '%s' desconhecido" % [_onde(ins), args[0]])


func _alvo(alvo: String, ins: Dictionary) -> void:
	if not parser.nos.has(alvo):
		erros.append("%s: pulo pra nó inexistente '%s'" % [_onde(ins), alvo])


func _asset(caminho: String, ins: Dictionary) -> void:
	if not FileAccess.file_exists(caminho):
		avisos.append("%s: asset faltando (vai usar provisório): %s" % [_onde(ins), caminho])


func _validar_expr(expr: String, ins: Dictionary) -> void:
	var e := Expression.new()
	if e.parse(expr, PackedStringArray(_estado_aux.nomes_em(expr))) != OK:
		erros.append("%s: expressão inválida '%s': %s" % [_onde(ins), expr, e.get_error_text()])


var _re_tag := RegEx.create_from_string("\\[/?[a-z]+[^\\]]*\\]")


func _validar_texto(texto: String, ins: Dictionary) -> void:
	var visivel := _re_tag.sub(texto, "", true)
	if visivel.length() > 140:
		erros.append("%s: fala com %d caracteres (máximo 140; quebre em duas)" % [_onde(ins), visivel.length()])
	if fonte:
		for c in visivel:
			if c in ICONES or c == " ":
				continue
			if not fonte.has_char(c.unicode_at(0)):
				avisos.append("%s: o caractere '%s' não existe na fonte pixel" % [_onde(ins), c])


# =================================================================== alcance

func _dia_do_no(id: String, no: Dictionary) -> int:
	var m := RegEx.create_from_string("(?:^dia|_d)(\\d\\d)").search(id)
	if m:
		return int(m.get_string(1))
	var dia := -1
	for ins in no["instrucoes"]:
		if ins["tipo"] == "cmd" and ins["nome"] == "dia" and not (ins["args"] as Array).is_empty():
			dia = int(ins["args"][0])
	return dia


func _arestas(id: String) -> Array:
	var no: Dictionary = parser.nos[id]
	var saida: Array = []
	for ins in DlgParser.todas_instrucoes(no):
		match ins["tipo"]:
			"pulo", "se":
				saida.append(ins["alvo"])
			"escolha":
				for op in ins["opcoes"]:
					if op["alvo"] != "":
						saida.append(op["alvo"])
			"cmd":
				var args: Array = ins["args"]
				match ins["nome"]:
					"chamar":
						if not args.is_empty():
							saida.append(args[0])
					"mapa":
						var dia := _dia_do_no(id, no)
						var pre: String = args[0] if not args.is_empty() else "dia%02d" % dia
						for local in Elenco.LOCAIS:
							saida.append("%s_tarde_%s" % [pre, local])
					"reacao":
						var pre_r: String = args[0] if not args.is_empty() else "reacao_d%02d" % _dia_do_no(id, no)
						for p in Elenco.PRETENDENTES:
							saida.append("%s_%s" % [pre_r, p])
	return saida


func _validar_alcance() -> void:
	var visto := {}
	var fila: Array = []
	for r in RAIZES:
		if parser.nos.has(r):
			fila.append(r)
	while not fila.is_empty():
		var id: String = fila.pop_front()
		if visto.has(id):
			continue
		visto[id] = true
		for alvo in _arestas(id):
			if parser.nos.has(alvo):
				if not visto.has(alvo):
					fila.append(alvo)
			elif not alvo.contains("_tarde_") and not alvo.begins_with("reacao_") and not alvo.contains("_reacao_"):
				pass  # pulos inexistentes já viram erro na estrutura
			else:
				erros.append("nó '%s' manda pra '%s', que não existe" % [id, alvo])
	for id in parser.nos:
		if not visto.has(id):
			erros.append("%s:%d: nó inalcançável '%s'" % [parser.nos[id]["arquivo"], parser.nos[id]["linha"], id])


# ===================================================================== flags

func _eh_sistema(nome: String) -> bool:
	if nome in SISTEMA:
		return true
	for p in PREFIXOS_SISTEMA:
		if nome.begins_with(p):
			return true
	return false


func _validar_flags() -> void:
	var definidas := {}
	var lidas := {}
	var re_interp := RegEx.create_from_string("\\$([a-z_][a-z0-9_]*)")
	for id in parser.nos:
		for ins in DlgParser.todas_instrucoes(parser.nos[id]):
			var exprs: Array = []
			if ins["cond"] != "":
				exprs.append(ins["cond"])
			if ins["tipo"] == "se":
				exprs.append(ins["expr"])
			var efs: Array = ins.get("efeitos", [])
			if ins["tipo"] == "escolha":
				for op in ins["opcoes"]:
					efs = efs + op["efeitos"]
					if op["cond"] != "":
						exprs.append(op["cond"])
			for ef in efs:
				definidas[ef["var"]] = _onde(ins)
				exprs.append(ef["expr"])
			for ex in exprs:
				for n in _estado_aux.nomes_em(ex):
					lidas[n] = _onde(ins)
			for chave in ["texto", "pergunta"]:
				if ins.has(chave):
					for m in re_interp.search_all(str(ins[chave])):
						lidas[m.get_string(1)] = _onde(ins)
	for n in lidas:
		if not definidas.has(n) and not _eh_sistema(n):
			avisos.append("%s: flag '%s' é lida mas nunca definida (erro de digitação?)" % [lidas[n], n])
	for n in definidas:
		if not lidas.has(n) and not _eh_sistema(n):
			avisos.append("%s: flag '%s' é definida mas nunca lida (callback perdido?)" % [definidas[n], n])


# ================================================================= contagem

func _bloco(arquivo: String) -> String:
	if arquivo.ends_with("/demo.dlg"):
		return ""
	if arquivo.ends_with("/prologo.dlg"):
		return "Prólogo"
	if "/ato1/" in arquivo:
		return "Ato 1"
	if arquivo.ends_with("/arraia.dlg"):
		return "Arraiá"
	if "/rotas/" in arquivo and arquivo.ends_with("ato2.dlg"):
		return "Ato 2"
	if "/rotas/" in arquivo and arquivo.ends_with("ato3.dlg"):
		return "Ato 3"
	if "/finais/" in arquivo:
		return "Finais"
	if "/extras/" in arquivo:
		return "Reações e extras"
	return "?"


func _contagem() -> void:
	print("\n-- Falas e escolhas por arquivo --")
	var por_bloco := {}
	var total_f := 0
	var total_e := 0
	for arq in parser.arquivos:
		var f: int = parser.falas_por_arquivo[arq]
		var e: int = parser.escolhas_por_arquivo[arq]
		print("  %-44s %5d falas  %3d escolhas" % [arq.trim_prefix("res://roteiro/"), f, e])
		var b := _bloco(arq)
		if b == "":
			continue
		if not por_bloco.has(b):
			por_bloco[b] = [0, 0]
		por_bloco[b][0] += f
		por_bloco[b][1] += e
		total_f += f
		total_e += e
	print("\n-- Metas por bloco (bíblia 15) --")
	for meta in BLOCOS:
		var feito: Array = por_bloco.get(meta[0], [0, 0])
		var estado := "ok"
		if feito[0] == 0 and feito[1] == 0:
			estado = "pendente"
		elif abs(feito[0] - meta[1]) > meta[1] * 0.05 or abs(feito[1] - meta[2]) > maxi(1, int(meta[2] * 0.1)):
			estado = "fora da meta"
			avisos.append("bloco %s: %d/%d falas, %d/%d escolhas" % [meta[0], feito[0], meta[1], feito[1], meta[2]])
		print("  %-18s %5d/%d falas  %3d/%d escolhas  %s" % [meta[0], feito[0], meta[1], feito[1], meta[2], estado])
	print("  %-18s %5d/5000 falas  %3d/300 escolhas" % ["TOTAL", total_f, total_e])


# =============================================================== simulações

func simular(inicio: String, politica: Callable, semente: int, persistente := {}) -> Dictionary:
	var estado := DlgEstado.new()
	estado.persistente = persistente
	if inicio == "prologo_inicio" and _final7_liberado(persistente):
		estado.definir("defeito", true)
	var motor := DlgMotor.new(parser.nos, estado)
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var bil := BilheteLogica.new()
	bil.palavras = palavras
	bil.rng.seed = semente
	if not motor.iniciar(inicio):
		return {"erro": "nó inicial '%s' não existe" % inicio}
	for passo in 500000:
		var ev := motor.proximo()
		match ev["tipo"]:
			"escolha":
				motor.escolher(int(politica.call("escolha", ev, estado, rng, motor)))
			"mapa":
				motor.escolher_local(str(politica.call("mapa", ev, estado, rng, motor)), ev["prefixo"])
			"bilhete":
				var usadas: Array = []
				var escolhidas: Array = []
				for r in BilheteLogica.RODADAS:
					var rodada := bil.sortear_rodada(usadas)
					var p: Dictionary = politica.call("palavra", rodada, estado, rng, motor)
					escolhidas.append(p)
					usadas.append(p["texto"])
				motor.concluir_bilhete(BilheteLogica.vencedor(BilheteLogica.somar(escolhidas), estado))
			"final":
				return {"final": ev["numero"], "variacao": ev["variacao"], "vars": estado.vars.duplicate()}
			"fim":
				return {"erro": "o roteiro acabou sem @final (último nó: %s)" % motor.no_atual()}
			"erro":
				return {"erro": ev["msg"]}
	return {"erro": "parece um laço infinito"}


func _final7_liberado(p: Dictionary) -> bool:
	for n in [1, 2, 3, 4, 5]:
		if not n in p.get("finais_vistos", []):
			return false
	return (p.get("ingredientes", []) as Array).size() >= 5 and not bool(p.get("final7_visto", false))


## Políticas de bot (bíblia 16). Cada uma recebe (tipo, dados, estado, rng, motor).
func bot_aleatorio(tipo: String, dados: Variant, estado: DlgEstado, rng: RandomNumberGenerator, motor: DlgMotor) -> Variant:
	match tipo:
		"escolha":
			var ops: Array = dados["opcoes"]
			return ops[rng.randi_range(0, ops.size() - 1)]["indice"]
		"mapa":
			var locais := Elenco.LOCAIS.keys()
			return locais[rng.randi_range(0, locais.size() - 1)]
		"palavra":
			return dados[rng.randi_range(0, (dados as Array).size() - 1)]
	return null


func _delta(op: Dictionary, nome: String, estado: DlgEstado) -> float:
	var d := 0.0
	for ef in op["efeitos"]:
		if ef["var"] != nome:
			continue
		var v: Variant = estado.avaliar(ef["expr"])
		if typeof(v) in [TYPE_INT, TYPE_FLOAT]:
			d += float(v) * (-1.0 if ef["op"] == "-=" else 1.0)
	return d


func _define(op: Dictionary, nome: String, valor: String) -> bool:
	for ef in op["efeitos"]:
		if ef["var"] == nome and ef["op"] == "=" and ef["expr"].strip_edges() == valor:
			return true
	return false


func _pontuar(op: Dictionary, alvo: String, galinha: bool, sem_climax: bool, estado: DlgEstado) -> float:
	var s := 0.0
	if galinha:
		s += _delta(op, "flertes_fora", estado) * 100.0 + _delta(op, "ciume", estado) * 2.0
		if _define(op, "rota", "\"espantalho\""):
			s -= 1000.0
		for id in Elenco.PRETENDENTES:
			s += _delta(op, id, estado)
	else:
		s += _delta(op, alvo, estado) * 10.0
		if _define(op, "rota", "\"%s\"" % alvo):
			s += 10000.0
		if _define(op, FLAGS_FINAIS.get(alvo, "?"), "true"):
			s += -5000.0 if sem_climax else 5000.0
		var ciume := int(estado.obter("ciume"))
		s -= _delta(op, "ciume", estado) * (3.0 if ciume >= 60 or alvo == "cida" else 0.3)
		s -= _delta(op, "flertes_fora", estado) * 1000.0
	return s


func politica_pontuada(alvo: String, galinha := false, sem_climax := false) -> Callable:
	return func(tipo: String, dados: Variant, estado: DlgEstado, rng: RandomNumberGenerator, motor: DlgMotor) -> Variant:
		match tipo:
			"escolha":
				var melhor := -INF
				var escolha := 0
				for o in dados["opcoes"]:
					var op: Dictionary = motor.escolha_pendente["opcoes"][o["indice"]]
					var s := _pontuar(op, alvo, galinha, sem_climax, estado) + rng.randf() * 0.01
					if s > melhor:
						melhor = s
						escolha = o["indice"]
				return escolha
			"mapa":
				if galinha:
					var menos := ""
					for local in Elenco.LOCAIS:
						var id: String = Elenco.LOCAIS[local]
						if menos == "" or int(estado.obter("visitas_" + id)) < int(estado.obter("visitas_" + Elenco.LOCAIS[menos])):
							menos = local
					return menos
				for local in Elenco.LOCAIS:
					if Elenco.LOCAIS[local] == alvo:
						return local
				return Elenco.LOCAIS.keys()[0]
			"palavra":
				var melhor_p: Dictionary = dados[0]
				for p in dados:
					var v := 0
					if galinha:
						for id in Elenco.PRETENDENTES:
							v += BilheteLogica.pontos(p, id)
					else:
						v = BilheteLogica.pontos(p, alvo)
					var v_melhor := 0
					if galinha:
						for id in Elenco.PRETENDENTES:
							v_melhor += BilheteLogica.pontos(melhor_p, id)
					else:
						v_melhor = BilheteLogica.pontos(melhor_p, alvo)
					if v > v_melhor:
						melhor_p = p
				return melhor_p
		return null


func _simulacoes() -> void:
	print("\n-- Simulações --")
	if parser.nos.has("demo_inicio"):
		var finais := {}
		var falhas := 0
		for semente in range(1, 201):
			var r := simular("demo_inicio", bot_aleatorio, semente)
			if r.has("erro"):
				falhas += 1
				if falhas <= 3:
					erros.append("demo (semente %d): %s" % [semente, r["erro"]])
			else:
				finais[r["final"]] = finais.get(r["final"], 0) + 1
		print("  demo, 200 partidas aleatórias: %d falha(s), finais: %s" % [falhas, str(finais)])
	if not parser.nos.has("prologo_inicio"):
		print("  bots do jogo: pendente (o prólogo ainda não foi escrito)")
		return
	if not parser.nos.has("checagem_final"):
		_simulacoes_parciais()
		return
	var esperado := {"mel": 1, "cida": 2, "geraldo": 3, "stef": 4, "edilaine": 5}
	for id in Elenco.PRETENDENTES:
		var r := simular("prologo_inicio", politica_pontuada(id), 7)
		_conferir("apaixonado_%s" % id, r, esperado[id])
		if r.has("vars"):
			var v: Dictionary = r["vars"]
			print("    afeto %s=%s, ciúme=%s, flertes=%s" % [id, v.get(id), v.get("ciume"), v.get("flertes_fora")])
		_conferir("sem_climax_%s" % id, simular("prologo_inicio", politica_pontuada(id, false, true), 7), 6)
	_conferir("galinha", simular("prologo_inicio", politica_pontuada("", true), 7), 6)
	var dist := {}
	var falhas_a := 0
	for semente in range(1, 1001):
		var r := simular("prologo_inicio", bot_aleatorio, semente)
		if r.has("erro"):
			falhas_a += 1
			if falhas_a <= 3:
				erros.append("aleatório (semente %d): %s" % [semente, r["erro"]])
		else:
			var chave: String = str(r["final"]) + ("/" + r["variacao"] if r["variacao"] != "" else "")
			dist[chave] = dist.get(chave, 0) + 1
	print("  aleatório, 1000 partidas: %d falha(s), finais: %s" % [falhas_a, str(dist)])
	if parser.nos.has("final7_inicio"):
		var persist := {"finais_vistos": [1, 2, 3, 4, 5], "ingredientes": ["mel", "cida", "geraldo", "stef", "edilaine"]}
		_conferir("secreto", simular("prologo_inicio", bot_aleatorio, 1, persist), 7)


## Enquanto os finais não existem, a história termina num "@final 0 continua". Os bots conferem
## que tudo roda até lá e que os afetos batem com a bíblia (5.2: antes da quadrilha).
func _simulacoes_parciais() -> void:
	print("  (conteúdo parcial: os bots vão até o fim do que já foi escrito)")
	for id in Elenco.PRETENDENTES:
		var r := simular("prologo_inicio", politica_pontuada(id), 7)
		_conferir("apaixonado_%s" % id, r, 0)
		if r.has("vars"):
			var v: Dictionary = r["vars"]
			var limite_ciume := 35 if id == "cida" else 75
			print("    afeto %s=%s, ciúme=%s, dia=%s" % [id, v.get(id), v.get("ciume"), v.get("dia")])
			if int(v.get("dia", 0)) >= 6 and int(v.get(id, 0)) < 60:
				avisos.append("bot apaixonado_%s terminou o Ato 1 com afeto %s (esperado 60 ou mais)" % [id, v.get(id)])
			if int(v.get("ciume", 0)) > limite_ciume:
				avisos.append("bot apaixonado_%s terminou com ciúme %s (limite %d)" % [id, v.get("ciume"), limite_ciume])
	var r_g := simular("prologo_inicio", politica_pontuada("", true), 7)
	_conferir("galinha", r_g, 0)
	if r_g.has("vars"):
		var vg: Dictionary = r_g["vars"]
		print("    galinha: mel=%s cida=%s geraldo=%s stef=%s edilaine=%s ciúme=%s" % [vg.get("mel"), vg.get("cida"),
			vg.get("geraldo"), vg.get("stef"), vg.get("edilaine"), vg.get("ciume")])
	var falhas := 0
	var soma := {}
	var n := 0
	for semente in range(1, 1001):
		var r := simular("prologo_inicio", bot_aleatorio, semente)
		if r.has("erro"):
			falhas += 1
			if falhas <= 3:
				erros.append("aleatório (semente %d): %s" % [semente, r["erro"]])
			continue
		n += 1
		for k in ["mel", "cida", "geraldo", "stef", "edilaine", "ciume"]:
			soma[k] = soma.get(k, 0) + int(r["vars"].get(k, 0))
	var medias := []
	for k in ["mel", "cida", "geraldo", "stef", "edilaine", "ciume"]:
		medias.append("%s=%d" % [k, soma.get(k, 0) / max(1, n)])
	print("  aleatório, 1000 partidas: %d falha(s); médias no fim: %s" % [falhas, ", ".join(medias)])


func _conferir(nome: String, r: Dictionary, final_esperado: int) -> void:
	if r.has("erro"):
		erros.append("bot %s: %s" % [nome, r["erro"]])
		print("  %-22s ERRO: %s" % [nome, r["erro"]])
	elif int(r["final"]) != final_esperado:
		erros.append("bot %s chegou no final %d (esperado: %d)" % [nome, r["final"], final_esperado])
		print("  %-22s final %d (esperado %d) FALHOU" % [nome, r["final"], final_esperado])
	else:
		print("  %-22s final %d ok" % [nome, r["final"]])
