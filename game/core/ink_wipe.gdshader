shader_type canvas_item;
// Full-screen scene transition. progress 0 = clear, 1 = fully covered.
// mode 0: ink spreading from the left with a ragged, bleeding edge.
// mode 1: plain fade.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform int mode = 0;
uniform vec4 ink_color : source_color = vec4(0.035, 0.032, 0.03, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	if (mode == 1) {
		COLOR = vec4(ink_color.rgb, progress);
	} else {
		vec2 uv = UV;
		float n = fbm(uv * vec2(7.0, 4.0));
		float fine = fbm(uv * vec2(38.0, 22.0));
		float edge = uv.x * 0.72 + n * 0.42 + fine * 0.08;
		float t = progress * 1.42 - 0.12;
		float body = smoothstep(edge - 0.035, edge + 0.01, t);
		// Thin wet rim slightly lighter than the ink body.
		float rim = smoothstep(edge - 0.07, edge - 0.03, t) * (1.0 - body);
		vec3 col = mix(ink_color.rgb, ink_color.rgb + vec3(0.10, 0.09, 0.08), rim);
		COLOR = vec4(col, max(body, rim * 0.55));
	}
}
