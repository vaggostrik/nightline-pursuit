// Gameplay-only speed feel: sparse radial streaks plus an edge darkening that
// ramp up with speed and nitro. One cheap full-screen pass, no texture reads.
shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.6, 0.85, 1.0, 1.0);

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	vec2 p = SCREEN_UV - vec2(0.5);
	p.x *= 1.78;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float segment = floor(angle * 46.0);
	float rnd = hash(segment + floor(TIME * 16.0) * 0.37);
	float inner = 0.30 + (1.0 - intensity) * 0.32;
	float streak = step(0.74, rnd) * smoothstep(inner, 0.95, r);
	float vignette = smoothstep(0.5, 1.05, r) * 0.38;
	COLOR = vec4(tint.rgb, clamp((streak * 0.3 + vignette) * intensity, 0.0, 1.0));
}
