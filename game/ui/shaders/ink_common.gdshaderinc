// Shared noise helpers for the ink-wash UI shaders.
// Hash without sin() so it stays stable on GLES3 / compatibility.

float ink_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ink_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = ink_hash(i);
	float b = ink_hash(i + vec2(1.0, 0.0));
	float c = ink_hash(i + vec2(0.0, 1.0));
	float d = ink_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ink_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * ink_noise(p);
		p = p * 2.03 + vec2(17.13, 9.71);
		a *= 0.5;
	}
	return v;
}

float ink_fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * ink_noise(p);
		p = p * 2.07 + vec2(5.31, 13.7);
		a *= 0.5;
	}
	return v / 0.875;
}
