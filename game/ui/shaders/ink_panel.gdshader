shader_type canvas_item;
// Soft ink-wash panel with ragged, feathered brush edges. Put it on a
// ColorRect and keep rect_size equal to the rect size (px).
//   feather: per-edge feather width in px (left, top, right, bottom); 0 = hard.
//   progress < 1 spreads the wash out from the centre.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform vec2 rect_size = vec2(800.0, 200.0);
uniform vec4 color : source_color = vec4(0.07, 0.063, 0.055, 0.82);
uniform vec4 feather = vec4(60.0, 40.0, 60.0, 0.0);
uniform float rough = 1.0;
uniform float seed = 0.0;
uniform float wash = 0.22;
uniform float grain = 0.06;
uniform float progress = 1.0;

float edge_alpha(float d, float f, float n) {
	if (f <= 0.0) {
		return 1.0;
	}
	float dd = d + (n - 0.5) * f * 0.9 * rough;
	return smoothstep(0.0, f, dd);
}

void fragment() {
	vec2 px = UV * rect_size;
	float s = seed * 11.7;
	float nl = ink_fbm(vec2(px.y / 38.0 + s, 1.0));
	float nr = ink_fbm(vec2(px.y / 38.0 + s, 5.0));
	float nt = ink_fbm(vec2(px.x / 46.0 + s, 9.0));
	float nb = ink_fbm(vec2(px.x / 46.0 + s, 13.0));
	float a = edge_alpha(px.x, feather.x, nl);
	a *= edge_alpha(px.y, feather.y, nt);
	a *= edge_alpha(rect_size.x - px.x, feather.z, nr);
	a *= edge_alpha(rect_size.y - px.y, feather.w, nb);
	float cloud = ink_fbm(px / 150.0 + s);
	a *= mix(1.0 - wash, 1.0, cloud);
	a *= 1.0 - grain * ink_noise(px / 1.7 + s);
	if (progress < 0.999) {
		float asp = rect_size.x / max(rect_size.y, 1.0);
		vec2 c = (UV - 0.5) * vec2(asp, 1.0);
		float r = length(c) / (0.5 * length(vec2(asp, 1.0)));
		float n = ink_fbm(UV * 5.0 + s) * 0.35;
		a *= 1.0 - smoothstep(progress * 1.45 - 0.1, progress * 1.45 + 0.05, r + n);
	}
	COLOR = vec4(color.rgb, color.a * a);
}
