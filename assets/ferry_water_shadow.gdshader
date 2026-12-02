shader_type canvas_item;
uniform float water_clock=0.;
varying vec2 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}
void fragment(){
	float depth=world.y-(616.+2.*sin(world.x*.024+water_clock*1.6)+.8*sin(world.x*.067-water_clock*1.1));
	float ripples=sin(world.y*.69+water_clock*1.6+sin(world.x*.023));
	vec2 uv=UV+vec2(ripples*mix(.001,.009,smoothstep(0.,35.,depth)),0.);
	float coverage=texture(TEXTURE,uv).a;
	COLOR=vec4(.19,.12,.17,coverage*smoothstep(-1.,3.,depth)*exp(-max(depth,0.)*.060)*(.38+.15*ripples));
}
