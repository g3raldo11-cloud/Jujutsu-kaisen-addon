## Gerenciador de telas: pilha de menus, pausa (opção "pausar ao abrir menus"; o inventário sempre
## pausa), mouse visível com menus, ESC fecha a tela de cima, teclas de atalho alternam entre as
## telas principais e o jogo só volta a ler comandos no quadro seguinte ao fechar.
class_name ScreenManager
extends CanvasLayer

const TOGGLES := {"inventory": "inventory", "character": "character", "skills": "skills", "map": "map", "journal": "journal"}
const RELEASE := ["pause", "attack", "block", "interact", "inventory", "character", "skills", "map", "journal", "jump", "dodge", "ui_cancel", "ui_accept"]

var stack: Array = []
var root: Control
var _resume_frames := 0


static func screen_class(sid: String) -> Variant:
	match sid:
		"main_menu": return MainMenuScreen
		"new_game": return NewGameScreen
		"load": return LoadScreen
		"save": return SaveScreen
		"options": return OptionsScreen
		"credits": return CreditsScreen
		"pause": return PauseScreen
		"confirm": return ConfirmScreen
		"inventory": return InventoryScreen
		"character": return CharacterScreen
		"skills": return SkillsScreen
		"map": return MapScreen
		"journal": return JournalScreen
		"death": return DeathScreen
		"lantern": return LanternScreen
		"artifacts": return ArtifactsScreen
		"dialogue": return DialogueScreen
		"note": return NoteScreen
		"lockpick": return LockpickScreen
		"craft", "crafting": return CraftScreen
		"stash": return StashScreen
		"shop": return ShopScreen
		"board", "bounty": return BoardScreen
		"wait": return WaitScreen
		"flask": return FlaskScreen
		"appearance": return AppearanceScreen
		"ending": return EndingScreen
		"achievements": return AchievementsScreen
	return null


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	add_child(root)
	Events.open_screen.connect(func(sid: String, d: Dictionary): open(sid, d))
	Events.close_screens.connect(close_all)


func top() -> UIScreen:
	return stack[-1] if stack.size() > 0 else null


func is_open(sid: String) -> bool:
	for s in stack:
		if s.id == sid:
			return true
	return false


func has_any() -> bool:
	return stack.size() > 0


func open(sid: String, d: Dictionary = {}) -> UIScreen:
	var cls: Variant = screen_class(sid)
	if cls == null:
		push_warning("tela desconhecida: " + sid)
		return null
	# não empilha a mesma tela principal duas vezes
	var t := top()
	if t != null and t.id == sid and sid != "confirm":
		t.data = d
		t.refresh()
		return t
	if t != null and t.tab_id != "" and TOGGLES.has(sid):
		return replace(t, sid, d)
	var s: UIScreen = (cls as GDScript).new()
	s.id = sid
	s.mgr = self
	root.add_child(s)
	stack.append(s)
	s.open(d)
	_update_state()
	return s


func replace(old: UIScreen, sid: String, d: Dictionary = {}) -> UIScreen:
	if old != null and stack.has(old):
		stack.erase(old)
		old.queue_free()
	Audio.ui("ui_page")
	return open(sid, d)


func close(s: UIScreen) -> void:
	if s == null or not stack.has(s):
		return
	stack.erase(s)
	s.hide_tip()
	s.queue_free()
	Audio.ui("ui_close")
	for a in RELEASE:
		if InputMap.has_action(a):
			Input.action_release(a)
	_resume_frames = 2
	_update_state()


func close_top() -> void:
	close(top())


func close_all() -> void:
	for s in stack.duplicate():
		stack.erase(s)
		s.queue_free()
	_resume_frames = 2
	_update_state()


## Fecha tudo, inclusive telas que não fecham com ESC (morte, final).
func clear() -> void:
	close_all()


func _update_state() -> void:
	var pause := false
	for s in stack:
		if s.force_pause or Settings.gb("accessibility", "pause_on_menu"):
			pause = true
	if Game.in_game:
		get_tree().paused = pause
	else:
		get_tree().paused = false
	_apply_playing()


func _apply_playing() -> void:
	var main: Node = Game.main
	var loading := main != null and "loading" in main and bool(main.loading)
	var alive: bool = Game.player != null and is_instance_valid(Game.player) and not Game.player.dead
	var console := Debug.is_open()
	Game.playing = stack.is_empty() and Game.in_game and Game.world != null and not loading and alive and _resume_frames <= 0 and not console
	if DisplayServer.get_name() == "headless":
		return
	if stack.is_empty() and Game.in_game and not loading and not console:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_delta: float) -> void:
	if _resume_frames > 0:
		_resume_frames -= 1
	_apply_playing()


func _input(e: InputEvent) -> void:
	if stack.is_empty():
		return
	var t := top()
	if t == null:
		return
	if e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton:
		if t.on_input(e):
			get_viewport().set_input_as_handled()
			return
	if (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")) and not e.is_echo():
		if t.can_close and t.back():
			close(t)
		get_viewport().set_input_as_handled()
		return
	for a in TOGGLES.keys():
		if InputMap.has_action(a) and e.is_action_pressed(a) and not e.is_echo():
			if e is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit:
				return
			if t.tab_id == TOGGLES[a]:
				close(t)
			elif t.tab_id != "" or (t.id == "pause"):
				replace(t, TOGGLES[a], {})
			get_viewport().set_input_as_handled()
			return
