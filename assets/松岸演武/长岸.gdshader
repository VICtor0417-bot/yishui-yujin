shader_type canvas_item;
uniform float softness=0.;
uniform float water=0.;
void fragment(){
	vec2 uv=UV;
	if(water>0.) uv.x+=sin(uv.y*163.+TIME*1.4)*TEXTURE_PIXEL_SIZE.x*.65;
	vec4 c=texture(TEXTURE,uv);
	vec2 d=TEXTURE_PIXEL_SIZE*softness;
	vec4 blur=(texture(TEXTURE,uv+d)+texture(TEXTURE,uv-d)+texture(TEXTURE,uv+vec2(d.x,-d.y))+texture(TEXTURE,uv+vec2(-d.x,d.y)))*.25;
	c=mix(c,blur,min(softness*.60,.50));
	float l=dot(c.rgb,vec3(.299,.587,.114));
	c.rgb*=mix(.84,.94,smoothstep(.20,.88,l));
	c.rgb+=water*.022*max(0.,sin(uv.y*171.+uv.x*58.+TIME*1.4))*smoothstep(.46,.74,l);
	COLOR=c;
}
