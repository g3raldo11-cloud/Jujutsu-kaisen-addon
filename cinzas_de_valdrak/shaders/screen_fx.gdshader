// Efeitos de tela (seção 2.7) aplicados sobre o mundo e o viewmodel:
// vinheta (0,25; 0,45 vermelha com vida < 25%), granulação de filme (0,08),
// aberração cromática em pulsos, dessaturação de vida baixa (30%),
// Fúria de Sangue (tudo dessatura menos o vermelho, vinheta vermelha pulsando),
// flash branco do aparar, bordas vermelhas do Último Fôlego, câmera de morte.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.25;
uniform vec3 vignette_color : source_color = vec3(0.0);
uniform float grain = 0.08;
uniform float desaturate = 0.0;
uniform float aberration = 0.0;
uniform float fury = 0.0;
uniform float pulse = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float red_edges = 0.0;
uniform float darken = 0.0;
uniform float blur = 0.0;
uniform float time_seed = 0.0;

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;
	if (aberration > 0.001) {
		vec2 dir = (uv - 0.5) * aberration * 0.025;
		col.r = textureLod(screen_tex, uv + dir, blur).r;
		col.g = textureLod(screen_tex, uv, blur).g;
		col.b = textureLod(screen_tex, uv - dir, blur).b;
	} else {
		col = textureLod(screen_tex, uv, blur).rgb;
	}
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum), clamp(desaturate, 0.0, 1.0));
	if (fury > 0.0) {
		float redness = clamp((col.r - max(col.g, col.b)) * 4.0, 0.0, 1.0);
		vec3 blood_gray = vec3(lum) * vec3(1.08, 0.86, 0.86);
		col = mix(col, mix(blood_gray, col * vec3(1.15, 0.9, 0.9), redness), fury);
	}
	float d = distance(uv, vec2(0.5)) * 1.4142;
	float v = smoothstep(0.35, 1.05, d) * vignette;
	col = mix(col, vignette_color, clamp(v, 0.0, 1.0));
	float edge_pulse = smoothstep(0.55, 1.0, d) * (fury * (0.35 + 0.35 * pulse) + red_edges * 0.8);
	col = mix(col, vec3(0.55, 0.04, 0.04), clamp(edge_pulse, 0.0, 0.85));
	float n = rand(uv * vec2(1920.0, 1080.0) * 0.5 + vec2(time_seed, time_seed * 1.7));
	col += (n - 0.5) * grain * 0.33;
	col = mix(col, flash_color, clamp(flash, 0.0, 1.0));
	col *= 1.0 - clamp(darken, 0.0, 1.0);
	COLOR = vec4(col, 1.0);
}
