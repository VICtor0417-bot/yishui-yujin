shader_type canvas_item;
uniform vec4 ambient : source_color = vec4(1.);
uniform float silhouette=0.;
uniform vec4 rim : source_color = vec4(.65,.75,.88,1.);
varying vec4 tint;
void vertex(){ tint=COLOR; }
void fragment(){
	vec4 texel=texture(TEXTURE,UV);
	float lum=dot(texel.rgb,vec3(.30,.59,.11));
	vec3 cloth=mix(vec3(lum),texel.rgb,.87);
	vec3 cool=vec3(.396,.506,.671);
	vec3 sand=vec3(.549,.596,.714);
	cloth=mix(cloth,cool,.12*(1.-smoothstep(.18,.73,lum)));
	cloth=mix(cloth,sand,.055);
	cloth*=mix(.74,.96,smoothstep(.18,.92,lum));
	float edge=1.-texture(TEXTURE,UV-vec2(0.,TEXTURE_PIXEL_SIZE.y)).a;
	cloth=mix(cloth*ambient.rgb,vec3(.032,.048,.078)+lum*.032,silhouette);
	cloth+=rim.rgb*edge*(.06+.30*silhouette);
	COLOR=vec4(cloth,texel.a)*tint;
}
