// Contorno por casco invertido (inverted hull, seção 2.3) para personagens,
// inimigos e armas. Usado como next_pass do material de cel shading.
// A espessura é em pixels a 1080p e escala com a resolução.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.0706, 0.0549, 0.0706, 1.0); // #120E12
uniform float thickness = 2.0;
uniform bool use_custom_normal = true;

instance uniform vec4 outline_tint : source_color, instance_index(8) = vec4(0.0);  // rgb = cor, a = mistura (alerta, elite)
instance uniform float outline_scale : instance_index(9) = 1.0;                     // acessibilidade: contornos grossos
instance uniform float dissolve : instance_index(2) = 0.0;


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

varying vec3 v_world;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 n = NORMAL;
	if (use_custom_normal && dot(CUSTOM0.xyz, CUSTOM0.xyz) > 0.01) {
		n = normalize(CUSTOM0.xyz);
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 nv = normalize(MODELVIEW_NORMAL_MATRIX * n);
	vec2 dir = (PROJECTION_MATRIX * vec4(nv, 0.0)).xy;
	float len = length(dir);
	dir = len > 0.00001 ? dir / len : vec2(0.0);
	float px = max(thickness * outline_scale, retro_px) * (VIEWPORT_SIZE.y / 1080.0);
	clip.xy += dir * (px * 2.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = retro_position(clip, VIEWPORT_SIZE);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (dissolve > 0.0) {
		float dn = vnoise(v_world * 3.5) * 0.7 + vnoise(v_world * 9.0) * 0.3;
		if (dn < dissolve) {
			discard;
		}
	}
	ALBEDO = mix(outline_color.rgb, outline_tint.rgb, outline_tint.a);
}
