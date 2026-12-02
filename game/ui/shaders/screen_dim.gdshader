shader_type canvas_item;
// Pause backdrop: reads the screen, blurs it softly and washes it toward warm
// desaturated ink, with a vignette. `amount` animates the whole effect.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float blur = 2.6;
uniform float desat = 0.82;
uniform float darken = 0.46;
uniform vec4 tint : source_color = vec4(0.085, 0.075, 0.068, 1.0);

vec3 tap(vec2 uv) {
	return texture(screen_tex, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 ps = SCREEN_PIXEL_SIZE * blur * amount;
	vec3 c = tap(uv) * 0.16;
	float w = 0.16;
	for (int ring = 1; ring <= 3; ring++) {
		float rr = float(ring);
		float k = 0.12 / rr;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785398 + rr * 0.39;
			vec2 o = vec2(cos(ang), sin(ang)) * rr * 1.6;
			c += tap(uv + o * ps) * k;
			w += k;
		}
	}
	c /= w;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 sepia = vec3(l) * vec3(1.05, 0.98, 0.87);
	c = mix(c, sepia, desat * amount);
	c = mix(c, tint.rgb, darken * amount);
	vec2 v = UV - 0.5;
	float vig = smoothstep(0.3, 0.9, length(v * vec2(1.25, 1.0)));
	c *= 1.0 - 0.5 * vig * amount;
	COLOR = vec4(c, 1.0);
}
