shader_type spatial;
render_mode specular_schlick_ggx, shadows_disabled;
// Rivers and ponds from a WaterBaker. Doesn't read the screen or its depth, which is slow on phones: the
// depth is stored in the mesh instead.
// UV is the place in the river in meters: to the side of its course, and along it.
// Vertex color R is the depth, 0.5 at the shore. G is how white the water is, such as below a waterfall.

/** Ripples in red and green, foam in blue. */
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

group_uniforms look;
uniform vec3 shallow_color : source_color = vec3(0.24, 0.62, 0.60);
uniform vec3 deep_color : source_color = vec3(0.05, 0.36, 0.44);
/** Water this deep hides the ground as much as it can, in meters. */
uniform float full_depth : hint_range(0.1, 2.0, 0.05) = 1.1;
uniform float shallow_opacity : hint_range(0.0, 1.0, 0.01) = 0.38;
uniform float deep_opacity : hint_range(0.0, 1.0, 0.01) = 0.90;
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.10;
uniform float ripple_strength : hint_range(0.0, 1.0, 0.01) = 0.22;

group_uniforms flow;
/** Meters per second. */
uniform float flow_speed : hint_range(0.0, 8.0, 0.05) = 1.3;
/** Meters per repeat of the texture, to the side and along the flow. */
uniform vec2 pattern_size = vec2(5.0, 9.0);

group_uniforms foam;
uniform vec3 foam_color : source_color = vec3(0.93, 0.98, 1.0);
/** Foam at the shore reaches this deep, in meters. */
uniform float shore_foam : hint_range(0.0, 1.0, 0.01) = 0.18;
/** Streaks on open water. */
uniform float open_foam : hint_range(0.0, 1.0, 0.01) = 0.24;

// The same as in WaterBaker.
const float DEPTH_RANGE = 2.0;

void fragment() {
	float depth = (COLOR.r * 2.0 - 1.0) * DEPTH_RANGE;
	vec2 place = UV / pattern_size;
	float moved = TIME * flow_speed / pattern_size.y;
	// Two layers at different speeds never look like one picture sliding by.
	vec3 near_layer = texture(detail, place - vec2(0.0, moved)).rgb;
	vec3 far_layer = texture(detail, place.yx * vec2(1.9, 1.3) + vec2(-moved * 1.2, 0.37)).rgb;

	vec2 slope = (near_layer.rg + far_layer.rg - 1.0) * ripple_strength;
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);

	float pattern = near_layer.b * 0.62 + far_layer.b * 0.38;
	float shore = 1.0 - smoothstep(0.0, shore_foam, depth);
	// Foam grows out of the bright lines of the pattern as the amount rises.
	float amount = clamp(shore * 0.85 + COLOR.g * 0.95 + open_foam, 0.0, 1.0);
	float foam = smoothstep(1.0 - amount, 1.25 - amount * 0.8, pattern + amount * 0.18);
	foam = max(foam, COLOR.g * COLOR.g * 0.55);

	float fill = smoothstep(0.0, full_depth, depth);
	ALBEDO = mix(mix(shallow_color, deep_color, fill), foam_color, foam);
	ALPHA = max(mix(shallow_opacity, deep_opacity, fill), foam * 0.92) * smoothstep(0.0, 0.05, depth);
	ROUGHNESS = mix(roughness, 0.9, foam);
	// Less than real water, so that the sky doesn't wash out its color.
	SPECULAR = 0.3;
}
