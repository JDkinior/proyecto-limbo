shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_disabled;

// ==========================================
// HOJAS EN EL SUELO (ESTILO ÓLEO)
// Proyecto Limbo - Compatible PC y Mobile
// ==========================================

group_uniforms Apariencia;
uniform sampler2D textura_hoja : source_color, filter_linear;
uniform vec4 color_vivo_1 : source_color = vec4(0.92, 0.72, 0.24, 1.0); // Ocre dorado
uniform vec4 color_vivo_2 : source_color = vec4(0.84, 0.45, 0.16, 1.0); // Naranja quemado
uniform vec4 color_vivo_3 : source_color = vec4(0.68, 0.24, 0.16, 1.0); // Carmesí cálido

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_fant_1 : source_color = vec4(0.28, 0.82, 0.98, 1.0);
uniform vec4 color_fant_2 : source_color = vec4(0.14, 0.52, 0.86, 1.0);
uniform vec4 color_fant_3 : source_color = vec4(0.10, 0.28, 0.62, 1.0);
uniform float brillo_fantasma : hint_range(0.0, 0.5) = 0.10;

varying float v_tono;
varying float v_var;
varying vec3 v_normal_up;

vec3 paleta_3(vec3 a, vec3 b, vec3 c, float t) {
	float tc = clamp(t, 0.0, 1.0);
	if (tc < 0.5) {
		return mix(a, b, tc * 2.0);
	}
	return mix(b, c, (tc - 0.5) * 2.0);
}

void vertex() {
	v_tono = clamp(INSTANCE_CUSTOM.r, 0.0, 1.0);
	v_var = clamp(INSTANCE_CUSTOM.g, 0.0, 1.0);
	vec3 up_raw = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	v_normal_up = length(up_raw) > 0.0001 ? normalize(up_raw) : vec3(0.0, 1.0, 0.0);
	NORMAL = v_normal_up;
}

void fragment() {
	vec4 tex = texture(textura_hoja, UV);
	if (tex.a < 0.35) {
		discard;
	}
	float lum = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
	float matiz = smoothstep(0.35, 0.92, lum);
	vec3 c_vivo = paleta_3(color_vivo_1.rgb, color_vivo_2.rgb, color_vivo_3.rgb, v_tono);
	vec3 c_fant = paleta_3(color_fant_1.rgb, color_fant_2.rgb, color_fant_3.rgb, v_tono);
	vec3 col = mix(c_vivo, c_fant, factor_fantasma);
	col *= mix(0.80, 1.10, matiz) * mix(0.88, 1.10, v_var);

	NORMAL = v_normal_up;
	ALBEDO = col;
	EMISSION = clamp(c_fant * brillo_fantasma * factor_fantasma, vec3(0.0), vec3(0.5));
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = 0.92;
	SPECULAR = 0.0;
}
