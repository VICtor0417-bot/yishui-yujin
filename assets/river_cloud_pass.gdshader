shader_type canvas_item;
#include "res://assets/river_wave.gdshaderinc"
uniform sampler2D cloud_loop : source_color, filter_nearest, repeat_disable;
void fragment() {
	vec2 uv = UV - vec2(0.011*sin(TIME*.034),0.001*sin(TIME*.051));
	vec4 cloud = loop_sample(cloud_loop,vec2(uv.x,uv.y/0.4),TIME*.85);
	COLOR = vec4(cloud.rgb,cloud.a*texture(ridge_opening,UV).r*(1.0-step(.4,uv.y)));
}
