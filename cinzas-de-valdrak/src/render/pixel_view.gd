## Vista em baixa resolução (17.1): o mundo é renderizado num SubViewport pequeno (padrão 480 × 270)
## e ampliado sem filtro. Um segundo SubViewport desenha só a arma em primeira pessoa (camada 2),
## compartilhando o mesmo mundo. Um terceiro, ligado só perto da água, desenha o corpo espelhado do
## jogador (camada 3) para o reflexo (2.9). A composição final aplica posterização, vinheta e efeitos.
class_name PixelView
extends Control

const LAYER_WORLD := 1
const LAYER_VIEWMODEL := 2
const LAYER_REFLECTION := 3
const LAYER_POST := 8          # bit da camada 4

var world_vp: SubViewport
var vm_vp: SubViewport
var vm_camera: Camera3D
var vm_env: Environment
var refl_vp: SubViewport
var refl_camera: Camera3D
var reflection_on := false
var final_rect: ColorRect
var final_mat: ShaderMaterial
var post_mat: ShaderMaterial
var main_camera: Camera3D
var internal_h := 270
var _post_quad: MeshInstance3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_vp = SubViewport.new()
	world_vp.name = "WorldVP"
	world_vp.own_world_3d = false
	world_vp.msaa_3d = Viewport.MSAA_DISABLED
	world_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	world_vp.positional_shadow_atlas_size = 1024
	world_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_vp.audio_listener_enable_3d = true
	add_child(world_vp)
	refl_vp = SubViewport.new()
	refl_vp.name = "ReflectionVP"
	refl_vp.transparent_bg = true
	refl_vp.own_world_3d = false
	refl_vp.msaa_3d = Viewport.MSAA_DISABLED
	refl_vp.positional_shadow_atlas_size = 0
	refl_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(refl_vp)
	move_child(refl_vp, 0)
	refl_camera = Camera3D.new()
	refl_camera.cull_mask = 1 << (LAYER_REFLECTION - 1)
	var renv := Environment.new()
	renv.background_mode = Environment.BG_CLEAR_COLOR
	renv.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	renv.ambient_light_color = Color(1, 1, 1)
	refl_camera.environment = renv
	refl_vp.add_child(refl_camera)
	refl_camera.current = true
	vm_vp = SubViewport.new()
	vm_vp.name = "ViewmodelVP"
	vm_vp.transparent_bg = true
	vm_vp.own_world_3d = false
	vm_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vm_vp)
	vm_camera = Camera3D.new()
	vm_camera.cull_mask = 1 << (LAYER_VIEWMODEL - 1)
	vm_camera.fov = 60.0
	vm_camera.near = 0.01
	vm_camera.far = 10.0
	vm_env = Environment.new()
	vm_env.background_mode = Environment.BG_CLEAR_COLOR
	vm_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	vm_env.ambient_light_color = Color(0.4, 0.4, 0.45)
	vm_env.ambient_light_energy = 1.25
	vm_camera.environment = vm_env
	vm_vp.add_child(vm_camera)
	vm_camera.current = true
	final_rect = ColorRect.new()
	final_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	final_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	final_mat = ShaderMaterial.new()
	final_mat.shader = Shaders.shader("final")
	final_mat.set_shader_parameter("world_tex", world_vp.get_texture())
	final_mat.set_shader_parameter("vm_tex", vm_vp.get_texture())
	final_rect.material = final_mat
	add_child(final_rect)
	post_mat = ShaderMaterial.new()
	post_mat.shader = Shaders.shader("post")
	get_viewport().size_changed.connect(_resize)
	Events.settings_changed.connect(_apply_settings)
	_apply_settings()


func _apply_settings() -> void:
	internal_h = int(Settings.g("graphics", "internal_res", 270))
	_resize()
	post_mat.set_shader_parameter("outline_on", 1.0 if Settings.gb("graphics", "outlines") else 0.0)
	post_mat.set_shader_parameter("outline_thick", 2.0 if Settings.gb("accessibility", "thick_outlines") else 1.0)
	post_mat.set_shader_parameter("outline_color", Color(str(Settings.g("accessibility", "outline_color", "#120E12"))))
	post_mat.set_shader_parameter("view_distance", Settings.gf("graphics", "view_distance"))
	final_mat.set_shader_parameter("brightness", Settings.gf("graphics", "brightness"))
	final_mat.set_shader_parameter("gamma", Settings.gf("graphics", "gamma"))
	final_mat.set_shader_parameter("reduce_fx", 1.0 if Settings.gb("accessibility", "reduce_effects") else 0.0)
	final_mat.set_shader_parameter("palette_mode", 1 if str(Settings.g("graphics", "palette", "default")) == "high_contrast" else 0)
	if main_camera:
		main_camera.fov = Settings.gf("camera", "fov")
		main_camera.far = Settings.gf("graphics", "view_distance") + 60.0


func _resize() -> void:
	var win := get_viewport().get_visible_rect().size
	if win.y <= 0:
		return
	var aspect: float = clamp(win.x / win.y, 1.0, 3.0)
	var h: int = clamp(internal_h, 180, 540)
	var w := int(round(h * aspect))
	world_vp.size = Vector2i(w, h)
	vm_vp.size = Vector2i(w, h)
	refl_vp.size = Vector2i(w, h)
	RenderingServer.global_shader_parameter_set("g_res", Vector2(w, h))


## Conecta a câmera do jogador: aplica máscara de camadas e cria o quadro de pós-processamento.
func attach_camera(cam: Camera3D) -> void:
	main_camera = cam
	cam.cull_mask = 0xFFFFF & ~(1 << (LAYER_VIEWMODEL - 1)) & ~(1 << (LAYER_REFLECTION - 1))
	cam.fov = Settings.gf("camera", "fov")
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.05
	cam.far = Settings.gf("graphics", "view_distance") + 60.0
	if _post_quad and is_instance_valid(_post_quad):
		_post_quad.queue_free()
	_post_quad = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	q.flip_faces = true
	_post_quad.mesh = q
	_post_quad.material_override = post_mat
	_post_quad.extra_cull_margin = 16384.0
	_post_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_post_quad.layers = LAYER_POST
	_post_quad.position = Vector3(0, 0, -0.5)
	cam.add_child(_post_quad)
	cam.current = true


func _process(_delta: float) -> void:
	if main_camera and is_instance_valid(main_camera) and main_camera.is_inside_tree():
		vm_camera.global_transform = main_camera.global_transform
		vm_camera.fov = DB.cfgf("player.viewmodel_fov", 60) * (main_camera.fov / max(Settings.gf("camera", "fov"), 1.0))
		if reflection_on:
			refl_camera.global_transform = main_camera.global_transform
			refl_camera.fov = main_camera.fov
			refl_camera.keep_aspect = main_camera.keep_aspect
			refl_camera.near = main_camera.near
			refl_camera.far = main_camera.far


## Liga ou desliga a câmera de reflexo (só gasta quadros perto da água).
func set_reflection(on: bool) -> void:
	if on == reflection_on:
		return
	reflection_on = on
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## Parâmetros de céu e neblina vindos do sistema de dia e noite.
func set_atmosphere(p: Dictionary) -> void:
	for k in p.keys():
		post_mat.set_shader_parameter(k, p[k])
	if p.has("ambient"):
		# a arma em primeira pessoa só recebe luz ambiente: soma uma parte do sol para não ficar preta
		var a: Color = p["ambient"]
		var sc: Color = p.get("sun_color", Color.WHITE)
		var sv := float(p.get("sun_visible", 0.0))
		vm_env.ambient_light_color = Color(a.r + sc.r * sv * 0.3, a.g + sc.g * sv * 0.3, a.b + sc.b * sv * 0.3)


func fx(name: String, value: Variant) -> void:
	final_mat.set_shader_parameter(name, value)


func thumbnail() -> Image:
	# sem tela (testes automáticos) não há imagem para capturar
	if DisplayServer.get_name() == "headless":
		return null
	var img := world_vp.get_texture().get_image()
	if img == null:
		return null
	img.resize(160, 90, Image.INTERPOLATE_NEAREST)
	return img
