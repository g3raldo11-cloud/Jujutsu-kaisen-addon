extends Node
## Roteiro: carrega todos os .dlg, roda o DlgMotor e guarda o que está no palco (pra salvar/carregar).

const CENA_PALCO := "res://cenas/palco.tscn"

var parser: DlgParser
var motor: DlgMotor
var modo_demo := false              # na demo nada vai pro save persistente (finais, ingredientes, galeria)
var historico: Array = []           # {"nome", "texto", "cor"}
var palco_estado := {}
var tempo_jogo := 0.0


func _ready() -> void:
	parser = DlgParser.new()
	parser.carregar_pasta("res://roteiro")
	for e in parser.erros:
		push_error("Roteiro: " + e)
	motor = DlgMotor.new(parser.nos, GameState.estado)
	_limpar_palco()


func _process(delta: float) -> void:
	var cena := get_tree().current_scene
	if cena and cena.name == "Palco":
		tempo_jogo += delta


func _limpar_palco() -> void:
	palco_estado = {"bg": "", "musica": "", "sprites": {}}


func tem_no(id: String) -> bool:
	return parser.nos.has(id)


func novo_jogo() -> void:
	GameState.estado.novo()
	GameState.estado.persistente = SaveSystem.persistente
	if SaveSystem.final7_liberado():
		GameState.estado.definir("defeito", true)
	SaveSystem.nova_partida_contada()
	_comecar("prologo_inicio" if tem_no("prologo_inicio") else "demo_inicio")


func iniciar_demo() -> void:
	GameState.estado.novo()
	GameState.estado.persistente = SaveSystem.persistente
	_comecar("demo_inicio")


func ir_para(no: String) -> bool:
	if not tem_no(no):
		return false
	_comecar(no)
	return true


func _comecar(no: String) -> void:
	modo_demo = no.begins_with("demo_")
	historico.clear()
	_limpar_palco()
	tempo_jogo = 0.0
	if not motor.iniciar(no):
		push_error("Roteiro: o nó inicial '%s' não existe" % no)
		return
	Transicao.trocar_cena(CENA_PALCO)


func proximo() -> Dictionary:
	var ev := motor.proximo()
	if ev["tipo"] == "cmd":
		_registrar_palco(ev)
	for a in motor.avisos:
		push_warning("Roteiro: " + a)
	motor.avisos.clear()
	return ev


func _registrar_palco(ev: Dictionary) -> void:
	var args: Array = ev["args"]
	match ev["nome"]:
		"bg":
			palco_estado["bg"] = args[0] if not args.is_empty() else ""
		"musica":
			palco_estado["musica"] = args[0] if not args.is_empty() else ""
		"mostrar":
			if args.size() >= 1:
				palco_estado["sprites"][args[0]] = {"emocao": args[1] if args.size() > 1 else "neutra",
					"posicao": args[2] if args.size() > 2 else "centro"}
		"esconder":
			if args.is_empty() or args[0] == "todos":
				palco_estado["sprites"] = {}
			else:
				palco_estado["sprites"].erase(args[0])


func atualizar_emocao(id: String, emocao: String) -> void:
	if palco_estado["sprites"].has(id) and emocao != "":
		palco_estado["sprites"][id]["emocao"] = emocao


func anotar_historico(nome: String, texto: String, cor: Color) -> void:
	historico.append({"nome": nome, "texto": texto, "cor": cor.to_html(false)})
	if historico.size() > 200:
		historico.pop_front()


func dados_save() -> Dictionary:
	return {
		"versao": 1, "dia": GameState.obter("dia"), "rota": GameState.obter("rota"), "tempo": tempo_jogo,
		"estado": GameState.estado.para_dicionario(), "motor": motor.estado_execucao(),
		"palco": palco_estado.duplicate(true), "demo": modo_demo,
	}


func salvar(slot: int) -> void:
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		img = get_viewport().get_texture().get_image()
		if img:
			img.resize(160, 90, Image.INTERPOLATE_NEAREST)
	SaveSystem.salvar_slot(slot, dados_save(), img)


func carregar(slot: int) -> bool:
	var d := SaveSystem.carregar_slot(slot)
	if d.is_empty():
		return false
	GameState.estado.de_dicionario(d.get("estado", {}))
	GameState.estado.persistente = SaveSystem.persistente
	if not motor.restaurar(d.get("motor", {})):
		push_error("Save %d: posição do roteiro não existe mais" % slot)
		return false
	palco_estado = d.get("palco", {"bg": "", "musica": "", "sprites": {}})
	modo_demo = bool(d.get("demo", false))
	tempo_jogo = float(d.get("tempo", 0.0))
	historico.clear()
	Transicao.trocar_cena(CENA_PALCO)
	return true
