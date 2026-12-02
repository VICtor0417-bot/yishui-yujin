shader_type canvas_item;
// Fighter sprite shader: hit flash, tint, rim light / outline (boss rim,
// telegraph glint, charge glow, execution mark), chill (frost), ink dissolve.

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float rim : hint_range(0.0, 2.0) = 0.0;
uniform float chill : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float ink : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink_color : source_color = vec4(0.06, 0.05, 0.05, 1.0);

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (rim > 0.0 && c.a < 0.5) {
		float n = texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float edge = clamp(n, 0.0, 1.0);
		if (edge > 0.0) {
			c = vec4(rim_color.rgb, edge * clamp(rim, 0.0, 1.0) * rim_color.a);
		}
	} else {
		c.rgb *= tint.rgb;
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 frost = vec3(lum) * vec3(0.72, 0.92, 1.25) + vec3(0.08, 0.14, 0.24);
		c.rgb = mix(c.rgb, frost, chill * 0.75);
		c.rgb = mix(c.rgb, ink_color.rgb, ink);
		c.rgb = mix(c.rgb, flash_color.rgb, flash);
		if (rim > 1.0) {
			// strong glow: brighten the whole body toward the rim color
			c.rgb = mix(c.rgb, rim_color.rgb, (rim - 1.0) * 0.45);
		}
	}
	if (dissolve > 0.0) {
		vec2 p = UV / px;
		float nz = vnoise(p * 0.11) * 0.65 + vnoise(p * 0.37) * 0.35;
		float edge = smoothstep(dissolve - 0.08, dissolve, nz);
		float burn = smoothstep(dissolve, dissolve + 0.1, nz);
		c.rgb = mix(ink_color.rgb, c.rgb, burn);
		c.a *= edge;
	}
	COLOR = c * vcol;
}
