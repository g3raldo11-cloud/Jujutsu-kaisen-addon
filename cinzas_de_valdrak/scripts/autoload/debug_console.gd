extends CanvasLayer
## Modo de depuração (0.4): F1 ou ' abre o console.
## Comandos: dar XP, dar item, curar, invencibilidade, teleportar, gerar inimigo etc.

var _panel: PanelContainer
var _log: RichTextLabel
var _input: LineEdit
var _fps_label: Label
var _open := false
var _history: Array = []
var _hist_idx := -1


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.anchor_right = 1.0
	_panel.offset_bottom = 420
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.05, 0.92)
	sb.border_color = Color("5C5A57")
	sb.border_width_bottom = 2
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	_panel.add_child(vb)
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 18)
	vb.add_child(_log)
	_input = LineEdit.new()
	_input.placeholder_text = "comando (ajuda)"
	_input.add_theme_font_size_override("font_size", 20)
	_input.text_submitted.connect(_on_submit)
	_input.gui_input.connect(_on_input_gui)
	vb.add_child(_input)
	_panel.visible = false
	add_child(_panel)
	_fps_label = Label.new()
	_fps_label.position = Vector2(12, 1040)
	_fps_label.add_theme_font_size_override("font_size", 18)
	_fps_label.visible = false
	add_child(_fps_label)
	_print("[color=#A89F92]%s[/color]" % tr("DEBUG_HELP"))


func _process(_d: float) -> void:
	if _fps_label.visible:
		_fps_label.text = "%d FPS  |  %d draw calls" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_console"):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	_open = not _open
	_panel.visible = _open
	if _open:
		Game.open_menu(self)
		_input.grab_focus()
		_input.clear()
	else:
		Game.close_menu(self)


func close() -> void:
	if _open:
		toggle()


func _on_input_gui(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_UP and not _history.is_empty():
			_hist_idx = clampi(_hist_idx - 1, 0, _history.size() - 1)
			_input.text = _history[_hist_idx]
			_input.caret_column = _input.text.length()
		elif event.keycode == KEY_ESCAPE or event.keycode == KEY_F1 or event.keycode == KEY_QUOTELEFT:
			toggle()
			_input.accept_event()


func _print(text: String) -> void:
	_log.append_text(text + "\n")


func _on_submit(text: String) -> void:
	_input.clear()
	text = text.strip_edges()
	if text.is_empty():
		return
	_history.append(text)
	_hist_idx = _history.size()
	_print("> " + text)
	_print(run(text))


## Executa um comando e retorna o texto de resposta (também usado nos testes).
func run(text: String) -> String:
	var parts := text.split(" ", false)
	if parts.is_empty():
		return ""
	var cmd := parts[0].to_lower()
	var p: Node = Game.player
	match cmd:
		"ajuda", "help":
			return tr("DEBUG_HELP")
		"fps":
			_fps_label.visible = not _fps_label.visible
			return "FPS: %s" % ("ligado" if _fps_label.visible else "desligado")
	if Game.pdata == null or p == null:
		return "Comece um jogo primeiro."
	match cmd:
		"xp":
			var n := int(parts[1]) if parts.size() > 1 else 500
			Game.give_xp(n, "debug")
			return "+%d XP" % n
		"nivel":
			var target := clampi(int(parts[1]) if parts.size() > 1 else 10, 1, Balance.max_level())
			var guard := 0
			while Game.pdata.stats.level < target and guard < 100:
				Game.give_xp(Game.pdata.stats.xp_needed() - Game.pdata.stats.xp, "debug")
				guard += 1
			return "Nível %d" % Game.pdata.stats.level
		"item":
			if parts.size() < 2:
				return "uso: item ID [N]"
			var id := parts[1]
			if DataDB.get_item(id).is_empty():
				return "item desconhecido: %s" % id
			var n := int(parts[2]) if parts.size() > 2 else 1
			if id == "frasco_vigilante":
				Game.pdata.flask_charges = mini(Game.pdata.flask_charges + n, 8)
			else:
				Game.pdata.add_item(id, n)
			Events.item_picked.emit(id, n)
			return "+%d %s" % [n, DataDB.item_name(id)]
		"curar":
			p.full_restore()
			return "Vida, stamina e mana restauradas."
		"deus":
			Game.debug_god = not Game.debug_god
			return "Invencibilidade: %s" % ("ligada" if Game.debug_god else "desligada")
		"furia":
			p.fury = 100.0
			return "Fúria cheia."
		"habilidades":
			for id in Game.pdata.stats.ability_ranks.keys():
				if Game.pdata.stats.ability_ranks[id] == 0:
					Game.pdata.stats.ability_ranks[id] = 1
					Events.ability_unlocked.emit(id)
			Game.pdata.stats.skill_points += 10
			Game.pdata.has_weapon = true
			p.refresh_equipment()
			return "Todas as habilidades liberadas (+10 pontos de habilidade)."
		"tp":
			var dest := parts[1] if parts.size() > 1 else ""
			if Game.world and Game.world.has_method("teleport_target"):
				var pos = Game.world.teleport_target(dest)
				if pos is Vector3:
					p.teleport(pos)
					return "Teleportado para %s" % dest
			return "Locais: inicio, lanterna_estrada, fogueira, ponte, torre, acampamento, ogro, arvore_mae, lanterna_arvore_mae"
		"spawn":
			if parts.size() < 2:
				return "uso: spawn goblin_raider|goblin_archer|ogre_chained [nivel] [quantidade]"
			var lvl := int(parts[2]) if parts.size() > 2 else 0
			var count := int(parts[3]) if parts.size() > 3 else 1
			if Game.world and Game.world.has_method("debug_spawn"):
				for i in range(count):
					Game.world.debug_spawn(parts[1], lvl)
				return "Gerado(s): %d × %s" % [count, parts[1]]
			return "Mundo indisponível."
		"hora":
			var h := float(parts[1]) if parts.size() > 1 else 12.0
			Game.pdata.time_of_day = fposmod(h, 24.0)
			return "Hora: %.1f" % Game.pdata.time_of_day
		"noite":
			Game.pdata.time_of_day = 22.0
			return "Noite."
		"dia":
			Game.pdata.time_of_day = 10.0
			return "Dia."
		"matar":
			var n := 0
			for e in AIDirector.enemies.duplicate():
				if is_instance_valid(e) and e.is_alive() and e.global_position.distance_to(p.global_position) < 25.0:
					e.debug_kill()
					n += 1
			return "%d inimigo(s) derrotado(s)." % n
		"arma":
			Game.pdata.has_weapon = true
			p.refresh_equipment()
			return "Espada e escudo equipados."
	return "Comando desconhecido. " + tr("DEBUG_HELP")
