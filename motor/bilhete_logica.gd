class_name BilheteLogica
extends RefCounted
## Regras do minigame "Bilhete no Saquinho" (bíblia 5.6), sem tela: o jogo e os bots usam a mesma lógica.

const RODADAS := 8
const ORDEM: Array[String] = ["mel", "cida", "geraldo", "stef", "edilaine"]

var palavras: Array = []            # {"texto": String, "pontos": {id: int}}
var rng := RandomNumberGenerator.new()


func carregar(caminho := "res://data/palavras.json") -> bool:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not dados is Dictionary or not (dados as Dictionary).has("palavras"):
		push_error("Bilhete: não consegui ler %s" % caminho)
		return false
	palavras = dados["palavras"]
	return true


static func pontos(palavra: Dictionary, id: String) -> int:
	return int((palavra["pontos"] as Dictionary).get(id, 0))


## Pra quem a palavra é (quem ganha 3 pontos); "mista" se ninguém ganha 3.
static func dono(palavra: Dictionary) -> String:
	for id in ORDEM:
		if pontos(palavra, id) >= 3:
			return id
	return "mista"


## 4 palavras ainda não usadas, com pelo menos 3 "donos" diferentes quando der.
func sortear_rodada(usadas: Array) -> Array:
	var livres: Array = []
	for p in palavras:
		if not p["texto"] in usadas:
			livres.append(p)
	for i in range(livres.size() - 1, 0, -1):  # embaralha com o rng (reproduzível pela semente)
		var j := rng.randi_range(0, i)
		var t: Variant = livres[i]
		livres[i] = livres[j]
		livres[j] = t
	var escolhidas: Array = []
	var donos: Array = []
	for p in livres:
		if escolhidas.size() >= 3:
			break
		var d := dono(p)
		if not d in donos:
			donos.append(d)
			escolhidas.append(p)
	for p in livres:
		if escolhidas.size() >= 4:
			break
		if not p in escolhidas:
			escolhidas.append(p)
	return escolhidas


static func somar(escolhidas: Array) -> Dictionary:
	var totais := {}
	for id in ORDEM:
		totais[id] = 0
	for p in escolhidas:
		for id in ORDEM:
			totais[id] += pontos(p, id)
	return totais


## Vencedor: maior soma; empate -> quem é a rota -> maior afeto -> ordem fixa.
static func vencedor(totais: Dictionary, estado: DlgEstado) -> String:
	var melhor := -1
	for id in ORDEM:
		melhor = maxi(melhor, int(totais.get(id, 0)))
	var empatados: Array[String] = []
	for id in ORDEM:
		if int(totais.get(id, 0)) == melhor:
			empatados.append(id)
	if empatados.size() == 1:
		return empatados[0]
	var rota := str(estado.obter("rota"))
	if rota in empatados:
		return rota
	var escolhido := empatados[0]
	for id in empatados:
		if int(estado.obter(id)) > int(estado.obter(escolhido)):
			escolhido = id
	return escolhido
