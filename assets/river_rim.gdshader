shader_type canvas_item;
varying vec4 tint;
varying float world_x;
void vertex() {
	tint = COLOR;
	world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}
void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	float side = sign(690.0 - world_x) * sign(dFdx(UV.x));
	float neighbor = texture(TEXTURE, UV + TEXTURE_PIXEL_SIZE * vec2(side, -1.0)).a;
	float edge = clamp(texel.a - neighbor, 0.0, 1.0);
	COLOR = vec4(mix(texel.rgb, vec3(1.0, 0.78, 0.48), edge * 0.63), texel.a) * tint;
}
