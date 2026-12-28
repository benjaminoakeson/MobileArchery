shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
// A sheet of falling water, see models/source/waterfall.py. UV is meters to the side and the time the
// water has been falling. Vertex color R is how solid the water is, G how white, and B how far it covers
// the river before the edge. It hides the river completely before that ends, so its end never shows.

/** The same as for the river: foam in blue. */
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

group_uniforms look;
uniform vec3 water_color : source_color = vec3(0.22, 0.56, 0.62);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);
/** At the top, to match the river it comes from. */
uniform vec3 river_color : source_color = vec3(0.235, 0.46, 0.49);
uniform float opacity : hint_range(0.0, 1.0, 0.01) = 0.72;
/** Lights it a little by itself, since falling water is bright from every side. */
uniform float glow : hint_range(0.0, 1.0, 0.01) = 0.18;

group_uniforms flow;
/** At 1 the pattern falls as fast as real water. */
uniform float fall_speed : hint_range(0.0, 3.0, 0.01) = 0.75;
/** Size of the pattern: meters to the side, and length along the fall. */
uniform vec2 pattern_size = vec2(3.4, 11.0);

// The same as in waterfall.py.
const float STRETCH = 7.0;

void fragment() {
	vec2 place = UV / pattern_size;
	float moved = TIME * fall_speed * STRETCH / pattern_size.y;
	float wide = texture(detail, place - vec2(0.0, moved)).b;
	float fine = texture(detail, place * vec2(2.3, 1.6) + vec2(0.31, -moved * 1.9)).b;
	float pattern = wide * 0.6 + fine * 0.55;

	float white = smoothstep(0.75 - COLOR.g * 0.75, 1.05 - COLOR.g * 0.6, pattern);
	// The sides fray instead of ending in a line.
	float body = smoothstep(0.0, 0.55, COLOR.r + (pattern - 0.45) * 0.8 * (1.0 - COLOR.r)) * step(0.01, COLOR.r);
	// 1 on the river, fading out over the first meters of the fall.
	float top = smoothstep(7.0, 0.0, UV.y);
	ALBEDO = mix(mix(water_color, river_color, top), foam_color, white);
	EMISSION = ALBEDO * glow * (1.0 - top);
	// Streaks show first, then the water between them.
	float cover = smoothstep(0.0, 1.0, COLOR.b * 1.5 - 0.5 + white * 0.5 * COLOR.b);
	ALPHA = body * mix(mix(opacity, 1.0, white), 1.0, top) * cover;
	// Seen from upstream, the back of the fall would be drawn over the water in front of it.
	if (!FRONT_FACING) {
		ALPHA *= smoothstep(3.0, 7.0, UV.y);
	}
	// Reflects the sky like the river does.
	ROUGHNESS = mix(0.6, 0.12, top * (1.0 - white));
	SPECULAR = 0.3;
}
