class_name DlgEstado
extends RefCounted
## Variáveis da partida (bíblia 5.1): afetos, ciúme, rota, flags...
## Avalia condições e efeitos com a classe Expression. Não depende de autoload.

const AFETOS: Array[String] = ["mel", "cida", "geraldo", "stef", "edilaine"]
const LIMITADOS: Array[String] = ["mel", "cida", "geraldo", "stef", "edilaine", "ciume"]
const PREFIXOS_NUMERICOS: Array[String] = ["visitas_", "bilhetes_"]
const TEXTOS: Array[String] = ["rota", "bilhete_vencedor", "nome_espantalho", "lado_bolacha", "classe_rpg",
	"descricao_bolo", "resposta_rant", "pao_coracao", "roupa_espantalho", "roupa_arraia", "arraia_chuva",
	"verso_geraldo", "canja_d16", "usuario", "contou_pra_mae"]
const PALAVRAS_RESERVADAS: Array[String] = ["and", "or", "not", "true", "false", "null", "in", "PI", "TAU", "INF", "NAN"]

var vars: Dictionary = {}
var persistente: Dictionary = {}    # cópia do save persistente (pros valores p_*)
var usuario := "jogador"
var ultimo_erro := ""

var _re_id := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
var _re_texto := RegEx.create_from_string("\"[^\"]*\"")
var _re_interp := RegEx.create_from_string("\\$([a-z_][a-z0-9_]*)")
var _cache: Dictionary = {}         # expressão -> [Expression, nomes]


func _init() -> void:
	novo()


func novo() -> void:
	vars = {
		"dia": 0, "rota": "", "ciume": 20, "flertes_fora": 0, "pego_no_flagra": false,
		"bilhete_vencedor": "", "pontual": 0, "trocadilhos": 0, "pressa": 0,
		"tem_muda": false, "muda_regada": 0, "nome_espantalho": "Zé Palha", "lado_bolacha": "",
		"defeito": false,
	}
	for id in AFETOS:
		vars[id] = 10
		vars["visitas_" + id] = 0
		vars["bilhetes_" + id] = 0


func obter(nome: String) -> Variant:
	if vars.has(nome):
		return vars[nome]
	if nome == "usuario":
		return usuario
	if nome.begins_with("p_"):
		return _persistente(nome)
	for pre in PREFIXOS_NUMERICOS:
		if nome.begins_with(pre):
			return 0
	if nome in TEXTOS:
		return ""
	return false


func _persistente(nome: String) -> Variant:
	var finais: Array = persistente.get("finais_vistos", [])
	match nome:
		"p_finais_bons":
			var n := 0
			for f in [1, 2, 3, 4, 5]:
				if f in finais or float(f) in finais:
					n += 1
			return n
		"p_ingredientes":
			return (persistente.get("ingredientes", []) as Array).size()
		"p_final7_visto":
			return bool(persistente.get("final7_visto", false))
		"p_partidas":
			return int(persistente.get("partidas", 0))
		"p_primeiro_final":
			var ordem: Array = persistente.get("ordem_finais", [])
			return int(ordem[0]) if not ordem.is_empty() else 0
	return false


func definir(nome: String, valor: Variant) -> void:
	if nome in LIMITADOS:
		valor = clampi(int(valor), 0, 100)
	vars[nome] = valor
	if nome == "flertes_fora":
		vars["pego_no_flagra"] = int(valor) >= 3


func avaliar(expr: String) -> Variant:
	ultimo_erro = ""
	var e: Expression
	var nomes: Array
	if _cache.has(expr):
		e = _cache[expr][0]
		nomes = _cache[expr][1]
	else:
		nomes = nomes_em(expr)
		e = Expression.new()
		if e.parse(expr, PackedStringArray(nomes)) != OK:
			ultimo_erro = e.get_error_text()
			return null
		_cache[expr] = [e, nomes]
	var valores: Array = []
	for n in nomes:
		valores.append(obter(n))
	var r: Variant = e.execute(valores, null, false)
	if e.has_execute_failed():
		ultimo_erro = e.get_error_text()
		return null
	return r


func verdade(expr: String) -> bool:
	var r: Variant = avaliar(expr)
	return r != null and bool(r)


## Identificadores usados numa expressão (ignora textos entre aspas, palavras reservadas e funções).
func nomes_em(expr: String) -> Array:
	var limpo := _re_texto.sub(expr, "\"\"", true)
	var nomes: Array = []
	for m in _re_id.search_all(limpo):
		var n := m.get_string()
		var depois := limpo.substr(m.get_end()).strip_edges()
		if n in PALAVRAS_RESERVADAS or depois.begins_with("("):
			continue
		if m.get_start() > 0 and limpo[m.get_start() - 1] == ".":
			continue
		if not n in nomes:
			nomes.append(n)
	return nomes


func aplicar_efeitos(efeitos: Array) -> void:
	for ef in efeitos:
		var v: Variant = avaliar(ef["expr"])
		if v == null:
			push_warning("Efeito inválido '%s %s %s': %s" % [ef["var"], ef["op"], ef["expr"], ultimo_erro])
			continue
		match ef["op"]:
			"=":
				definir(ef["var"], v)
			"+=":
				var atual: Variant = obter(ef["var"])
				definir(ef["var"], (0 if atual is bool else atual) + v)
			"-=":
				var atual2: Variant = obter(ef["var"])
				definir(ef["var"], (0 if atual2 is bool else atual2) - v)


## Troca $variavel pelo valor ("$$" vira "$").
func interpolar(texto: String) -> String:
	if texto.find("$") < 0:
		return texto
	var marca := "\u0001"
	var t := texto.replace("$$", marca)
	var saida := ""
	var pos := 0
	for m in _re_interp.search_all(t):
		saida += t.substr(pos, m.get_start() - pos) + str(obter(m.get_string(1)))
		pos = m.get_end()
	saida += t.substr(pos)
	return saida.replace(marca, "$")


func para_dicionario() -> Dictionary:
	return vars.duplicate(true)


func de_dicionario(d: Dictionary) -> void:
	novo()
	for k in d:
		var v: Variant = d[k]
		if typeof(v) == TYPE_FLOAT and v == floor(v):
			v = int(v)  # o JSON devolve números como float
		vars[k] = v
	for k in LIMITADOS:
		vars[k] = int(vars[k])
