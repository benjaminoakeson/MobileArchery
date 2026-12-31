shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// A small flame on a quad that always turns to the camera. No textures.

uniform vec3 inner_color : source_color = vec3(1.0, 0.86, 0.45);
uniform vec3 outer_color : source_color = vec3(1.0, 0.36, 0.08);
uniform float brightness : hint_range(0.0, 4.0, 0.05) = 1.5;
/** How much of what is behind it a flame hides. At 0 it only adds light, which can't be seen against a bright
 * sky. */
uniform float cover : hint_range(0.0, 1.0, 0.05) = 0.0;
/** How fast it flickers. */
uniform float speed : hint_range(0.0, 5.0, 0.05) = 1.0;

varying float phase;

void vertex() {
	// Turns around its upright axis only.
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - middle));
	vec3 world = middle + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	// So that no two flames move alike.
	phase = dot(middle, vec3(1.7, 0.0, 2.3));
}

void fragment() {
	float up = 1.0 - UV.y;
	float time = TIME * speed + phase;
	float sway = (sin(time * 7.0 + up * 5.0) * 0.06 + sin(time * 12.7 + up * 9.0) * 0.04) * up;
	float from_middle = abs(UV.x - 0.5 + sway) * 2.0;
	float tall = 0.86 + 0.09 * sin(time * 9.0) + 0.05 * sin(time * 15.3);
	float rise = up / tall;
	// Widest near the bottom, and pointed at the top.
	float width = 1.35 * sqrt(max(rise, 0.0)) * pow(max(1.0 - rise, 0.0), 0.8);
	float body = smoothstep(width, width * 0.35, from_middle) * step(0.02, width);
	float heart = smoothstep(width * 0.75, 0.0, from_middle) * (1.0 - rise);
	// The colors are multiplied with how solid the flame is here, and ALPHA only hides what is behind.
	ALBEDO = mix(outer_color, inner_color, heart) * brightness * body * body;
	ALPHA = body * cover;
}
