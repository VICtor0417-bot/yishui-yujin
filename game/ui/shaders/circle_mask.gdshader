shader_type canvas_item;
// Circular crop with a feathered edge (HUD portrait medallion, round seals).
uniform float feather = 0.05;
uniform float desat = 0.0;
uniform vec4 tone : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float r = length(UV - 0.5) * 2.0;
	float m = 1.0 - smoothstep(1.0 - feather, 1.0, r);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l), desat) * tone.rgb;
	COLOR = vec4(c.rgb, c.a * m) * COLOR;
}
