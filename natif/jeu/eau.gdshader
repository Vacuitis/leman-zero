shader_type spatial;
// Eau résiduelle du lac : sombre, brillante, parcourue de lueurs de lumen.
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D brume0 : filter_linear, repeat_disable;
uniform sampler2D brume1 : filter_linear, repeat_disable;
uniform float melange = 1.0;
uniform float taille = 144.0;
uniform sampler2D rive : filter_linear, repeat_disable;      // 1 au large, 0 sur la terre, dégradé entre les deux
varying vec3 pm;
void vertex() { pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = pm.xz * 0.05;
	float a = texture(bruit, u + TIME * vec2(0.010, 0.006)).r;
	float b = texture(bruit, u * 1.9 - TIME * vec2(0.008, 0.011)).r;
	vec2 bu = pm.xz / taille + 0.5;
	float vu = mix(texture(brume0, bu).r, texture(brume1, bu).r, melange);
	float v = mix(0.25, 1.0, vu);
	// près de la rive : eau plus claire (hauts-fonds) et liseré d'écume qui respire avec le bruit
	float large = texture(rive, bu).r;
	float fond = smoothstep(0.95, 0.45, large);
	float ecume = smoothstep(0.62, 0.5, large) * smoothstep(0.28, 0.42, large);
	ecume *= smoothstep(0.35, 0.6, a + 0.25 * sin(TIME * 0.8 + large * 30.0));
	ALBEDO = (mix(vec3(0.008, 0.03, 0.05), vec3(0.02, 0.16, 0.2), fond) + vec3(0.4, 0.52, 0.56) * ecume) * v;
	NORMAL_MAP = vec3(0.5 + (a - 0.5) * 0.35, 0.5 + (b - 0.5) * 0.35, 1.0);
	ROUGHNESS = 0.16 + 0.5 * ecume;
	METALLIC = 0.0;
	SPECULAR = 0.45 * v;
	EMISSION = vec3(0.0, 0.55, 0.65) * smoothstep(0.9, 1.3, a * b * 2.2) * 0.3 * v;
}
