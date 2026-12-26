shader_type spatial;
// Eau résiduelle du lac : sombre, brillante, parcourue de lueurs de lumen.
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D brume0 : filter_linear, repeat_disable;
uniform sampler2D brume1 : filter_linear, repeat_disable;
uniform float melange = 1.0;
uniform float taille = 144.0;
varying vec3 pm;
void vertex() { pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = pm.xz * 0.05;
	float a = texture(bruit, u + TIME * vec2(0.010, 0.006)).r;
	float b = texture(bruit, u * 1.9 - TIME * vec2(0.008, 0.011)).r;
	vec2 bu = pm.xz / taille + 0.5;
	float vu = mix(texture(brume0, bu).r, texture(brume1, bu).r, melange);
	float v = mix(0.25, 1.0, vu);
	ALBEDO = vec3(0.008, 0.03, 0.05) * v;
	NORMAL_MAP = vec3(0.5 + (a - 0.5) * 0.35, 0.5 + (b - 0.5) * 0.35, 1.0);
	ROUGHNESS = 0.16;
	METALLIC = 0.0;
	SPECULAR = 0.45 * v;
	EMISSION = vec3(0.0, 0.55, 0.65) * smoothstep(0.9, 1.3, a * b * 2.2) * 0.3 * v;
}
