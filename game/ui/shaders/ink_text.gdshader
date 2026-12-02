shader_type canvas_item;
// Ink-bleed reveal for text (Labels / RichTextLabels): glyphs soak in behind
// a ragged front, starting blurred and pale like wet ink, then sharpen.
// Uses local VERTEX coordinates so it works with the font atlas.
//   direction: 0 left->right, 1 top->bottom, 2 centre-out, 3 scattered.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec2 box_size = vec2(400.0, 200.0);
uniform int direction = 0;
uniform float seed = 0.0;
uniform float soft = 0.16;
uniform float bleed = 2.0;
uniform vec4 wet_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 q = lp / max(box_size, vec2(1.0));
	float s = seed * 9.1;
	float d;
	if (direction == 1) {
		d = q.y;
	} else if (direction == 2) {
		d = length((q - 0.5) * vec2(box_size.x / max(box_size.y, 1.0), 1.0)) * 0.9;
	} else if (direction == 3) {
		d = ink_fbm(q * 3.0 + s);
	} else {
		d = q.x;
	}
	float n = (ink_fbm(q * vec2(4.0, 3.0) + s) - 0.5) * 0.45;
	float t = mix(-0.24 - soft, 1.24 + soft * 0.4, progress);
	float m = smoothstep(d + n - soft, d + n + soft * 0.4, t);
	vec4 tex = texture(TEXTURE, UV);
	float a = tex.a;
	if (bleed > 0.0 && m < 0.999) {
		vec2 o = TEXTURE_PIXEL_SIZE * bleed * (1.0 - m);
		float b = (texture(TEXTURE, UV + vec2(o.x, 0.0)).a + texture(TEXTURE, UV - vec2(o.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, o.y)).a + texture(TEXTURE, UV - vec2(0.0, o.y)).a) * 0.25;
		a = mix(a, max(a * 0.7, b * 0.75), 1.0 - m);
	}
	vec4 c = COLOR;
	c.rgb = mix(c.rgb, wet_color.rgb, wet_color.a * (1.0 - m));
	COLOR = vec4(c.rgb, c.a * a * m);
}
