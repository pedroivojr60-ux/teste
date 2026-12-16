// Superfície "dark fantasy" com textura pixelada gerada por código.
// pattern: 0 ruído, 1 tijolos, 2 calçamento, 3 couro trançado, 4 tábuas, 5 metal gasto
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 albedo : source_color = vec3(0.4);
uniform vec3 albedo2 : source_color = vec3(0.2);
uniform int pattern = 0;
uniform float scale = 1.0;
uniform float pixels = 40.0;
uniform float noise_amt = 0.18;
uniform float metallic_v = 0.0;
uniform float roughness_v = 0.9;
uniform float emission_v = 0.0;
uniform float grime = 0.0;
uniform float grime_height = 0.3;

varying vec3 p_pos;
varying vec3 p_nrm;
varying vec3 w_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	vec2 id = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				id = n + g;
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec3(sqrt(f2) - sqrt(f1), id);
}

vec3 surface(vec2 uv, out float rough_mul) {
	vec2 texel = floor(uv * pixels);
	vec2 q = (texel + 0.5) / pixels;
	float n = vnoise(q * 5.0) * 0.55 + hash12(texel) * 0.45;
	vec3 col = albedo;
	float shade = 1.0 + (n - 0.5) * noise_amt * 2.0;
	rough_mul = 1.0;
	if (pattern == 1) {
		vec2 b = q * vec2(scale, scale * 2.0);
		float row = floor(b.y);
		b.x += mod(row, 2.0) * 0.5;
		vec2 id = floor(b);
		vec2 f = fract(b);
		float m = max(step(f.x, 0.05), step(f.y, 0.1));
		col = albedo * (0.7 + 0.5 * hash12(id + 3.7));
		col *= 1.0 - 0.18 * step(0.82, f.y);
		col = mix(col, albedo2, m);
	} else if (pattern == 2) {
		vec3 v = voronoi(q * scale);
		col = albedo * (0.65 + 0.55 * hash12(v.yz));
		col = mix(albedo2, col, smoothstep(0.05, 0.14, v.x));
	} else if (pattern == 3) {
		float s = fract((q.x * 0.6 + q.y) * scale);
		col = mix(albedo, albedo2, step(0.5, s));
		col *= 1.0 - 0.4 * step(0.86, s);
	} else if (pattern == 4) {
		float y = q.y * scale;
		float id = floor(y);
		col = albedo * (0.78 + 0.4 * hash12(vec2(id, 1.3)));
		col = mix(col, albedo2, step(fract(y), 0.08));
		shade *= 1.0 + (vnoise(vec2(q.x * 25.0, y * 4.0)) - 0.5) * 0.35;
	} else if (pattern == 5) {
		float rust = smoothstep(0.6, 0.82, vnoise(q * 4.0 + 7.0));
		col = mix(albedo, albedo2, rust * 0.85);
		float scratch = step(0.94, hash12(floor(vec2(q.x * pixels * 0.25, q.y * 3.0))));
		col *= 1.0 + scratch * 0.4;
		rough_mul = 1.0 + rust * 0.8;
	}
	return col * shade;
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p_pos = VERTEX;
	p_nrm = NORMAL;
}

void fragment() {
	vec3 an = abs(p_nrm);
	vec2 uv = (an.x > an.y && an.x > an.z) ? p_pos.zy : ((an.y > an.z) ? p_pos.xz : p_pos.xy);
	float rm;
	vec3 c = surface(uv, rm);
	c *= mix(1.0 - grime, 1.0, clamp(w_pos.y * grime_height, 0.0, 1.0));
	ALBEDO = c;
	METALLIC = metallic_v;
	ROUGHNESS = clamp(roughness_v * rm, 0.05, 1.0);
	EMISSION = albedo * emission_v;
}
