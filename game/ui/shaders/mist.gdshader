shader_type canvas_item;
// Drifting mist band (two fbm layers sliding past each other).
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.75, 0.80, 0.88, 0.35);
uniform vec2 rect_size = vec2(1280.0, 200.0);
uniform float speed = 6.0;
uniform float scale = 220.0;
uniform float seed = 0.0;
uniform float density = 1.0;
uniform float offset_x = 0.0;

void fragment() {
	vec2 px = UV * rect_size + vec2(offset_x, 0.0);
	float t = TIME;
	float n = ink_fbm(vec2(px.x - t * speed, px.y * 2.2) / scale + seed);
	float n2 = ink_fbm(vec2(px.x + t * speed * 0.6, px.y * 3.0) / (scale * 0.6) + seed + 3.0);
	float band = smoothstep(0.0, 0.4, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float a = smoothstep(0.36, 0.86, n * 0.65 + n2 * 0.45) * band * density;
	COLOR = vec4(color.rgb, color.a * a);
}
