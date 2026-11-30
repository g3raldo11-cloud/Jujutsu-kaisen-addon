// Efeitos de tela (seção 2.7) aplicados sobre o mundo e o viewmodel:
// vinheta (0,25; 0,45 vermelha com vida < 25%), granulação de filme (0,08),
// aberração cromática em pulsos, dessaturação de vida baixa (30%),
// Fúria de Sangue (tudo dessatura menos o vermelho, vinheta vermelha pulsando),
// flash branco do aparar, bordas vermelhas do Último Fôlego, câmera de morte.
//
// Estilo retrô (PS1): imagem em baixa resolução com pixels grandes (retro_lines
// linhas), cores reduzidas a 5 bits por canal com pontilhado ordenado (Bayer 4×4)
// e linhas de TV de tubo opcionais.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D screen_px : hint_screen_texture, filter_nearest;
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
uniform float retro_lines = 0.0;     // 0 = desligado; 240 = estilo PS1
uniform float color_levels = 31.0;   // 5 bits por canal
uniform float dither = 1.0;
uniform float scanlines = 0.0;

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	// Matriz de Bayer 4×4 normalizada (0..15)/16
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 cell = floor(uv * res);
	float px = 1.0;
	bool retro = retro_lines > 1.0;
	if (retro) {
		px = max(res.y / retro_lines, 1.0);
		cell = floor(uv * res / px);
		uv = (cell + 0.5) * px / res;
	}
	vec3 col;
	if (aberration > 0.001) {
		vec2 dir = (uv - 0.5) * aberration * 0.025;
		col.r = textureLod(screen_tex, uv + dir, blur).r;
		col.g = textureLod(screen_tex, uv, blur).g;
		col.b = textureLod(screen_tex, uv - dir, blur).b;
	} else if (retro && blur < 0.01) {
		col = texture(screen_px, uv).rgb;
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
	float n = rand(cell * 0.73 + vec2(time_seed, time_seed * 1.7));
	col += (n - 0.5) * grain * 0.33;
	col = mix(col, flash_color, clamp(flash, 0.0, 1.0));
	col *= 1.0 - clamp(darken, 0.0, 1.0);
	if (retro) {
		// Cores de 15 bits com pontilhado ordenado, como nos consoles dos anos 90.
		float b = (bayer4(cell) - 0.5) * dither;
		col = floor(clamp(col, 0.0, 1.0) * color_levels + 0.5 + b) / color_levels;
		// Linhas de TV de tubo: escurece a parte de baixo de cada linha de pixels.
		float row = fract(SCREEN_UV.y * res.y / px);
		col *= 1.0 - scanlines * step(0.66, row);
	}
	COLOR = vec4(col, 1.0);
}
