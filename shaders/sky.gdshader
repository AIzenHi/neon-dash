shader_type sky;

// Neon Dash night sky: deep gradient, magenta horizon glow and hash-based stars.
uniform vec3 top_color : source_color = vec3(0.010, 0.014, 0.055);
uniform vec3 horizon_color : source_color = vec3(0.115, 0.035, 0.200);
uniform vec3 glow_color : source_color = vec3(0.550, 0.120, 0.660);
uniform float star_amount = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, -1.0, 1.0);
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.55, h));
	col += glow_color * exp(-abs(h) * 8.0) * 0.50;
	col = mix(vec3(0.006, 0.008, 0.020), col, smoothstep(-0.25, 0.0, h));
	if (h > 0.02) {
		vec2 sp = vec2(atan(dir.x, dir.z) * 38.0, asin(clamp(dir.y, -1.0, 1.0)) * 46.0);
		vec2 cell = floor(sp);
		vec2 f = fract(sp) - 0.5;
		float rnd = hash21(cell);
		vec2 off = vec2(hash21(cell + 3.1), hash21(cell + 7.7)) - 0.5;
		float d = length(f - off * 0.7);
		float star = smoothstep(0.20, 0.0, d) * step(0.88, rnd);
		float bright = 0.55 + 0.45 * hash21(cell + 11.0);
		col += vec3(0.72, 0.85, 1.0) * star * bright * 1.15 * star_amount * smoothstep(0.02, 0.18, h);
	}
	COLOR = col;
}
