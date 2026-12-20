shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

// ==========================================
// MATERIAL DE ROCA MATE AL ÓLEO (SIN REFLEJOS BISELADOS)
// Proyecto Limbo - Compatible PC y Mobile
// ==========================================

group_uniforms ColoresVivo;
uniform sampler2D textura_ruido_oleo : hint_default_white, repeat_enable;
uniform vec4 color_roca_sombra : source_color = vec4(0.38, 0.34, 0.32, 1.0);
uniform vec4 color_roca_base : source_color = vec4(0.56, 0.50, 0.45, 1.0);
uniform vec4 color_roca_clara : source_color = vec4(0.70, 0.63, 0.55, 1.0);
uniform vec4 color_patina_superior : source_color = vec4(0.62, 0.56, 0.38, 1.0);
uniform float escala_ruido : hint_range(0.2, 4.0) = 1.15;
uniform float rugosidad : hint_range(0.7, 1.0) = 0.96;

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_fant_sombra : source_color = vec4(0.10, 0.16, 0.30, 1.0);
uniform vec4 color_fant_base : source_color = vec4(0.22, 0.32, 0.48, 1.0);
uniform vec4 color_fant_clara : source_color = vec4(0.36, 0.52, 0.72, 1.0);
uniform vec4 color_rim_fantasma : source_color = vec4(0.28, 0.80, 1.0, 1.0);
uniform float rim_fantasma_intensidad : hint_range(0.0, 0.8) = 0.18;

varying vec3 v_pos_local;
varying vec3 v_normal_local;
varying vec3 v_normal_mundo;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_pos_local = VERTEX;
	v_normal_local = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 1.0, 0.0);
	vec3 nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_normal_mundo = length(nw) > 0.0001 ? normalize(nw) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 n_local = length(v_normal_local) > 0.0001 ? normalize(v_normal_local) : vec3(0.0, 1.0, 0.0);
	vec3 n_mundo = length(v_normal_mundo) > 0.0001 ? normalize(v_normal_mundo) : vec3(0.0, 1.0, 0.0);

	// Proyección triplanar suave para piedra pintada al óleo sin costuras
	vec3 w_tri = pow(abs(n_local), vec3(4.0));
	w_tri /= max(w_tri.x + w_tri.y + w_tri.z, 0.0001);

	vec2 uv_x = v_pos_local.zy * escala_ruido;
	vec2 uv_y = v_pos_local.xz * escala_ruido;
	vec2 uv_z = v_pos_local.xy * escala_ruido;

	float r_macro = texture(textura_ruido_oleo, uv_x * 0.55).r * w_tri.x
		+ texture(textura_ruido_oleo, uv_y * 0.55).r * w_tri.y
		+ texture(textura_ruido_oleo, uv_z * 0.55).r * w_tri.z;

	float r_fino = texture(textura_ruido_oleo, uv_x * 2.1 + vec2(0.31, 0.17)).r * w_tri.x
		+ texture(textura_ruido_oleo, uv_y * 2.1 + vec2(0.19, 0.47)).r * w_tri.y
		+ texture(textura_ruido_oleo, uv_z * 2.1 + vec2(0.53, 0.29)).r * w_tri.z;

	float grano_mineral = hash31(floor(v_pos_local * 18.0));
	float patron = clamp(r_macro * 0.55 + r_fino * 0.33 + grano_mineral * 0.12, 0.0, 1.0);

	vec3 c_sombra = mix(color_roca_sombra.rgb, color_fant_sombra.rgb, factor_fantasma);
	vec3 c_base = mix(color_roca_base.rgb, color_fant_base.rgb, factor_fantasma);
	vec3 c_clara = mix(color_roca_clara.rgb, color_fant_clara.rgb, factor_fantasma);

	vec3 col = patron < 0.5
		? mix(c_sombra, c_base, patron * 2.0)
		: mix(c_base, c_clara, (patron - 0.5) * 2.0);

	// Suave sombreado de cavidad en base y realce muy sutil de piedra cálida arriba
	float hemi = clamp(n_mundo.y * 0.5 + 0.5, 0.0, 1.0);
	col = mix(col * 0.84, col * 1.06, hemi);
	float patina = smoothstep(0.55, 0.92, n_mundo.y) * smoothstep(0.32, 0.78, r_macro) * (1.0 - factor_fantasma);
	col = mix(col, color_patina_superior.rgb, patina * 0.32);

	// Suavizar ligeramente la normal geométrica hacia el hemisferio superior para eliminar filos duros
	vec3 n_frag = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 up_vn = length(up_v) > 0.0001 ? normalize(up_v) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize(mix(n_frag, up_vn, 0.22));

	// Rim lunar sutil solo en Reino Fantasma
	vec3 v_frag = length(VIEW) > 0.0001 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float fresnel = pow(max(1.0 - clamp(dot(NORMAL, v_frag), 0.0, 1.0), 0.0001), 3.2);

	ALBEDO = col;
	EMISSION = clamp(color_rim_fantasma.rgb * fresnel * rim_fantasma_intensidad * factor_fantasma, vec3(0.0), vec3(1.5));
	ROUGHNESS = rugosidad;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
