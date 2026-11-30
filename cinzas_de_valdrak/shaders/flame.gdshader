// Chama estilizada em 3 tons (amarelo, laranja, vermelho) com bordas duras (2.12).
// Aplicada em um quad que sempre gira para a câmera no eixo Y.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

uniform vec3 color_core : source_color = vec3(0.949, 0.710, 0.267);  // #F2B544
uniform vec3 color_mid : source_color = vec3(0.878, 0.478, 0.180);   // #E07A2E
uniform vec3 color_outer : source_color = vec3(0.557, 0.106, 0.106); // #8E1B1B
uniform float speed = 1.0;
uniform float intensity = 2.2;
uniform float seed = 0.0;


// Estilo retrô (PS1): vértices "tremidos", presos a uma grade de baixa resolução.
global uniform float retro_snap;
global uniform float retro_px;

vec4 retro_position(vec4 clip, vec2 viewport) {
	if (retro_snap > 0.0) {
		vec2 grid = vec2(retro_snap * viewport.x / max(viewport.y, 1.0), retro_snap) * 0.5;
		clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	}
	return clip;
}

instance uniform float flame_scale : instance_index(10) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// Billboard no eixo Y.
	vec3 cam_right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 world_center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 local = VERTEX * flame_scale;
	vec3 wpos = world_center + cam_right * local.x * length(MODEL_MATRIX[0].xyz) + up * local.y * length(MODEL_MATRIX[1].xyz);
	POSITION = retro_position(PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0), VIEWPORT_SIZE);
}

void fragment() {
	vec2 uv = UV;
	uv.y = 1.0 - uv.y;  // 0 = base, 1 = topo
	float t = TIME * speed + seed * 13.1;
	float n = noise2(vec2(uv.x * 4.0, uv.y * 3.0 - t * 2.6)) * 0.6 + noise2(vec2(uv.x * 9.0, uv.y * 6.0 - t * 4.1)) * 0.4;
	// Forma de gota: larga embaixo, pontuda em cima.
	float width = mix(0.42, 0.02, pow(uv.y, 0.8));
	float x = abs(uv.x - 0.5 + (n - 0.5) * 0.18 * uv.y);
	float shape = width - x + (n - 0.5) * 0.22 * uv.y - smoothstep(0.75, 1.0, uv.y) * 0.1;
	if (shape < 0.0 || uv.y < 0.02) {
		discard;
	}
	float s = shape / max(width, 0.001);
	vec3 col = color_outer;
	if (s > 0.35) {
		col = color_mid;
	}
	if (s > 0.68 && uv.y < 0.7) {
		col = color_core;
	}
	ALBEDO = col * intensity;
}
