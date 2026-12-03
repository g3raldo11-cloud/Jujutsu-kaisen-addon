## Tabela de textos (localização). Textos da interface ficam em
## data/strings_<idioma>.json. Nomes e descrições de conteúdo ficam nos
## próprios arquivos de dados em pt-BR (idioma-fonte) e podem ser
## sobrescritos por chaves "<tipo>.<id>.<campo>" na tabela do idioma ativo.
extends Node

var language := "pt_BR"
var table: Dictionary = {}

func _init() -> void:
	load_language(language)

func load_language(lang: String) -> void:
	language = lang
	var path := "res://data/strings_%s.json" % lang
	table = {}
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(data) == TYPE_DICTIONARY:
			table = data

## Texto da interface por chave, com substituição {0}, {1}... ou {nome}.
func t(key: String, args: Variant = null) -> String:
	var s: String = str(table.get(key, key))
	if args == null:
		return s
	if typeof(args) == TYPE_ARRAY:
		for i in range(args.size()):
			s = s.replace("{%d}" % i, str(args[i]))
	elif typeof(args) == TYPE_DICTIONARY:
		for k in args:
			s = s.replace("{%s}" % k, str(args[k]))
	else:
		s = s.replace("{0}", str(args))
	return s

## Campo de texto de uma entrada de dados (ex.: nome de habilidade).
func field(kind: String, entry: Dictionary, f: String = "name") -> String:
	var key := "%s.%s.%s" % [kind, str(entry.get("id", "")), f]
	if table.has(key):
		return str(table[key])
	return str(entry.get(f, ""))

## Formata números no padrão brasileiro (1.234 e 1,5).
func num(v: float, decimals: int = 0) -> String:
	if decimals <= 0:
		var n := int(round(v))
		var neg := n < 0
		var s := str(abs(n))
		var out := ""
		while s.length() > 3:
			out = "." + s.substr(s.length() - 3) + out
			s = s.substr(0, s.length() - 3)
		return ("-" if neg else "") + s + out
	return String.num(v, decimals).replace(".", ",")

func pct(v: float, decimals: int = 0) -> String:
	return num(v * 100.0, decimals) + "%"
