shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

// ==========================================
// MUSGO ESTILIZADO ATERCIOPELADO (ESTILO ÓLEO)
// Proyecto Limbo - Compatible PC y Mobile
// ==========================================

group_uniforms Apariencia;
uniform sampler2D textura_ruido_oleo : hint_default_white, repeat_enable;
uniform vec4 color_musgo_sombra : source_color = vec4(0.32, 0.36, 0.14, 1.0);
uniform vec4 color_musgo_medio : source_color = vec4(0.46, 0.50, 0.20, 1.0);
uniform vec4 color_musgo_punta : source_color = vec4(0.68, 0.66, 0.28, 1.0);
uniform float escala_ruido : hint_range(0.5, 8.0) = 2.6;

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_fant_sombra : source_color = vec4(0.03, 0.20, 0.30, 1.0);
uniform vec4 color_fant_medio : source_color = vec4(0.07, 0.44, 0.54, 1.0);
uniform vec4 color_fant_punta : source_color = vec4(0.26, 0.86, 0.84, 1.0);
uniform float brillo_fantasma : hint_range(0.0, 0.6) = 0.18;

varying vec3 v_pos_mundo;
varying float v_altura_local;
varying float v_var;
varying vec3 v_normal_up;

void vertex() {
	v_pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_altura_local = clamp(UV.y, 0.0, 1.0);
	v_var = clamp(INSTANCE_CUSTOM.r, 0.0, 1.0);
	vec3 up_raw = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	v_normal_up = length(up_raw) > 0.0001 ? normalize(up_raw) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize(mix(NORMAL, v_normal_up, 0.72));
}

void fragment() {
	vec2 uv_b = v_pos_mundo.xz * escala_ruido;
	float r_g = texture(textura_ruido_oleo, uv_b * 0.55).r;
	vec2 uv_oleo = uv_b + vec2(r_g - 0.5, 0.5 - r_g) * 0.18;
	float r1 = texture(textura_ruido_oleo, uv_oleo).r;
	float r2 = texture(textura_ruido_oleo, uv_oleo * 1.9 + vec2(0.31, 0.67)).r;
	float patron = clamp(mix(r1, r2, 0.42), 0.0, 1.0);
	float t = clamp(patron * 0.55 + v_altura_local * 0.45 + (v_var - 0.5) * 0.20, 0.0, 1.0);

	vec3 c_vivo = t < 0.5
		? mix(color_musgo_sombra.rgb, color_musgo_medio.rgb, t * 2.0)
		: mix(color_musgo_medio.rgb, color_musgo_punta.rgb, (t - 0.5) * 2.0);
	vec3 c_fant = t < 0.5
		? mix(color_fant_sombra.rgb, color_fant_medio.rgb, t * 2.0)
		: mix(color_fant_medio.rgb, color_fant_punta.rgb, (t - 0.5) * 2.0);

	NORMAL = normalize(mix(NORMAL, v_normal_up, 0.72));
	vec3 col = mix(c_vivo, c_fant, factor_fantasma);
	ALBEDO = col;
	EMISSION = clamp(c_fant * smoothstep(0.45, 0.95, t) * brillo_fantasma * factor_fantasma, vec3(0.0), vec3(0.6));
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
}
