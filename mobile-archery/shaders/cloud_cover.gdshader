shader_type canvas_item;

// Clouds that close over the screen from both sides.
//
// Two banks of clouds slide in, and the right one ends up in front of the left one. Each is a heap of
// puffs on a jittered grid, lit from above, with smaller ones on top of the large ones. It is a single
// pass without textures.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
// Of the screen, set by the script.
uniform vec2 size = vec2(1080.0, 1920.0);
uniform float cloud_size : hint_range(20.0, 1000.0) = 300.0;
uniform vec3 light : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 shade : source_color = vec3(0.6, 0.72, 0.9);
// How far the edge of a bank sticks out and in, in clouds.
uniform float ragged : hint_range(0.0, 3.0) = 1.0;
// How strong the small puffs look.
uniform float detail : hint_range(0.0, 2.0) = 0.6;
// Low values melt the puffs together, high ones keep them apart.
uniform float crispness : hint_range(1.0, 30.0) = 7.0;

const vec3 LIGHT_FROM = vec3(-0.36, -0.75, 0.55);
// Largest puff, compared to the grid it is on.
const float LARGEST = 1.0;
// How far a bank reaches past the middle at least, in clouds.
const float OVERLAP = 0.9;


vec3 random(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}


// How far a bank reaches at a height.
float get_edge(float height, float front) {
	return front + (sin(height * 1.3 + 0.7) * 0.6 + sin(height * 2.9) * 0.4) * ragged;
}


// How the puffs of one grid look at a point: xyz is the way they face, w how solid they are. Only those
// with their middle inside of the bank are there. The offset keeps two grids from lining up.
vec4 get_puffs(vec2 point, float grid, float offset, float front) {
	vec2 at = point / grid + offset;
	vec2 cell = floor(at);
	vec3 facing = vec3(0.0);
	float weights = 0.0;
	float solid = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 neighbor = cell + vec2(float(x), float(y));
			vec3 roll = random(neighbor);
			vec2 middle = neighbor + 0.5 + (roll.xy - 0.5) * 0.6;
			vec2 place = (middle - offset) * grid;
			float inside = get_edge(place.y, front) - place.x;
			if (inside <= 0.0) {
				continue;
			}
			// Puffs right at the edge of the bank are a bit smaller.
			float radius = (0.76 + (LARGEST - 0.76) * roll.z) * mix(0.72, 1.0, min(inside, 1.0));
			vec2 away = (at - middle) / radius;
			float rise = 1.0 - dot(away, away);
			if (rise <= 0.0) {
				continue;
			}
			rise = sqrt(rise);
			float weight = exp(crispness * (rise * radius + roll.z * 0.4));
			facing += vec3(away, rise) * weight;
			weights += weight;
			solid = max(solid, rise);
		}
	}
	return vec4(facing / max(weights, 0.0001), solid);
}


// A bank that comes in from x = 0 and reaches to about front.
vec4 get_bank(vec2 point, float front) {
	// Behind the last puffs there is nothing to draw.
	if (point.x > front + ragged + LARGEST) {
		return vec4(0.0);
	}
	vec4 large = get_puffs(point, 1.0, 0.0, front);
	vec4 small = get_puffs(point, 0.42, 12.7, front + 0.25);
	float alpha = smoothstep(0.0, 0.3, max(large.w, small.w * 0.8));
	vec3 facing = normalize(large.xyz + vec3(small.xy * detail, 0.35));
	float lit = dot(facing, normalize(LIGHT_FROM)) * 0.5 + 0.5;
	// Gaps deep inside of the bank are in the shade.
	float deep = smoothstep(1.5, 3.0, get_edge(point.y, front) - point.x);
	vec3 color = mix(shade, light, smoothstep(0.3, 0.92, lit) * mix(1.0, alpha, deep));
	return vec4(color, max(alpha, deep));
}


void fragment() {
	vec2 point = UV * size / cloud_size;
	float width = size.x / cloud_size;
	// Closed, both banks reach past the middle, so that nothing shows between them.
	float front = width * 0.5 + ragged + OVERLAP;
	// Open, they are just out of sight.
	float moved = (front + ragged + LARGEST) * (1.0 - amount);
	vec4 right = get_bank(vec2(width - point.x + moved, point.y + 20.0), front);
	vec4 left = vec4(0.0);
	if (right.a < 1.0) {
		left = get_bank(vec2(point.x + moved, point.y), front);
	}
	COLOR.a = right.a + left.a * (1.0 - right.a);
	COLOR.rgb = (right.rgb * right.a + left.rgb * left.a * (1.0 - right.a)) / max(COLOR.a, 0.0001);
}
