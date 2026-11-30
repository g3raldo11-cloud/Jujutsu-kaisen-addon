// Contornos do cenário por pós-processamento (seção 2.3): detecção de bordas por
// profundidade e normais. Desenhado num quad de tela cheia preso à câmera.
// 1,5 px a 1080p; some gradualmente entre 60 m e 120 m.
// Durante a Fúria de Sangue a cor dos contornos fica vermelha (6.7.5).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec4 edge_color : source_color = vec4(0.0706, 0.0549, 0.0706, 1.0);
uniform float thickness = 1.5;
uniform float fade_start = 60.0;
uniform float fade_end = 120.0;
uniform float depth_threshold = 0.035;
uniform float normal_threshold = 0.45;
uniform float strength = 1.0;
global uniform float retro_px;
global uniform float retro_snap;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 view_normal(vec2 uv) {
	return texture(normal_tex, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	// No retrô o traço tem a largura de um "pixel grande" e só vale de perto:
	// de longe, galhos finos virariam tracinhos soltos e a névoa já separa os planos.
	bool retro = retro_snap > 0.0;
	vec2 px = vec2(max(thickness, retro_px) * (VIEWPORT_SIZE.y / 1080.0)) / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float d0 = lin_depth(uv, INV_PROJECTION_MATRIX);
	float dl = lin_depth(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = lin_depth(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float du = lin_depth(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float dd = lin_depth(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	// Segunda derivada: planos inclinados (chão) não geram borda falsa.
	float depth_edge = max(abs(dl + dr - 2.0 * d0), abs(du + dd - 2.0 * d0)) / max(d0, 0.001);
	// A borda é marcada do lado mais próximo (silhueta por cima do fundo).
	float nearest = min(min(dl, dr), min(du, dd));
	float on_front = step(d0, nearest + 0.05 * d0);
	vec3 n0 = view_normal(uv);
	vec3 nl = view_normal(uv - vec2(px.x, 0.0));
	vec3 nr = view_normal(uv + vec2(px.x, 0.0));
	vec3 nu = view_normal(uv - vec2(0.0, px.y));
	vec3 nd = view_normal(uv + vec2(0.0, px.y));
	float normal_edge = max(max(1.0 - dot(n0, nl), 1.0 - dot(n0, nr)), max(1.0 - dot(n0, nu), 1.0 - dot(n0, nd)));
	// No retrô as faces são chapadas: só a silhueta (profundidade) vira contorno.
	float normal_term = retro ? 0.0 : step(normal_threshold, normal_edge);
	float e = max(step(depth_threshold, depth_edge) * on_front, normal_term);
	float fade = 1.0 - smoothstep(retro ? 10.0 : fade_start, retro ? 26.0 : fade_end, d0);
	ALBEDO = edge_color.rgb;
	ALPHA = clamp(e * fade * strength * edge_color.a, 0.0, 1.0);
}
