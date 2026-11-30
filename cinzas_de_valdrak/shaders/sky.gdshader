// Céu estilizado: gradiente em faixas, disco do sol/lua com borda dura e
// nuvens em manchas sólidas. As cores mudam com o ciclo de dia e noite (3.9).
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.30, 0.32, 0.36);
uniform vec3 horizon_color : source_color = vec3(0.55, 0.55, 0.58);
uniform vec3 ground_color : source_color = vec3(0.16, 0.16, 0.18);
uniform vec3 sun_dir = vec3(0.3, 0.6, -0.5);     // direção PARA o sol
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.75);
uniform float sun_size = 0.012;
uniform float sun_visible = 0.4;                  // nublado: o disco aparece fraco
uniform vec3 moon_dir = vec3(-0.3, 0.5, 0.5);
uniform vec3 moon_color : source_color = vec3(0.75, 0.82, 0.95);
uniform float moon_size = 0.016;
uniform float moon_visible = 0.0;
uniform vec3 cloud_color : source_color = vec3(0.42, 0.42, 0.46);
uniform vec3 cloud_shadow : source_color = vec3(0.30, 0.30, 0.34);
uniform float cloud_cover = 0.62;
uniform vec2 cloud_offset = vec2(0.0);
uniform float bands = 6.0;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise2(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

global uniform float retro_snap;

void sky() {
	vec3 d = normalize(EYEDIR);
	if (retro_snap > 0.0) {
		// Direção presa a uma grade: nuvens e faixas em blocos, como um céu pintado em pixels.
		d = normalize(floor(d * 96.0) / 96.0 + 0.0001);
	}
	float y = d.y;
	vec3 col;
	if (y >= 0.0) {
		float t = pow(clamp(y, 0.0, 1.0), 0.55);
		float tb = floor(t * bands) / bands;
		col = mix(horizon_color, zenith_color, mix(t, tb, retro_snap > 0.0 ? 1.0 : 0.75));
	} else {
		col = mix(horizon_color, ground_color, clamp(-y * 5.0, 0.0, 1.0));
	}
	// Sol e lua: discos de borda dura e um halo em faixa.
	float sd = dot(d, normalize(sun_dir));
	col += sun_color * sun_visible * smoothstep(1.0 - sun_size, 1.0 - sun_size + 0.0015, sd);
	col += sun_color * sun_visible * 0.18 * step(1.0 - sun_size * 6.0, sd);
	float md = dot(d, normalize(moon_dir));
	col += moon_color * moon_visible * smoothstep(1.0 - moon_size, 1.0 - moon_size + 0.0015, md);
	col += moon_color * moon_visible * 0.08 * step(1.0 - moon_size * 7.0, md);
	// Nuvens em manchas sólidas, com sombra na parte de baixo.
	if (y > 0.0) {
		vec2 cuv = d.xz / (y + 0.18) * 0.55 + cloud_offset;
		float c = fbm(cuv);
		float thr = 1.0 - cloud_cover;
		float cm = smoothstep(thr, thr + 0.02, c) * smoothstep(0.0, 0.12, y);
		float cs = smoothstep(thr + 0.12, thr + 0.14, c);
		vec3 cc = mix(cloud_shadow, cloud_color, cs);
		col = mix(col, cc, cm * 0.92);
	}
	COLOR = col;
}
