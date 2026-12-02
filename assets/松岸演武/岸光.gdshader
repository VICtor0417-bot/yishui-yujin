shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pine_mask : filter_linear, repeat_disable;
uniform vec2 follow = vec2(0.0);
void fragment(){
	float pine=texture(pine_mask,UV).r;
	float near_depth=smoothstep(.65,.96,UV.y);
	float depth=max(pine*.86,max(near_depth,.16));
	vec2 uv=clamp(UV+follow*depth,vec2(.0006),vec2(.9994));
	float water=smoothstep(.585,.61,uv.y)*(1.-smoothstep(.69,.72,uv.y))*(1.-pine)*(1.-smoothstep(.53,.74,uv.x));
	uv.x+=water*.0009*sin(uv.y*425.-TIME*1.5+uv.x*13.);
	vec3 art=texture(TEXTURE,uv).rgb;
	float crest=smoothstep(.59,.90,sin(uv.y*540.+sin(uv.x*48.+TIME*.85)));
	float glint=water*crest*smoothstep(.37,.65,art.b)*(.5+.5*sin(uv.x*57.+TIME*1.35));
	float dawn=exp(-length((uv-vec2(.09,.50))*vec2(4.,5.))*3.);
	float luminance=dot(art,vec3(.299,.587,.114));
	art*=mix(.84,.94,smoothstep(.20,.88,luminance));
	COLOR=vec4(art+vec3(1.,.78,.46)*(dawn*.065+glint*.075),1.);
}
