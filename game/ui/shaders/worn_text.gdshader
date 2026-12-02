shader_type canvas_item;
// Breaks up glyphs a little, like characters on a worn seal or old print.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform float wear = 0.4;
uniform float seed = 0.0;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec4 c = COLOR * texture(TEXTURE, UV);
	float n = ink_noise(lp / 1.6 + seed);
	float p = ink_fbm3(lp / 9.0 + seed + 2.0);
	float keep = smoothstep(0.08 * wear, 0.16 * wear + 0.02, n);
	keep *= 1.0 - (1.0 - smoothstep(0.18 * wear, 0.18 * wear + 0.1, p)) * 0.85;
	COLOR = vec4(c.rgb, c.a * keep);
}
