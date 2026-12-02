shader_type canvas_item;
// 演武场召唤物的阵营淡色：我方略偏淡蓝，敌方略偏淡红（叠加在原配色上，不改变明暗）。
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.04) {
		discard;
	}
	COLOR = vec4(c.rgb * tint.rgb, c.a);
}
