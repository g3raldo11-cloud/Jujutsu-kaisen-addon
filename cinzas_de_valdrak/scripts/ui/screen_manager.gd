class_name ScreenManager
extends CanvasLayer
## Abre e fecha as telas do jogo pelas teclas (Tab, K, P, Esc, M, J) e pelos
## eventos (Lanterna, notas) e mostra a tela de morte "A BRASA SE APAGA" (17.8).

var pause_menu: UIScreen
var options: OptionsMenu
var character: CharacterScreen
var skills: SkillsScreen
var inventory: InventoryScreen
var lantern_menu: UIScreen
var note_reader: UIScreen
var _death: Control
var _death_title: Label
var _death_info: Label
var _death_button: Button
var _death_t := -1.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	options = OptionsMenu.new()
	character = CharacterScreen.new()
	skills = SkillsScreen.new()
	inventory = InventoryScreen.new()
	lantern_menu = SimpleScreens.LanternMenu.new(self)
	note_reader = SimpleScreens.NoteReader.new()
	pause_menu = SimpleScreens.PauseMenu.new(self)
	for s in [pause_menu, character, skills, inventory, lantern_menu, note_reader, options]:
		add_child(s)
	_build_death()
	Events.open_screen.connect(_on_open_screen)
	Events.player_died.connect(func(): _death_t = 0.0)
	Events.player_respawned.connect(_hide_death)


func _build_death() -> void:
	_death = Control.new()
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.theme = UITheme.theme()
	_death.visible = false
	add_child(_death)
	_death_title = UITheme.title(tr("DEATH_TITLE"), 88, Color("C8B8A0"))
	_death_title.set_anchors_preset(Control.PRESET_CENTER)
	_death_title.offset_left = -700
	_death_title.offset_right = 700
	_death_title.offset_top = -160
	_death_title.offset_bottom = -40
	_death_title.add_theme_constant_override("outline_size", 12)
	_death_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_death.add_child(_death_title)
	_death_info = UITheme.label("", 22, Mat.TEXT2)
	_death_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_info.set_anchors_preset(Control.PRESET_CENTER)
	_death_info.offset_left = -600
	_death_info.offset_right = 600
	_death_info.offset_top = -20
	_death_info.offset_bottom = 20
	_death.add_child(_death_info)
	_death_button = UITheme.button(tr("DEATH_RETURN"), func():
		_death.visible = false
		Game.world.respawn_player()
		Game.capture_mouse(true), 360)
	_death_button.set_anchors_preset(Control.PRESET_CENTER)
	_death_button.offset_left = -180
	_death_button.offset_right = 180
	_death_button.offset_top = 60
	_death_button.offset_bottom = 112
	_death.add_child(_death_button)


func _process(delta: float) -> void:
	if _death_t >= 0.0:
		_death_t += delta
		if _death_t >= 2.0 and not _death.visible:
			_death.visible = true
			_death.modulate.a = 0.0
			var echo: Dictionary = Game.pdata.echo
			_death_info.text = (tr("DEATH_ECHO_LEFT") % int(echo["xp"])) if not echo.is_empty() else ""
			Game.close_all_menus()
			Game.capture_mouse(false)
		if _death.visible:
			_death.modulate.a = minf(_death.modulate.a + delta * 0.8, 1.0)


func _hide_death() -> void:
	_death_t = -1.0
	_death.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if Game.state != Game.State.PLAYING:
		return
	if event.is_action_pressed("pause"):
		if not Game.any_menu_open():
			pause_menu.open()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		_toggle(inventory)
	elif event.is_action_pressed("character"):
		_toggle(character)
	elif event.is_action_pressed("skills"):
		_toggle(skills)
	elif event.is_action_pressed("map") or event.is_action_pressed("journal"):
		if not Game.any_menu_open():
			Events.notify.emit(tr("NOTIFY_NOT_IN_PROTOTYPE"), Mat.TEXT2)


func _toggle(s: UIScreen) -> void:
	if s.is_open:
		s.close()
	elif not Game.any_menu_open():
		s.open()
	get_viewport().set_input_as_handled()


func open_screen(name: String) -> void:
	match name:
		"character":
			character.open()
		"skills":
			skills.open()
		"inventory":
			inventory.open()


func _on_open_screen(what: String) -> void:
	if what.begins_with("lantern:"):
		lantern_menu.open_for(what.trim_prefix("lantern:"))
	elif what.begins_with("note:"):
		note_reader.open_note(what.trim_prefix("note:"))
	else:
		open_screen(what)
