class_name DlgParser
extends RefCounted
## Lê os arquivos .dlg (bíblia, seção 7) e monta os nós com as instruções.
## Não depende de autoload: o validador usa a mesma classe.
##
## Instrução = Dictionary com "tipo" (fala, narracao, cmd, se, pulo, escolha), "linha", "arquivo", "cond".

var nos: Dictionary = {}            # id -> {"id", "arquivo", "linha", "instrucoes": Array}
var erros: Array[String] = []
var falas_por_arquivo: Dictionary = {}
var escolhas_por_arquivo: Dictionary = {}
var arquivos: Array[String] = []

var _re_no := RegEx.create_from_string("^==\\s*([a-z0-9_]+)\\s*$")
var _re_fala := RegEx.create_from_string("^([a-z0-9_]+)\\s*(?:\\(([^)]*)\\))?\\s*(?:\\[([a-z0-9_]+)\\])?\\s*:\\s?(.*)$")
var _re_se := RegEx.create_from_string("^se\\s+(.+?)\\s*->\\s*([a-z0-9_]+)\\s*$")
var _re_pulo := RegEx.create_from_string("^->\\s*([a-z0-9_]+)\\s*$")
var _re_alvo_final := RegEx.create_from_string("\\s*->\\s*([a-z0-9_]+)\\s*$")
var _re_efeito := RegEx.create_from_string("^\\s*([a-z_][a-z0-9_]*)\\s*(\\+=|-=|=)\\s*(.+?)\\s*$")

# estado da leitura
var _no_atual: Dictionary = {}
var _escolha_aberta: Dictionary = {}
var _arquivo := ""
var _contador_falas := 0


func carregar_pasta(pasta: String) -> void:
	var lista: Array[String] = []
	_listar(pasta, lista)
	lista.sort()
	for caminho in lista:
		carregar_arquivo(caminho)


func _listar(pasta: String, lista: Array[String]) -> void:
	var dir := DirAccess.open(pasta)
	if dir == null:
		return
	dir.list_dir_begin()
	var nome := dir.get_next()
	while nome != "":
		if not nome.begins_with("."):
			var caminho := pasta.path_join(nome)
			if dir.current_is_dir():
				_listar(caminho, lista)
			elif nome.ends_with(".dlg"):
				lista.append(caminho)
		nome = dir.get_next()
	dir.list_dir_end()


func carregar_arquivo(caminho: String) -> void:
	var f := FileAccess.open(caminho, FileAccess.READ)
	if f == null:
		erros.append("%s: não consegui abrir o arquivo" % caminho)
		return
	analisar_texto(f.get_as_text(), caminho)


func analisar_texto(texto: String, arquivo: String) -> void:
	_arquivo = arquivo
	arquivos.append(arquivo)
	falas_por_arquivo[arquivo] = 0
	escolhas_por_arquivo[arquivo] = 0
	_no_atual = {}
	_escolha_aberta = {}
	var linhas := texto.split("\n")
	for i in linhas.size():
		_ler_linha(linhas[i].replace("\r", ""), i + 1)
	_fechar_escolha()


func _erro(linha: int, msg: String) -> void:
	erros.append("%s:%d: %s" % [_arquivo, linha, msg])


func _ler_linha(bruta: String, n: int) -> void:
	var recuo := 0
	for c in bruta:
		if c == " ":
			recuo += 1
		elif c == "\t":
			recuo += 4
		else:
			break
	var linha := bruta.strip_edges()
	if linha == "" or linha.begins_with("#"):
		return
	if linha.begins_with("=="):
		var m := _re_no.search(linha)
		if m == null:
			_erro(n, "id de nó inválido (use letras minúsculas, números e _): %s" % linha)
			return
		_fechar_escolha()
		var id := m.get_string(1)
		if nos.has(id):
			_erro(n, "nó '%s' duplicado (já existe em %s:%d)" % [id, nos[id]["arquivo"], nos[id]["linha"]])
			return
		_no_atual = {"id": id, "arquivo": _arquivo, "linha": n, "instrucoes": []}
		nos[id] = _no_atual
		_contador_falas = 0
		return
	if _no_atual.is_empty():
		_erro(n, "linha fora de um nó (falta um '== id' antes)")
		return
	# linha recuada = sub-bloco da última opção
	if recuo > 0:
		if _escolha_aberta.is_empty() or (_escolha_aberta["opcoes"] as Array).is_empty():
			_erro(n, "linha recuada fora do sub-bloco de uma opção")
			return
		var ins := _instrucao(linha, n)
		if ins.is_empty():
			return
		if ins["tipo"] == "escolha" or ins["tipo"] == "opcao":
			_erro(n, "não pode ter escolha dentro do sub-bloco de uma opção (use um nó)")
			return
		(_escolha_aberta["opcoes"].back()["bloco"] as Array).append(ins)
		return
	var ins := _instrucao(linha, n)
	if ins.is_empty():
		return
	if ins["tipo"] == "opcao":
		if _escolha_aberta.is_empty():
			_erro(n, "opção '*' sem a pergunta '?' antes")
			return
		ins.erase("tipo")
		(_escolha_aberta["opcoes"] as Array).append(ins)
		return
	_fechar_escolha()
	(_no_atual["instrucoes"] as Array).append(ins)
	if ins["tipo"] == "escolha":
		_escolha_aberta = ins


func _fechar_escolha() -> void:
	if not _escolha_aberta.is_empty() and (_escolha_aberta["opcoes"] as Array).is_empty():
		erros.append("%s:%d: escolha '?' sem nenhuma opção '*'" % [_escolha_aberta["arquivo"], _escolha_aberta["linha"]])
	_escolha_aberta = {}


func _instrucao(linha: String, n: int) -> Dictionary:
	var cond := ""
	if linha.begins_with("[se ") and not linha.begins_with("* "):
		var fim := linha.find("]")
		if fim < 0:
			_erro(n, "condição '[se ...]' sem o ']'")
			return {}
		cond = linha.substr(4, fim - 4).strip_edges()
		linha = linha.substr(fim + 1).strip_edges()
	var base := {"linha": n, "arquivo": _arquivo, "cond": cond}
	if linha.begins_with("*"):
		return _opcao(linha.substr(1).strip_edges(), n, base)
	if linha.begins_with("?"):
		base["tipo"] = "escolha"
		base["pergunta"] = linha.substr(1).strip_edges()
		base["opcoes"] = []
		escolhas_por_arquivo[_arquivo] += 1
		return base
	if linha.begins_with(">"):
		base["tipo"] = "narracao"
		base["texto"] = linha.substr(1).strip_edges()
		base["id"] = _novo_id_fala()
		return base
	if linha.begins_with("->"):
		var m := _re_pulo.search(linha)
		if m == null:
			_erro(n, "pulo inválido: %s" % linha)
			return {}
		base["tipo"] = "pulo"
		base["alvo"] = m.get_string(1)
		return base
	if linha.begins_with("@"):
		return _comando(linha.substr(1).strip_edges(), n, base)
	var mf := _re_fala.search(linha)
	if mf == null:
		_erro(n, "não entendi a linha: %s" % linha)
		return {}
	base["tipo"] = "fala"
	base["personagem"] = mf.get_string(1)
	base["nome"] = mf.get_string(2).strip_edges()
	base["emocao"] = mf.get_string(3)
	base["texto"] = mf.get_string(4).strip_edges()
	base["id"] = _novo_id_fala()
	return base


func _novo_id_fala() -> String:
	_contador_falas += 1
	falas_por_arquivo[_arquivo] += 1
	return "%s:%d" % [_no_atual["id"], _contador_falas]


func _comando(resto: String, n: int, base: Dictionary) -> Dictionary:
	if resto.begins_with("se ") or resto.begins_with("se\t"):
		var m := _re_se.search(resto)
		if m == null:
			_erro(n, "desvio inválido (use '@se condição -> id'): @%s" % resto)
			return {}
		base["tipo"] = "se"
		base["expr"] = m.get_string(1)
		base["alvo"] = m.get_string(2)
		return base
	var partes := resto.split(" ", false)
	if partes.is_empty():
		_erro(n, "comando vazio")
		return {}
	base["tipo"] = "cmd"
	base["nome"] = partes[0]
	var args: Array[String] = []
	for i in range(1, partes.size()):
		args.append(partes[i])
	base["args"] = args
	if partes[0] == "efeito":
		var a := resto.find("{")
		var b := resto.rfind("}")
		if a < 0 or b < a:
			_erro(n, "@efeito precisa de {efeitos}")
			return {}
		base["efeitos"] = _efeitos(resto.substr(a + 1, b - a - 1), n)
	return base


func _opcao(texto: String, n: int, base: Dictionary) -> Dictionary:
	var op := {"tipo": "opcao", "linha": n, "arquivo": _arquivo, "cond": "", "alvo": "", "efeitos": [], "bloco": []}
	if texto.begins_with("[se "):
		var fim := texto.find("]")
		if fim < 0:
			_erro(n, "condição '[se ...]' da opção sem o ']'")
			return {}
		op["cond"] = texto.substr(4, fim - 4).strip_edges()
		texto = texto.substr(fim + 1).strip_edges()
	var m := _re_alvo_final.search(texto)
	if m != null:
		op["alvo"] = m.get_string(1)
		texto = texto.substr(0, m.get_start()).strip_edges()
	if texto.ends_with("}"):
		var a := texto.rfind("{")
		if a < 0:
			_erro(n, "efeito sem '{'")
			return {}
		op["efeitos"] = _efeitos(texto.substr(a + 1, texto.length() - a - 2), n)
		texto = texto.substr(0, a).strip_edges()
	op["texto"] = texto
	if texto == "":
		_erro(n, "opção sem texto")
	return op


func _efeitos(texto: String, n: int) -> Array:
	var lista: Array = []
	for parte in texto.split(";", false):
		if parte.strip_edges() == "":
			continue
		var m := _re_efeito.search(parte)
		if m == null:
			_erro(n, "efeito inválido: '%s' (use var = valor, var += n ou var -= n)" % parte.strip_edges())
			continue
		lista.append({"var": m.get_string(1), "op": m.get_string(2), "expr": m.get_string(3)})
	return lista


## Todas as instruções de um nó, incluindo as dos sub-blocos (pra contagem e validação).
static func todas_instrucoes(no: Dictionary) -> Array:
	var lista: Array = []
	for ins in no["instrucoes"]:
		lista.append(ins)
		if ins["tipo"] == "escolha":
			for op in ins["opcoes"]:
				for sub in op["bloco"]:
					lista.append(sub)
	return lista
