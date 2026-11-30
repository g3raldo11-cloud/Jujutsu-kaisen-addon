// Água estilizada do riacho: cor escura, faixas claras de ondulação em tons sólidos
// e brilho branco-azulado (#CFE3F0) duro, como manda o 2.2.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, shadows_disabled;

uniform vec3 deep_color : source_color = vec3(0.10, 0.14, 0.15);
uniform vec3 band_color : source_color = vec3(0.20, 0.27, 0.27);
uniform vec3 foam_color : source_color = vec3(0.62, 0.70, 0.72);
uniform vec3 spec_color : source_color = vec3(0.812, 0.890, 0.941);
uniform float flow_speed = 0.35;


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
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = retro_position(PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)), VIEWPORT_SIZE);
}

void fragment() {
	vec2 p = v_world.xz * 0.45 + vec2(TIME * flow_speed, TIME * 0.05);
	float n = noise2(p) * 0.6 + noise2(p * 2.7 - vec2(TIME * 0.2, 0.0)) * 0.4;
	vec3 col = deep_color;
	if (n > 0.58) {
		col = band_color;
	}
	if (n > 0.78) {
		col = foam_color;
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = 0.9;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float b = ndl > 0.45 ? 1.0 : (ndl > 0.0 ? 0.65 : 0.35);
	DIFFUSE_LIGHT += b * LIGHT_COLOR / PI * (LIGHT_IS_DIRECTIONAL ? 1.0 : smoothstep(0.02, 0.05, ATTENUATION));
	vec3 h = normalize(LIGHT + VIEW);
	float sp = step(0.985, max(dot(NORMAL, h), 0.0));
	SPECULAR_LIGHT += spec_color * sp * LIGHT_COLOR / PI * 0.8;
}
