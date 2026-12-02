shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
	vec2 size = vec2(640.0,360.0);
	vec2 sample_uv = (floor(SCREEN_UV * size) + 0.5) / size;
	COLOR = vec4(textureLod(frame,sample_uv,0.0).rgb,1.0);
}
