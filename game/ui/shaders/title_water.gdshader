shader_type canvas_item;
// Title water: horizontal ripple displacement that grows toward the viewer
// and slow glints sliding over the bright (moonlit) parts of the texture.
uniform float amp = 1.3;
uniform float glint = 0.22;
uniform float speed = 1.0;

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float depth = clamp(UV.y, 0.0, 1.0);
	float t = TIME * speed;
	float w = sin(px.y * 0.85 + t * 1.3) * 0.6 + sin(px.y * 0.37 - t * 0.8 + px.x * 0.013) * 0.4;
	vec2 uv = UV + vec2(w * amp * (0.35 + depth * 1.4) * TEXTURE_PIXEL_SIZE.x, 0.0);
	vec4 c = texture(TEXTURE, uv);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float g = sin(px.x * 0.11 + t * 1.9 + sin(px.y * 0.5 + t) * 2.0) * sin(px.y * 0.9 - t * 1.4);
	c.rgb += glint * smoothstep(0.55, 1.0, g) * smoothstep(0.4, 0.85, l);
	COLOR = c * COLOR;
}
