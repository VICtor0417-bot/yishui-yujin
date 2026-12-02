shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://assets/river_wave.gdshaderinc"



void fragment() {
	vec2 sun = vec2(sun_x, 0.480);
	vec2 offset_px = (UV - sun) / TEXTURE_PIXEL_SIZE;
	float radius = length(offset_px);
	vec2 direction = offset_px / max(radius, 0.001);
	// Probe the painted sky and rock around the notch. Dark rock blocks the shaft.
	float opening = 0.0;
	for (int i = 0; i < 8; i++) {
		float r = min(radius, 8.0 + float(i) * 1.7);
		vec3 ridge = texture(TEXTURE, sun + direction * r * TEXTURE_PIXEL_SIZE).rgb;
		opening += smoothstep(0.48, 0.86, dot(ridge, vec3(0.30, 0.59, 0.11))) / 8.0;
	}
	float fan = smoothstep(-0.15, 0.45, direction.y);
	float haze = smoothstep(4.0, 18.0, radius) * exp(-radius / 49.0);
	float shore = 1.0 - smoothstep(0.60, 0.69, UV.y);
	float shafts = opening * opening * fan * haze * shore;
	float sky = texture(ridge_opening, UV).r;
	float disc = sky * (1.0 - smoothstep(6.2, 6.8, radius));
	float visible = sunlight_visible();
	float halo = exp(-radius / 12.0);
	// Follow the painted glints; the reflection widens toward the near bank.
	float water = smoothstep(0.600, 0.615, UV.y);
	float width = mix(0.012, 0.055, smoothstep(0.60, 0.92, UV.y));
	float across = (UV.x - sun.x) / width;
	vec3 pigment = river_color(texture(TEXTURE, UV).rgb, UV, TIME);
	float glints = smoothstep(0.42, 0.71, pigment.g) * smoothstep(0.10, 0.31, pigment.g - pigment.b);
	float ripple = 0.94 + 0.06 * sin(UV.y * 470.0 + TIME * 1.3);
	float reflection = water * exp(-across * across) * glints * ripple;
	vec3 sunlight = vec3(1.0, 0.85, 0.57) * (0.90 * disc + visible * (0.25 * halo + 0.52 * shafts));
	COLOR = vec4(sunlight + vec3(1.0, 0.79, 0.46) * (0.47 * reflection * visible), 1.0);
}
