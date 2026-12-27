shader_type spatial;
// Air trail behind an arrow, for a TrailMesh driven by ArrowTrail. Ribbon 0 is a streak along the
// path. The others start at the tips of the fletching and spiral around it when the arrow spins:
// first one main wisp per tip, then fainter ones that peel away from them.
// When the arrow is stopped by a hit, the air behind it keeps going: it closes in on the arrow, rolls
// along the shaft from the fletching to the tip and curls up where it meets the surface.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

const int PATH_POINTS = 32;
const float FLETCHING_TIPS = 4.0;
const int FLOW_STEPS = 5;

// Set by ArrowTrail.
/** From the arrow backwards, evenly spaced in time: world position, and the arrow's roll in w. */
uniform vec4 path[32];
/** Flight time in seconds at the front of the trail. */
uniform float head_time = 0.0;
/** Flight time covered by the path. */
uniform float span = 0.1;
/** Flight time now. */
uniform float now = 0.0;
uniform float lifetime = 0.8;
/** 0 for a straight shot, 1 for a fully spinning arrow. */
uniform float swirl = 0.0;
/** Different for every shot, from 0 to 1. */
uniform float seed = 0.0;
/** How fast the air first turns, in rad/s. */
uniform float air_spin = 0.0;
/** Which way the arrow spins, 1 or -1. Air rushing on after a hit turns the same way. */
uniform float spin_direction = 1.0;
uniform float arrow_speed = 30.0;
/** How hard the air rushes on after a hit. 0 without a hit. */
uniform float woosh = 0.0;
/** From the front of the trail to the surface that was hit, in meters. */
uniform float impact_distance = 0.6;
/** Points out of the surface that was hit. */
uniform vec3 impact_normal = vec3(0.0, 0.0, 1.0);

group_uniforms look;
uniform vec3 color : source_color = vec3(0.94, 0.98, 1.0);
/** Opacity of the streak on a straight shot. */
uniform float core_opacity : hint_range(0.0, 1.0, 0.01) = 0.55;
/** Opacity of the streak when the arrow spins fully. */
uniform float core_swirl_opacity : hint_range(0.0, 1.0, 0.01) = 0.25;
/** Opacity of the lines from the fletching on a straight shot. */
uniform float line_opacity : hint_range(0.0, 1.0, 0.01) = 0.16;
/** Opacity of the wisps when the arrow spins fully. */
uniform float wisp_opacity : hint_range(0.0, 1.0, 0.01) = 0.55;
/** Opacity of the wisps that peel away, compared to the main ones. */
uniform float loose_wisp_opacity : hint_range(0.0, 1.0, 0.01) = 0.55;

group_uniforms size;
/** Width in meters right behind the arrow and at the end of its life. */
uniform vec2 core_width = vec2(0.02, 0.05);
uniform vec2 line_width = vec2(0.006, 0.01);
uniform vec2 wisp_width = vec2(0.012, 0.13);

group_uniforms swirl_shape;
/** Distance from the shaft to the tips of the fletching, in meters. */
uniform float fletching_radius : hint_range(0.0, 0.5, 0.001) = 0.045;
/** How far the swirl opens up, in meters. */
uniform float swirl_radius : hint_range(0.0, 1.0, 0.01) = 0.16;
/** Time in seconds the swirl takes to open up and lose most of its turn. */
uniform float swirl_time : hint_range(0.01, 2.0, 0.01) = 0.25;
/** How much the spread and turn differ along the trail and between wisps. */
uniform float unevenness : hint_range(0.0, 1.0, 0.01) = 0.85;
/** How much old wisps break up into strands. */
uniform float breakup : hint_range(0.0, 1.0, 0.01) = 0.8;

group_uniforms flow;
/** How fast eddies carry the air around, in meters per second. */
uniform float flow_speed : hint_range(0.0, 5.0, 0.05) = 0.7;
/** Size of the eddies, higher is finer. */
uniform float flow_frequency : hint_range(0.1, 20.0, 0.1) = 3.2;
/** Strength of the small eddies compared to the large ones. */
uniform float flow_detail : hint_range(0.0, 2.0, 0.01) = 0.3;
/** How much of the flow a straight shot gets. */
uniform float straight_flow : hint_range(0.0, 1.0, 0.01) = 0.12;

group_uniforms rush;
/** How far the air keeps going after a full speed hit, in meters. */
uniform float rush_distance : hint_range(0.0, 10.0, 0.05) = 3.2;
/** Time in seconds the air takes to slow down. */
uniform float rush_time : hint_range(0.01, 2.0, 0.01) = 0.35;
/** How far back along the trail the air keeps going, in meters. More than rush_distance. */
uniform float rush_reach : hint_range(0.1, 50.0, 0.1) = 8.0;
/** The air starts closing in on the arrow this far behind the fletching, in meters. */
uniform float rush_gather : hint_range(0.01, 5.0, 0.01) = 0.9;
/** How closely the air hugs the shaft, in meters. */
uniform float rush_radius : hint_range(0.0, 0.5, 0.001) = 0.036;
/** How many turns the air keeps making after a hit, for a fully spinning arrow. Too many and it
 *  turns too far between two frames, which looks like it turns backwards. */
uniform float rush_spin : hint_range(0.0, 4.0, 0.05) = 2.5;
/** How much the wisps wrap around the shaft, in turns per meter. */
uniform float rush_twist : hint_range(0.0, 3.0, 0.05) = 0.35;
/** Size of the curl where the air meets the surface, in meters. */
uniform float rush_spread : hint_range(0.0, 1.0, 0.005) = 0.03;
/** Width of the wisps along the shaft, in meters. */
uniform float rush_width : hint_range(0.001, 0.2, 0.001) = 0.03;
/** Opacity of the wisps along the shaft. */
uniform float rush_opacity : hint_range(0.0, 1.0, 0.01) = 0.8;
/** The air is gone after flowing this far past the surface, in meters. */
uniform float rush_fade : hint_range(0.01, 2.0, 0.01) = 0.2;

group_uniforms fading;
/** The trail fades in over this distance from the bow, in meters. */
uniform float start_fade : hint_range(0.0, 5.0, 0.05) = 0.8;
/** The trail is invisible at the first distance from the camera and full at the second. */
uniform vec2 camera_fade = vec2(0.25, 1.4);

varying float opacity;
varying float flown;
varying float life;
varying flat float ribbon;
varying float wispiness;

float hash(float n) {
	return fract(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

// Path position and roll. The path is a parabola between hits, which this follows exactly.
vec4 get_path(float along) {
	float at = clamp(along, 0.0, 1.0) * float(PATH_POINTS - 1);
	int i = min(int(at), PATH_POINTS - 2);
	float t = at - float(i);
	vec4 b = path[i];
	vec4 c = path[i + 1];
	vec4 a = i > 0 ? path[i - 1] : 3.0 * (b - c) + path[i + 2];
	vec4 d = i < PATH_POINTS - 2 ? path[i + 2] : 3.0 * (c - b) + path[i - 1];
	return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)));
}

// Smoothly varying value from 0 to 1. Each number gives a different one.
float vary(float at, float number) {
	return 0.5 + 0.27 * sin(at * 2.4 + number * 1.93) + 0.23 * sin(at * 1.07 + number * 4.37 + 1.0);
}

// Swirling air with no sources or sinks, so whatever it carries folds and stretches but never bunches up.
vec3 get_flow(vec3 p) {
	return 0.5 * (sin(p.yzx + vec3(0.3, 2.4, 4.4)) + cos(p.zxy * 1.27 + vec3(1.9, 5.2, 3.1)));
}

// Lets the flow carry a bit of air along since the arrow passed it.
vec3 carry(vec3 p, float age, float strength) {
	const mat3 TILT = mat3(vec3(0.36, 0.48, -0.8), vec3(-0.8, 0.6, 0.0), vec3(0.48, 0.64, 0.6));
	float step_time = age / float(FLOW_STEPS);
	for (int i = 0; i < FLOW_STEPS; i++) {
		float t = (float(i) + 0.5) * step_time;
		vec3 at = p * flow_frequency + (seed * 40.0 + (now - age + t) * 0.9);
		vec3 flow = get_flow(at) + flow_detail * get_flow(TILT * at * 2.9);
		// Picks up after the arrow has passed, then dies down.
		float speed = flow_speed * (1.0 - exp(-t / 0.06)) * exp(-t * 1.1);
		p += flow * speed * strength * step_time;
	}
	return p;
}

float get_age(float along) {
	return max(now - head_time + along * span, 0.0);
}

// Which bit of air this is, in meters along the shot. It stays the same as the air moves.
float get_place(float along) {
	return (head_time - along * span) * arrow_speed + seed * 100.0;
}

// Where the air of a ribbon is now. Every bit of air has its own speed, spread and turn, so the
// trail never moves as one piece. Also gives how far the air has rushed on after a hit: past the
// fletching (x) and against the surface (y), in meters, and how much of its rush is done (z).
vec3 get_ribbon_point(float along, float number, out vec3 rushed) {
	float age = get_age(along);
	float path_length = max(span * arrow_speed, 0.001);
	float behind = along * path_length;
	float place = get_place(along);

	// After a hit the air keeps moving along the path, and only slows down gradually.
	float settled = max(now - head_time, 0.0);
	float rush = woosh * (1.0 - exp(-settled / (rush_time * mix(0.8, 1.25, vary(place * 0.25, number + 3.0)))));
	float left = behind - rush * rush_distance * exp(-behind / rush_reach) * mix(0.8, 1.2, vary(place * 0.2, number + 9.0));
	// The shaft slows it down to half its speed.
	float past = max(-left, 0.0);
	past = 0.5 * past + 0.05 * (1.0 - exp(-past / 0.1));
	along = clamp(left / path_length, 0.0, 1.0);
	left = max(left, 0.0) - past;
	vec3 center = get_path(along).xyz;

	const float STEP = 0.01;
	vec3 forward = get_path(max(along - STEP, 0.0)).xyz - get_path(min(along + STEP, 1.0)).xyz;
	forward = normalize(forward + vec3(0.0, 0.0, -1e-6));
	vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)) + vec3(1e-6, 0.0, 0.0));
	vec3 up = cross(right, forward);

	// Air that reaches the surface can't go forward any more, and turns aside in a smooth bend.
	float to_wall = impact_distance + left;
	const float BEND = 0.08;
	float blocked = 0.5 * (sqrt(to_wall * to_wall + BEND * BEND) - to_wall) * smoothstep(0.0, 0.05, rush);
	center += forward * (past - blocked);
	rushed = vec3(past, blocked, rush);

	// Close to the arrow the air follows the shaft instead of the eddies.
	float close = (1.0 - smoothstep(0.0, rush_gather, left)) * smoothstep(0.0, 0.3, rush);
	float strength = mix(straight_flow, 1.0, swirl) * (1.0 - 0.92 * close);
	if (number < 0.5) {
		return carry(center, age, strength);
	}

	// The swirl opens in uneven puffs, and turns slower where it is wider.
	float open_time = swirl_time * mix(0.6, 2.0, vary(place * 0.5, number + 20.0));
	float opened = 1.0 - exp(-age / open_time);
	float puff = mix(1.0, 2.0 * vary(place * 0.8, number), unevenness) * mix(1.0, 2.0 * vary(place * 0.4, 50.0), unevenness * 0.6);
	float radius = fletching_radius + swirl_radius * swirl * opened * puff;
	float wideness = radius / (fletching_radius + swirl_radius);
	// After a hit the winding stays where it is while the air flows through it. If it moved along,
	// the swirl would seem to turn back.
	float wound = 1.0 - exp(-(woosh > 0.0 ? max(left, 0.0) / arrow_speed : age) / open_time);
	float turned = air_spin * swirl_time * wound / (1.0 + 1.5 * wideness * wideness);
	turned *= mix(1.0, 2.0 * vary(place * 0.3, number + 30.0), unevenness);
	// The first air to roll along the shaft is a thicker puff than what follows it.
	float hug = rush_radius * mix(0.6, 1.4, vary(place * 0.9, number + 15.0)) * (1.0 + 0.5 * exp(-behind / 0.3));
	radius = mix(radius, hug, close);

	// Where this fletching was when it passed, plus how far the air has turned since.
	float angle = get_path(along).w + TAU * (number - 1.0) / FLETCHING_TIPS + turned;
	// The swirl coasts on the way the arrow was spinning.
	wideness = radius / (fletching_radius + swirl_radius);
	float coasted = rush_spin * swirl * woosh * (1.0 - exp(-settled / (rush_time * 1.4))) * exp(-max(left, 0.0) / rush_reach);
	angle += spin_direction * TAU * coasted / (1.0 + 1.5 * wideness * wideness) * mix(0.88, 1.12, hash(number + 35.0));
	// Near the shaft the wisps gather in two strands, one on each side, so it's clear which way they
	// turn. Every other wisp moves over to the next one, always along with the spin.
	float moves_over = abs(mod(number, 2.0) - (spin_direction > 0.0 ? 1.0 : 0.0)) < 0.5 ? 1.0 : 0.0;
	angle += close * spin_direction * moves_over * 0.25 * TAU;
	angle += smoothstep(0.0, 0.15, past) * mix(-0.5, 0.5, vary(place * 0.4, number + 11.0));
	// They wrap against the spin: that way they turn with it and move to the tip at once.
	angle -= spin_direction * (past - blocked) * TAU * rush_twist * mix(0.15, 1.0, swirl) * mix(0.85, 1.15, hash(number + 40.0));
	vec3 outward = right * cos(angle) + up * sin(angle);
	float turned_aside = smoothstep(0.0, 0.1, blocked);
	vec3 along_wall = normalize(outward - impact_normal * dot(outward, impact_normal) + vec3(1e-6));
	outward = normalize(mix(outward, along_wall, turned_aside));

	// At the surface it rolls up on itself in a small, tight curl.
	float curled = 2.6 * (1.0 - exp(-blocked / 0.25));
	float curl_size = rush_spread * mix(0.5, 1.5, vary(place * 0.6, number + 80.0));
	vec3 point = center + outward * (radius + curl_size * sin(curled));
	point += impact_normal * curl_size * (1.0 - cos(curled));
	point = carry(point, age, strength);

	// Keep the curl in front of the surface.
	vec3 hit = path[0].xyz + normalize(path[0].xyz - path[1].xyz + vec3(0.0, 0.0, -1e-6)) * impact_distance;
	float height = dot(point - hit, impact_normal);
	return point + impact_normal * max(0.015 - height, 0.0) * turned_aside;
}

void vertex() {
	// More detail close to the arrow.
	float along = mix(UV.x, UV.x * UV.x, 0.6);
	ribbon = floor(UV2.x + 0.5);
	life = get_age(along) / lifetime;
	flown = (head_time - along * span) * arrow_speed;

	// Compare with the air this far ahead and behind, in meters.
	float reach = 0.07 / max(span * arrow_speed, 0.07);
	vec3 rushed;
	vec3 unused;
	vec3 point = (VIEW_MATRIX * vec4(get_ribbon_point(along, ribbon, rushed), 1.0)).xyz;
	vec3 ahead = (VIEW_MATRIX * vec4(get_ribbon_point(along - reach, ribbon, unused), 1.0)).xyz;
	vec3 behind = (VIEW_MATRIX * vec4(get_ribbon_point(along + reach, ribbon, unused), 1.0)).xyz;
	// Air along the shaft looks like wisps, even when the arrow didn't spin. The streak gets streaks
	// of its own once it rushes on, or its movement wouldn't show.
	float on_shaft = smoothstep(0.0, 0.2, rushed.x);
	float wispy = max(swirl, on_shaft);
	wispiness = ribbon < 0.5 ? 0.7 * smoothstep(0.0, 0.4, rushed.z) : wispy;
	vec3 side = cross(normalize(ahead - behind + vec3(1e-7)), normalize(point));
	// How much the ribbon is seen from the side: 0 when it points straight at the camera.
	float sideways = length(side);
	side /= max(sideways, 1e-6);

	vec2 widths = ribbon < 0.5 ? core_width : mix(line_width, wisp_width, wispy);
	float width = mix(widths.x, widths.y, sqrt(clamp(life, 0.0, 1.0)));
	float place = get_place(along);
	width = mix(width, rush_width, on_shaft);
	width *= mix(1.0, mix(0.4, 1.6, vary(place * 1.1, ribbon + 60.0)), wispiness);
	// The front of the rush is a soft point.
	float tip = mix(1.0, smoothstep(0.0, 0.25, along * span * arrow_speed), on_shaft);
	width *= mix(0.3, 1.0, tip);
	// A wide ribbon can't follow a fold that looks tighter than itself, so thin it out there.
	vec2 at = point.xy / point.z;
	vec2 leg_ahead = (ahead.xy / ahead.z - at) * point.z;
	vec2 leg_behind = (at - behind.xy / behind.z) * point.z;
	float legs = length(leg_ahead) + length(leg_behind);
	float bent = length(normalize(leg_ahead + vec2(1e-6)) - normalize(leg_behind + vec2(1e-6)));
	float fold_radius = 0.5 * legs / max(bent, 1e-3);
	float fold = mix(1.0, fold_radius / (fold_radius + width), wispiness);
	width *= fold;
	// Air that is squeezed together or turning back on itself would draw a hard spike.
	float stretch = (distance(ahead, point) + distance(point, behind)) / (2.0 * reach * span * arrow_speed + 1e-5);
	float smoothness = mix(1.0, smoothstep(0.1, 0.6, stretch) * smoothstep(0.35, 0.85, fold), wispiness);
	// Never thinner than about a pixel and a half: fade instead, so thin lines don't shimmer.
	float pixel = max(-point.z, 0.001) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float drawn_width = max(width, pixel * 1.5);

	// Air fades at its own pace everywhere, so wisps thin out in patches.
	float faded = life / mix(1.0, mix(0.5, 1.0, vary(place * 0.8, ribbon + 70.0)), wispiness);
	opacity = pow(max(1.0 - faded, 0.0), mix(1.6, 1.1, on_shaft));
	opacity *= ribbon < 0.5
			? mix(core_opacity, core_swirl_opacity, swirl) * (1.0 - on_shaft)
			: mix(mix(line_opacity, wisp_opacity, swirl), rush_opacity * exp(-rushed.y / rush_fade), on_shaft);
	if (ribbon > FLETCHING_TIPS + 0.5) {
		// These would only double the lines of a straight shot.
		opacity *= mix(loose_wisp_opacity * swirl, 1.0, on_shaft);
	}
	// A coil that turns toward the camera would fold into a sharp, bright point.
	opacity *= mix(1.0, smoothstep(0.06, 0.35, sideways), wispiness);
	opacity *= smoothness * tip * width / drawn_width;
	opacity *= smoothstep(0.0, max(start_fade, 0.001), flown);
	opacity *= smoothstep(camera_fade.x, camera_fade.y, -point.z);

	VERTEX = point + side * drawn_width * (UV.y - 0.5);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float get_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = cell.x + cell.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}

void fragment() {
	float across = UV.y * 2.0 - 1.0;
	float edge = 1.0 - across * across;
	float alpha = opacity * edge * edge;

	if (wispiness > 0.01) {
		// Long threads that pull apart with age.
		float threads = get_noise(vec2(flown * 0.9 + seed * 50.0, across * 2.6 + ribbon * 13.0)) * 0.65
				+ get_noise(vec2(flown * 2.7 + seed * 90.0, across * 5.0 + ribbon * 29.0)) * 0.35;
		float gap = sqrt(clamp(life, 0.0, 1.0)) * 0.85;
		float torn = smoothstep(gap - 0.3, gap + 0.3, threads);
		alpha *= mix(1.0, torn, breakup * wispiness);
	}
	ALBEDO = color;
	ALPHA = alpha;
}
