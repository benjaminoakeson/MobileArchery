shader_type spatial;
// Archery target face for a RoundedDiscMesh or CylinderMesh. The rings go on the +Y side, including its
// rounded rim; the side and back use side_color. Works from the UVs, so it fits a mesh of any size.

// Where both meshes place the +Y face in UV space.
const vec2 CAP_CENTER = vec2(0.25, 0.75);
const float CAP_RADIUS = 0.25;

group_uniforms rings;
/** How many of the ring colors are used. Keep it in step with the points of the target. */
uniform int ring_count : hint_range(2, 10) = 10;
/** Ring colors from the center outward. All rings are equally wide. */
uniform vec3 ring_colors[10] : source_color;
/** Line on the outer edge of each ring, from the center outward. Alpha 0 hides it. */
uniform vec4 line_colors[9] : source_color;
/** Line thickness as a fraction of the target radius. */
uniform float line_width : hint_range(0.0, 0.05, 0.001) = 0.008;

group_uniforms center_mark;
uniform vec4 center_mark_color : source_color = vec4(0.2, 0.12, 0.02, 1.0);
/** Mark radius as a fraction of the target radius. */
uniform float center_mark_radius : hint_range(0.0, 0.1, 0.001) = 0.012;

group_uniforms outline;
/** Outline around the face, as a fraction of the target radius. It also covers the side. 0 is no outline. */
uniform float outline_width : hint_range(0.0, 0.3, 0.001) = 0.0;
uniform vec3 outline_color : source_color = vec3(1.0, 0.76, 0.16);
/** How much of its color the outline shows without any light. */
uniform float outline_glow : hint_range(0.0, 1.0, 0.01) = 0.0;

group_uniforms surface;
uniform vec3 side_color : source_color = vec3(0.93, 0.94, 0.96);
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.7;
uniform float specular : hint_range(0.0, 1.0, 0.01) = 0.3;

varying float is_face;
varying float is_back;

void vertex() {
	is_face = step(0.01, NORMAL.y);
	is_back = step(NORMAL.y, -0.99);
}

// How much of a pixel lies beyond an edge, from the signed distance to that edge.
float coverage(float dist, float pixel) {
	return clamp(dist / pixel + 0.5, 0.0, 1.0);
}

void fragment() {
	// 0 at the center, 1 at the rim.
	float radius = length(UV - CAP_CENTER) / CAP_RADIUS;
	float pixel = max(fwidth(radius), 0.00001);

	// Only the nearest ring boundary can affect this pixel.
	int inner = clamp(int(round(radius * float(ring_count))), 1, ring_count - 1) - 1;
	float dist = radius - float(inner + 1) / float(ring_count);
	vec3 color = mix(ring_colors[inner], ring_colors[inner + 1], coverage(dist, pixel));

	float half_line = line_width * 0.5;
	float line = coverage(dist + half_line, pixel) - coverage(dist - half_line, pixel);
	color = mix(color, line_colors[inner].rgb, line * line_colors[inner].a);

	float mark = 1.0 - coverage(radius - center_mark_radius, pixel);
	color = mix(color, center_mark_color.rgb, mark * center_mark_color.a);

	// On the face it is a band at the rim, and the side is all outline.
	float outline = mix(1.0 - is_back, coverage(radius - (1.0 - outline_width), pixel), is_face);
	outline *= step(0.0001, outline_width);

	ALBEDO = mix(mix(side_color, color, is_face), outline_color, outline);
	EMISSION = outline_color * outline * outline_glow;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
