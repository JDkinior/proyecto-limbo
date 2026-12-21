shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, skip_vertex_transform;
stencil_mode write, compare_always, 1;

// ==========================================
// SHADER DE FLORES SILVESTRES ESTILIZADAS 3D
// Proyecto Limbo - Estilo óleo / 4 especies
// COLOR.r = pétalos, COLOR.g = centro/polen, COLOR.b = hojas basales
// ==========================================

group_uniforms Colores;
uniform vec4 color_tallo_base : source_color = vec4(0.56, 0.36, 0.14, 1.0);
uniform vec4 color_tallo_punta : source_color = vec4(0.82, 0.66, 0.26, 1.0);
uniform vec4 color_hoja_base : source_color = vec4(0.54, 0.38, 0.15, 1.0);
uniform vec4 color_hoja_punta : source_color = vec4(0.80, 0.64, 0.25, 1.0);
uniform vec4 color_petalo_1 : source_color = vec4(0.96, 0.92, 0.80, 1.0);
uniform vec4 color_petalo_2 : source_color = vec4(0.91, 0.78, 0.44, 1.0);
uniform vec4 color_petalo_3 : source_color = vec4(0.88, 0.66, 0.28, 1.0);
uniform vec4 color_petalo_4 : source_color = vec4(0.84, 0.56, 0.24, 1.0);
uniform vec4 color_centro : source_color = vec4(0.86, 0.56, 0.16, 1.0);
uniform float brillo_emision : hint_range(0.0, 1.2) = 0.04;

group_uniforms Viento;
uniform vec2 direccion_viento = vec2(1.0, 0.4);
uniform float velocidad_viento : hint_range(0.0, 10.0) = 2.2;
uniform float fuerza_viento : hint_range(0.0, 2.0) = 0.25;
uniform float escala_onda : hint_range(0.1, 20.0) = 2.5;
uniform float turbulencia : hint_range(0.0, 2.0) = 0.35;

group_uniforms Interaccion_Suave;
uniform vec3 posicion_jugador = vec3(0.0, 9999.0, 0.0);
uniform vec3 posicion_fantasma = vec3(0.0, 9999.0, 0.0);
uniform float radio_interaccion : hint_range(0.1, 3.0) = 0.75;
uniform float fuerza_interaccion : hint_range(0.0, 2.0) = 0.45;

group_uniforms Desvanecimiento_Distancia;
uniform bool desvanecimiento_distancia = true;
uniform float distancia_fade_inicio : hint_range(10.0, 150.0) = 38.0;
uniform float distancia_fade_fin : hint_range(10.0, 200.0) = 58.0;

varying vec3 v_color_final;
varying float v_es_flor;
varying vec3 v_normal_up;

vec3 elegir_color_petalo(float selector) {
	if (selector < 0.25) {
		return color_petalo_1.rgb;
	} else if (selector < 0.50) {
		return color_petalo_2.rgb;
	} else if (selector < 0.75) {
		return color_petalo_3.rgb;
	}
	return color_petalo_4.rgb;
}

void vertex() {
	float factor_altura = clamp(UV.y, 0.0, 1.0);
	float es_petalo = clamp(COLOR.r, 0.0, 1.0);
	float es_centro = clamp(COLOR.g, 0.0, 1.0);
	float es_hoja = clamp(COLOR.b, 0.0, 1.0);
	v_es_flor = max(es_petalo, es_centro);

	vec3 root_mundo = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_pos_mundo = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist_cam = distance(root_mundo, cam_pos_mundo);

	float escala_dist = 1.0;
	if (desvanecimiento_distancia) {
		float t_dist = clamp((dist_cam - distancia_fade_inicio) / max(0.1, distancia_fade_fin - distancia_fade_inicio), 0.0, 1.0);
		escala_dist = 1.0 - smoothstep(0.0, 1.0, t_dist);
	}

	vec3 up_raw = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	v_normal_up = length(up_raw) > 0.0001 ? normalize(up_raw) : vec3(0.0, 1.0, 0.0);

	if (escala_dist <= 0.001) {
		VERTEX = (VIEW_MATRIX * vec4(root_mundo, 1.0)).xyz;
		NORMAL = v_normal_up;
		v_color_final = color_tallo_base.rgb;
	} else {
		float selector_color = clamp(INSTANCE_CUSTOM.r, 0.0, 0.999);
		float variacion_brillo = mix(0.86, 1.14, clamp(INSTANCE_CUSTOM.g, 0.0, 1.0));

		vec3 col_tallo = mix(color_tallo_base.rgb, color_tallo_punta.rgb, factor_altura);
		vec3 col_hoja = mix(color_hoja_base.rgb, color_hoja_punta.rgb, clamp(UV.x, 0.0, 1.0));
		vec3 col_petalo_base = elegir_color_petalo(selector_color) * variacion_brillo;
		// Gradiente pictórico pronunciado de la base del pétalo (más profunda) hacia la punta iluminada
		float g_pet = clamp(UV.x, 0.0, 1.0);
		vec3 col_petalo = mix(col_petalo_base * 0.72, col_petalo_base * 1.12, smoothstep(0.08, 0.95, g_pet));
		vec3 col_btn = color_centro.rgb * variacion_brillo;

		vec3 col_final = mix(col_tallo, col_hoja, es_hoja);
		col_final = mix(col_final, col_petalo, es_petalo);
		v_color_final = mix(col_final, col_btn, es_centro);

		VERTEX *= escala_dist;
		vec3 pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

		// Viento sincronizado con el pasto
		float len_v_sq = dot(direccion_viento, direccion_viento);
		vec2 dir_v = len_v_sq > 0.0001 ? direccion_viento * inversesqrt(len_v_sq) : vec2(1.0, 0.0);
		float inv_escala = 1.0 / max(0.1, escala_onda);
		float tiempo = TIME * velocidad_viento;
		float coord_onda = (pos_mundo.x * dir_v.x + pos_mundo.z * dir_v.y) * inv_escala;
		float onda1 = sin(tiempo + coord_onda);
		float onda2 = cos(tiempo * 1.45 + (pos_mundo.x * dir_v.y - pos_mundo.z * dir_v.x) * (inv_escala * 1.42857)) * turbulencia;
		float viento_mag = (onda1 + onda2) * fuerza_viento * 0.85;

		float escala_y_inst = clamp(length(MODEL_MATRIX[1].xyz), 0.1, 2.5);
		float flexion = pow(max(factor_altura, 0.0001), 1.35) * escala_y_inst;
		vec3 viento_mundo = vec3(dir_v.x * viento_mag, -abs(viento_mag) * 0.18, dir_v.y * viento_mag) * flexion;

		// Interacción suave con personajes
		vec3 empuje_mundo = vec3(0.0);
		float r_sq = radio_interaccion * radio_interaccion;

		vec3 d_j = pos_mundo - posicion_jugador;
		if (abs(d_j.y) < 1.8) {
			float dist_sq_j = d_j.x * d_j.x + d_j.z * d_j.z;
			if (dist_sq_j < r_sq && dist_sq_j > 0.0001) {
				float dist_j = sqrt(dist_sq_j);
				float fs = smoothstep(radio_interaccion, 0.0, dist_j);
				float f = fs * fs * fuerza_interaccion * flexion;
				empuje_mundo += (vec3(d_j.x, 0.0, d_j.z) / dist_j * f * 0.35) + vec3(0.0, -f * 0.72, 0.0);
			}
		}

		vec3 d_f = pos_mundo - posicion_fantasma;
		if (abs(d_f.y) < 1.8) {
			float dist_sq_f = d_f.x * d_f.x + d_f.z * d_f.z;
			if (dist_sq_f < r_sq && dist_sq_f > 0.0001) {
				float dist_f = sqrt(dist_sq_f);
				float fs = smoothstep(radio_interaccion, 0.0, dist_f);
				float f = fs * fs * fuerza_interaccion * flexion;
				empuje_mundo += (vec3(d_f.x, 0.0, d_f.z) / dist_f * f * 0.35) + vec3(0.0, -f * 0.72, 0.0);
			}
		}

		vec3 pos_final_mundo = pos_mundo + (viento_mundo + empuje_mundo) * escala_dist;
		VERTEX = (VIEW_MATRIX * vec4(pos_final_mundo, 1.0)).xyz;
		NORMAL = v_normal_up;
	}
}

void fragment() {
	NORMAL = v_normal_up;
	ALBEDO = v_color_final;
	EMISSION = clamp(v_color_final * brillo_emision * v_es_flor, vec3(0.0), vec3(1.5));
	ROUGHNESS = 0.90;
	SPECULAR = 0.0;
}
