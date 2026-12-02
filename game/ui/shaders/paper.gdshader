shader_type canvas_item;
// Aged rice paper: cloudy tone, fibres, fine grain, browned edges and an
// optional deckled (torn) edge. `scroll` offsets the pattern vertically.
// With use_tex = 1 the tileable paper_tex (res://assets/ui/paper.png) is blended in.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform vec4 paper_color : source_color = vec4(0.914, 0.875, 0.784, 1.0);
uniform vec4 paper_dark : source_color = vec4(0.847, 0.796, 0.690, 1.0);
uniform float seed = 0.0;
uniform float age = 0.55;
uniform float deckle = 0.0;
uniform float alpha = 1.0;
uniform float scroll = 0.0;
uniform float use_tex = 0.0;
uniform sampler2D paper_tex : filter_linear, repeat_enable;
uniform float tex_px = 512.0;

void fragment() {
	vec2 px = UV * rect_size;
	vec2 tp = px + vec2(0.0, scroll);
	float s = seed * 7.3;
	float cloud = ink_fbm(tp / 260.0 + s);
	vec3 col = mix(paper_color.rgb, paper_dark.rgb, smoothstep(0.35, 0.8, cloud) * 0.85);
	float f1 = ink_noise(vec2(tp.x / 90.0, tp.y / 1.3) + s);
	float f2 = ink_noise(vec2(tp.x / 1.4, tp.y / 70.0) + s + 31.0);
	float fib = smoothstep(0.80, 0.96, f1) * 0.45 + smoothstep(0.84, 0.97, f2) * 0.3;
	col -= vec3(0.05, 0.045, 0.035) * fib;
	float g = ink_noise(tp / 1.15 + s * 3.0);
	col *= 0.968 + 0.045 * g;
	if (use_tex > 0.5) {
		vec3 t = texture(paper_tex, tp / tex_px).rgb;
		col = mix(col, t * (paper_color.rgb / vec3(0.914, 0.875, 0.784)), 0.6);
	}
	vec2 e = min(px, rect_size - px);
	float edge = min(e.x, e.y);
	float vign = 1.0 - smoothstep(0.0, 170.0, edge + (ink_fbm(px / 60.0 + s) - 0.5) * 90.0);
	col *= 1.0 - age * 0.14 * vign;
	col = mix(col, col * vec3(0.93, 0.85, 0.72), age * 0.4 * vign);
	float a = alpha;
	if (deckle > 0.0) {
		float n = ink_fbm(vec2((px.x - px.y) / 7.0, s)) * 0.7 + ink_noise(px / 2.0) * 0.3;
		a *= smoothstep(0.0, deckle * 0.6, edge - n * deckle * 1.3);
	}
	COLOR = vec4(col, a);
}
