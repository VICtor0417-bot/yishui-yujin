shader_type canvas_item;
// Low-health vignette: blood-red ink creeping in from the screen edges.
#include "res://game/ui/shaders/ink_common.gdshaderinc"

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse = 0.0;
uniform vec4 color : source_color = vec4(0.40, 0.03, 0.02, 1.0);
uniform vec2 rect_size = vec2(1280.0, 720.0);

void fragment() {
	float asp = rect_size.x / max(rect_size.y, 1.0);
	vec2 p = (UV - 0.5) * vec2(asp, 1.0);
	float r = length(p) / (0.5 * length(vec2(asp, 1.0)));
	vec2 dir = length(p) > 0.0001 ? normalize(p) : vec2(1.0, 0.0);
	float n = ink_fbm(dir * 2.2 + vec2(TIME * 0.03, 0.0));
	float n2 = ink_fbm(UV * vec2(9.0, 5.0) + TIME * 0.02);
	float edge = 1.04 - intensity * 0.46 - pulse * 0.06 + (n - 0.5) * 0.36 + (n2 - 0.5) * 0.12;
	float a = smoothstep(edge - 0.1, edge + 0.24, r);
	COLOR = vec4(color.rgb * (0.75 + 0.45 * n2), a * clamp(intensity * 1.15, 0.0, 0.9));
}
