shader_type canvas_item;
uniform vec2 foot_a;
uniform vec2 foot_b;
float ankle(vec2 p,vec2 foot,float n){
	vec2 d=(p-foot-vec2(0.,-4.+n*3.))/vec2(62.,10.);
	return exp(-dot(d,d));
}
void fragment(){
	vec2 p=UV*vec2(960.,106.)+vec2(0.,371.);
	float n=sin(p.x*.033-TIME*.61+sin(p.y*.11))*.55+sin(p.x*.09+p.y*.18-TIME*.87)*.35;
	float wisps=smoothstep(-.63,.72,n);
	float low=exp(-pow(abs(p.y-434.-6.*n)/16.,2.));
	float density=(ankle(p,foot_a,n)+ankle(p,foot_b,n))*.24+low*.055;
	COLOR=vec4(.77,.83,.90,min(.30,density*(.40+.60*wisps)));
}
