shader_type spatial;
// Boulders and cliffs. Vertex color RGB is how much light reaches a point, alpha how much moss grows
// there. Moss shows the grass texture, so the top of a cliff goes over into the ground behind it.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
/** Above 1 for rock that is lighter than its texture. */
uniform float brightness : hint_range(0.0, 3.0, 0.01) = 1.25;
uniform float roughness : hint_range(0.0, 1.0, 0.01) = 0.95;
/** How much the sun shines on the rock. Fades out where little light reaches, such as in a cave. */
uniform float shine : hint_range(0.0, 1.0, 0.01) = 0.5;

group_uniforms moss;
uniform sampler2D moss_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 moss_tint : source_color = vec3(1.0);
/** How much moss grows wherever it can. */
uniform float moss_amount : hint_range(0.0, 1.0, 0.01) = 1.0;

void fragment() {
	vec3 rock = texture(albedo_map, UV).rgb;
	vec3 color = rock * tint * brightness;
	float moss = COLOR.a * moss_amount;
	if (moss > 0.01) {
		// Moss starts in the dark cracks and covers the bright parts last.
		float cover = smoothstep(rock.g * 1.6, rock.g * 1.6 + 0.25, moss);
		color = mix(color, texture(moss_map, UV).rgb * moss_tint, cover);
	}
	ALBEDO = color * COLOR.rgb;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = roughness;
	// The game has no shadows, so the sun would even shine on the roof of a cave. Blue leaves out the
	// light of torches.
	SPECULAR = shine * smoothstep(0.6, 0.95, COLOR.b);
}
