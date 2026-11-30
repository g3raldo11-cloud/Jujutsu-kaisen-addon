// Rastro de arma (2.12): faixa branco-acinzentada de 0,15 s que some com a idade.
// A cor e o alfa vêm do vértice (COLOR), montados pelo script do rastro.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec4 trail_color : source_color = vec4(0.86, 0.86, 0.84, 0.85);

void fragment() {
	float edge = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALBEDO = trail_color.rgb * COLOR.rgb;
	ALPHA = trail_color.a * COLOR.a * mix(0.55, 1.0, edge);
}
