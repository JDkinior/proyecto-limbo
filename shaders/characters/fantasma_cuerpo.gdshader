shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
stencil_mode write, compare_always, 1;

// ==============================================================================
// SHADER DE CUERPO DEL FANTASMA (PROYECTO LIMBO)
// Replica la suavidad de sombra, contorno Fresnel y destello especular con bloom
// del Vivo, adaptado a la paleta azul/cian del Reino Espiritual.
// ==============================================================================

group_uniforms PaletaCuerpo;
uniform vec4 color_luz : source_color = vec4(0.13, 0.53, 1.0, 1.0);
uniform vec4 color_sombra : source_color = vec4(0.08, 0.37, 0.92, 1.0);
uniform float umbral_luz : hint_range(-1.0, 1.0) = 0.05;
uniform float suavizado_transicion : hint_range(0.05, 1.0) = 0.42;
uniform float luminosidad_sombra : hint_range(0.0, 1.0) = 0.19;

group_uniforms Superficie;
uniform float specular : hint_range(0.0, 1.0) = 0.53;
uniform float roughness : hint_range(0.0, 1.0) = 0.32;
uniform float rim : hint_range(0.0, 1.0) = 0.30;
uniform float rim_tint : hint_range(0.0, 1.0) = 0.50;

group_uniforms ContornoYBloom;
uniform vec4 color_contorno : source_color = vec4(0.45, 0.88, 1.0, 1.0);
uniform float potencia_contorno : hint_range(0.5, 6.0) = 2.8;
uniform float intensidad_contorno : hint_range(0.0, 2.0) = 0.54;
uniform vec4 color_brillo_bloom : source_color = vec4(0.75, 0.94, 1.0, 1.0);
uniform float brillo_bloom_exponente : hint_range(4.0, 128.0) = 34.0;
uniform float intensidad_brillo_bloom : hint_range(0.0, 3.0) = 0.62;

// Dirección del sol principal en mundo (apunta hacia la fuente de luz)
uniform vec3 dir_sol_mundo = vec3(-0.25, 0.8660254, -0.4330127);

void fragment() {
	vec3 n_raw = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 normal_mundo = length(n_raw) > 0.0001 ? normalize(n_raw) : vec3(0.0, 1.0, 0.0);
	vec3 sol_dir = length(dir_sol_mundo) > 0.0001 ? normalize(dir_sol_mundo) : vec3(0.0, 1.0, 0.0);
	float ndotl = dot(normal_mundo, sol_dir);
	float factor_luz = smoothstep(umbral_luz - suavizado_transicion, umbral_luz + suavizado_transicion, ndotl);

	vec3 albedo_base = mix(color_sombra.rgb, color_luz.rgb, factor_luz);
	ALBEDO = albedo_base;
	SPECULAR = specular;
	ROUGHNESS = roughness;
	RIM = rim;
	RIM_TINT = rim_tint;

	vec3 n_frag = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_frag = length(VIEW) > 0.0001 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float fresnel = pow(max(1.0 - clamp(dot(n_frag, v_frag), 0.0, 1.0), 0.0001), potencia_contorno);
	vec3 vista_raw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 vista_mundo = length(vista_raw) > 0.0001 ? normalize(vista_raw) : vec3(0.0, 0.0, 1.0);
	vec3 half_raw = sol_dir + vista_mundo;
	vec3 half_vec = length(half_raw) > 0.0001 ? normalize(half_raw) : sol_dir;
	float spec_bloom = pow(max(dot(normal_mundo, half_vec), 0.0001), brillo_bloom_exponente) * smoothstep(-0.1, 0.25, ndotl);

	EMISSION = clamp(
		albedo_base * luminosidad_sombra
		+ color_contorno.rgb * (fresnel * intensidad_contorno)
		+ color_brillo_bloom.rgb * (spec_bloom * intensidad_brillo_bloom),
		vec3(0.0),
		vec3(3.5)
	);
}
