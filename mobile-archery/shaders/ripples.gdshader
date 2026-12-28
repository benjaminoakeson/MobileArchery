shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Rings that spread over water after something fell in. For a flat square with UVs from 0 to 1.

/** 0 when it falls in, 1 when the last ring is gone. */
instance uniform float age : hint_range(0.0, 1.0, 0.01) = 0.3;
uniform vec3 color : source_color = vec3(0.95, 0.99, 1.0);
uniform float opacity : hint_range(0.0, 1.0, 0.01) = 0.75;
/** Width of a ring compared to the square. */
uniform float ring_width : hint_range(0.005, 0.2, 0.005) = 0.045;

float ring(float from_middle, float ring_age) {
	if (ring_age <= 0.0 || ring_age >= 1.0) {
		return 0.0;
	}
	float radius = sqrt(ring_age) * (0.5 - ring_width);
	return smoothstep(ring_width, 0.0, abs(from_middle - radius)) * (1.0 - ring_age);
}

void fragment() {
	float from_middle = distance(UV, vec2(0.5));
	float rings = ring(from_middle, age * 1.35) + ring(from_middle, age * 1.35 - 0.16) * 0.8 + ring(from_middle, age * 1.35 - 0.34) * 0.6;
	// The white water where it fell in.
	float foam = smoothstep(0.16 + age * 0.12, 0.0, from_middle) * smoothstep(0.45, 0.0, age);
	ALBEDO = color;
	ALPHA = clamp(rings + foam, 0.0, 1.0) * opacity;
}
