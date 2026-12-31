shader_type spatial;

// Wet asphalt that shows the planar mirror render (scripts/road_mirror.gd).
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform vec4 asphalt_color : source_color = vec4(0.2, 0.21, 0.23, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.22;
uniform float reflect_strength : hint_range(0.0, 2.0) = 0.7;

void fragment() {
	ALBEDO = asphalt_color.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.6;
	// Stronger reflection at grazing angles, as a wet surface behaves.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 mirror = texture(mirror_tex, SCREEN_UV).rgb;
	EMISSION = mirror * reflect_strength * (0.25 + 0.75 * fresnel);
}
