## Modo de depuração (regra 0.x do documento): console aberto com F1 ou ` (crase). Pausa o jogo
## enquanto está aberto. Comandos: help, xp, level, points, item, gold, heal, god, noclip, tp, spawn,
## kill, flag, quest, time, weather, macula, artifact, lanterns, reveal, save, fps.
## Disponível em builds de depuração ou com "--debug" na linha de comando (ex.: godot -- --debug).
extends CanvasLayer

const HELP := [
	"help — lista os comandos",
	"xp <n> — ganha XP · level <n> — sobe até o nível · points <atrib> <hab> — dá pontos",
	"item <id> [qtd] — dá item (materiais, consumíveis, leg_*, unique_*, acessórios)",
	"item weapon <tipo> [faixa] [raridade] · item armor <tipo> <espaço> [faixa] [raridade] · item random [raridade]",
	"gold <n> · heal · god · noclip · macula <v>",
	"tp <região> [spawn] · tp <x> <y> <z> · tp lantern <id> — teleporta",
	"spawn <inimigo> [nível] [qtd] — gera inimigos à frente · kill — mata inimigos a 60 m",
	"flag <nome> [0|1] · quest <id> start|complete · time <hora> · weather <tipo>",
	"artifact <id> · lanterns — acende as Lanternas da região · reveal — revela o mapa",
	"save [auto|m1|m2|m3] · fps — mostra FPS",
]

var enabled := false
var root: PanelContainer
var log_label: RichTextLabel
var input: LineEdit
var fps_label: Label
var history: Array = []
var hist_i := -1
var _was_paused := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	enabled = OS.is_debug_build() or args.has("--debug")
	root = PanelContainer.new()
	root.theme = UI.theme()
	root.add_theme_stylebox_override("panel", UI.flat(Color(0.05, 0.04, 0.05, 0.92), UI.IRON, 1, 4))
	root.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.custom_minimum_size = Vector2(0, 150)
	root.visible = false
	add_child(root)
	var v := UI.vbox(root, 2)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.custom_minimum_size = Vector2(0, 124)
	log_label.add_theme_font_size_override("normal_font_size", UI.SMALL)
	log_label.add_theme_font_override("normal_font", UI.font("small"))
	v.add_child(log_label)
	input = LineEdit.new()
	input.placeholder_text = "comando (help)"
	input.add_theme_font_size_override("font_size", UI.BODY)
	input.text_submitted.connect(_submit)
	v.add_child(input)
	fps_label = UI.outlined(UI.label(self, "", UI.SMALL, UI.EMBER, "small"))
	fps_label.position = Vector2(4, 4)
	fps_label.visible = false
	_print("[color=#F2B544]Console de depuração.[/color] Digite help.")


func _process(_delta: float) -> void:
	if fps_label.visible:
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
		if Game.world and is_instance_valid(Game.world) and Game.world.has_method("full_ai_count"):
			fps_label.text += " · IA %d/%d" % [Game.world.full_ai_count(), Game.world.enemies_root.get_child_count()]


func _input(e: InputEvent) -> void:
	if not enabled:
		return
	if e.is_action_pressed("debug_console") and not e.is_echo():
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not root.visible:
		return
	if e is InputEventKey and e.pressed:
		match (e as InputEventKey).keycode:
			KEY_ESCAPE:
				toggle()
				get_viewport().set_input_as_handled()
			KEY_UP:
				_history(-1)
				get_viewport().set_input_as_handled()
			KEY_DOWN:
				_history(1)
				get_viewport().set_input_as_handled()


## Console aberto: o jogo para de ler os comandos e o cursor fica solto.
func is_open() -> bool:
	return root != null and root.visible


func toggle() -> void:
	root.visible = not root.visible
	if root.visible:
		_was_paused = get_tree().paused
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		input.grab_focus.call_deferred()
	else:
		input.release_focus()
		get_tree().paused = _was_paused


func _history(d: int) -> void:
	if history.is_empty():
		return
	hist_i = clampi(hist_i + d, 0, history.size() - 1) if hist_i >= 0 else history.size() - 1
	input.text = str(history[hist_i])
	input.caret_column = input.text.length()


func _print(t: String) -> void:
	log_label.append_text(t + "\n")


func _submit(text: String) -> void:
	input.clear()
	text = text.strip_edges()
	if text == "":
		return
	history.append(text)
	hist_i = -1
	_print("[color=#A89F92]> " + text + "[/color]")
	var out := run(text)
	if out != "":
		_print(out)


func _pl() -> Node:
	if Game.player != null and is_instance_valid(Game.player):
		return Game.player
	return null


## Executa um comando e devolve o texto de resposta (também usado pelos testes).
func run(line: String) -> String:
	var a := line.split(" ", false)
	if a.is_empty():
		return ""
	var cmd := a[0].to_lower()
	if cmd == "help":
		return "\n".join(HELP)
	if cmd == "fps":
		fps_label.visible = not fps_label.visible
		return "FPS " + ("ligado" if fps_label.visible else "desligado")
	if not Game.in_game:
		return "[color=#D05040]Comece ou carregue uma partida primeiro.[/color]"
	var pl := _pl()
	match cmd:
		"xp":
			var n := float(a[1]) if a.size() > 1 else 1000.0
			Game.gain_xp(n, "debug")
			return "XP +%d (nível %d)" % [int(n), Game.level()]
		"level":
			var target := clampi(int(a[1]) if a.size() > 1 else Game.level() + 1, 1, Game.max_level())
			var guard := 0
			while Game.level() < target and guard < 200:
				guard += 1
				Game.gain_xp(maxf(1.0, float(Game.xp_needed()) - float(Game.state["player"]["xp"])), "debug")
			return "Nível %d" % Game.level()
		"points":
			var ap := int(a[1]) if a.size() > 1 else 5
			var sp := int(a[2]) if a.size() > 2 else 5
			Game.state["player"]["attr_points"] = int(Game.state["player"]["attr_points"]) + ap
			Game.state["player"]["skill_points"] = int(Game.state["player"]["skill_points"]) + sp
			Events.attribute_points_changed.emit()
			Events.skill_points_changed.emit()
			return "+%d pontos de atributo, +%d de habilidade" % [ap, sp]
		"item":
			return _item(a)
		"gold":
			var g := int(a[1]) if a.size() > 1 else 1000
			Game.inv.add_gold(g)
			return "Moedas: %d" % Game.inv.gold()
		"heal":
			if pl == null:
				return "Sem jogador."
			pl.heal_full()
			pl.add_macula(-1000.0, true)
			Game.state["flask"]["charges"] = Game.flask_max()
			return "Curado."
		"god":
			if pl == null:
				return "Sem jogador."
			pl.god = not pl.god
			return "Invencibilidade " + ("ligada" if pl.god else "desligada")
		"noclip":
			if pl == null:
				return "Sem jogador."
			pl.noclip = not pl.noclip
			return "Atravessar paredes " + ("ligado" if pl.noclip else "desligado")
		"macula":
			if pl == null:
				return "Sem jogador."
			var mv := float(a[1]) if a.size() > 1 else 0.0
			pl.add_macula(mv - float(Game.state["player"].get("macula", 0.0)), true)
			return "Mácula %d" % int(Game.state["player"].get("macula", 0.0))
		"tp":
			return _tp(a)
		"spawn":
			return _spawn(a)
		"kill":
			if Game.world == null or pl == null:
				return "Sem região."
			var n2 := 0
			for e in Game.world.enemies_near(pl.global_position, 60.0):
				if e.has_method("die"):
					e.die(pl)
					n2 += 1
			return "%d inimigos mortos." % n2
		"flag":
			if a.size() < 2:
				return "flag <nome> [0|1]"
			Game.set_flag(a[1], a.size() < 3 or a[2] != "0")
			return "flag %s = %s" % [a[1], str(Game.flag(a[1]))]
		"quest":
			if a.size() < 3:
				return "quest <id> start|complete"
			if not DB.quests.has(a[1]):
				return "Missão desconhecida: " + a[1]
			if a[2] == "start":
				QuestSys.start(a[1])
			else:
				if not QuestSys.is_active(a[1]):
					QuestSys.start(a[1])
				QuestSys.complete(a[1])
			return "%s: %s" % [a[1], QuestSys.state_of(a[1])]
		"time":
			var h := fposmod(float(a[1]) if a.size() > 1 else 12.0, 24.0)
			Game.w()["time"] = h
			return "Hora: %s" % T.num(h, 1)
		"weather":
			var k := a[1] if a.size() > 1 else "clear"
			Game.w()["weather"] = k
			Events.weather_changed.emit(k)
			return "Clima: " + k
		"artifact":
			if a.size() < 2 or not DB.artifacts.has(a[1]):
				return "Artefatos: " + ", ".join(DB.artifacts.keys())
			Game.give_artifact(a[1])
			return "Artefato: " + a[1]
		"lanterns":
			if Game.world == null:
				return "Sem região."
			for lid in Game.world.lanterns.keys():
				if not Game.w()["lanterns_lit"].has(lid):
					Game.world.light_lantern(str(lid))
			return "Lanternas acesas: %d" % Game.world.lanterns.size()
		"reveal":
			var rid := Game.region_id()
			var mr: Dictionary = Game.w()["map_reveal"]
			if not mr.has(rid):
				mr[rid] = {}
			var nc := ceili(Terrain.region_size(DB.regions.get(rid, {})) / 32.0)
			for x in range(-nc, nc):
				for z in range(-nc, nc):
					mr[rid]["%d_%d" % [x, z]] = true
			return "Mapa revelado: " + rid
		"save":
			var kind := a[1] if a.size() > 1 else "auto"
			return "Salvo." if SaveSys.save(kind) else "Falhou: " + SaveSys.last_error
	return "[color=#D05040]Comando desconhecido: %s[/color] (help)" % cmd


func _item(a: PackedStringArray) -> String:
	if a.size() < 2:
		return "item <id> [qtd]"
	var lv := Game.level()
	var cls := str(Game.state["player"]["class_id"])
	match a[1]:
		"weapon":
			if a.size() < 3 or not DB.weapons.has(a[2]):
				return "Tipos: " + ", ".join(DB.weapons.keys())
			var it := ItemGen.make_weapon(a[2], int(a[3]) if a.size() > 3 else ItemGen.tier_for_ilvl(lv), a[4] if a.size() > 4 else "rare", lv)
			Game.inv.add(it)
			return "Dado: " + ItemGen.display_name(it)
		"armor":
			if a.size() < 4:
				return "item armor <cloth|leather|chain|plate> <head|chest|hands|legs|feet> [faixa] [raridade]"
			var it2 := ItemGen.make_armor(a[2], a[3], int(a[4]) if a.size() > 4 else ItemGen.tier_for_ilvl(lv), a[5] if a.size() > 5 else "rare", lv)
			Game.inv.add(it2)
			return "Dado: " + ItemGen.display_name(it2)
		"random":
			var it3 := ItemGen.roll_gear(lv, cls, 0.0, false, a[2] if a.size() > 2 else "")
			if it3.is_empty():
				return "Nada sorteado."
			Game.inv.add(it3)
			return "Dado: " + ItemGen.display_name(it3)
	var id := a[1]
	var q := int(a[2]) if a.size() > 2 else 1
	var known := DB.stack_kind(id) != "" or DB.accessories.has(id) or id.begins_with("leg_") or id.begins_with("unique_") \
		or DB.artifacts.has(id) or id in ["rune_random", "dye_random", "recipe_scroll"]
	if not known:
		return "[color=#D05040]Item desconhecido: %s[/color]" % id
	var left := Game.inv.add(id, q)
	return "Dado: %s ×%d" % [DB.item_name(id), q - left]


func _tp(a: PackedStringArray) -> String:
	if a.size() < 2:
		return "tp <região> [spawn] · tp <x> <y> <z> · tp lantern <id>"
	var pl := _pl()
	if a.size() >= 4 and a[1].is_valid_float():
		if pl == null:
			return "Sem jogador."
		pl.teleport(Vector3(float(a[1]), float(a[2]), float(a[3])))
		return "Teleportado."
	if a[1] == "lantern":
		if Game.world == null or a.size() < 3:
			return "Lanternas: " + (", ".join(Game.world.lanterns.keys()) if Game.world else "")
		var lp: Variant = Game.world.lantern_pos(a[2])
		if lp == null or pl == null:
			return "Lanterna não encontrada."
		pl.teleport(lp + Vector3(1.5, 0.3, 1.5))
		return "Na Lanterna " + a[2]
	if not DB.regions.has(a[1]):
		return "Regiões: " + ", ".join(DB.regions.keys())
	toggle()
	Game.travel(a[1], a[2] if a.size() > 2 else "default")
	return "Viajando para " + a[1]


func _spawn(a: PackedStringArray) -> String:
	if a.size() < 2 or not DB.enemies.has(a[1]):
		return "Inimigos: " + ", ".join(DB.enemies.keys())
	var pl := _pl()
	if Game.world == null or pl == null:
		return "Sem região."
	var lv := int(a[2]) if a.size() > 2 else Game.level()
	var n := clampi(int(a[3]) if a.size() > 3 else 1, 1, 20)
	var fwd: Vector3 = pl.forward_flat()
	for i in range(n):
		var p: Vector3 = pl.global_position + fwd * (6.0 + i * 1.5) + fwd.cross(Vector3.UP) * (i % 3 - 1) * 1.5
		p.y = Game.world.height_at(p.x, p.z)
		Game.world.spawn_enemy(a[1], lv, p)
	return "Gerado: %s ×%d (nível %d)" % [a[1], n, lv]
