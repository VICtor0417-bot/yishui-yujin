shader_type canvas_item;
// Worn vermilion seal (square or round) — procedural fallback when
// res://assets/ui/seal_*.png are not available. Characters are drawn on top
// by a Label (paper colour) so the seal reads as a 白文印.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.659, 0.125, 0.11, 1.0);
uniform float round_shape = 0.0;
uniform float seed = 0.0;
uniform float wear = 0.5;
uniform float border = 0.0;
uniform float stamp = 1.0;
uniform vec2 rect_size = vec2(64.0, 64.0);

void fragment() {
	vec2 uv = UV;
	vec2 p = uv - 0.5;
	float s = seed * 5.7;
	float n = ink_fbm(uv * 6.0 + s);
	float d;
	if (round_shape > 0.5) {
		d = 0.5 - length(p);
	} else {
		vec2 q = 0.5 - abs(p);
		d = min(q.x, q.y);
		// slightly rounded corners
		vec2 k = max(vec2(0.06) - q, vec2(0.0));
		d = min(d, 0.06 - length(k));
	}
	d += (n - 0.5) * 0.045;
	float aa = 1.6 / max(rect_size.x, 1.0);
	float shape = smoothstep(0.0, aa, d);
	if (border > 0.0) {
		float inner = 0.07;
		float line = smoothstep(inner - aa, inner, d) * (1.0 - smoothstep(inner + border, inner + border + aa, d));
		shape *= 1.0 - line;
	}
	float sp = ink_noise(uv * rect_size / 2.4 + s);
	float patch = ink_fbm(uv * 3.2 + s + 4.0);
	float near_edge = 1.0 - smoothstep(0.0, 0.12, d);
	float holes = 1.0 - smoothstep(0.08 * wear, 0.13 * wear + 0.01, sp - near_edge * 0.08 * wear);
	float worn = 1.0 - smoothstep(0.26 * wear, 0.26 * wear + 0.07, patch);
	float keep = 1.0 - max(holes, worn) * 0.92;
	float dens = 0.84 + 0.16 * ink_fbm3(uv * 9.0 + s);
	COLOR = vec4(color.rgb * (0.9 + 0.1 * dens), color.a * shape * keep * stamp * mix(0.9, 1.0, dens));
}
