shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// Sunlight falling through an opening, on a cone without its ends. Fades toward the bottom, and where
// the cone is seen from the side, so that its edge stays soft.

uniform vec3 color : source_color = vec3(1.0, 0.95, 0.8);
uniform float strength : hint_range(0.0, 1.0, 0.01) = 0.2;
uniform float softness : hint_range(0.5, 6.0, 0.1) = 2.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color;
	ALPHA = strength * pow(facing, softness) * smoothstep(1.0, 0.35, UV.y) * smoothstep(0.0, 0.12, UV.y);
}
