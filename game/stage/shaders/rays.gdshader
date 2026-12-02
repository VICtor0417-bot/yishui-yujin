shader_type canvas_item;
render_mode blend_add, unshaded;
// Soft god rays falling from the upper side of the view.
uniform float intensity = 0.6;
uniform vec4 ray_color : source_color = vec4(1.0, 0.88, 0.66, 1.0);
uniform float angle = 0.32;
uniform float origin_x = 0.18;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	vec2 uv = UV;
	// Distance along the ray direction from the origin above the view.
	vec2 o = vec2(origin_x, -0.25);
	vec2 d = uv - o;
	float ang = atan(d.x, d.y);
	float r = length(d);
	float rays = noise1(ang * 22.0 + TIME * 0.12) * 0.6 + noise1(ang * 47.0 - TIME * 0.2) * 0.4;
	rays = smoothstep(0.42, 0.95, rays);
	float fall = smoothstep(1.35, 0.15, r) * smoothstep(0.0, 0.35, r);
	float flicker = 0.85 + 0.15 * sin(TIME * 0.7 + ang * 3.0);
	float a = rays * fall * intensity * flicker * 0.28;
	COLOR = vec4(ray_color.rgb, a);
}
