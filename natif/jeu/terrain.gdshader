shader_type spatial;
// Sol de la carte : terre du lit asséché, roche sur les reliefs, assombri là où l'on ne voit pas.
uniform sampler2D sol_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sol_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roc_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roc_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D brume0 : filter_linear, repeat_disable;
uniform sampler2D brume1 : filter_linear, repeat_disable;
uniform float melange = 1.0;
uniform float taille = 144.0;
uniform vec3 teinte_sol : source_color = vec3(0.80, 0.76, 0.74);
varying vec3 pm;
varying vec3 nm;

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
	float humide = COLOR.g;
	alb *= mix(1.0, 0.55, humide);
	vec2 bu = pm.xz / taille + 0.5;
	float vu = mix(texture(brume0, bu).r, texture(brume1, bu).r, melange);
	vec3 voile = mix(vec3(0.16, 0.19, 0.30), vec3(1.0), smoothstep(0.0, 1.0, vu));
	ALBEDO = alb * voile;
	NORMAL_MAP = mix(texture(sol_n, uv).rgb, texture(roc_n, pm.xz * 0.07).rgb, roche);
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = mix(mix(0.85, 0.35, humide), 0.8, roche);
	SPECULAR = 0.4 * vu;
	METALLIC = 0.0;
}
