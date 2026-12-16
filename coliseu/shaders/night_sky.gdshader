// Céu noturno roxo com nebulosa, estrelas e lua.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.03, 0.015, 0.08);
uniform vec3 horizon_color : source_color = vec3(0.2, 0.1, 0.34);
uniform vec3 nebula_color : source_color = vec3(0.42, 0.16, 0.75);
uniform vec3 nebula_color2 : source_color = vec3(0.12, 0.18, 0.6);
uniform vec3 moon_dir = vec3(0.45, 0.42, -0.79);

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * noise3(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), 0.55));
	float above = clamp(h * 2.0 + 0.2, 0.0, 1.0);
	float neb = fbm(d * 2.6 + vec3(3.0, 0.0, 1.0));
	float neb2 = fbm(d * 5.0 + vec3(9.0, 2.0, 4.0));
	col += nebula_color * smoothstep(0.48, 0.82, neb) * 0.55 * above;
	col += nebula_color2 * smoothstep(0.5, 0.85, neb2) * 0.35 * above;
	col *= 0.85 + 0.3 * fbm(d * 9.0);

	vec3 sp = d * 260.0;
	vec3 cell = floor(sp);
	float st = hash13(cell);
	float star = step(0.982, st) * smoothstep(0.45, 0.0, length(fract(sp) - 0.5));
	col += vec3(0.9, 0.9, 1.0) * star * (0.5 + 1.2 * hash13(cell + 1.7)) * clamp(h * 4.0, 0.0, 1.0);

	vec3 md = normalize(moon_dir);
	float m = dot(d, md);
	col += vec3(0.95, 0.92, 1.0) * smoothstep(0.99935, 0.99965, m) * 2.5;
	col += vec3(0.4, 0.32, 0.7) * pow(max(m, 0.0), 80.0) * 0.7;

	if (h < 0.0) {
		col = mix(horizon_color * 0.5, vec3(0.015, 0.01, 0.025), clamp(-h * 5.0, 0.0, 1.0));
	}
	COLOR = col;
}
