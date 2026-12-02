shader_type canvas_item;
uniform float water_clock = 0.0;
varying vec2 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	float wave = 2.0*sin(world.x*.024+water_clock*1.6) + .8*sin(world.x*.067-water_clock*1.1);
	float depth = world.y - (616.0+wave);
	vec4 hull = COLOR;
	float wet = smoothstep(-3.0,3.0,depth);
	hull.rgb = mix(hull.rgb, hull.rgb*vec3(.67,.62,.68), wet*.72);
	float glint = smoothstep(.16,.80,sin(world.x*.081-water_clock)*.6 + .4*sin(world.x*.043));
	hull.rgb = mix(hull.rgb,vec3(.79,.55,.38),glint*(1.0-smoothstep(.2,1.4,abs(depth)))*.27);
	hull.a *= exp(-max(depth,0.0)*.20)*(1.0-smoothstep(8.,16.,depth));
	COLOR = hull;
}
