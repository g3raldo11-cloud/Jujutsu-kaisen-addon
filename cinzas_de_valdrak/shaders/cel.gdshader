// Cinzas de Valdrak — shader de cel shading (seção 2.2).
// Rampa de 3 faixas (luz / meia-sombra / sombra) com bordas quase duras,
// brilho especular em mancha dura, luz de borda (rim) contra a luz,
// emissão por vértice, dissolver, flash de dano, congelado e queimando.
//
// Convenções de malha (geradas por MeshKit):
//   COLOR.rgb  = cor base (albedo) da parte
//   COLOR.a    = emissão (0..1) — olhos, brasas, runas
//   CUSTOM0.xyz= normal suavizada (usada pelo contorno)
//   CUSTOM0.w  = tamanho do brilho especular (0 = sem brilho; metais ~0.5)
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform bool use_instance_custom = false;   // MultiMesh: INSTANCE_CUSTOM.rgb tinge a cor
uniform float light_threshold = 0.45;       // N·L acima disso: faixa de luz
uniform float band_smooth = 0.02;           // suavização máxima entre faixas
uniform vec3 half_tint : source_color = vec3(0.90, 0.94, 1.04);   // meia-sombra: azul-acinzentado
uniform vec3 shadow_tint : source_color = vec3(0.86, 0.74, 1.00); // sombra: roxo-escuro
uniform float half_level = 0.65;
uniform float shadow_level = 0.35;
uniform float rim_intensity = 0.35;         // 0,35 personagens / 0,2 cenário
uniform float rim_width = 0.30;
uniform vec3 spec_color : source_color = vec3(0.949, 0.902, 0.788); // #F2E6C9
uniform float spec_size = 0.0;              // tamanho padrão (0..1) quando a malha não informa
uniform float emission_strength = 2.4;
uniform float paint_noise = 0.0;            // variação "pintada" em até 3 tons
uniform float paint_scale = 0.45;
uniform float wind_strength = 0.0;          // balanço de vegetação (MultiMesh de grama/folhas)
// Estilo retrô: "textura" de baixa resolução (texels por metro, no espaço do objeto)
uniform float retro_texel = 8.0;
uniform float retro_texture = 1.0;          // força da variação por texel
uniform float retro_fade = 1.0;             // 1 = some com a distância (evita cintilar)

// Índices fixos: o contorno (next_pass) usa 2, 8 e 9 no mesmo objeto.
instance uniform vec4 tint : source_color, instance_index(0) = vec4(1.0);
instance uniform float flash : instance_index(1) = 0.0;          // flash branco de dano (0,08 s)
instance uniform float dissolve : instance_index(2) = 0.0;       // 0..1
instance uniform vec4 dissolve_edge : source_color, instance_index(3) = vec4(0.761, 0.188, 0.478, 1.0); // #C2307A
instance uniform float frozen : instance_index(4) = 0.0;
instance uniform float burning : instance_index(5) = 0.0;
instance uniform float glow_boost : instance_index(6) = 0.0;     // pulso extra de emissão (veias da Fúria, lanternas)
instance uniform vec4 emissive_tint : source_color, instance_index(7) = vec4(1.0);


// Estilo retrô (PS1): vértices "tremidos", presos a uma grade de baixa resolução,
// faces chapadas (uma normal por triângulo) e textura em pixels grandes.
global uniform float retro_snap;
global uniform float retro_px;

vec4 retro_position(vec4 clip, vec2 viewport) {
	if (retro_snap > 0.0) {
		vec2 grid = vec2(retro_snap * viewport.x / max(viewport.y, 1.0), retro_snap) * 0.5;
		clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	}
	return clip;
}

varying float v_spec;
varying float v_emit;
varying vec3 v_world;
varying float v_height;
varying vec3 v_inst;
varying vec3 v_obj;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1, 0, 0));
	float n010 = hash13(i + vec3(0, 1, 0));
	float n110 = hash13(i + vec3(1, 1, 0));
	float n001 = hash13(i + vec3(0, 0, 1));
	float n101 = hash13(i + vec3(1, 0, 1));
	float n011 = hash13(i + vec3(0, 1, 1));
	float n111 = hash13(i + vec3(1, 1, 1));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void vertex() {
	v_spec = max(CUSTOM0.w, spec_size);
	v_emit = use_vertex_color ? COLOR.a : 0.0;
	v_inst = use_instance_custom ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	if (wind_strength > 0.0) {
		// Vértices mais altos balançam mais (a base fica presa ao chão).
		vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float sway = sin(TIME * 1.7 + wpos.x * 0.35 + wpos.z * 0.21) * 0.6 + sin(TIME * 3.1 + wpos.z * 0.7) * 0.25;
		VERTEX.x += sway * wind_strength * max(VERTEX.y, 0.0);
		VERTEX.z += sway * 0.5 * wind_strength * max(VERTEX.y, 0.0);
	}
	v_obj = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_height = v_world.y - NODE_POSITION_WORLD.y;
	POSITION = retro_position(PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)), VIEWPORT_SIZE);
}

void fragment() {
	vec3 col = base_color.rgb * tint.rgb * v_inst;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	if (paint_noise > 0.0) {
		// Textura "pintada": ruído em espaço de mundo quantizado em 3 tons (2.2: até 4 tons por material).
		float n = vnoise(v_world * paint_scale) * 0.65 + vnoise(v_world * paint_scale * 3.1) * 0.35;
		n = floor(n * 3.0) / 2.0;
		col *= 1.0 + (n - 0.5) * paint_noise;
	}
	if (retro_snap > 0.0) {
		// Faces chapadas: a normal de cada triângulo sai das derivadas da posição.
		vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		if (dot(fn, NORMAL) < 0.0) {
			fn = -fn;
		}
		NORMAL = fn;
		// Textura de baixa resolução: cada texel ganha um tom, com manchas maiores
		// por cima (projeção no plano dominante da face, no espaço do objeto).
		vec3 on = abs(cross(dFdx(v_obj), dFdy(v_obj)));
		vec2 tuv = (on.y >= on.x && on.y >= on.z) ? v_obj.xz : ((on.x >= on.z) ? v_obj.zy : v_obj.xy);
		vec2 cell = floor(tuv * retro_texel);
		float t1 = hash13(vec3(cell, 17.0));
		float t2 = hash13(vec3(floor(cell / 3.0), 5.0));
		float fade = mix(1.0, 1.0 - smoothstep(16.0, 38.0, length(VERTEX)), retro_fade);
		col *= 1.0 + ((t1 - 0.5) * 0.16 + (t2 - 0.5) * 0.12) * retro_texture * fade;
	}
	vec3 emis = vec3(0.0);
	if (dissolve > 0.0) {
		float dn = vnoise(v_world * 3.5) * 0.7 + vnoise(v_world * 9.0) * 0.3;
		if (dn < dissolve) {
			discard;
		}
		float edge = 1.0 - smoothstep(dissolve, dissolve + 0.05, dn);
		emis += dissolve_edge.rgb * edge * 3.0;
	}
	if (frozen > 0.0) {
		col = mix(col, vec3(0.86, 0.92, 0.95), frozen * 0.65);
		float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		emis += vec3(0.85, 0.95, 1.0) * step(0.62, fres) * frozen * 0.9;
	}
	if (burning > 0.0) {
		float base_mask = 1.0 - smoothstep(0.0, 0.9, v_height);
		float flick = 0.65 + 0.35 * sin(TIME * 13.0 + v_world.x * 3.0);
		emis += vec3(1.0, 0.42, 0.08) * burning * base_mask * flick * 1.6;
	}
	emis += col * v_emit * emission_strength * emissive_tint.rgb * (1.0 + glow_boost);
	col = mix(col, vec3(1.0), clamp(flash, 0.0, 1.0));
	emis += vec3(1.0) * flash * 0.7;
	ALBEDO = col;
	EMISSION = emis;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

vec3 ramp(float x) {
	float s = band_smooth * 0.5;
	float b1 = smoothstep(-s, s, x);
	float b2 = smoothstep(light_threshold - s, light_threshold + s, x);
	vec3 c_shadow = shadow_level * shadow_tint;
	vec3 c_half = half_level * half_tint;
	return mix(mix(c_shadow, c_half, b1), vec3(1.0), b2);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float atten = 1.0;
	if (LIGHT_IS_DIRECTIONAL) {
		// Sombra projetada vira a faixa de sombra, sem gradiente.
		float sh = smoothstep(0.42, 0.58, ATTENUATION);
		ndl = min(ndl, mix(-0.2, 1.0, sh));
	} else {
		// Luz pontual em anéis: alcance externo e núcleo mais forte.
		atten = smoothstep(0.024, 0.03, ATTENUATION) * 0.55 + smoothstep(0.24, 0.255, ATTENUATION) * 0.45;
	}
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += ramp(ndl) * lc * atten;

	if (v_spec > 0.001) {
		vec3 h = normalize(LIGHT + VIEW);
		float nh = max(dot(NORMAL, h), 0.0);
		float thr = 1.0 - v_spec * 0.11;
		float sp = smoothstep(thr - 0.004, thr + 0.004, nh) * step(0.0, ndl);
		SPECULAR_LIGHT += spec_color * sp * lc * atten * (retro_snap > 0.0 ? 0.8 : 1.4);
	}

	// Luz de borda: faixa fina na silhueta, mais forte quando a luz vem de trás.
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width - 0.012, 1.0 - rim_width + 0.012, fres);
	float back = clamp(dot(LIGHT, -VIEW) * 0.5 + 0.5, 0.0, 1.0);
	// (no retrô não há luz de borda: com faces chapadas ela acenderia faces inteiras)
	SPECULAR_LIGHT += rim * rim_intensity * mix(0.3, 1.0, back) * lc * atten * (retro_snap > 0.0 ? 0.0 : 1.0);
}
