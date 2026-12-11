shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, skip_vertex_transform;
stencil_mode write, compare_always, 1;

// ==========================================
// SHADER DE PASTO ESTILIZADO 3D (GODOT 4)
// Proyecto Limbo - Optimizado para Mobile / PC
// ==========================================

group_uniforms Colores;
uniform vec4 color_base : source_color = vec4(0.56, 0.34, 0.14, 1.0);
uniform vec4 color_punta : source_color = vec4(0.83, 0.65, 0.25, 1.0);
uniform vec4 color_base_secundario : source_color = vec4(0.50, 0.29, 0.10, 1.0);
uniform vec4 color_punta_secundario : source_color = vec4(0.76, 0.56, 0.17, 1.0);
uniform float variacion_macro_escala : hint_range(0.01, 1.0) = 0.12;
uniform float variacion_brizna_fuerza : hint_range(0.0, 1.0) = 0.45;
uniform float suavizado_gradiente : hint_range(0.1, 1.0) = 0.78;
uniform float curva_gradiente : hint_range(0.2, 4.0) = 1.30;
uniform float saturacion : hint_range(0.0, 1.0) = 0.90;
uniform float brillo_autiluminado : hint_range(0.0, 0.30) = 0.0;
uniform float brillo_puntas : hint_range(0.0, 1.0) = 0.03;
uniform float translucidencia : hint_range(0.0, 1.0) = 0.06;
uniform float oclusion_base : hint_range(0.0, 1.0) = 0.08;

group_uniforms Viento;
uniform vec2 direccion_viento = vec2(0.868, 0.496);
uniform float velocidad_viento : hint_range(0.0, 10.0) = 2.0;
uniform float fuerza_viento : hint_range(0.0, 2.0) = 0.18;
uniform float escala_onda : hint_range(0.1, 20.0) = 2.5;
uniform float turbulencia : hint_range(0.0, 2.0) = 0.35;

group_uniforms Interaccion_Suave;
uniform vec3 posicion_jugador = vec3(0.0, 9999.0, 0.0);
uniform vec3 posicion_fantasma = vec3(0.0, 9999.0, 0.0);
uniform float radio_interaccion : hint_range(0.1, 3.0) = 0.75;
uniform float fuerza_interaccion : hint_range(0.0, 2.0) = 0.45;

group_uniforms TexturaRuido;
uniform sampler2D textura_ruido : hint_default_white;
uniform bool usar_textura_ruido = false;

group_uniforms Desvanecimiento_Distancia;
uniform bool desvanecimiento_distancia = true;
uniform float distancia_fade_inicio : hint_range(10.0, 150.0) = 40.0;
uniform float distancia_fade_fin : hint_range(10.0, 200.0) = 60.0;

group_uniforms CaidaBordeIsla;
uniform bool habilitar_caida_borde = true;
uniform float caida_borde_vertical : hint_range(0.0, 1.5, 0.01) = 0.34;
uniform float empuje_borde_exterior : hint_range(0.0, 1.0, 0.01) = 0.16;

varying float factor_altura;
varying float v_variacion_brizna;
varying vec3 v_color_final;
varying float v_ao_valor;
varying float v_backlight_factor;
varying vec3 v_normal_up;

float hash_pasto_2d(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	// factor_altura: 0.0 en la raíz (suelo), 1.0 en la punta afilada
	factor_altura = clamp(UV.y, 0.0, 1.0);

	// Posición de la raíz en mundo y distancia a la cámara
	vec3 root_mundo = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_pos_mundo = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dist_cam = distance(root_mundo, cam_pos_mundo);

	float escala_dist = 1.0;
	if (desvanecimiento_distancia) {
		float t_dist = clamp((dist_cam - distancia_fade_inicio) / max(0.1, distancia_fade_fin - distancia_fade_inicio), 0.0, 1.0);
		escala_dist = 1.0 - smoothstep(0.0, 1.0, t_dist);
	}

	// Early-out por distancia: evita calcular bordes, viento, ruido e interacción fuera de rango
	if (escala_dist <= 0.001) {
		VERTEX = (VIEW_MATRIX * vec4(root_mundo, 1.0)).xyz;
		vec3 up_raw = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		v_normal_up = length(up_raw) > 0.0001 ? normalize(up_raw) : vec3(0.0, 1.0, 0.0);
		NORMAL = v_normal_up;
		v_variacion_brizna = 0.0;
		v_color_final = color_base.rgb;
		v_ao_valor = 1.0;
		v_backlight_factor = 0.0;
	} else {
		// Variación sutil entre briznas (mezcla de ondas suaves espaciales + hash por instancia)
		float macro_onda = sin(root_mundo.x * variacion_macro_escala * 6.2831) * cos(root_mundo.z * variacion_macro_escala * 6.2831) * 0.5 + 0.5;
		float micro_hash = hash_pasto_2d(floor(root_mundo.xz * 20.0));
		v_variacion_brizna = mix(macro_onda, micro_hash, 0.65) * variacion_brizna_fuerza;

		// Cálculo de color, gradiente, AO y backlight en vértice (optimización móvil)
		vec4 base_var = mix(color_base, color_base_secundario, v_variacion_brizna);
		vec4 punta_var = mix(color_punta, color_punta_secundario, v_variacion_brizna);
		float factor_t = clamp(factor_altura / max(0.01, suavizado_gradiente), 0.0, 1.0);
		float factor_color = pow(max(factor_t, 0.0001), curva_gradiente);
		vec3 col_rgb = mix(base_var.rgb, punta_var.rgb, factor_color);
		if (brillo_puntas > 0.01) {
			float brillo = smoothstep(0.75, 1.0, factor_altura) * brillo_puntas;
			col_rgb += punta_var.rgb * (brillo * 0.25);
		}
		float luma = dot(col_rgb, vec3(0.299, 0.587, 0.114));
		v_color_final = mix(vec3(luma), col_rgb, saturacion);
		v_ao_valor = mix(1.0 - oclusion_base, 1.0, pow(max(factor_altura, 0.0001), 0.70));
		v_backlight_factor = translucidencia * smoothstep(0.6, 1.0, factor_altura);

		// Escala progresiva por brizna: reduce suavemente altura y grosor hacia el suelo sin pops
		VERTEX.y *= escala_dist;
		VERTEX.xz *= escala_dist;

		// Curvatura natural hacia abajo en los bordes de las islas (codificada en INSTANCE_CUSTOM.rgb desde GeneradorPasto)
		vec3 pos_mundo;
		if (habilitar_caida_borde && INSTANCE_CUSTOM.b > 0.001) {
			vec2 dir_afuera = INSTANCE_CUSTOM.rg * 2.0 - 1.0;
			float peso_borde = INSTANCE_CUSTOM.b;
			float len_dir = length(dir_afuera);
			dir_afuera = len_dir > 0.001 ? dir_afuera / len_dir : vec2(1.0, 0.0);

			// Extraer la escala y altura real de la brizna para doblarla en un arco circular continuo
			// sin que jamás se pliegue sobre sí misma ni quede invertida bajo su raíz
			float len_up = length(MODEL_MATRIX[1].xyz);
			float escala_inst = max(len_up, 0.001);
			float h_vert = max(VERTEX.y, 0.0);
			vec3 v_base = vec3(VERTEX.x, 0.0, VERTEX.z);
			vec3 pos_base_mundo = (MODEL_MATRIX * vec4(v_base, 1.0)).xyz;
			vec3 up_inst = len_up > 0.0001 ? MODEL_MATRIX[1].xyz / len_up : vec3(0.0, 1.0, 0.0);

			// Ángulo progresivo de doblado desde la raíz (0 rad) hasta la punta (hasta ~108° en el filo extremo)
			float ang_max = (1.15 + clamp(caida_borde_vertical, 0.0, 1.2) * 0.85) * peso_borde;
			float theta = pow(max(factor_altura, 0.0001), 1.15) * ang_max;

			// Integración analítica suave de arco: mantiene la longitud de la brizna sin aplastarla ni invertirla
			float reach_up = h_vert * escala_inst * (sin( max(theta, 0.05) ) / max(theta, 0.05));
			float reach_out = h_vert * escala_inst * ((1.0 - cos(theta)) / max(theta, 0.05)) * (1.0 + empuje_borde_exterior * 1.4);
			// Caída adicional suave solo en el tramo final de la punta cuando asoma por el precipicio
			float caida_punta = pow(max(factor_altura, 0.0001), 2.0) * h_vert * escala_inst * (0.42 * clamp(caida_borde_vertical / 0.34, 0.2, 2.0)) * smoothstep(0.35, 1.0, peso_borde);

			pos_mundo = pos_base_mundo
				+ up_inst * (reach_up - caida_punta)
				+ vec3(dir_afuera.x, 0.0, dir_afuera.y) * reach_out;
		} else {
			pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		}

		// 1. Simulación de Viento suave
		float len_viento_sq = dot(direccion_viento, direccion_viento);
		vec2 dir_viento = len_viento_sq > 0.0001 ? direccion_viento * inversesqrt(len_viento_sq) : vec2(1.0, 0.0);

		float inv_escala = 1.0 / max(0.1, escala_onda);
		float tiempo = TIME * velocidad_viento;
		float coord_onda = (pos_mundo.x * dir_viento.x + pos_mundo.z * dir_viento.y) * inv_escala;
		float onda1 = sin(tiempo + coord_onda);
		float onda2 = cos(tiempo * 1.5 + (pos_mundo.x * dir_viento.y - pos_mundo.z * dir_viento.x) * (inv_escala * 1.42857)) * turbulencia;

		float viento_magnitud = (onda1 + onda2) * fuerza_viento;

		if (usar_textura_ruido) {
			vec2 noise_uv = (pos_mundo.xz * 0.06) + dir_viento * (TIME * velocidad_viento * 0.04);
			float ruido = texture(textura_ruido, noise_uv).r * 2.0 - 1.0;
			viento_magnitud += ruido * fuerza_viento * 0.4;
		}

		float escala_y_inst = clamp(length(MODEL_MATRIX[1].xyz), 0.05, 2.0);
		float flexion_altura = pow(max(factor_altura, 0.0001), 1.4) * escala_y_inst;

		vec3 viento_mundo = vec3(
			dir_viento.x * viento_magnitud,
			-abs(viento_magnitud) * 0.2,
			dir_viento.y * viento_magnitud
		) * flexion_altura;

		// 2. Interacción Suave con Personajes
		vec3 empuje_mundo = vec3(0.0);
		float r_interac_sq = radio_interaccion * radio_interaccion;

		// Interacción Jugador (verificación rápida de distancia cuadrática en XZ)
		vec3 delta_jugador = pos_mundo - posicion_jugador;
		if (abs(delta_jugador.y) < 1.8) {
			float dist_sq_j = delta_jugador.x * delta_jugador.x + delta_jugador.z * delta_jugador.z;
			if (dist_sq_j < r_interac_sq && dist_sq_j > 0.0001) {
				float dist_jugador = sqrt(dist_sq_j);
				float factor_suave = smoothstep(radio_interaccion, 0.0, dist_jugador);
				float factor = factor_suave * factor_suave * fuerza_interaccion * flexion_altura;
				empuje_mundo += (vec3(delta_jugador.x, 0.0, delta_jugador.z) / dist_jugador * factor * 0.35) + vec3(0.0, -factor * 0.75, 0.0);
			}
		}

		// Interacción Fantasma
		vec3 delta_fantasma = pos_mundo - posicion_fantasma;
		if (abs(delta_fantasma.y) < 1.8) {
			float dist_sq_f = delta_fantasma.x * delta_fantasma.x + delta_fantasma.z * delta_fantasma.z;
			if (dist_sq_f < r_interac_sq && dist_sq_f > 0.0001) {
				float dist_fantasma = sqrt(dist_sq_f);
				float factor_suave_f = smoothstep(radio_interaccion, 0.0, dist_fantasma);
				float factor_f = factor_suave_f * factor_suave_f * fuerza_interaccion * flexion_altura;
				empuje_mundo += (vec3(delta_fantasma.x, 0.0, delta_fantasma.z) / dist_fantasma * factor_f * 0.35) + vec3(0.0, -factor_f * 0.75, 0.0);
			}
		}

		vec3 pos_final_mundo = pos_mundo + (viento_mundo + empuje_mundo) * escala_dist;
		VERTEX = (VIEW_MATRIX * vec4(pos_final_mundo, 1.0)).xyz;

		// Normales estilizadas hacia arriba (Upward Foliage Normals) para iluminación uniforme total sin sombras de espalda
		vec3 up_raw = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		v_normal_up = length(up_raw) > 0.0001 ? normalize(up_raw) : vec3(0.0, 1.0, 0.0);
		NORMAL = v_normal_up;
	}
}

void fragment() {
	// Anula el volteo automático de NORMAL en caras traseras (cull_disabled) sin multiplicar matrices en fragment
	NORMAL = v_normal_up;
	ALBEDO = v_color_final;
	// Compensa la oclusión densa del campo sin aclarar la iluminación global.
	EMISSION = clamp(v_color_final * brillo_autiluminado, vec3(0.0), vec3(2.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;

	// AO sutil basado en altura para preservar variación suave entre briznas
	AO = v_ao_valor;
	AO_LIGHT_AFFECT = 0.25;

	BACKLIGHT = color_punta.rgb * v_backlight_factor;
}

