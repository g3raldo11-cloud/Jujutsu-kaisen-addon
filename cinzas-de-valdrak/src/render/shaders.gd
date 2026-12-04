## Shaders do estilo pixel 3D (seção 17): snap de vértices, luz em 3 faixas, neblina em faixas com
## dithering, contornos por profundidade, céu em gradiente e composição final com efeitos de estado.
class_name Shaders
extends RefCounted

const COMMON := """
global uniform vec2 g_res;
global uniform float g_vertex_snap;
global uniform float g_wind;
float bayer2(vec2 a) { a = floor(a); return fract(a.x * 0.5 + a.y * a.y * 0.75); }
float bayer4(vec2 a) { return bayer2(0.5 * a) * 0.25 + bayer2(a); }
vec4 snap_pos(vec4 c) {
	vec2 grid = g_res * 0.5;
	vec2 ndc = c.xy / c.w;
	vec2 s = round(ndc * grid) / grid;
	c.xy = mix(ndc, s, g_vertex_snap) * c.w;
	return c;
}
"""

const LIGHT3 := """
void light() {
	float n = dot(NORMAL, LIGHT);
	float band = n > 0.45 ? 1.0 : (n > 0.0 ? 0.55 : 0.18);
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION * 0.32;
}
"""

## Material de mundo: cor de vértice × textura opcional, luz em faixas, emissão e clarão de dano.
const WORLD := """
shader_type spatial;
render_mode cull_back, specular_disabled;
%s
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_nearest, repeat_enable;
uniform float use_tex = 0.0;
uniform vec2 uv_scale = vec2(1.0);
uniform vec4 emission : source_color = vec4(0.0);
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float wind_amount = 0.0;
uniform float fade = 1.0;
varying vec3 wpos;
void vertex() {
	if (wind_amount > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float k = max(VERTEX.y, 0.0) * wind_amount;
		VERTEX.x += sin(TIME * 1.6 + w.x * 0.37 + w.z * 0.21) * k * (0.04 + g_wind * 0.08);
		VERTEX.z += cos(TIME * 1.3 + w.z * 0.41) * k * (0.03 + g_wind * 0.06);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = snap_pos(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
void fragment() {
	vec4 c = COLOR * tint;
	if (use_tex > 0.5) {
		c *= texture(tex, UV * uv_scale);
	}
	if (fade < 0.999) {
		if (bayer4(FRAGCOORD.xy) > fade) { discard; }
	}
	if (c.a < 0.5) { discard; }
	ALBEDO = mix(c.rgb, flash_color.rgb, flash);
	EMISSION = emission.rgb * emission.a + flash_color.rgb * flash * 0.6;
	ROUGHNESS = 1.0;
}
%s
"""

## Terreno: até 4 materiais por vértice (pesos em COLOR), escolhidos com dithering ordenado.
const TERRAIN := """
shader_type spatial;
render_mode cull_back, specular_disabled;
%s
uniform sampler2D atlas : source_color, filter_nearest, repeat_enable;
uniform float atlas_tiles = 8.0;
uniform vec4 mats = vec4(0.0, 1.0, 2.0, 3.0);
uniform float tex_scale = 0.5;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = snap_pos(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
vec3 sample_mat(float idx, vec2 uv) {
	vec2 cell = vec2(mod(idx, atlas_tiles), floor(idx / atlas_tiles));
	vec2 f = fract(uv);
	return texture(atlas, (cell + f) / atlas_tiles).rgb;
}
void fragment() {
	vec4 w = COLOR;
	vec2 uv = wpos.xz * tex_scale;
	vec2 tp = floor(uv * 32.0);
	float t = bayer4(tp) * (w.r + w.g + w.b + w.a);
	float idx = mats.x;
	float acc = w.r;
	if (t > acc) { idx = mats.y; acc += w.g; }
	if (t > acc) { idx = mats.z; acc += w.b; }
	if (t > acc) { idx = mats.w; }
	vec3 c = sample_mat(idx, uv);
	ALBEDO = c * UV2.y;
	ROUGHNESS = 1.0;
}
%s
"""

const WATER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_opaque;
%s
uniform vec4 deep : source_color = vec4(0.12, 0.16, 0.18, 1.0);
uniform vec4 shallow : source_color = vec4(0.25, 0.32, 0.3, 1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform float speed = 1.0;
uniform sampler2D refl_tex : source_color, filter_nearest;
uniform float refl_on = 0.0;
uniform float refl_flip = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.2 * speed + wpos.x * 0.6) * 0.04 + cos(TIME * 0.9 * speed + wpos.z * 0.5) * 0.04;
	POSITION = snap_pos(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
void fragment() {
	vec2 p = floor(wpos.xz * 4.0) / 4.0;
	float w = sin(p.x * 0.9 + TIME * speed) + sin(p.y * 1.1 - TIME * 0.8 * speed) + sin((p.x + p.y) * 0.5 + TIME * 0.5);
	float band = floor((w * 0.5 + 1.5) * 1.5) / 4.0;
	ALBEDO = mix(deep.rgb, shallow.rgb, clamp(band, 0.0, 1.0));
	EMISSION = glow.rgb * (0.6 + 0.4 * band);
	if (refl_on > 0.5) {
		// reflexo do corpo do jogador: imagem da câmera de reflexo, com ondulação em degraus de pixel.
		// É luz que vem do corpo, não da superfície: entra como emissão e não escurece na sombra.
		vec2 uv = SCREEN_UV;
		if (refl_flip > 0.5) { uv.y = 1.0 - uv.y; }
		uv.x += (band - 0.5) * 2.0 / g_res.x;
		vec4 r = texture(refl_tex, uv);
		float k = r.a * 0.7;
		ALBEDO *= 1.0 - k;
		EMISSION += (r.rgb * 0.85 + deep.rgb * 0.15) * k;
	}
	ROUGHNESS = 1.0;
}
%s
"""

## Corpo espelhado do jogador, desenhado só na câmera de reflexo (2.9): sem luz, escurecido e
## cortado acima da linha d'água (a parte do corpo que estaria submersa não reflete). Só as faces
## externas: a escala negativa do espelho inverte a ordem dos vértices e o Godot compensa isso.
const REFLECT := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
%s
uniform vec4 tint : source_color = vec4(0.62, 0.66, 0.7, 1.0);
uniform float clip_y = 0.0;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = snap_pos(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
void fragment() {
	if (wpos.y > clip_y) { discard; }
	if (COLOR.a < 0.5) { discard; }
	ALBEDO = COLOR.rgb * tint.rgb;
}
"""

## Casca de contorno colorido (elites, Maculados, alvo travado).
const SHELL := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
%s
uniform vec4 color : source_color = vec4(0.76, 0.19, 0.48, 1.0);
uniform float grow = 0.035;
void vertex() {
	VERTEX += NORMAL * grow;
	POSITION = snap_pos(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
void fragment() {
	ALBEDO = color.rgb;
}
"""

## Efeitos sem luz (projéteis mágicos, brasas, rastros).
const UNSHADED := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;
%s
uniform vec4 color : source_color = vec4(1.0);
uniform float pulse = 0.0;
void vertex() {
	POSITION = snap_pos(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
void fragment() {
	vec4 c = color * COLOR;
	float p = 1.0 + sin(TIME * 12.0) * pulse;
	ALBEDO = c.rgb * p;
	if (c.a < 0.5) { discard; }
}
"""

## Pós-processamento no quadro de tela: céu, neblina em 8 faixas com dithering e contornos.
const POST := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
%s
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
global uniform float g_dither;
uniform vec3 sky_top : source_color = vec3(0.23, 0.25, 0.31);
uniform vec3 sky_horizon : source_color = vec3(0.48, 0.48, 0.51);
uniform vec3 fog_color : source_color = vec3(0.54, 0.54, 0.57);
uniform float fog_density = 0.015;
uniform float fog_start = 6.0;
uniform float fog_max = 1.0;
uniform vec3 sun_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.7);
uniform float sun_visible = 1.0;
uniform float night = 0.0;
uniform float outline_on = 1.0;
uniform float outline_thick = 1.0;
uniform vec3 outline_color : source_color = vec3(0.07, 0.05, 0.07);
uniform float indoor = 0.0;
uniform float view_distance = 140.0;
uniform float lightning = 0.0;
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}
vec3 view_pos(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 col = texture(screen_tex, uv).rgb;
	vec3 vp = view_pos(uv, INV_PROJECTION_MATRIX);
	float depth = -vp.z;
	vec3 vdir = normalize((INV_VIEW_MATRIX * vec4(normalize(vp), 0.0)).xyz);
	bool is_sky = depth > view_distance * 4.0 || texture(depth_tex, uv).r >= 0.99999;
	float b = mix(0.5, bayer4(FRAGCOORD.xy), g_dither);
	if (is_sky) {
		float h = clamp(vdir.y, -0.2, 1.0);
		float g = floor(clamp(h * 1.6 + 0.15, 0.0, 1.0) * 8.0 + b) / 8.0;
		vec3 sky = mix(sky_horizon, sky_top, clamp(g, 0.0, 1.0));
		if (indoor > 0.5) { sky = sky_top; }
		float s = dot(vdir, normalize(sun_dir));
		if (indoor < 0.5) {
			if (s > 0.9985 && sun_visible > 0.0) { sky = mix(sky, sun_color, sun_visible); }
			else if (s > 0.995 && sun_visible > 0.0) { sky = mix(sky, sun_color, 0.35 * sun_visible); }
			float m = dot(vdir, normalize(-sun_dir + vec3(0.0, 0.6, 0.0)));
			if (night > 0.5 && m > 0.9988) { sky = vec3(0.86, 0.88, 0.95); }
			if (night > 0.2 && vdir.y > 0.05) {
				vec2 sp = floor(vdir.xz / (vdir.y + 0.3) * 90.0);
				if (hash(sp) > 0.994) { sky += vec3(0.6, 0.6, 0.7) * night; }
			}
		}
		col = sky + vec3(lightning);
	} else {
		if (outline_on > 0.5) {
			float t = outline_thick;
			float dl = -view_pos(uv + vec2(-px.x * t, 0.0), INV_PROJECTION_MATRIX).z;
			float dr = -view_pos(uv + vec2(px.x * t, 0.0), INV_PROJECTION_MATRIX).z;
			float du = -view_pos(uv + vec2(0.0, -px.y * t), INV_PROJECTION_MATRIX).z;
			float dd = -view_pos(uv + vec2(0.0, px.y * t), INV_PROJECTION_MATRIX).z;
			float mx = max(max(dl, dr), max(du, dd));
			if (mx - depth > 0.2 * depth && depth < view_distance * 0.8) {
				col = mix(col, outline_color, 0.85);
			}
		}
		float f = 1.0 - exp(-fog_density * max(depth - fog_start, 0.0));
		f = max(f, smoothstep(view_distance * 0.75, view_distance, depth));
		f = clamp(floor(f * 8.0 + b) / 8.0, 0.0, fog_max);
		vec3 fc = mix(fog_color, sky_horizon, clamp(vdir.y * 2.0, 0.0, 1.0) * 0.5);
		col = mix(col, fc, f) + vec3(lightning * 0.5);
	}
	ALBEDO = col;
}
"""

## Composição final 2D: mundo + arma em primeira pessoa, posterização, vinheta em 4 passos e efeitos.
const FINAL := """
shader_type canvas_item;
uniform sampler2D world_tex : filter_nearest;
uniform sampler2D vm_tex : filter_nearest;
uniform float levels = 28.0;
uniform float vignette = 0.32;
uniform float low_hp = 0.0;
uniform float macula = 0.0;
uniform float falcon = 0.0;
uniform float fury = 0.0;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.2, 0.1, 1.0);
uniform float brightness = 1.0;
uniform float gamma = 1.0;
uniform float fade = 0.0;
uniform float reduce_fx = 0.0;
uniform int palette_mode = 0;
uniform float dark = 0.0;
uniform float holy = 0.0;
global uniform vec2 g_res;
void fragment() {
	vec2 uv = UV;
	float mk = clamp((macula - 0.5) * 2.0, 0.0, 1.0) * (1.0 - reduce_fx);
	if (mk > 0.0) {
		uv.x += sin(uv.y * 38.0 + TIME * 2.3) * 0.0025 * mk;
	}
	vec4 w = texture(world_tex, uv);
	vec4 v = texture(vm_tex, uv);
	vec3 c = mix(w.rgb, v.rgb, v.a);
	if (mk > 0.0) {
		float ca = 0.003 * mk;
		vec3 wr = texture(world_tex, uv + vec2(ca, 0.0)).rgb;
		vec3 wb = texture(world_tex, uv - vec2(ca, 0.0)).rgb;
		c.r = mix(c.r, wr.r, 0.6 * (1.0 - v.a));
		c.b = mix(c.b, wb.b, 0.6 * (1.0 - v.a));
		c = mix(c, c * vec3(0.9, 0.75, 1.05), mk * 0.5);
	}
	c = pow(max(c * brightness, vec3(0.0)), vec3(1.0 / gamma));
	float gray = dot(c, vec3(0.3, 0.59, 0.11));
	if (falcon > 0.0) {
		c = mix(c, vec3(gray) * vec3(0.95, 0.97, 1.05), falcon * 0.7 * (1.0 - reduce_fx * 0.7));
	}
	if (fury > 0.0) {
		c = mix(c, c * vec3(1.25, 0.75, 0.7), fury * 0.5 * (1.0 - reduce_fx * 0.7));
	}
	if (holy > 0.0) {
		c = mix(c, c * vec3(1.15, 1.08, 0.85) + vec3(0.04, 0.03, 0.0), holy * 0.5);
	}
	if (dark > 0.0) {
		c *= 1.0 - dark;
	}
	if (palette_mode == 1) {
		c = mix(vec3(gray), c, 1.35);
		c = (c - 0.5) * 1.25 + 0.5;
	}
	c = floor(c * levels + 0.5) / levels;
	// vinheta em degraus, medida na grade de pixels do mundo (as bordas também ficam pixeladas)
	vec2 pu = (floor(uv * g_res) + 0.5) / max(g_res, vec2(1.0));
	vec2 q = (pu - 0.5) * vec2(1.0, 0.85);
	float r = length(q);
	float vg = floor(smoothstep(0.42, 0.9, r) * 4.0) / 4.0;
	c *= 1.0 - vg * vignette;
	if (low_hp > 0.0) {
		float e = floor(smoothstep(0.3, 0.75, r) * 4.0) / 4.0;
		c = mix(c, vec3(0.45, 0.02, 0.03), e * low_hp * 0.8);
		c = mix(c, vec3(gray), low_hp * 0.35);
	}
	c = mix(c, flash_color.rgb, flash);
	c = mix(c, vec3(0.0), fade);
	COLOR = vec4(c, 1.0);
}
"""

static var _cache: Dictionary = {}


static func shader(name: String) -> Shader:
	if _cache.has(name):
		return _cache[name]
	var code := ""
	match name:
		"world":
			code = WORLD % [COMMON, LIGHT3]
		"world_unlit":
			code = (WORLD % [COMMON, ""]).replace("render_mode cull_back, specular_disabled;", "render_mode cull_back, unshaded;")
		"world_double":
			code = (WORLD % [COMMON, LIGHT3]).replace("cull_back", "cull_disabled")
		"terrain":
			code = TERRAIN % [COMMON, LIGHT3]
		"water":
			code = WATER % [COMMON, LIGHT3]
		"shell":
			code = SHELL % COMMON
		"reflect":
			code = REFLECT % COMMON
		"unshaded":
			code = UNSHADED % COMMON
		"post":
			code = POST % COMMON
		"final":
			code = FINAL
	var s := Shader.new()
	s.code = code
	_cache[name] = s
	return s


static var _mat_cache: Dictionary = {}


## Material de mundo compartilhado por chave (cor, textura, vento).
static func world_mat(tint: Color = Color.WHITE, tex: Texture2D = null, wind: float = 0.0, uv_scale: Vector2 = Vector2.ONE, double_sided: bool = false) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s" % [tint.to_html(), str(tex.get_instance_id()) if tex else "-", wind, uv_scale, double_sided]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader("world_double" if double_sided else "world")
	m.set_shader_parameter("tint", tint)
	if tex:
		m.set_shader_parameter("tex", tex)
		m.set_shader_parameter("use_tex", 1.0)
		m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("wind_amount", wind)
	_mat_cache[key] = m
	return m


## Material único (para clarão de dano e transparência por pontilhado de um ator).
static func actor_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("world")
	return m


static func glow_mat(c: Color, pulse: float = 0.0) -> ShaderMaterial:
	var key := "glow|%s|%s" % [c.to_html(), pulse]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = shader("unshaded")
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("pulse", pulse)
	_mat_cache[key] = m
	return m


static func shell_mat(c: Color, grow: float = 0.035) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("shell")
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("grow", grow)
	return m
