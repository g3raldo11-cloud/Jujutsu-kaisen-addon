class_name Mat
extends RefCounted
## Fábrica de materiais compartilhados (cel shading, contornos, efeitos) e paleta (2.4).

const CEL := preload("res://shaders/cel.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const FLAME := preload("res://shaders/flame.gdshader")
const WATER := preload("res://shaders/water.gdshader")
const TRAIL := preload("res://shaders/trail.gdshader")

# ---------------------------------------------------------------- paleta 2.4
const CHARCOAL := Color("2B2A2E")
const STONE := Color("4A4850")
const MIST := Color("7B7A82")
const DEAD_MOSS := Color("3E4A36")
const MUD := Color("4B3A2C")
const NIGHT_BLUE := Color("1E2433")
const TORCH := Color("E07A2E")
const EMBER := Color("F2B544")
const BLOOD := Color("8E1B1B")
const SPECTRAL := Color("6FA8C9")
const ICE := Color("DCEBF2")
const MACULA := Color("3A1F4A")
const VEIN := Color("C2307A")
const PARCHMENT := Color("2E2620")
const IRON := Color("5C5A57")
const TEXT := Color("E8DFCF")
const TEXT2 := Color("A89F92")
const OUTLINE_COLOR := Color("120E12")
const ALERT_RED := Color("2A0A0A")
const GOLD := Color("D4A23A")
const GOBLIN_SKIN := Color("5E6B4A")
const GOBLIN_BLOOD := Color("2F3A1E")
const OGRE_SKIN := Color("6E6A55")
const OGRE_BLOOD := Color("5A1414")

static var _cache: Dictionary = {}


static func _outline(px: float) -> ShaderMaterial:
	var key := "outline_%s" % px
	if not _cache.has(key):
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter("thickness", px)
		_cache[key] = o
	return _cache[key]


## Personagens e inimigos: rim 0,35 e contorno de 2,0 px.
static func character() -> ShaderMaterial:
	if not _cache.has("character"):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("rim_intensity", 0.35)
		m.set_shader_parameter("retro_texel", 18.0)
		m.next_pass = _outline(2.0)
		_cache["character"] = m
	return _cache["character"]


## Viewmodel (braços e armas): contorno de 1,5 px para não poluir a tela.
static func viewmodel() -> ShaderMaterial:
	if not _cache.has("viewmodel"):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("rim_intensity", 0.3)
		m.set_shader_parameter("retro_texel", 36.0)
		m.set_shader_parameter("retro_fade", 0.0)
		m.next_pass = _outline(1.5)
		_cache["viewmodel"] = m
	return _cache["viewmodel"]


## Cenário: rim 0,2, textura "pintada" sutil, contornos via pós-processamento.
static func environment(paint := 0.18) -> ShaderMaterial:
	var key := "env_%s" % paint
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("rim_intensity", 0.2)
		m.set_shader_parameter("paint_noise", paint)
		_cache[key] = m
	return _cache[key]


## Cenário instanciado (MultiMesh) com tom por instância em INSTANCE_CUSTOM.
static func environment_instanced(paint := 0.18, wind := 0.0) -> ShaderMaterial:
	var key := "envi_%s_%s" % [paint, wind]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("rim_intensity", 0.2)
		m.set_shader_parameter("paint_noise", paint)
		m.set_shader_parameter("use_instance_custom", true)
		m.set_shader_parameter("wind_strength", wind)
		_cache[key] = m
	return _cache[key]


## Props do cenário próximos que também ganham contorno de casco (1,5 px).
static func prop_outlined() -> ShaderMaterial:
	if not _cache.has("prop_outlined"):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("rim_intensity", 0.2)
		m.set_shader_parameter("paint_noise", 0.12)
		m.next_pass = _outline(1.5)
		_cache["prop_outlined"] = m
	return _cache["prop_outlined"]


static func terrain() -> ShaderMaterial:
	if not _cache.has("terrain"):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("rim_intensity", 0.0)
		m.set_shader_parameter("paint_noise", 0.22)
		m.set_shader_parameter("paint_scale", 0.18)
		m.set_shader_parameter("retro_texel", 3.0)
		m.set_shader_parameter("retro_texture", 1.4)
		_cache["terrain"] = m
	return _cache["terrain"]


## Cor sólida para malhas primitivas sem cor por vértice.
static func solid(color: Color, outlined := false, emission := 0.0) -> ShaderMaterial:
	var key := "solid_%s_%s_%s" % [color.to_html(), outlined, emission]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = CEL
		m.set_shader_parameter("use_vertex_color", false)
		m.set_shader_parameter("base_color", color)
		m.set_shader_parameter("rim_intensity", 0.25)
		if outlined:
			m.next_pass = _outline(2.0)
		_cache[key] = m
	return _cache[key]


static func flame(seed := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLAME
	m.set_shader_parameter("seed", seed)
	return m


static func water() -> ShaderMaterial:
	if not _cache.has("water"):
		var m := ShaderMaterial.new()
		m.shader = WATER
		_cache["water"] = m
	return _cache["water"]


static func trail() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TRAIL
	return m


## Material simples sem luz para efeitos (anéis, ondas, manchas).
static func fx(color: Color, additive := false, double_sided := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 0.999 or additive else BaseMaterial3D.TRANSPARENCY_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if double_sided else BaseMaterial3D.CULL_BACK
	m.shadow_to_opacity = false
	m.disable_receive_shadows = true
	m.no_depth_test = false
	return m


## Material de partículas sem luz. A cor vem da partícula (cor por vértice);
## `color` só define se há transparência.
static func particle(color: Color, additive := false) -> StandardMaterial3D:
	var key := "particle_%s_%s" % [color.a < 0.999, additive]
	if not _cache.has(key):
		var m := fx(Color(1, 1, 1, color.a), additive)
		m.vertex_color_use_as_albedo = true
		_cache[key] = m
	return _cache[key]


## Cria um MeshInstance3D com a malha e o material dados.
static func instance(mesh: Mesh, material: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
