// Sol : bitume mouillé, flaques qui reflètent les néons, ronds de pluie.
shader_type spatial;
render_mode cull_back;

uniform sampler2D alb : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bruit : repeat_enable, filter_linear_mipmap;
uniform float pluie = 1.0;
uniform float echelle = 0.11;
uniform vec3 reflet_ciel : source_color = vec3(0.10, 0.09, 0.22);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Ronds de pluie : renvoie une pente (xy) à ajouter à la normale.
vec2 ronds(vec2 uv, float t) {
	vec2 acc = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 p = uv * (k == 0 ? 1.0 : 1.7) + float(k) * 11.3;
		vec2 id = floor(p);
		vec2 f = fract(p) - 0.5;
		float r0 = h21(id + float(k) * 7.0);
		float ph = fract(t * (0.7 + 0.5 * r0) + r0 * 5.0);
		vec2 c = (vec2(h21(id + 3.1), h21(id + 9.7)) - 0.5) * 0.5;
		vec2 d = f - c;
		float l = length(d);
		float w = sin((l - ph * 0.45) * 60.0) * smoothstep(0.06, 0.0, abs(l - ph * 0.45)) * (1.0 - ph);
		acc += normalize(d + 1e-4) * w;
	}
	return acc;
}

void fragment() {
	vec2 uv = wp.xz * echelle;
	vec3 a = texture(alb, uv).rgb;
	vec3 o = texture(orm, uv).rgb;
	vec3 n = texture(nrm, uv).rgb;
	float g = texture(bruit, wp.xz * 0.021).r * 0.7 + texture(bruit, wp.xz * 0.083 + 0.37).r * 0.3;
	float flaque = smoothstep(0.50, 0.60, g) * pluie;
	float humide = smoothstep(0.30, 0.55, g) * pluie;
	a *= mix(1.0, 0.7, humide);
	ALBEDO = mix(a, a * 0.45, flaque);
	ROUGHNESS = mix(mix(o.g, o.g * 0.7, humide), 0.07, flaque);
	METALLIC = mix(o.b * 0.3, 0.0, flaque);
	SPECULAR = mix(0.5, 0.9, flaque);
	AO = o.r;
	vec2 rp = ronds(wp.xz * 1.6, TIME) * flaque * 0.35;
	vec3 plat = vec3(0.5 + rp.x, 0.5 + rp.y, 1.0);
	NORMAL_MAP = mix(n, plat, flaque);
	NORMAL_MAP_DEPTH = mix(0.8, 1.0, flaque);
	// Les flaques renvoient un peu de la lueur du ciel de nuit, plus fort en vue rasante.
	float rasant = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 3.0);
	EMISSION = reflet_ciel * flaque * (0.25 + 1.6 * rasant) + reflet_ciel * humide * 0.08;
}
