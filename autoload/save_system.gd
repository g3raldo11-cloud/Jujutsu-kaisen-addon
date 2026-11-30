extends Node
## SaveSystem: 6 slots + autosave (slot 0) + save persistente (bíblia 5.10).

const PASTA := "user://saves"
const PERSISTENTE := "user://persistente.json"
const SLOTS := 6

var persistente: Dictionary = {}
var _lidas_sem_salvar := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)
	carregar_persistente()
	aplicar_opcoes_de_tela()


static func padrao() -> Dictionary:
	return {
		"versao": 1, "finais_vistos": [], "ordem_finais": [], "final6_variacoes": [], "ingredientes": [],
		"galeria": [], "falas_lidas": {}, "partidas": 0, "final7_visto": false,
		"opcoes": {"velocidade_texto": 40, "auto_segundos": 2.5, "vol_musica": 80, "vol_efeitos": 80,
			"vol_voz": 70, "tela_cheia": false, "pular_so_lido": true},
	}


func carregar_persistente() -> void:
	persistente = padrao()
	if FileAccess.file_exists(PERSISTENTE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PERSISTENTE))
		if d is Dictionary:
			for k in d:
				if k == "opcoes":
					(persistente["opcoes"] as Dictionary).merge(d[k], true)
				else:
					persistente[k] = d[k]
	_normalizar_numeros()
	GameState.estado.persistente = persistente


func _normalizar_numeros() -> void:
	for chave in ["finais_vistos", "ordem_finais"]:
		var lista: Array = []
		for v in persistente[chave]:
			lista.append(int(v))
		persistente[chave] = lista
	persistente["partidas"] = int(persistente["partidas"])


func salvar_persistente() -> void:
	var f := FileAccess.open(PERSISTENTE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(persistente))
	_lidas_sem_salvar = 0


# --------------------------------------------------------------- opções

func opcao(nome: String) -> Variant:
	return persistente["opcoes"].get(nome)


func definir_opcao(nome: String, valor: Variant) -> void:
	persistente["opcoes"][nome] = valor
	salvar_persistente()
	if nome == "tela_cheia":
		aplicar_opcoes_de_tela()
	if nome.begins_with("vol_"):
		Audio.aplicar_volumes()


func aplicar_opcoes_de_tela() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cheia := bool(opcao("tela_cheia"))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if cheia else DisplayServer.WINDOW_MODE_WINDOWED)


# ------------------------------------------------------- progresso fixo

func marcar_lida(id: String) -> void:
	if persistente["falas_lidas"].has(id):
		return
	persistente["falas_lidas"][id] = true
	_lidas_sem_salvar += 1
	if _lidas_sem_salvar >= 20:
		salvar_persistente()


func foi_lida(id: String) -> bool:
	return persistente["falas_lidas"].has(id)


func registrar_final(numero: int, variacao: String) -> void:
	if numero <= 0:
		return
	if not numero in persistente["finais_vistos"]:
		persistente["finais_vistos"].append(numero)
		persistente["ordem_finais"].append(numero)
	if variacao != "" and not variacao in persistente["final6_variacoes"]:
		persistente["final6_variacoes"].append(variacao)
	if numero == 7:
		persistente["final7_visto"] = true
	salvar_persistente()


func registrar_ingrediente(id: String) -> int:
	if not id in persistente["ingredientes"]:
		persistente["ingredientes"].append(id)
		salvar_persistente()
	return (persistente["ingredientes"] as Array).size()


func registrar_cg(id: String) -> void:
	if not id in persistente["galeria"]:
		persistente["galeria"].append(id)
		salvar_persistente()


func nova_partida_contada() -> void:
	persistente["partidas"] = int(persistente["partidas"]) + 1
	salvar_persistente()


## Final 7 (bíblia 5.10): finais 1 a 5 vistos + 5 ingredientes, e o 7 ainda não visto.
func final7_liberado() -> bool:
	for n in [1, 2, 3, 4, 5]:
		if not n in persistente["finais_vistos"]:
			return false
	return (persistente["ingredientes"] as Array).size() >= 5 and not bool(persistente["final7_visto"])


# ---------------------------------------------------------------- slots

func caminho_slot(slot: int) -> String:
	return PASTA.path_join("auto.json" if slot == 0 else "slot_%d.json" % slot)


func salvar_slot(slot: int, dados: Dictionary, miniatura: Image = null) -> void:
	dados["salvo_em"] = Time.get_datetime_string_from_system(false, true)
	var f := FileAccess.open(caminho_slot(slot), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(dados))
	if miniatura:
		miniatura.save_png(caminho_slot(slot).replace(".json", ".png"))
	salvar_persistente()


func existe(slot: int) -> bool:
	return FileAccess.file_exists(caminho_slot(slot))


func carregar_slot(slot: int) -> Dictionary:
	if not existe(slot):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho_slot(slot)))
	return d if d is Dictionary else {}


func miniatura(slot: int) -> Texture2D:
	var caminho := caminho_slot(slot).replace(".json", ".png")
	if not FileAccess.file_exists(caminho):
		return null
	var img := Image.load_from_file(caminho)
	return ImageTexture.create_from_image(img) if img else null


func slot_mais_recente() -> int:
	var melhor := -1
	var data := ""
	for slot in range(0, SLOTS + 1):
		if existe(slot):
			var d := carregar_slot(slot)
			var s := str(d.get("salvo_em", ""))
			if s > data:
				data = s
				melhor = slot
	return melhor
