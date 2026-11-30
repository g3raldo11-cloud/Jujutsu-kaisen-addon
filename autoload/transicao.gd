extends CanvasLayer
## Transicao: fade, flash, tremor e glitch por cima de tudo. Também aplica o tema visual (fonte e caixas).

const SHADER_GLITCH := """
shader_type canvas_item;
uniform sampler2D tela : hint_screen_texture, filter_nearest;
uniform float forca = 0.0;
float aleatorio(vec2 c) { return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float faixa = floor(uv.y * 30.0);
	float r = aleatorio(vec2(faixa, floor(TIME * 14.0)));
	float desloc = (r > 0.72 ? (r - 0.72) * 0.25 : 0.0) * forca;
	vec4 c;
	c.r = texture(tela, uv + vec2(desloc + 0.005 * forca, 0.0)).r;
	c.g = texture(tela, uv + vec2(desloc, 0.0)).g;
	c.b = texture(tela, uv + vec2(desloc - 0.005 * forca, 0.0)).b;
	c.a = 1.0;
	COLOR = c;
}
"""

var _fade: ColorRect
var _flash: ColorRect
var _glitch: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_glitch = ColorRect.new()
	_glitch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER_GLITCH
	_material.shader = sh
	_glitch.material = _material
	_glitch.visible = false
	add_child(_glitch)
	_flash = _retangulo(Color(1, 1, 1, 0))
	_fade = _retangulo(Color(0.10, 0.06, 0.08, 0))
	get_tree().root.theme = Tema.criar()


func _retangulo(cor: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = cor
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func fade_saida(dur := 0.3) -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, dur)
	await tw.finished


func fade_entrada(dur := 0.3) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, dur)
	await tw.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func trocar_cena(caminho: String) -> void:
	await fade_saida()
	get_tree().change_scene_to_file(caminho)
	await get_tree().process_frame
	await get_tree().process_frame
	await fade_entrada()


func flash(cor := Color.WHITE, dur := 0.2) -> void:
	_flash.color = Color(cor, 0.9)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, dur)
	await tw.finished


func tremer(forca := 4.0, dur := 0.4) -> void:
	var alvo := get_tree().current_scene as CanvasItem
	if alvo == null or not alvo is Control:
		return
	var c := alvo as Control
	var original := c.position
	var passos := int(dur / 0.04)
	for i in passos:
		c.position = original + Vector2(randf_range(-forca, forca), randf_range(-forca, forca)).round()
		await get_tree().create_timer(0.04).timeout
	c.position = original


func glitch(forca := 1.0, dur := 0.6) -> void:
	_glitch.visible = true
	_material.set_shader_parameter("forca", forca)
	await get_tree().create_timer(dur).timeout
	_glitch.visible = false
