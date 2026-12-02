shader_type canvas_item;
render_mode unshaded;
// Full-screen post process (screen texture): colour grade, paper grain,
// vignette. Animated params are tweened by Stage.set_grade().
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 shade : source_color = vec4(1.0);
uniform float desat = 0.0;
uniform float contrast = 1.0;
uniform float bright = 0.0;
uniform float vignette = 0.3;
uniform vec4 vcolor : source_color = vec4(0.04, 0.035, 0.03, 1.0);
uniform float grain = 0.03;
uniform float sepia = 0.0;
uniform float keep_red = 0.0;
uniform float paper = 0.06;
uniform float pulse = 0.0;          // red heartbeat edge (low hp / tension)
uniform float aberration = 0.0;     // chromatic split on big hits

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c;
	if (aberration > 0.0) {
		vec2 dir = (uv - 0.5) * aberration * 0.012;
		c.r = texture(screen_tex, uv + dir).r;
		c.g = texture(screen_tex, uv).g;
		c.b = texture(screen_tex, uv - dir).b;
	} else {
		c = texture(screen_tex, uv).rgb;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float redness = clamp((c.r - max(c.g, c.b)) * 3.0, 0.0, 1.0);
	c = mix(c, vec3(l), desat * (1.0 - keep_red * redness));
	vec3 sep = vec3(l) * vec3(1.08, 0.95, 0.76) + vec3(0.03, 0.02, 0.0);
	c = mix(c, sep, sepia * (1.0 - keep_red * redness * 0.6));
	c = (c - 0.5) * contrast + 0.5 + bright;
	c *= shade.rgb;
	// Paper fibre: low-frequency blotches plus fine grain.
	vec2 fp = FRAGCOORD.xy;
	float blot = noise(fp * 0.011) * 0.6 + noise(fp * 0.037) * 0.4;
	c *= 1.0 - paper * (blot - 0.5);
	float g = hash(fp + vec2(fract(TIME * 7.13) * 91.0, fract(TIME * 3.7) * 57.0)) - 0.5;
	c += g * grain;
	vec2 q = uv - 0.5;
	q.x *= 1.3;
	float v = smoothstep(0.32, 0.92, length(q) * 1.45);
	c = mix(c, vcolor.rgb, v * vignette);
	if (pulse > 0.0) {
		float edge = smoothstep(0.45, 1.0, length(q) * 1.5);
		c = mix(c, vec3(0.45, 0.02, 0.02), edge * pulse);
	}
	COLOR = vec4(c, 1.0);
}
