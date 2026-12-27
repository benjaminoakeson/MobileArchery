shader_type spatial;
render_mode unshaded;

// Polished gold for coins and bars. Metal is only as good as what it reflects, and a blue sky
// turns gold green, so this reflects painted surroundings of its own: dark amber below, a hot band
// at the horizon and rich gold above, with one sharp light that flashes as the piece tumbles.

group_uniforms Colour;
uniform vec4 low_colour : source_color = vec4(0.5, 0.31, 0.1, 1.0);
uniform vec4 mid_colour : source_color = vec4(0.86, 0.62, 0.22, 1.0);
uniform vec4 high_colour : source_color = vec4(1.0, 0.83, 0.42, 1.0);
uniform vec4 band_colour : source_color = vec4(1.0, 0.95, 0.76, 1.0);
// What the recesses darken to. The mesh stores how open each spot is in its vertex color.
uniform vec4 recess_colour : source_color = vec4(0.6, 0.43, 0.26, 1.0);

group_uniforms Shine;
uniform float band_height : hint_range(-1.0, 1.0) = 0.12;
uniform float band_width : hint_range(0.01, 1.0) = 0.16;
uniform float band_strength : hint_range(0.0, 1.0) = 0.75;
// Bends the normals outward across a face, so light sweeps over flat sides instead of filling
// them all at once.
uniform float curvature : hint_range(0.0, 5.0) = 1.6;
uniform vec3 key_direction = vec3(0.35, 0.8, 0.5);
uniform vec4 key_colour : source_color = vec4(1.0, 0.97, 0.82, 1.0);
uniform float key_energy : hint_range(0.0, 4.0) = 1.4;
uniform float key_sharpness : hint_range(4.0, 256.0) = 42.0;
uniform float glow_energy : hint_range(0.0, 1.0) = 0.3;
uniform float glow_sharpness : hint_range(1.0, 32.0) = 5.0;

varying vec3 world_position;
varying vec3 world_normal;
varying float openness;


void vertex() {
	mat3 to_world = mat3(MODEL_MATRIX);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(to_world * (NORMAL + VERTEX * curvature));
	openness = COLOR.r;
}


void fragment() {
	vec3 view = normalize(world_position - CAMERA_POSITION_WORLD);
	vec3 bounce = reflect(view, normalize(world_normal));

	vec3 light = mix(low_colour.rgb, mid_colour.rgb, smoothstep(-0.75, 0.0, bounce.y));
	light = mix(light, high_colour.rgb, smoothstep(0.1, 0.9, bounce.y));
	float band = 1.0 - smoothstep(0.0, band_width, abs(bounce.y - band_height));
	light = mix(light, band_colour.rgb, band * band_strength);
	light *= mix(recess_colour.rgb, vec3(1.0), openness);

	float key = max(dot(bounce, normalize(key_direction)), 0.0);
	light += key_colour.rgb * pow(key, key_sharpness) * key_energy;
	light += high_colour.rgb * pow(key, glow_sharpness) * glow_energy;
	ALBEDO = light;
}
