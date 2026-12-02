shader_type canvas_item;
// Ground mist bands drawn as a world-space strip along the walk line.
// UV.y = 0 top of the strip, 1 bottom. `band` is where the fog is densest.
uniform float density = 0.5;
uniform vec4 fog_color : source_color = vec4(0.82, 0.85, 0.9, 1.0);
uniform float band = 0.62;
uniform float width_px = 3000.0;
uniform float speed = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 p = vec2(UV.x * width_px / 260.0, UV.y * 2.2);
	float t = TIME * 0.045 * speed;
	float n = fbm(p + vec2(t + seed, 0.0));
	float n2 = fbm(p * 1.7 + vec2(-t * 1.6 + seed * 2.0, 3.0));
	float wave = band + (n - 0.5) * 0.35;
	float d = exp(-pow((UV.y - wave) / 0.22, 2.0));
	float wisps = smoothstep(0.32, 0.78, n2);
	float top_fade = smoothstep(0.0, 0.25, UV.y);
	float bottom_fade = 1.0 - smoothstep(0.82, 1.0, UV.y);
	float a = density * d * (0.35 + 0.65 * wisps) * top_fade * bottom_fade;
	COLOR = vec4(fog_color.rgb, clamp(a, 0.0, 0.85) * fog_color.a);
}
