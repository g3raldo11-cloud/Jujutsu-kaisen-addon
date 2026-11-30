extends Node
## Cena principal (17.8): menu com uma Lanterna tremeluzindo na névoa, criação do
## personagem (classe e dificuldade), carregamento, Novo Jogo, Continuar, Opções,
## Créditos, Sair e a volta ao menu.
##
## Argumentos de linha de comando (depois de "--"), usados nos testes:
##   --novo-jogo     começa uma partida direto
##   --sem-intro     pula a abertura na vala comum
##   --teste-bot     roda o robô de testes (tests/smoke_bot.gd)

var menu_layer: CanvasLayer
var menu_root: Control
var menu_bg: Node3D
var world: GameWorld
var hud: HUD
var fx: ScreenFX
var screens: ScreenManager
var _options: OptionsMenu
var _main_box: VBoxContainer
var _class_panel: Control
var _credits_panel: Control
var _loading: Control
var _loading_tip: Label
var _continue_btn: Button
var _diff_desc: Label
var _cam: Camera3D
var _t := 0.0
var _selected_class := "guerreiro"
var _selected_diff := "portador"
var _args: PackedStringArray

const TIPS := [
	"Todo ataque inimigo tem aviso. O ogro ergue o porrete, levanta o pé ou acende a mão em vermelho antes de golpear.",
	"Aparar (apertar o bloqueio logo antes do golpe) deixa o inimigo aberto: +50% de dano por 1 s.",
	"Descansar numa Lanterna de Vigília cura, reabastece o Frasco Vigilante e salva o jogo. Os inimigos voltam.",
	"Agachado e por trás, você assassina goblins que não te viram.",
	"Ao morrer, parte do XP fica num Eco de Brasa no local. Toque nele para recuperar.",
	"As cordas nas árvores não são de enforcamento. Eram para secar a caça, no tempo do rei.",
]


func _ready() -> void:
	Game.main = self
	_args = OS.get_cmdline_user_args()
	get_tree().root.content_scale_factor = float(Settings.get_value("hud_scale", 1.0))
	fx = ScreenFX.new()
	add_child(fx)
	_build_menu()
	_show_menu()
	# Fontes em pixel: recalcula o tamanho quando a janela muda; troca de estilo
	# refaz o cenário do menu (os modelos 3D são montados no estilo escolhido).
	get_tree().root.size_changed.connect(func(): UITheme.refresh(get_tree().root))
	Settings.style_changed.connect(_on_style_changed)
	if "--novo-jogo" in _args:
		call_deferred("start_new_game")


# ---------------------------------------------------------------- menu
func _build_menu_background() -> void:
	menu_bg = Node3D.new()
	add_child(menu_bg)
	var env := Environment.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("zenith_color", Color(0.03, 0.04, 0.08))
	sky_mat.set_shader_parameter("horizon_color", Color(0.12, 0.13, 0.2))
	sky_mat.set_shader_parameter("ground_color", Color(0.05, 0.05, 0.07))
	sky_mat.set_shader_parameter("moon_dir", Vector3(-0.5, 0.45, -0.7))
	sky_mat.set_shader_parameter("moon_visible", 1.0)
	sky_mat.set_shader_parameter("sun_visible", 0.0)
	sky_mat.set_shader_parameter("cloud_color", Color(0.14, 0.15, 0.22))
	sky_mat.set_shader_parameter("cloud_shadow", Color(0.07, 0.08, 0.12))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.26, 0.31, 0.46)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.1, 0.15)
	env.fog_density = 0.06
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	menu_bg.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.56, 0.66, 0.92)
	moon.light_energy = 0.4
	moon.rotation_degrees = Vector3(-30, 140, 0)
	moon.shadow_enabled = true
	menu_bg.add_child(moon)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := Mat.solid(Color("3E4A36"))
	ground.material_override = gm
	menu_bg.add_child(ground)
	var lan := VigilLantern.new()
	lan.lantern_id = "menu"
	lan.lit = true
	menu_bg.add_child(lan)
	var fb_rng := RandomNumberGenerator.new()
	fb_rng.seed = 7
	for i in range(9):
		var kit := ForestBuilder.tree_variant(300 + i, 2 if i % 3 == 0 else 0)
		var mi := Mat.instance(kit.build(), Mat.environment(0.15), true)
		var a := fb_rng.randf() * TAU
		var r := fb_rng.randf_range(5.0, 14.0)
		mi.position = Vector3(cos(a) * r, -0.1, sin(a) * r)
		mi.rotation.y = fb_rng.randf() * TAU
		menu_bg.add_child(mi)
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = 70.0
	menu_bg.add_child(_cam)
	var edges := MeshInstance3D.new()
	edges.mesh = QuadMesh.new()
	var em := ShaderMaterial.new()
	em.shader = load("res://shaders/post_edges.gdshader")
	em.render_priority = -10
	edges.material_override = em
	edges.extra_cull_margin = 16384.0
	edges.position = Vector3(0, 0, -0.5)
	_cam.add_child(edges)
	_cam.current = true


func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 15
	add_child(menu_layer)
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.theme = UITheme.theme()
	menu_layer.add_child(menu_root)
	var title := UITheme.title(tr("GAME_TITLE"), 92, Color("E8DFCF"))
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -900
	title.offset_right = 900
	title.offset_top = 90
	title.offset_bottom = 210
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.03, 0.9))
	menu_root.add_child(title)
	var sub := UITheme.label(tr("GAME_SUBTITLE"), 24, Mat.TEXT2)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.offset_left = -600
	sub.offset_right = 600
	sub.offset_top = 212
	sub.offset_bottom = 250
	menu_root.add_child(sub)
	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 14)
	_main_box.anchor_left = 0.0
	_main_box.anchor_top = 0.5
	_main_box.anchor_bottom = 0.5
	_main_box.offset_left = 140
	_main_box.offset_top = -120
	_main_box.offset_right = 520
	_main_box.offset_bottom = 300
	menu_root.add_child(_main_box)
	_main_box.add_child(UITheme.button(tr("MENU_NEW_GAME"), _open_class_select, 380))
	_continue_btn = UITheme.button(tr("MENU_CONTINUE"), continue_game, 380)
	_main_box.add_child(_continue_btn)
	_main_box.add_child(UITheme.button(tr("MENU_OPTIONS"), func(): _options.open(), 380))
	_main_box.add_child(UITheme.button(tr("MENU_CREDITS"), func(): _credits_panel.visible = true, 380))
	_main_box.add_child(UITheme.button(tr("MENU_QUIT"), func(): get_tree().quit(), 380))
	var ver := UITheme.label("v%s · Godot %s" % [ProjectSettings.get_setting("application/config/version", ""), Engine.get_version_info().get("string", "4")], 17, Color("6E665C"))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -500
	ver.offset_top = -40
	ver.offset_right = -20
	ver.offset_bottom = -10
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	menu_root.add_child(ver)
	_build_class_select()
	_build_credits()
	_build_loading()
	_options = OptionsMenu.new()
	menu_layer.add_child(_options)


func _build_class_select() -> void:
	_class_panel = Control.new()
	_class_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_class_panel.visible = false
	menu_root.add_child(_class_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_class_panel.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -820
	panel.offset_right = 820
	panel.offset_top = -380
	panel.offset_bottom = 400
	_class_panel.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)
	vb.add_child(UITheme.title(tr("CLASS_SELECT"), 40))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 24)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(cards)
	for id in ["guerreiro", "mago", "arqueiro"]:
		var c := DataDB.get_class_data(id)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(480, 380)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)
		var avail := bool(c.get("disponivel", false))
		var col := Color(String(c.get("cor", "#E8DFCF")))
		cv.add_child(UITheme.title(String(c.get("nome", id)), 34, col.lightened(0.25) if avail else Color("6E665C")))
		var origin := UITheme.label(String(c.get("origem", "")), 20, Mat.TEXT2)
		origin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		origin.custom_minimum_size = Vector2(440, 0)
		cv.add_child(origin)
		var at: Dictionary = c.get("atributos_iniciais", {})
		var line := ""
		for a in Stats.ATTRS:
			line += "%s %d   " % [a, int(at.get(a, 0))]
		cv.add_child(UITheme.label(line, 20))
		var hp := Balance.max_hp(float(at.get("VIT", 10)), 1)
		var mana := Balance.max_mana(float(at.get("INT", 5)), 1)
		var st := Balance.max_stamina(float(at.get("RES", 10)))
		cv.add_child(UITheme.label("%s %d · %s %d · %s %d" % [tr("STAT_HP"), hp, tr("STAT_MANA"), mana, tr("STAT_STAMINA"), st], 20, Mat.TEXT2))
		if avail:
			cv.add_child(UITheme.label("Investida Brutal · Grito de Guerra · Golpe Sísmico · Redemoinho de Aço · Fúria de Sangue", 18, Mat.TEXT2))
			var b := UITheme.button(String(c.get("nome", id)), func(): _selected_class = id, 300)
			cv.add_child(b)
		else:
			cv.add_child(UITheme.label(tr("CLASS_LOCKED"), 22, Color("8A6A3A")))
		cards.add_child(card)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 16)
	dh.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(dh)
	dh.add_child(UITheme.label(tr("DIFFICULTY"), 24))
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(280, 48)
	var diffs := ["peregrino", "portador", "martir"]
	for i in range(diffs.size()):
		ob.add_item(tr("DIFF_" + diffs[i].to_upper()), i)
	ob.selected = 1
	ob.item_selected.connect(func(i):
		_selected_diff = diffs[i]
		_diff_desc.text = tr("DIFF_%s_DESC" % diffs[i].to_upper()))
	dh.add_child(ob)
	_diff_desc = UITheme.label(tr("DIFF_PORTADOR_DESC"), 20, Mat.TEXT2)
	_diff_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diff_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diff_desc.custom_minimum_size = Vector2(1400, 0)
	vb.add_child(_diff_desc)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	row.add_child(UITheme.button(tr("MENU_BACK"), func(): _class_panel.visible = false, 260))
	row.add_child(UITheme.button(tr("MENU_START"), start_new_game, 320))
	vb.add_child(row)


func _build_credits() -> void:
	_credits_panel = Control.new()
	_credits_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_panel.visible = false
	menu_root.add_child(_credits_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_panel.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -280
	panel.offset_bottom = 280
	_credits_panel.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)
	vb.add_child(UITheme.title(tr("MENU_CREDITS"), 40))
	var l := UITheme.label(tr("CREDITS_TEXT"), 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(960, 0)
	vb.add_child(l)
	vb.add_child(UITheme.button(tr("MENU_BACK"), func(): _credits_panel.visible = false, 260))


func _build_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.visible = false
	menu_root.add_child(_loading)
	var bg := ColorRect.new()
	bg.color = Color("120E12")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var t := UITheme.title(tr("MENU_LOADING"), 40, Mat.TEXT)
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.offset_left = -800
	t.offset_right = 800
	t.offset_top = -60
	t.offset_bottom = 0
	_loading.add_child(t)
	_loading_tip = UITheme.label("", 22, Mat.TEXT2)
	_loading_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading_tip.set_anchors_preset(Control.PRESET_CENTER)
	_loading_tip.offset_left = -600
	_loading_tip.offset_right = 600
	_loading_tip.offset_top = 30
	_loading_tip.offset_bottom = 130
	_loading.add_child(_loading_tip)


func _show_menu() -> void:
	if menu_bg == null:
		_build_menu_background()
	menu_layer.visible = true
	_class_panel.visible = false
	_credits_panel.visible = false
	_loading.visible = false
	_main_box.visible = true
	_continue_btn.disabled = not SaveSystem.has_save()
	Game.state = Game.State.MENU
	Game.capture_mouse(false)
	Audio.set_music_state("menu")


func _on_style_changed() -> void:
	if Game.state == Game.State.MENU and menu_bg:
		menu_bg.free()
		menu_bg = null
		_cam = null
		_build_menu_background()


func _open_class_select() -> void:
	_class_panel.visible = true


func _process(delta: float) -> void:
	_t += delta
	if _cam and is_instance_valid(_cam) and Game.state == Game.State.MENU:
		var a := _t * 0.05
		_cam.position = Vector3(sin(a) * 7.0, 2.2 + sin(_t * 0.3) * 0.15, cos(a) * 7.0)
		_cam.look_at(Vector3(0, 2.0, 0))


# ---------------------------------------------------------------- partida
func start_new_game() -> void:
	Settings.values["difficulty"] = _selected_diff
	var pd := PlayerData.new_game(_selected_class)
	if "--sem-intro" in _args:
		pd.intro_done = true
		pd.has_weapon = true
		pd.objective = "OBJ_LANTERN"
	start_game(pd, not pd.intro_done)


func continue_game() -> void:
	var d = SaveSystem.load_game()
	if d == null:
		return
	start_game(PlayerData.from_dict(d), false)


func start_game(pd: PlayerData, new_game: bool) -> void:
	_class_panel.visible = false
	_main_box.visible = false
	_loading.visible = true
	_loading_tip.text = TIPS[randi() % TIPS.size()]
	Audio.set_music_state("silent")
	await get_tree().process_frame
	await get_tree().process_frame
	if menu_bg:
		menu_bg.queue_free()
		menu_bg = null
		_cam = null
	Game.pdata = pd
	Game.state = Game.State.LOADING
	AIDirector.clear()
	var t0 := Time.get_ticks_msec()
	world = GameWorld.new()
	add_child(world)
	world.build(new_game)
	hud = HUD.new()
	add_child(hud)
	Game.hud = hud
	screens = ScreenManager.new()
	add_child(screens)
	print("Mundo montado em %d ms" % (Time.get_ticks_msec() - t0))
	_loading.visible = false
	menu_layer.visible = false
	Game.state = Game.State.PLAYING
	Game.capture_mouse(true)
	Audio.set_music_state("explore")
	if "--teste-bot" in _args and not has_node("SmokeBot"):
		var bot = load("res://tests/smoke_bot.gd").new()
		bot.name = "SmokeBot"
		add_child(bot)


func quit_to_menu() -> void:
	Game.close_all_menus()
	for n in [screens, hud, world]:
		if n and is_instance_valid(n):
			n.queue_free()
	screens = null
	hud = null
	world = null
	Game.hud = null
	Game.reset_session()
	AIDirector.clear()
	Game.pdata = null
	Audio.set_muffled(false)
	await get_tree().process_frame
	_show_menu()
