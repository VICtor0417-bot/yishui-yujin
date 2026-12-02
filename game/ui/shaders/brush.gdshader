shader_type canvas_item;
// Dry-brush stroke used for menu highlights, rules and HUD bars.
// Put it on a ColorRect and keep `rect_size` equal to the rect size (px).
//   fill / trail / back colours turn the stroke into a value bar.
//   center_out = 1 makes a symmetric bar that fills from the middle (posture).
//   reveal sweeps the stroke in from the left (or from the centre) with a wet,
//   ragged front. use_mask = 1 takes the stroke shape from mask_tex alpha.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform vec2 rect_size = vec2(300.0, 24.0);
uniform vec4 fill_color : source_color = vec4(0.10, 0.09, 0.08, 0.9);
uniform vec4 trail_color : source_color = vec4(0.92, 0.86, 0.74, 0.7);
uniform vec4 back_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float trail : hint_range(0.0, 1.0) = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float center_out = 0.0;
uniform float seed = 0.0;
uniform float dry : hint_range(0.0, 1.0) = 0.45;
uniform float thickness : hint_range(0.05, 0.5) = 0.38;
uniform float taper : hint_range(0.0, 1.0) = 0.55;
uniform float rough : hint_range(0.0, 2.0) = 1.0;
uniform float glow = 0.0;
uniform float use_mask = 0.0;
uniform sampler2D mask_tex : filter_linear, repeat_disable;

float along(vec2 uv) {
	return center_out > 0.5 ? abs(uv.x - 0.5) * 2.0 : uv.x;
}

float stroke_shape(vec2 uv, vec2 px, float s) {
	float ax = along(uv);
	float head = center_out > 0.5 ? 1.0 : smoothstep(0.0, 0.07, uv.x);
	float tail = 1.0 - taper * smoothstep(0.5, 1.0, ax);
	float wob = (ink_noise(vec2(px.x / 70.0 + s, s * 0.7)) - 0.5) * 0.16;
	float hw = thickness * (mix(0.66, 1.0, head) * tail + wob);
	float er = rough * 0.10;
	float nt = (ink_fbm(vec2(px.x / 11.0 + s, 3.1 + s)) - 0.5) * er;
	float nb = (ink_fbm(vec2(px.x / 11.0 + s, 7.7 + s)) - 0.5) * er;
	float c = 0.5 + (ink_noise(vec2(px.x / 230.0 + s, 1.3)) - 0.5) * 0.07;
	float top = c - hw + nt;
	float bot = c + hw + nb;
	float aa = 1.0 / max(rect_size.y, 1.0);
	float m = smoothstep(top - aa, top + aa, uv.y) * (1.0 - smoothstep(bot - aa, bot + aa, uv.y));
	// blunt, slightly ragged head and frayed tail (each bristle row ends elsewhere)
	float row = ink_noise(vec2(s * 2.0, px.y / 2.2));
	float px_x = 1.0 / max(rect_size.x, 1.0);
	float start = px_x * (2.0 + 9.0 * row);
	float endx = 1.0 - px_x * (2.0 + 26.0 * ink_noise(vec2(s * 3.0 + 9.0, px.y / 1.8)) * (0.3 + taper));
	if (center_out > 0.5) {
		m *= 1.0 - smoothstep(endx - px_x * 3.0, endx, ax);
	} else {
		m *= smoothstep(start, start + px_x * 4.0, uv.x) * (1.0 - smoothstep(endx - px_x * 3.0, endx, uv.x));
	}
	// dry-brush streaks: bristle gaps along the stroke, stronger toward the tail
	float streak = ink_noise(vec2(px.x / 46.0 + s * 5.0, px.y / 1.55 + s));
	float dryness = dry * (0.25 + 0.75 * smoothstep(0.3, 1.0, ax));
	m *= smoothstep(dryness * 0.85 - 0.06, dryness * 0.85 + 0.06, streak + 0.12);
	// ink density: pooled darker at the edges, cloudy inside
	float d = min(uv.y - top, bot - uv.y) / max(2.0 * hw, 0.001);
	float dens = mix(1.0, 0.86, smoothstep(0.0, 0.35, d)) * (0.88 + 0.12 * ink_fbm3(px / 18.0 + s));
	return clamp(m * dens, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 px = uv * rect_size;
	float s = seed * 17.31;
	float m;
	if (use_mask > 0.5) {
		m = texture(mask_tex, uv).a;
	} else {
		m = stroke_shape(uv, px, s);
	}
	float ax = along(uv);
	// reveal sweep with a ragged wet front
	float front = reveal * 1.16 - 0.08;
	float rn = (ink_fbm3(vec2(px.y / 9.0 + s, s)) - 0.5) * 0.08;
	m *= 1.0 - smoothstep(front - 0.03, front + 0.03, ax + rn);
	// value regions (fill, delayed trail, empty track)
	float jag = (ink_noise(vec2(s + 3.3, px.y / 2.5)) - 0.5) * (3.0 / max(rect_size.x, 1.0));
	float f_in = 1.0 - smoothstep(fill - 0.002, fill + 0.002, ax + jag);
	if (fill <= 0.0005) {
		f_in = 0.0;
	}
	float t_in = (1.0 - smoothstep(trail - 0.002, trail + 0.002, ax + jag)) * (1.0 - f_in);
	if (trail <= 0.0005) {
		t_in = 0.0;
	}
	vec4 col = back_color;
	col = mix(col, trail_color, t_in);
	col = mix(col, fill_color, f_in);
	col.rgb += glow * f_in;
	COLOR = vec4(col.rgb, col.a * m);
}
