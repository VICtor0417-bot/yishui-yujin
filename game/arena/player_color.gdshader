shader_type canvas_item;
render_mode unshaded;
// 演武场的荆轲：背景是淡墨纸色，原色容易糊进背景里，这里做一点提饱和 + 暖色偏。
uniform float saturation : hint_range(0.5, 2.0) = 1.38;
uniform vec3 warm : source_color = vec3(1.05, 1.0, 0.93);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.04) {
		discard;
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(vec3(l), c.rgb, saturation) * warm;
	COLOR = vec4(col, c.a);
}
