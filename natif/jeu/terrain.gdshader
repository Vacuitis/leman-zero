shader_type spatial;
// Sol de la carte : terre du lit asséché, roche sur les reliefs, assombri là où l'on ne voit pas.
uniform sampler2D sol_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sol_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roc_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roc_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D ville_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brume0 : filter_linear, repeat_disable;
uniform sampler2D brume1 : filter_linear, repeat_disable;
uniform float melange = 1.0;
uniform float taille = 144.0;
uniform vec3 teinte_sol : source_color = vec3(0.80, 0.76, 0.74);
uniform vec3 reflet_ciel : source_color = vec3(0.13, 0.15, 0.32);
varying vec3 pm;
varying vec3 nm;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Ronds de pluie dans les flaques.
vec2 ronds(vec2 uv, float t) {
	vec2 id = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float r0 = h21(id);
	float ph = fract(t * (0.7 + 0.5 * r0) + r0 * 5.0);
	vec2 c = (vec2(h21(id + 3.1), h21(id + 9.7)) - 0.5) * 0.5;
	vec2 d = f - c;
	float l = length(d);
	float w = sin((l - ph * 0.45) * 60.0) * smoothstep(0.06, 0.0, abs(l - ph * 0.45)) * (1.0 - ph);
	return normalize(d + 1e-4) * w;
}

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nm = NORMAL;
}

void fragment() {
	vec2 uv = pm.xz * 0.11;
	float grand = texture(bruit, pm.xz * 0.013).r;
	float roche = clamp(COLOR.r * 1.25 + (grand - 0.5) * 0.25, 0.0, 1.0);
	roche = smoothstep(0.25, 0.6, roche);
	vec3 a_sol = texture(sol_a, uv).rgb * teinte_sol * mix(0.75, 1.15, grand);
	vec3 pn = abs(normalize(nm));
	pn = pn * pn;
	pn /= (pn.x + pn.y + pn.z);
	vec3 a_roc = texture(roc_a, pm.xz * 0.07).rgb * pn.y + texture(roc_a, pm.xy * 0.07).rgb * pn.z + texture(roc_a, pm.zy * 0.07).rgb * pn.x;
	vec3 alb = mix(a_sol, a_roc * 0.9, roche);
	alb = mix(alb, texture(ville_a, pm.xz * 0.16).rgb * vec3(0.62, 0.64, 0.74), smoothstep(0.2, 0.6, COLOR.b));
	float humide = COLOR.g;
	alb *= mix(1.0, 0.55, humide);
	vec2 bu = pm.xz / taille + 0.5;
	float vu = mix(texture(brume0, bu).r, texture(brume1, bu).r, melange);
	vec3 voile = mix(vec3(0.22, 0.25, 0.36), vec3(1.0), smoothstep(0.0, 1.0, vu));
	// flaques laissées par la pluie sur le fond du lac : elles renvoient le ciel et les néons
	float g = texture(bruit, pm.xz * 0.021).r * 0.7 + texture(bruit, pm.xz * 0.083 + 0.37).r * 0.3;
	float sec = 1.0 - roche;
	float flaque = smoothstep(0.50, 0.58, g) * sec;
	float mouille = smoothstep(0.32, 0.55, g) * sec;
	alb *= mix(1.0, 0.72, mouille);
	alb = mix(alb, alb * 0.4, flaque);
	ALBEDO = alb * voile;
	vec3 n = mix(texture(sol_n, uv).rgb, texture(roc_n, pm.xz * 0.07).rgb, roche);
	vec2 rp = ronds(pm.xz * 1.6, TIME) * flaque * 0.3;
	NORMAL_MAP = mix(n, vec3(0.5 + rp.x, 0.5 + rp.y, 1.0), flaque);
	NORMAL_MAP_DEPTH = 1.2;
	float r_sol = mix(mix(0.85, 0.5, mouille), 0.06, flaque);
	ROUGHNESS = mix(mix(r_sol, 0.35, humide), 0.8, roche);
	SPECULAR = mix(0.4, 0.9, flaque) * vu;
	METALLIC = 0.0;
	float rasant = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 3.0);
	EMISSION = reflet_ciel * flaque * (0.10 + 1.5 * rasant) * vu;
}
