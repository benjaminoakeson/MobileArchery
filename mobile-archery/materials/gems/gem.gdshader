shader_type spatial;
render_mode unshaded;

// One shader for every gem: a clean, brilliant-cut stone. Set `gem_colour` per
// material and leave the rest alone -- an emerald and a ruby differ only in
// that one swatch.
//
// What makes a diamond read as a diamond is not the colour, it is three things
// happening at the edges: a mirror-bright surface at glancing angles, a jumble
// of bright shapes shifting about inside as it turns, and a rainbow fringe on
// those shapes. All three are here, and none of them need the screen texture.
//
// There is no real geometry inside the stone and there does not need to be. The
// view ray is refracted at the surface and then bounced off IMAGINARY facets:
// the direction is chopped into cells, each cell gets its own fixed mirror, and
// each bounce is a lookup into a painted-on surrounding light. The cells are
// measured in the gem's own space, so the pattern is welded to the stone and
// sweeps round with it as it spins -- which is the whole trick. A pattern fixed
// to the screen looks like a texture; one fixed to the stone looks like a cut.
//
// Kept cheap for phones:
// - Opaque, so gems behind gems and the far side of a stone are never shaded.
// - No scene lighting. The light on each face is worked out once per corner.
// - Everything happens in the gem's space. The light is turned into that space
//   once, instead of turning every ray out of it.
// - Red, green and blue rays are looked up together, three to a vector.
// It relies on a mesh with flat normals and on gems being scaled evenly.

group_uniforms Colour;
// The one knob per gem. Everything below is shared.
uniform vec4 gem_colour : source_color = vec4(0.25, 0.9, 0.55, 1.0);
// How hard the colour soaks up light along the ray's run through the stone.
// Low is a pale, watery stone; high is a deep, saturated one.
uniform float absorption : hint_range(0.0, 8.0) = 2.5;
uniform float inner_brightness : hint_range(0.0, 4.0) = 1.6;
// Light every face gets, so the gem still reads as a pickup from its dark side.
uniform float inner_glow : hint_range(0.0, 2.0) = 0.35;
// Extra light for faces turned toward the key light.
uniform float face_light : hint_range(0.0, 2.0) = 1.5;

group_uniforms Cut;
// Diamond is about 2.42. Lower it towards 1.5 for glass, raise it for a stone
// that bends the light hard enough to fold the inside over on itself.
uniform float ior : hint_range(1.0, 3.0) = 2.42;
// The rainbow fringe. Red bends least and blue most, so the three channels are
// gathered along slightly different rays.
uniform float dispersion : hint_range(0.0, 1.0) = 0.4;
// How many imaginary facets the inside is chopped into. More means a finer,
// busier sparkle.
uniform float facet_count : hint_range(1.0, 24.0) = 6.0;
// How far each bounce turns onto its facet. A full reflection off a random
// mirror scatters the ray so hard the facets stop reading as flats.
uniform float facet_bite : hint_range(0.0, 1.0) = 0.75;
// How unevenly the facets catch the light. At zero every one of them gathers
// the same amount and the inside goes to mush; this is what gives a cut stone
// its scatter of bright and near-black flats.
uniform float facet_contrast : hint_range(0.0, 1.0) = 0.6;
// Half the width of the stone, used to measure how far a ray runs through it.
uniform float gem_radius = 0.22;

group_uniforms Surface;
// How much of the surroundings the polished surface throws back head on. At
// glancing angles it always becomes a mirror.
uniform float reflectivity : hint_range(0.0, 1.0) = 0.06;
uniform float fresnel_power : hint_range(0.5, 8.0) = 4.0;

group_uniforms Sparkle;
uniform vec4 sparkle_colour : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sparkle_strength : hint_range(0.0, 4.0) = 1.0;
uniform float sparkle_sharpness : hint_range(4.0, 256.0) = 28.0;

group_uniforms Surroundings;
// A painted-on sky, not the real one. Nothing here reads the scene's
// environment -- a stone with a plausible world reflected in it beats one with
// the true world reflected in it, and this costs a handful of instructions.
uniform vec3 key_direction = vec3(0.35, 0.9, 0.4);
uniform vec4 sky_colour : source_color = vec4(0.55, 0.72, 1.0, 1.0);
uniform vec4 horizon_colour : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform vec4 ground_colour : source_color = vec4(0.16, 0.15, 0.14, 1.0);
uniform float key_energy : hint_range(0.0, 8.0) = 2.0;
uniform float key_sharpness : hint_range(4.0, 512.0) = 90.0;

varying vec3 obj_position;
// From the eye to the surface.
varying vec3 obj_view;
varying flat vec3 obj_normal;
// Up and the key light, seen from the gem.
varying flat vec3 obj_up;
varying flat vec3 obj_key;
varying flat float light;


vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}


// The light the stone sits in: sky above, a bright band at the horizon, dark
// ground below, and one hard sun to throw glints off. Takes the height of the
// ray for each channel, and the log of how squarely it faces the sun.
vec3 surroundings(vec3 height, vec3 log_aim) {
	vec3 around = mix(horizon_colour.rgb, sky_colour.rgb, smoothstep(0.0, 0.6, height));
	around = mix(around, ground_colour.rgb, smoothstep(0.0, 0.45, -height));
	return around + exp2(log_aim * key_sharpness) * key_energy;
}


vec3 get_log_aim(vec3 aim) {
	return log2(max(aim, vec3(0.0001)));
}


// Past the critical angle refract() gives up and returns zero. That is real:
// it is the total internal reflection a stone shows at its shallow edges, and
// bouncing the ray back inside is exactly what happens there. Going into a
// denser stone it never happens, so there is nothing to check for.
vec3 bend(vec3 incoming, float facing, vec3 n, float eta) {
	return eta * incoming + (eta * facing - sqrt(1.0 - eta * eta * (1.0 - facing * facing))) * n;
}


// Turns a ray onto the imaginary facet it hits. `traits` is what is random
// about that facet.
vec3 bounce(vec3 d, out vec2 traits) {
	vec3 rnd = hash33(floor(d * facet_count));
	traits = rnd.xy;
	vec3 mirror = normalize(rnd * 2.0 - 1.0);
	return normalize(d - (2.0 * facet_bite * dot(d, mirror)) * mirror);
}


// One bounce for all three channels. `glint` keeps how squarely a facet lined
// up with the key light -- that is the flash.
vec3 gather(inout vec3 red, inout vec3 green, inout vec3 blue, inout float glint) {
	vec2 red_traits;
	vec2 green_traits;
	vec2 blue_traits;
	red = bounce(red, red_traits);
	green = bounce(green, green_traits);
	blue = bounce(blue, blue_traits);

	vec3 height = vec3(dot(red, obj_up), dot(green, obj_up), dot(blue, obj_up));
	vec3 log_aim = get_log_aim(vec3(dot(red, obj_key), dot(green, obj_key), dot(blue, obj_key)));
	vec3 catch_light = vec3(red_traits.y, green_traits.y, blue_traits.y) * 2.0 - 1.0;

	// Only some facets ever flash -- a stone where every flat flashes at once
	// is a disco ball, not a diamond.
	vec3 flashes = exp2(log_aim * sparkle_sharpness)
			* smoothstep(0.45, 1.0, vec3(red_traits.x, green_traits.x, blue_traits.x));
	glint = max(glint, max(flashes.r, max(flashes.g, flashes.b)));
	return surroundings(height, log_aim) * (1.0 + facet_contrast * catch_light);
}


void vertex() {
	mat3 to_world = mat3(MODEL_MATRIX);
	float size = length(to_world[0]);
	// Multiplying from the left turns world directions into the gem's space.
	obj_position = VERTEX;
	obj_normal = NORMAL;
	obj_view = VERTEX - (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * to_world / (size * size);
	obj_up = vec3(0.0, 1.0, 0.0) * to_world / size;
	obj_key = normalize(key_direction) * to_world / size;
	light = inner_glow + face_light * (0.5 + 0.5 * dot(NORMAL, obj_key));
}


void fragment() {
	vec3 view = normalize(obj_view);
	float facing = clamp(-dot(view, obj_normal), 0.0, 1.0);

	// How far the ray runs through the stone, as a fraction of its full width,
	// measured across the bounding sphere. Thick through the middle, thin at
	// the edges -- this is what stops a tinted gem reading as flat paint.
	float b = dot(obj_position, view);
	float c = dot(obj_position, obj_position) - gem_radius * gem_radius;
	float chord = max(sqrt(max(b * b - c, 0.0)) - b, 0.0) / (gem_radius * 2.0);

	float eta = 1.0 / ior;
	float spread = dispersion * 0.06;
	vec3 red = bend(view, facing, obj_normal, min(eta * (1.0 + spread), 1.0));
	vec3 green = bend(view, facing, obj_normal, eta);
	vec3 blue = bend(view, facing, obj_normal, eta * (1.0 - spread));

	// The second bounce has lost light, so the first facet the eye looks
	// through counts for most of what it sees.
	float glint = 0.0;
	vec3 inner = gather(red, green, blue, glint) * 0.625;
	inner += gather(red, green, blue, glint) * 0.375;

	// Beer-Lambert: everything but the gem's own colour is soaked up along the
	// run, and the longer the run the less of it survives.
	inner *= exp((gem_colour.rgb - 1.0) * (absorption * chord)) * inner_brightness;

	// What the polished surface throws back. Glancing angles turn a stone into
	// a mirror, and this and the glints are what sell it as glass.
	vec3 back = reflect(view, obj_normal);
	vec3 sheen = surroundings(vec3(dot(back, obj_up)), get_log_aim(vec3(dot(back, obj_key))));
	float mirror = mix(reflectivity, 1.0, pow(1.0 - facing, fresnel_power));

	vec3 body = (inner + sparkle_colour.rgb * (glint * sparkle_strength)) * light;
	ALBEDO = mix(body, sheen, mirror);
}
