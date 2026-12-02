shader_type canvas_item;
// Ink blot / stain spreading with `progress`, with a darker wet rim and a
// cloudy body. inner_fade > 0 leaves the centre paler (a ring of ink).
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.07, 0.06, 0.055, 0.9);
uniform float progress : hint_range(0.0, 1.5) = 1.0;
uniform float seed = 0.0;
uniform float soft = 0.12;
uniform float rim = 0.35;
uniform float lobes = 1.0;
uniform float inner_fade = 0.0;
uniform float base_radius = 0.72;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float s = seed * 3.3;
	float r = length(p);
	vec2 dir = r > 0.0001 ? p / r : vec2(1.0, 0.0);
	float n = ink_fbm(dir * 1.7 + s);
	float n2 = ink_fbm(p * 3.0 + s + 7.0);
	float radius = progress * (base_radius + (n - 0.5) * 0.55 * lobes) + (n2 - 0.5) * 0.14 * lobes * progress;
	float a = 1.0 - smoothstep(radius - soft, radius, r);
	float rim_m = smoothstep(radius - soft * 2.6, radius - soft * 0.6, r) * a;
	float inner = mix(1.0, smoothstep(0.0, max(radius, 0.001), r), inner_fade);
	float dens = 0.72 + 0.28 * ink_fbm3(p * 4.0 + s);
	float alpha = a * mix(dens * inner, 1.0, rim * rim_m);
	COLOR = vec4(color.rgb, color.a * clamp(alpha, 0.0, 1.0));
}
