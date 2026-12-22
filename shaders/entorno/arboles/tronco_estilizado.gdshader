shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

group_uniforms Colores;
uniform vec4 color_base : source_color = vec4(0.56, 0.37, 0.23, 1.0);
uniform vec4 color_sombra : source_color = vec4(0.36, 0.22, 0.14, 1.0);
uniform vec4 color_cielo : source_color = vec4(0.74, 0.54, 0.34, 1.0);

group_uniforms VolumenMate;
uniform vec3 direccion_relleno = vec3(-0.65, 0.35, -0.65);
uniform float fuerza_relleno : hint_range(0.0, 1.0) = 0.28;
uniform float fuerza_hemisferio : hint_range(0.0, 1.0) = 0.42;
uniform float intensidad_vetas : hint_range(0.0, 0.3) = 0.04;
uniform float rugosidad : hint_range(0.0, 1.0) = 0.94;

group_uniforms CortezaOleo;
uniform sampler2D textura_ruido_oleo : hint_default_white, repeat_enable;
uniform sampler2D textura_normal_oleo : hint_normal, repeat_enable;
uniform vec4 color_grieta : source_color = vec4(0.28, 0.17, 0.11, 1.0);
uniform vec4 color_pincelada_clara : source_color = vec4(0.68, 0.48, 0.30, 1.0);
uniform vec4 color_grieta_fantasma : source_color = vec4(0.04, 0.08, 0.19, 1.0);
uniform vec4 color_pincelada_fantasma : source_color = vec4(0.32, 0.62, 0.88, 1.0);
uniform float escala_corteza_x : hint_range(0.5, 12.0) = 1.6;
uniform float escala_corteza_y : hint_range(0.1, 4.0) = 0.32;
uniform float deformacion_pincelada : hint_range(0.0, 0.5) = 0.06;
uniform float intensidad_pincelada : hint_range(0.0, 1.0) = 0.36;
uniform float fuerza_relieve_oleo : hint_range(0.0, 1.0) = 0.12;

group_uniforms MusgoBase;
uniform bool habilitar_musgo_base = false;
uniform float altura_musgo_base : hint_range(0.1, 2.0) = 0.50;
uniform float intensidad_musgo_base : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_musgo_vivo : source_color = vec4(0.48, 0.44, 0.18, 1.0);
uniform vec4 color_musgo_fantasma : source_color = vec4(0.07, 0.42, 0.52, 1.0);

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_base_fantasma : source_color = vec4(0.16, 0.27, 0.46, 1.0);
uniform vec4 color_sombra_fantasma : source_color = vec4(0.07, 0.12, 0.26, 1.0);
uniform vec4 color_cielo_fantasma : source_color = vec4(0.28, 0.48, 0.74, 1.0);
uniform vec4 color_rim_fantasma : source_color = vec4(0.24, 0.78, 1.0, 1.0);
uniform float rim_fantasma_intensidad : hint_range(0.0, 1.0) = 0.20;
uniform float rim_fantasma_potencia : hint_range(1.0, 6.0) = 3.0;

group_uniforms VariacionInstancia;
uniform float variacion_intensidad : hint_range(0.0, 1.0) = 1.0;
uniform float variacion_tono : hint_range(0.0, 0.15) = 0.0075;
uniform float variacion_saturacion : hint_range(0.0, 0.35) = 0.072;
uniform float variacion_brillo : hint_range(0.0, 0.35) = 0.098;

varying vec3 v_pos_local;
varying vec3 v_normal_local;
varying vec3 v_normal_mundo;
varying vec3 v_var_hsv;
varying vec2 v_uv_offset_arbol;

vec3 hash23_arbol(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yzz) * p3.zyx);
}

vec3 rgb_a_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_a_rgb(vec3 c) {
	vec4 k = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + k.xyz) * 6.0 - k.www);
	return c.z * mix(k.xxx, clamp(p - k.xxx, 0.0, 1.0), c.y);
}

vec3 ajustar_hsv(vec3 col, vec3 delta_hsv) {
	vec3 hsv = rgb_a_hsv(col);
	hsv.x = fract(hsv.x + delta_hsv.x);
	hsv.y = clamp(hsv.y * (1.0 + delta_hsv.y), 0.0, 1.0);
	hsv.z = clamp(hsv.z * (1.0 + delta_hsv.z), 0.0, 1.0);
	return hsv_a_rgb(hsv);
}

void vertex() {
	vec3 origen_arbol = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Semilla independiente del follaje basada solo en XZ (estable en árboles que caen)
	vec2 semilla_tronco = floor(origen_arbol.xz * 10.0 + 0.5) + vec2(137.3, 293.7);
	vec3 rnd = hash23_arbol(semilla_tronco) * 2.0 - 1.0;
	float atenuacion_fant = mix(1.0, 0.65, factor_fantasma);
	v_var_hsv = vec3(
		rnd.x * variacion_tono * atenuacion_fant,
		rnd.y * variacion_saturacion,
		rnd.z * variacion_brillo
	) * variacion_intensidad;
	v_uv_offset_arbol = rnd.xy * 1.5;

	v_pos_local = VERTEX;
	v_normal_local = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 1.0, 0.0);
	vec3 n_raw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_normal_mundo = length(n_raw) > 0.0001 ? normalize(n_raw) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 n_mundo = length(v_normal_mundo) > 0.0001 ? normalize(v_normal_mundo) : vec3(0.0, 1.0, 0.0);
	vec3 n_local = length(v_normal_local) > 0.0001 ? normalize(v_normal_local) : vec3(0.0, 1.0, 0.0);

	// Proyección triplanar suave en espacio de objeto para evitar costuras o estiramientos
	vec3 w_tri = pow(abs(n_local), vec3(4.0));
	w_tri /= max(w_tri.x + w_tri.y + w_tri.z, 0.0001);

	vec2 uv_x = vec2(v_pos_local.z * escala_corteza_x * 0.42, v_pos_local.y * escala_corteza_y) + v_uv_offset_arbol;
	vec2 uv_z = vec2(v_pos_local.x * escala_corteza_x * 0.42, v_pos_local.y * escala_corteza_y) + v_uv_offset_arbol;
	vec2 uv_y = vec2(v_pos_local.x * escala_corteza_x * 0.35, v_pos_local.z * escala_corteza_x * 0.35) + v_uv_offset_arbol;

	float n_g_x = texture(textura_ruido_oleo, uv_x * 0.55).r;
	float n_g_z = texture(textura_ruido_oleo, uv_z * 0.55 + vec2(0.17, 0.31)).r;
	float n_g_y = texture(textura_ruido_oleo, uv_y * 0.55 + vec2(0.41, 0.13)).r;
	float r_guia = n_g_x * w_tri.x + n_g_y * w_tri.y + n_g_z * w_tri.z;

	vec2 warp = vec2(r_guia - 0.5, (0.5 - r_guia) * 0.35) * deformacion_pincelada;
	float b_x = texture(textura_ruido_oleo, (uv_x + warp) * vec2(1.05, 0.62)).r;
	float b_z = texture(textura_ruido_oleo, (uv_z + warp) * vec2(1.05, 0.62) + vec2(0.23, 0.19)).r;
	float b_y = texture(textura_ruido_oleo, (uv_y + warp) * vec2(0.95, 0.95) + vec2(0.37, 0.51)).r;
	float pincelada_ancha = b_x * w_tri.x + b_y * w_tri.y + b_z * w_tri.z;

	float s_x = texture(textura_ruido_oleo, (uv_x + warp * 0.6) * vec2(2.1, 0.42) + vec2(0.61, 0.17)).r;
	float s_z = texture(textura_ruido_oleo, (uv_z + warp * 0.6) * vec2(2.1, 0.42) + vec2(0.11, 0.73)).r;
	float s_y = texture(textura_ruido_oleo, (uv_y + warp * 0.6) * vec2(1.6, 1.6)).r;
	float trazo_suave = s_x * w_tri.x + s_y * w_tri.y + s_z * w_tri.z;

	float patron_oleo = clamp(mix(pincelada_ancha, trazo_suave, 0.45), 0.0, 1.0);
	float mascara_sombra_trazo = smoothstep(0.34, 0.08, patron_oleo);
	float mascara_luz_trazo = smoothstep(0.56, 0.88, patron_oleo);

	float azimut = (abs(v_pos_local.x) + abs(v_pos_local.z)) > 0.0001 ? atan(v_pos_local.z, v_pos_local.x) : 0.0;
	float vetas = sin(azimut * 4.0 + v_pos_local.y * 0.8 + r_guia * 0.9) * (1.0 - w_tri.y);

	vec3 c_base = mix(color_base.rgb, color_base_fantasma.rgb, factor_fantasma);
	vec3 c_sombra = mix(color_sombra.rgb, color_sombra_fantasma.rgb, factor_fantasma);
	vec3 c_cielo = mix(color_cielo.rgb, color_cielo_fantasma.rgb, factor_fantasma);
	vec3 c_grieta = mix(color_grieta.rgb, color_grieta_fantasma.rgb, factor_fantasma);
	vec3 c_clara = mix(color_pincelada_clara.rgb, color_pincelada_fantasma.rgb, factor_fantasma);

	vec3 col_corteza = mix(c_base, c_clara, mascara_luz_trazo * 0.62);
	col_corteza = mix(col_corteza, c_grieta, mascara_sombra_trazo * 0.42);
	col_corteza = mix(c_base, col_corteza, intensidad_pincelada);

	float hemi = clamp(n_mundo.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col_hemi = hemi < 0.5
		? mix(c_sombra, col_corteza, hemi * 2.0)
		: mix(col_corteza, c_cielo, (hemi - 0.5) * 2.0);
	vec3 col = mix(col_corteza, col_hemi, fuerza_hemisferio);

	// Rebote luminoso cálido sutil de la copa dorada
	float rebote_copa = smoothstep(0.15, 0.85, n_mundo.y) * smoothstep(1.2, 4.2, v_pos_local.y);
	col = mix(col, mix(c_cielo, c_clara, 0.35), rebote_copa * 0.16);

	vec3 dir_fill = length(direccion_relleno) > 0.001 ? normalize(direccion_relleno) : vec3(-0.65, 0.35, -0.65);
	float wrap_relleno = clamp(dot(n_mundo, dir_fill) * 0.5 + 0.5, 0.0, 1.0);
	col = mix(col * 0.90, col * 1.09, smoothstep(0.0, 1.0, wrap_relleno) * fuerza_relleno + (1.0 - fuerza_relleno) * 0.5);

	// Sombra terrosa cálida limpia en el contacto con el suelo/pasto
	float ao_suelo = smoothstep(0.0, 0.60, v_pos_local.y);
	col = mix(c_sombra * 0.92, col, mix(0.78, 1.0, ao_suelo));

	col *= 1.0 + vetas * intensidad_vetas;

	if (variacion_intensidad > 0.001) {
		col = ajustar_hsv(col, v_var_hsv);
	}

	if (habilitar_musgo_base && intensidad_musgo_base > 0.001) {
		float h_ruido = v_pos_local.y + (r_guia - 0.5) * 0.38;
		float mask_base = 1.0 - smoothstep(0.0, altura_musgo_base, h_ruido);
		float mask_organica = smoothstep(0.28, 0.82, pincelada_ancha);
		float factor_musgo = clamp(mask_base * mix(0.55, 1.0, mask_organica) * intensidad_musgo_base, 0.0, 1.0);
		vec3 c_musgo = mix(color_musgo_vivo.rgb, color_musgo_fantasma.rgb, factor_fantasma);
		col = mix(col, c_musgo, factor_musgo);
	}

	vec3 n_frag = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	if (fuerza_relieve_oleo > 0.001) {
		vec3 nm_x = texture(textura_normal_oleo, (uv_x + warp) * vec2(1.0, 0.55)).rgb * 2.0 - 1.0;
		vec3 nm_z = texture(textura_normal_oleo, (uv_z + warp) * vec2(1.0, 0.55) + vec2(0.23, 0.19)).rgb * 2.0 - 1.0;
		vec3 nm_y = texture(textura_normal_oleo, (uv_y + warp) * vec2(0.9, 0.9)).rgb * 2.0 - 1.0;
		vec3 nmap = nm_x * w_tri.x + nm_y * w_tri.y + nm_z * w_tri.z;
		vec3 n_pert = n_frag + vec3(nmap.x * 0.5, nmap.y * 0.4, 0.0) * fuerza_relieve_oleo;
		n_frag = length(n_pert) > 0.0001 ? normalize(n_pert) : n_frag;
		NORMAL = n_frag;
	}

	vec3 v_frag = length(VIEW) > 0.0001 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndotv = clamp(dot(n_frag, v_frag), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), rim_fantasma_potencia);

	ALBEDO = col;
	EMISSION = clamp(color_rim_fantasma.rgb * fresnel * rim_fantasma_intensidad * factor_fantasma, vec3(0.0), vec3(3.0));
	ROUGHNESS = rugosidad;
	SPECULAR = 0.0;
}
