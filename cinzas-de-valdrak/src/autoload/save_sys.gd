## Salvamento (19.1): 3 espaços de personagem, cada um com 1 automático e 3 manuais.
## Arquivo binário com versão, verificação de integridade (SHA-256) e cópia de segurança (.bak).
extends Node

const DIR := "user://saves/"
const MAGIC := 0x444C4156  # "VALD"
const VERSION := 1
const KINDS := ["auto", "m1", "m2", "m3"]

var slot := 0
var _auto_timer := 0.0
var last_error := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR)
	Events.lantern_rested.connect(func(_l): autosave())
	Events.quest_completed.connect(func(_q): call_deferred("autosave"))


func _process(delta: float) -> void:
	if not Game.in_game or not Game.playing or Game.world == null or get_tree().paused:
		return
	_auto_timer += delta
	if _auto_timer >= DB.cfgf("save.autosave_minutes", 5) * 60.0:
		if Game.player and Game.player.has_method("in_combat") and Game.player.in_combat():
			return
		_auto_timer = 0.0
		autosave()


func path(s: int, kind: String) -> String:
	return DIR + "slot%d_%s.sav" % [s, kind]


func autosave() -> void:
	if Game.in_game and not Game.state.get("dead_lock", false):
		save("auto")


func save(kind: String = "auto") -> bool:
	if Game.state.is_empty():
		return false
	_capture_position()
	var p: Dictionary = Game.state["player"]
	var meta := {
		"name": p["name"], "class_id": p["class_id"], "level": p["level"], "region": Game.region_id(),
		"playtime": Game.state.get("playtime", 0.0), "date": Time.get_datetime_string_from_system(false, true),
		"unix": Time.get_unix_time_from_system(), "version": VERSION, "kind": kind, "ng_plus": Game.ng_plus(),
		"difficulty": Game.state.get("difficulty", "bearer"), "hardcore": Game.state.get("hardcore", false),
	}
	var bytes := var_to_bytes(Game.state)
	var hash := _sha(bytes)
	var file_path := path(slot, kind)
	var tmp := file_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "open"
		return false
	f.store_32(MAGIC)
	f.store_32(VERSION)
	f.store_var(meta)
	f.store_pascal_string(hash)
	f.store_var(bytes)
	f.close()
	if FileAccess.file_exists(file_path) and _verify(file_path):
		DirAccess.copy_absolute(file_path, file_path + ".bak")
	DirAccess.remove_absolute(file_path)
	DirAccess.rename_absolute(tmp, file_path)
	_save_thumb(slot, kind)
	Events.notify.emit(T.t("save.saved"), "info")
	return true


func _sha(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


func _capture_position() -> void:
	if Game.player != null and is_instance_valid(Game.player) and Game.world != null:
		var pos: Vector3 = Game.player.global_position
		Game.w()["pos"] = [pos.x, pos.y, pos.z]
		Game.w()["yaw"] = Game.player.rotation.y
		var pl: Dictionary = Game.state["player"]
		pl["hp"] = Game.player.hp
		pl["mana"] = Game.player.mana
		pl["stamina"] = Game.player.stamina
		pl["resource"] = Game.player.resource


func _save_thumb(s: int, kind: String) -> void:
	if Game.main == null or not Game.main.has_method("thumbnail"):
		return
	var img: Image = Game.main.thumbnail()
	if img != null:
		img.save_png(DIR + "slot%d_%s.png" % [s, kind])


func thumb(s: int, kind: String) -> Texture2D:
	var p := DIR + "slot%d_%s.png" % [s, kind]
	if not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(p)
	return ImageTexture.create_from_image(img) if img else null


## Lê só o cabeçalho (meta) de um arquivo.
func read_meta(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() != MAGIC:
		return {}
	f.get_32()
	var m: Variant = f.get_var()
	return m if typeof(m) == TYPE_DICTIONARY else {}


func _read(file_path: String) -> Dictionary:
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() != MAGIC:
		return {}
	var ver := f.get_32()
	f.get_var()
	var hash := f.get_pascal_string()
	var bytes: Variant = f.get_var()
	if typeof(bytes) != TYPE_PACKED_BYTE_ARRAY or _sha(bytes) != hash:
		return {}
	var st: Variant = bytes_to_var(bytes)
	if typeof(st) != TYPE_DICTIONARY:
		return {}
	return _migrate(st, ver)


func _verify(file_path: String) -> bool:
	return not _read(file_path).is_empty()


func _migrate(st: Dictionary, from_version: int) -> Dictionary:
	# Versão 1 é a atual. Futuras versões convertem aqui campo a campo.
	if from_version < 1:
		st["version"] = 1
	for k in ["map_reveal", "markers", "echoes", "secrets", "interacted", "destroyed"]:
		if not st["world"].has(k):
			st["world"][k] = {} if k != "markers" else []
	return st


func list_slot(s: int) -> Array:
	var out: Array = []
	for k in KINDS:
		var p := path(s, k)
		out.append({"kind": k, "path": p, "meta": read_meta(p)})
	return out


## Resumo de um espaço: o salvamento mais recente.
func slot_summary(s: int) -> Dictionary:
	var best := {}
	for e in list_slot(s):
		var m: Dictionary = e["meta"]
		if not m.is_empty() and (best.is_empty() or float(m.get("unix", 0)) > float(best["meta"].get("unix", 0))):
			best = e
	return best


func has_any() -> bool:
	for s in range(int(DB.cfg("save.slots", 3))):
		if not slot_summary(s).is_empty():
			return true
	return false


func latest() -> Dictionary:
	var best := {}
	for s in range(int(DB.cfg("save.slots", 3))):
		var e := slot_summary(s)
		if not e.is_empty() and (best.is_empty() or float(e["meta"].get("unix", 0)) > float(best["meta"].get("unix", 0))):
			best = e
			best["slot"] = s
	return best


func load_save(s: int, kind: String) -> bool:
	var p := path(s, kind)
	var st := _read(p)
	if st.is_empty():
		st = _read(p + ".bak")
		if st.is_empty():
			last_error = "corrupt"
			Events.notify.emit(T.t("save.corrupt"), "bad")
			return false
		Events.notify.emit(T.t("save.restored_backup"), "info")
	slot = s
	_auto_timer = 0.0
	Game.load_state(st)
	return true


func delete_slot(s: int) -> void:
	for k in KINDS:
		for suffix in ["", ".bak", ".tmp"]:
			var p: String = path(s, k) + str(suffix)
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
		var t := DIR + "slot%d_%s.png" % [s, k]
		if FileAccess.file_exists(t):
			DirAccess.remove_absolute(t)


func first_free_slot() -> int:
	for s in range(int(DB.cfg("save.slots", 3))):
		if slot_summary(s).is_empty():
			return s
	return -1


# ------------------------------------------------------------------ perfil (fora dos espaços)
## Dados que valem para todas as partidas: finais vistos, modo "Brasa Única" desbloqueado.
const PROFILE := "user://profile.json"


func profile() -> Dictionary:
	if not FileAccess.file_exists(PROFILE):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func profile_set(key: String, value: Variant) -> void:
	var d := profile()
	d[key] = value
	var f := FileAccess.open(PROFILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, "\t"))


func one_ember_unlocked() -> bool:
	return bool(profile().get("game_beaten", false))
