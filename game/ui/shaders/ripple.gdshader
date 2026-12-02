shader_type canvas_item;
// Water reflection for silhouettes (works with atlas frames: uses local VERTEX).
// Put on a sprite inside a parent flipped with scale.y = -1.
uniform vec4 tint : source_color = vec4(0.08, 0.10, 0.14, 0.4);
uniform float amp = 1.6;
uniform float freq = 0.32;
uniform float fade_len = 90.0;
uniform float origin_y = 0.0;
uniform float sheen = 0.0;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float w = sin(lp.y * freq + TIME * 2.1) * amp + sin(lp.y * freq * 2.7 - TIME * 3.3) * amp * 0.4;
	vec4 c = texture(TEXTURE, UV + vec2(w * TEXTURE_PIXEL_SIZE.x, 0.0));
	float band = 0.62 + 0.38 * sin(lp.y * 1.05 - TIME * 1.7);
	float fade = 1.0 - clamp(abs(lp.y - origin_y) / max(fade_len, 1.0), 0.0, 1.0);
	vec3 rgb = mix(tint.rgb, c.rgb, sheen);
	COLOR = vec4(rgb, c.a * tint.a * band * fade);
}
