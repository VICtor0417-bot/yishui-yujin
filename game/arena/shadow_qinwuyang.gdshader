shader_type canvas_item;
render_mode unshaded;
// 演武场里的「秦舞阳 · 影」：灰白色的虚影（半透明），没有眼睛/红点；
// 比背景纸色略深一点，保证能看清是一缕人形，而不是完全消失。

uniform vec4 pale_dark : source_color = vec4(0.44, 0.48, 0.54, 1.0);
uniform vec4 pale_light : source_color = vec4(0.84, 0.86, 0.90, 1.0);
uniform float ghost_alpha : hint_range(0.05, 1.0) = 0.84;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.05) {
		discard;
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(pale_dark.rgb, pale_light.rgb, clamp(l * 1.1, 0.0, 1.0));
	COLOR = vec4(col, c.a * ghost_alpha);
}
