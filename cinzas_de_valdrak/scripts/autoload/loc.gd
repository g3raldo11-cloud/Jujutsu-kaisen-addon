extends Node
## Loc: registra a tabela de strings (data/strings_pt_BR.json) no TranslationServer.
## Todo texto do jogo passa por tr("CHAVE"), pronto para outros idiomas.

const LOCALE := "pt_BR"


func _ready() -> void:
	var t := Translation.new()
	t.locale = LOCALE
	for key in DataDB.strings.keys():
		t.add_message(StringName(key), String(DataDB.strings[key]))
	TranslationServer.add_translation(t)
	TranslationServer.set_locale(LOCALE)


## Atalho com formatação estilo printf: Loc.f("NOTIFY_XP", [25]).
func f(key: String, args: Array = []) -> String:
	var s := tr(key)
	if args.is_empty():
		return s
	return s % args
