// Menu-only cinematic overlay: soft vignette + animated film grain.
// Runs once per frame over the 1280x720 UI in the GL Compatibility renderer.
shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.035;
uniform float grain_speed = 14.0;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 centered = SCREEN_UV - vec2(0.5);
	float vignette = smoothstep(0.36, 0.82, length(centered)) * vignette_strength;
	vec2 grain_uv = fract(SCREEN_UV * vec2(720.0, 405.0) + vec2(TIME * grain_speed, TIME * (grain_speed * 0.63)));
	float grain = hash(grain_uv);
	vec3 tint = vec3(0.006, 0.012, 0.026) * (0.35 + 0.65 * grain);
	float alpha = clamp(vignette + grain_strength * grain, 0.0, 1.0);
	COLOR = vec4(tint, alpha);
}
