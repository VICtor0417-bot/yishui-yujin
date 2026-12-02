shader_type canvas_item;
render_mode blend_add;
// Soft additive radial glow (moon halo, skill-ready shimmer).
uniform vec4 color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float intensity = 0.35;
uniform float power = 2.2;
uniform float flicker = 0.0;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(clamp(1.0 - r, 0.0, 1.0), power);
	float f = 1.0 + flicker * (sin(TIME * 1.3) * 0.5 + sin(TIME * 2.9) * 0.3) * 0.2;
	COLOR = vec4(color.rgb, clamp(a * intensity * f, 0.0, 1.0));
}
