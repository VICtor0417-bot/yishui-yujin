shader_type canvas_item;
#include "res://assets/river_wave.gdshaderinc"



void fragment() {
	vec3 bank = river_color(texture(TEXTURE, UV).rgb, UV, TIME);
	// The far shore lies around y=.60. Let the reflections sharpen toward the bank.
	float distance_band = 1.0 - smoothstep(0.53, 0.80, UV.y);
	vec2 step_uv = TEXTURE_PIXEL_SIZE * (0.85 * distance_band);
	vec3 soft = bank * 0.20;
	soft += 0.12 * (texture(TEXTURE, UV + vec2(step_uv.x, 0)).rgb + texture(TEXTURE, UV - vec2(step_uv.x, 0)).rgb);
	soft += 0.12 * (texture(TEXTURE, UV + vec2(0, step_uv.y)).rgb + texture(TEXTURE, UV - vec2(0, step_uv.y)).rgb);
	soft += 0.08 * (texture(TEXTURE, UV + step_uv).rgb + texture(TEXTURE, UV - step_uv).rgb);
	vec2 cross_uv = vec2(step_uv.x, -step_uv.y);
	soft += 0.08 * (texture(TEXTURE, UV + cross_uv).rgb + texture(TEXTURE, UV - cross_uv).rgb);
	bank = mix(bank, soft, 0.30 * distance_band);
	vec2 sun = vec2(sun_x, 0.480);
	vec2 delta = (UV - sun) * vec2(3.0, 1.0);
	float glow = exp(-length(delta) * 6.0);
	float mist = exp(-abs(delta.y + 0.025) * 21.0);
	float edges = smoothstep(0.25, 1.1, length(delta));
	vec3 graded = mix(bank, bank * vec3(0.77, 0.81, 0.95), edges);
	graded = mix(graded, vec3(0.88, 0.66, 0.59), mist * 0.14);
	float drift = sin(UV.x * 26.0 + TIME * 0.14) * 0.013 + sin(UV.x * 53.0 - TIME * 0.09) * 0.006;
	float fog_height = (UV.y - 0.56 - drift) / 0.074;
	float fog = exp(-fog_height * fog_height);
	graded = mix(graded, vec3(0.79, 0.69, 0.73), fog * 0.28 * distance_band);
	COLOR = vec4(graded + vec3(1.0, 0.66, 0.30) * glow * 0.15 * sunlight_visible(), 1.0);
}
