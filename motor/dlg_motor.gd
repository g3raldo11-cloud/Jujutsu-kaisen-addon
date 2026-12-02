class_name DlgMotor
extends RefCounted
## Executa os nós .dlg (bíblia 7). Não sabe nada de tela: devolve "eventos" pra quem estiver rodando
## (o palco do jogo ou os bots do validador).
##
## Eventos: fala, narracao, escolha, mapa, bilhete, final, cmd (comandos de palco), fim, erro.
## Pilha de quadros: cada quadro é um nó (ou o sub-bloco de uma opção). @chamar empilha, @voltar desempilha.

var nos: Dictionary
var estado: DlgEstado
var pilha: Array = []               # {"no", "lista", "idx", "chamada", "caminho"}
var escolha_pendente: Dictionary = {}
var avisos: Array[String] = []
var _erro := ""

const LOGICOS: Array[String] = ["efeito", "chamar", "voltar", "reacao"]


func _init(p_nos: Dictionary, p_estado: DlgEstado) -> void:
	nos = p_nos
	estado = p_estado


func iniciar(no: String) -> bool:
	pilha.clear()
	escolha_pendente = {}
	_erro = ""
	if not nos.has(no):
		return false
	pilha.append(_quadro(no, false))
	return true


func _quadro(no: String, chamada: bool) -> Dictionary:
	return {"no": no, "lista": nos[no]["instrucoes"], "idx": 0, "chamada": chamada, "caminho": []}


func no_atual() -> String:
	return pilha.back()["no"] if not pilha.is_empty() else ""


func proximo() -> Dictionary:
	while true:
		if _erro != "":
			var e := _erro
			_erro = ""
			return {"tipo": "erro", "msg": e}
		if pilha.is_empty():
			return {"tipo": "fim"}
		var q: Dictionary = pilha.back()
		if q["idx"] >= (q["lista"] as Array).size():
			if not (q["caminho"] as Array).is_empty():
				pilha.pop_back()      # fim do sub-bloco: segue depois da escolha
				continue
			if q["chamada"]:
				avisos.append("o nó '%s' terminou sem @voltar (voltei sozinho)" % q["no"])
				pilha.pop_back()
				continue
			return {"tipo": "erro", "msg": "o nó '%s' terminou sem pulo (->, @final, @voltar ou @mapa)" % q["no"]}
		var ins: Dictionary = q["lista"][q["idx"]]
		q["idx"] += 1
		if ins["cond"] != "" and not estado.verdade(ins["cond"]):
			continue
		match ins["tipo"]:
			"fala":
				return {"tipo": "fala", "personagem": ins["personagem"], "nome": estado.interpolar(ins["nome"]), "emocao": ins["emocao"],
					"texto": estado.interpolar(ins["texto"]), "id": ins["id"]}
			"narracao":
				return {"tipo": "narracao", "texto": estado.interpolar(ins["texto"]), "id": ins["id"]}
			"pulo":
				_pular(ins["alvo"])
			"se":
				if estado.verdade(ins["expr"]):
					_pular(ins["alvo"])
			"escolha":
				var opcoes: Array = []
				for i in (ins["opcoes"] as Array).size():
					var op: Dictionary = ins["opcoes"][i]
					if op["cond"] == "" or estado.verdade(op["cond"]):
						opcoes.append({"texto": estado.interpolar(op["texto"]), "indice": i})
				if opcoes.is_empty():
					avisos.append("%s:%d: escolha sem nenhuma opção visível (pulei)" % [ins["arquivo"], ins["linha"]])
					continue
				escolha_pendente = ins
				return {"tipo": "escolha", "pergunta": estado.interpolar(ins["pergunta"]), "opcoes": opcoes}
			"cmd":
				var ev := _comando(ins)
				if not ev.is_empty():
					return ev
	return {"tipo": "fim"}


func _comando(ins: Dictionary) -> Dictionary:
	var nome: String = ins["nome"]
	var args: Array = ins["args"]
	match nome:
		"efeito":
			estado.aplicar_efeitos(ins["efeitos"])
		"chamar":
			if args.is_empty() or not nos.has(args[0]):
				_erro = "@chamar pra nó inexistente: %s" % str(args)
			else:
				pilha.append(_quadro(args[0], true))
		"voltar":
			_voltar()
		"reacao":
			var pre: String = args[0] if not args.is_empty() else "reacao_d%02d" % int(estado.obter("dia"))
			var alvo := "%s_%s" % [pre, estado.obter("bilhete_vencedor")]
			if nos.has(alvo):
				pilha.append(_quadro(alvo, true))
			else:
				avisos.append("@reacao: não existe o nó '%s' (pulei)" % alvo)
		"dia":
			estado.definir("dia", int(args[0]) if not args.is_empty() else 0)
			return {"tipo": "cmd", "nome": "dia", "args": args}
		"ingrediente":
			if not args.is_empty():
				estado.definir("achou_ingrediente_" + str(args[0]), true)
			return {"tipo": "cmd", "nome": "ingrediente", "args": args}
		"mapa":
			var pre_m: String = args[0] if not args.is_empty() else "dia%02d" % int(estado.obter("dia"))
			return {"tipo": "mapa", "prefixo": pre_m}
		"bilhete":
			return {"tipo": "bilhete"}
		"final":
			var n := int(args[0]) if not args.is_empty() else 6
			return {"tipo": "final", "numero": n, "variacao": args[1] if args.size() > 1 else ""}
		_:
			return {"tipo": "cmd", "nome": nome, "args": args}
	return {}


func escolher(indice: int) -> void:
	var ins := escolha_pendente
	escolha_pendente = {}
	if ins.is_empty():
		return
	var op: Dictionary = ins["opcoes"][indice]
	estado.aplicar_efeitos(op["efeitos"])
	var bloco: Array = op["bloco"]
	if not bloco.is_empty():
		var lista := bloco.duplicate()
		if op["alvo"] != "":
			lista.append({"tipo": "pulo", "alvo": op["alvo"], "cond": "", "linha": op["linha"], "arquivo": op["arquivo"]})
		var q: Dictionary = pilha.back()
		var idx_escolha: int = (q["lista"] as Array).find(ins)
		pilha.append({"no": q["no"], "lista": lista, "idx": 0, "chamada": false, "caminho": [idx_escolha, indice]})
	elif op["alvo"] != "":
		_pular(op["alvo"])


## @mapa: o jogador escolheu um local (bíblia 5.5).
func escolher_local(local: String, prefixo: String) -> void:
	var id: String = Elenco.LOCAIS.get(local, "")
	if id != "":
		estado.definir("visitas_" + id, int(estado.obter("visitas_" + id)) + 1)
		estado.definir("visitou_%s_d%02d" % [id, int(estado.obter("dia"))], true)
	_pular("%s_tarde_%s" % [prefixo, local])


## @bilhete: o minigame terminou (bíblia 5.6).
func concluir_bilhete(vencedor: String) -> void:
	estado.definir("bilhete_vencedor", vencedor)
	estado.definir("bilhetes_" + vencedor, int(estado.obter("bilhetes_" + vencedor)) + 1)


func _pular(alvo: String) -> void:
	if not nos.has(alvo):
		_erro = "pulo pra nó inexistente: '%s'" % alvo
		return
	while not pilha.is_empty() and not (pilha.back()["caminho"] as Array).is_empty():
		pilha.pop_back()
	if pilha.is_empty():
		pilha.append(_quadro(alvo, false))
		return
	var chamada: bool = pilha.back()["chamada"]
	pilha[pilha.size() - 1] = _quadro(alvo, chamada)


func _voltar() -> void:
	while not pilha.is_empty():
		var q: Dictionary = pilha.pop_back()
		if q["chamada"] and (q["caminho"] as Array).is_empty():
			return


# ------------------------------------------------------------ salvar/carregar

## Posição atual pra salvar. A instrução que está na tela (fala, escolha, mapa) é repetida ao carregar.
func estado_execucao() -> Dictionary:
	var quadros: Array = []
	for i in pilha.size():
		var q: Dictionary = pilha[i]
		var idx: int = q["idx"]
		if i == pilha.size() - 1:
			idx = maxi(0, idx - 1)
		quadros.append({"no": q["no"], "idx": idx, "chamada": q["chamada"], "caminho": q["caminho"]})
	return {"pilha": quadros}


func restaurar(dados: Dictionary) -> bool:
	pilha.clear()
	escolha_pendente = {}
	for qd in dados.get("pilha", []):
		var no: String = qd["no"]
		if not nos.has(no):
			return false
		var q := _quadro(no, bool(qd["chamada"]))
		var caminho: Array = qd.get("caminho", [])
		if not caminho.is_empty():
			var ins: Dictionary = nos[no]["instrucoes"][int(caminho[0])]
			var op: Dictionary = ins["opcoes"][int(caminho[1])]
			var lista: Array = (op["bloco"] as Array).duplicate()
			if op["alvo"] != "":
				lista.append({"tipo": "pulo", "alvo": op["alvo"], "cond": "", "linha": op["linha"], "arquivo": op["arquivo"]})
			q["lista"] = lista
			q["caminho"] = [int(caminho[0]), int(caminho[1])]
		q["idx"] = int(qd["idx"])
		pilha.append(q)
	return not pilha.is_empty()
