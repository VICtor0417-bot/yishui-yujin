uniform sampler2D water_loop : source_color, filter_nearest, repeat_disable;
vec2 loop_tile(vec2 uv, float frame) {
	return (vec2(mod(frame,4.0),floor(frame/4.0)) + clamp(uv,vec2(0.0007,0.0053),vec2(0.9993,0.9947))) * 0.25;
}
vec4 loop_sample(sampler2D sheet, vec2 uv, float phase) {
	float frame = mod(floor(phase),16.0);
	return mix(texture(sheet,loop_tile(uv,frame)),texture(sheet,loop_tile(uv,mod(frame+1.0,16.0))),fract(phase));
}
uniform float sun_x = 0.5235;
uniform sampler2D ridge_opening : filter_linear, repeat_disable;

float sunlight_visible() {
	float visible = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 offset = vec2(float(i%3)-1.0,float(i/3)-1.0) * vec2(4.0/720.0,4.0/240.0);
		visible += texture(ridge_opening,vec2(sun_x,0.480)+offset).r/9.0;
	}
	return visible;
}

vec3 river_color(vec3 base, vec2 uv, float clock) {
	if (uv.y < 0.6) { return base; }
	vec2 local = vec2(uv.x,(uv.y-0.6)/0.4);
	float reach = mix(0.026,0.080,local.y);
	float shift = sun_x-0.5235;
	float area = 1.0-smoothstep(reach,reach+0.055,abs(uv.x-(0.5235+shift*.5)));
	local.x -= shift * area;
	vec3 river = loop_sample(water_loop,local,clock*4.0).rgb;
	float band = 1.0-smoothstep(reach*.55,reach,abs(local.x-.5235));
	vec3 shade = loop_sample(water_loop,local+vec2(reach*1.6,0.0),clock*4.0).rgb;
	return mix(river,shade,band*(1.0-sunlight_visible()));
}