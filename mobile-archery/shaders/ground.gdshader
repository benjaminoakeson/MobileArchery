shader_type spatial;
// Uneven ground with up to four textures, laid flat over X and Z. TerrainBaker makes the materials.
// Vertex color RGBA is how much of each texture a point shows, adding up to 1.
// UV.x is how dark a point is, from 0 to 1. On steep ground the textures are laid against the side
// instead, so they don't stretch.
// Textures with no share are not read, so ground with one texture costs two reads per pixel, or four
// where flat ground goes over into steep ground.

uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.95;
/** How much larger the squares of the textures are on steep ground. Seen from far away, small squares
on a mountain turn into noise. */
uniform float steep_size : hint_range(1.0, 10.0, 0.5) = 4.0;

group_uniforms texture_1;
uniform sampler2D albedo_1 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_1 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 color_1 : source_color = vec3(1.0);
/** Repeats per meter. */
uniform float scale_1 = 0.25;

group_uniforms texture_2;
uniform sampler2D albedo_2 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_2 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 color_2 : source_color = vec3(1.0);
uniform float scale_2 = 0.25;

group_uniforms texture_3;
uniform sampler2D albedo_3 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_3 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 color_3 : source_color = vec3(1.0);
uniform float scale_3 = 0.25;

group_uniforms texture_4;
uniform sampler2D albedo_4 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_4 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 color_4 : source_color = vec3(1.0);
uniform float scale_4 = 0.25;

const float LEAST_SHARE = 0.004;
/** The Y of the normal from which ground counts as flat and as steep: about 44 and 54 degrees. */
const float FLAT = 0.72;
const float STEEP = 0.59;

varying vec3 place;
varying float up;
// Whether steep ground mostly faces along X. The same for a whole triangle, so it never blurs.
varying flat float faces_x;

void vertex() {
	place = VERTEX;
	up = NORMAL.y;
	faces_x = abs(NORMAL.x) > abs(NORMAL.z) ? 1.0 : 0.0;
	// Along X and Z, bent to follow the slope.
	BINORMAL = normalize(cross(NORMAL, vec3(1.0, 0.0, 0.0)));
	TANGENT = cross(BINORMAL, NORMAL);
}

void add_layer(
	sampler2D albedo_map, sampler2D normal_map, vec3 color, float scale, float share, vec2 at,
	float size, inout vec3 albedo, inout vec3 normal
) {
	if (share > LEAST_SHARE) {
		albedo += texture(albedo_map, at * scale / size).rgb * color * share;
		// Never larger, so that rock stays sharp up close.
		normal += texture(normal_map, at * scale).rgb * share;
	}
}

void add_layers(vec4 shares, vec2 at, float size, inout vec3 albedo, inout vec3 normal) {
	add_layer(albedo_1, normal_1, color_1, scale_1, shares.r, at, size, albedo, normal);
	add_layer(albedo_2, normal_2, color_2, scale_2, shares.g, at, size, albedo, normal);
	add_layer(albedo_3, normal_3, color_3, scale_3, shares.b, at, size, albedo, normal);
	add_layer(albedo_4, normal_4, color_4, scale_4, shares.a, at, size, albedo, normal);
}

void fragment() {
	vec3 albedo = vec3(0.0);
	vec3 normal = vec3(0.0);
	float steep = smoothstep(FLAT, STEEP, up);
	add_layers(COLOR * (1.0 - steep), place.xz, 1.0, albedo, normal);
	add_layers(COLOR * steep, faces_x > 0.5 ? place.zy : place.xy, steep_size, albedo, normal);
	ALBEDO = albedo * (1.0 - UV.x);
	NORMAL_MAP = normal;
	ROUGHNESS = roughness;
}
