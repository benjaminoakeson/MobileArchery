shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A thin column of smoke on a quad that always turns to the camera. Soft puffs rise, grow and fade. No
// textures.

uniform vec3 color : source_color = vec3(0.86, 0.88, 0.92);
uniform float opacity : hint_range(0.0, 1.0, 0.01) = 0.55;
/** How many times per second a puff rises from the bottom to the top. */
uniform float speed : hint_range(0.0, 2.0, 0.01) = 0.16;
/** How far the wind pushes the top to the side, as a part of the width. */
uniform float lean : hint_range(-0.5, 0.5, 0.01) = 0.2;

/** The width of the quad compared to its height, so that puffs stay round. */
uniform float ratio : hint_range(0.05, 1.0, 0.01) = 0.41;

const int PUFFS = 8;

varying float phase;

void vertex() {
	// Turns around its upright axis only.
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - middle));
	vec3 world = middle + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	phase = dot(middle, vec3(0.31, 0.0, 0.17));
}

void fragment() {
	vec2 place = vec2(UV.x - 0.5, 1.0 - UV.y);
	float clear = 1.0;
	for (int i = 0; i < PUFFS; i++) {
		float number = float(i);
		float rise = fract(TIME * speed + phase + number / float(PUFFS));
		vec2 middle = vec2(lean * rise * rise + sin(number * 2.4 + rise * 5.0) * 0.07 * (0.3 + rise), 0.04 + rise * 0.84);
		vec2 away = vec2(place.x - middle.x, (place.y - middle.y) / ratio);
		float size = mix(0.12, 0.36, rise);
		float body = smoothstep(size, 0.0, length(away));
		clear *= 1.0 - body * smoothstep(0.0, 0.12, rise) * (1.0 - rise) * (1.0 - rise);
	}
	ALBEDO = color;
	ALPHA = (1.0 - clear) * opacity;
}
