shader_type spatial;
render_mode cull_disabled, specular_disabled, vertex_lighting;
// Shared by every tree. Lit per vertex, since the normals are smooth across the whole crown and
// nothing else changes inside a leaf card.
// A leaf card has all its corners at its middle, with the way to each corner in UV2, in meters. They
// are moved there facing the camera, so a card is never seen from its side. UV2 is 0 for the rest.
// Vertex color RGB tints the texture, as sRGB. Alpha is how much a point flutters: 0 for wood.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
/** Pixels with less alpha than this are cut out. */
uniform float cutout : hint_range(0.0, 1.0, 0.01) = 0.45;

group_uniforms look;
/** Tints all trees with this material, for example for a sunset or a winter level. */
uniform vec3 tint : source_color = vec3(1.0);
/** How much trees differ from each other in brightness and warmth. */
uniform float variation : hint_range(0.0, 0.5, 0.01) = 0.12;

group_uniforms wind;
/** Direction the wind blows to, on the ground plane. */
uniform vec2 wind_direction = vec2(1.0, 0.35);
/** How far the top of a 10 m tree moves, in meters. */
uniform float sway : hint_range(0.0, 1.0, 0.01) = 0.12;
uniform float sway_speed : hint_range(0.0, 5.0, 0.05) = 1.1;
/** How far single leaf clusters move, in meters. */
uniform float flutter : hint_range(0.0, 0.3, 0.005) = 0.04;
uniform float flutter_speed : hint_range(0.0, 10.0, 0.1) = 2.6;

const float SWAY_HEIGHT = 10.0;

void vertex() {
	// Every tree gets its own rhythm and tint from where it stands, also inside a MultiMesh.
	vec2 place = MODEL_MATRIX[3].xz;
	float random = fract(sin(dot(place, vec2(12.9898, 78.233))) * 43758.5453);

	vec3 color = pow(COLOR.rgb, vec3(2.2)) * tint;
	float change = (random - 0.5) * 2.0 * variation;
	COLOR.rgb = color * vec3(1.0 + change * 1.4, 1.0 + change * 0.7, 1.0 - change * 0.6);

	float bend = max(VERTEX.y, 0.0) / SWAY_HEIGHT;
	float phase = TIME * sway_speed + random * TAU;
	// Two waves that never line up, with a lean, so it doesn't look like a pendulum.
	float push = (0.35 + 0.45 * sin(phase) + 0.2 * sin(phase * 2.3)) * sway * bend * bend;
	vec3 wave = sin(vec3(1.0, 1.3, 0.8) * TIME * flutter_speed + VERTEX.zxy * 1.7 + random * TAU);
	VERTEX += wave * flutter * COLOR.a;

	// Wind and camera work in world space, whichever way the tree is turned.
	vec3 wind = normalize(vec3(wind_direction.x, 0.0, wind_direction.y)) * push;
	vec3 corner = INV_VIEW_MATRIX[0].xyz * UV2.x + INV_VIEW_MATRIX[1].xyz * UV2.y;
	float scale = length(MODEL_MATRIX[1].xyz);
	VERTEX += ((wind + corner) * mat3(MODEL_MATRIX)) / scale;
	ROUGHNESS = 1.0;
}

void fragment() {
	vec4 leaf = texture(atlas, UV);
	ALBEDO = leaf.rgb * COLOR.rgb;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cutout;
}
