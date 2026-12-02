shader_type canvas_item;
// Backdrop layer: optional water shimmer below `water_from` (uv.y inside the
// layer image), optional depth-of-field softness for far painted layers and a
// gentle aerial haze.
uniform float softness = 0.0;
uniform float water = 0.0;
uniform float water_from = 0.0;
uniform float pixel_art = 0.0;
uniform vec4 haze_color : source_color = vec4(0.8, 0.82, 0.86, 1.0);
uniform float haze = 0.0;

void fragment() {
	vec2 uv = UV;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float w = water * step(water_from, uv.y);
	float depth_in_water = clamp((uv.y - water_from) / max(1.0 - water_from, 0.001), 0.0, 1.0);
	if (w > 0.0) {
		float row = uv.y / px.y;
		if (pixel_art > 0.5) {
			row = floor(row * 0.5);
			float wob = sin(row * 0.9 + TIME * 1.7) + 0.6 * sin(row * 2.3 - TIME * 2.6);
			uv.x += floor(wob * (0.6 + depth_in_water * 1.2) + 0.5) * px.x * w;
		} else {
			uv.x += sin(row * 0.255 + TIME * 1.4) * px.x * (0.5 + depth_in_water * 1.6) * w;
		}
	}
	vec4 c = texture(TEXTURE, uv);
	if (softness > 0.0) {
		vec2 d = px * softness;
		vec4 blur = (texture(TEXTURE, uv + d) + texture(TEXTURE, uv - d)
			+ texture(TEXTURE, uv + vec2(d.x, -d.y)) + texture(TEXTURE, uv + vec2(-d.x, d.y))) * 0.25;
		c = mix(c, blur, min(softness * 0.6, 0.5));
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	if (w > 0.0) {
		float glint = max(0.0, sin(uv.y / px.y * 0.27 + uv.x * 58.0 + TIME * 1.4));
		glint *= max(0.0, sin(uv.x / px.x * 0.031 - TIME * 0.7 + uv.y * 9.0));
		c.rgb += w * 0.05 * glint * smoothstep(0.35, 0.8, l);
	}
	c.rgb = mix(c.rgb, haze_color.rgb, haze * c.a);
	COLOR = c * COLOR;
}
