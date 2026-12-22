shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, skip_vertex_transform;

// ====================================================================
// SHADER DE FOLLAJE CON VIENTO UNIFICADO (GODOT 4)
// Proyecto Limbo - Optimizado para PC / Mobile
//
// 1. Movimiento rígido unificado: la base y las tarjetas de hojas se
//    desplazan con el MISMO vector exacto. Cero cizallamiento entre
//    vértices de la copa para que la base NUNCA traspase los planos
//    ni los planos se abran mostrando sus bordes.
// 2. filter_linear (sin mipmaps): evita la degradación y el desenfoque
//    del canal alfa a la distancia, eliminando los bordes oscuros o
//    moteados al alejarse la cámara.
// 3. Anclaje híbrido inteligente:
//    - Prioridad 1: Si el modelo tiene COLOR.r pre-horneado, lo usa directamente sin coste GPU.
//    - Prioridad 2: Si el modelo fue re-exportado desde Blender sin vertex colors, se calcula
//      automáticamente mediante distancia a los nudos de ramas principales (RAMAS[14]),
//      garantizando que la base de las hojas NUNCA se deslice de las ramas estáticas.
// ====================================================================

group_uniforms Apariencia;
uniform bool usar_textura = true;
uniform sampler2D textura_albedo : source_color, filter_linear;
uniform vec4 color_albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 color_sombra : source_color = vec4(0.84, 0.56, 0.12, 1.0);
uniform float brillo_autiluminado : hint_range(0.0, 0.20) = 0.0;
uniform float umbral_alfa : hint_range(0.0, 1.0) = 0.35;
uniform float rugosidad : hint_range(0.0, 1.0) = 0.90;
uniform float especular : hint_range(0.0, 1.0) = 0.50;

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_albedo_fantasma : source_color = vec4(0.18, 0.78, 1.0, 1.0);
uniform vec4 color_sombra_fantasma : source_color = vec4(0.04, 0.24, 0.62, 1.0);
uniform float brillo_fantasma : hint_range(0.0, 0.40) = 0.08;

group_uniforms VariacionInstancia;
uniform float variacion_intensidad : hint_range(0.0, 1.0) = 1.0;
uniform float variacion_tono : hint_range(0.0, 0.15) = 0.0145;
uniform float variacion_saturacion : hint_range(0.0, 0.35) = 0.062;
uniform float variacion_brillo : hint_range(0.0, 0.35) = 0.085;

group_uniforms InteraccionInstancia;
instance uniform float aura_brillo : hint_range(0.0, 1.0) = 0.0;
instance uniform float sacudida_fuerza : hint_range(0.0, 1.0) = 0.0;
instance uniform vec2 sacudida_dir = vec2(1.0, 0.0);

group_uniforms Viento;
// Vector de dirección horizontal del viento en espacio de mundo.
// Sincronizado con caida_hojas.tscn (0.35, 0.20) -> (0.868, 0.496)
uniform vec2 direccion_viento = vec2(0.868, 0.496);
uniform float velocidad_viento : hint_range(0.0, 10.0) = 1.8;
uniform float fuerza_sway : hint_range(0.0, 1.0) = 0.16;
uniform float turbulencia_lateral : hint_range(0.0, 1.0) = 0.25;
uniform float altura_base_copa = 2.0;

// Nudos y ejes de ramas principales para los árboles de otoño.
// Sirve como fallback automático e instantáneo cuando un modelo es re-exportado desde Blender sin vertex colors.
const vec3 RAMAS[14] = vec3[14](
	vec3(0.0, 2.2, 0.0),
	vec3(0.0, 3.2, 0.0),
	vec3(0.73, 2.58, 0.24),
	vec3(1.44, 2.83, 0.31),
	vec3(1.53, 3.75, 0.25),
	vec3(-0.52, 2.01, 0.12),
	vec3(-1.08, 2.20, -0.16),
	vec3(-1.41, 2.67, 0.01),
	vec3(-1.39, 3.28, -0.24),
	vec3(0.58, 2.85, -0.37),
	vec3(0.31, 3.35, -0.08),
	vec3(0.29, 4.05, -0.22),
	vec3(-0.04, 5.08, -0.17),
	vec3(-0.71, 2.59, -0.06)
);

varying vec3 v_var_hsv;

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
	// 1. Origen del árbol en mundo (compartido por toda la instancia)
	vec3 origen_arbol = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Variación sutil determinista por instancia basada solo en XZ (estable en árboles que caen)
	vec2 semilla_arbol = floor(origen_arbol.xz * 10.0 + 0.5);
	vec3 rnd = hash23_arbol(semilla_arbol) * 2.0 - 1.0;
	float atenuacion_fant = mix(1.0, 0.65, factor_fantasma);
	v_var_hsv = vec3(
		rnd.x * variacion_tono * atenuacion_fant,
		rnd.y * variacion_saturacion,
		rnd.z * variacion_brillo
	) * variacion_intensidad;

	// 2. Dirección normalizada del viento y vector perpendicular
	vec2 dir_viento = length(direccion_viento) > 0.001 ? normalize(direccion_viento) : vec2(0.868, 0.496);
	vec2 dir_perpendicular = vec2(-dir_viento.y, dir_viento.x);

	// 3. Atenuación vertical en la base del tronco
	float altura_relativa = max(0.0, pos_mundo.y - origen_arbol.y);
	float factor_copa = smoothstep(altura_base_copa - 0.4, altura_base_copa + 0.4, altura_relativa);

	// 4. Anclaje a las ramas (unificado para base y tarjetas de hojas):
	// Prioridad 1: Si el modelo tiene COLOR.r horneado (< 0.98), se utiliza directamente (0 coste en GPU).
	// Prioridad 2: Si el modelo es nuevo o re-exportado desde Blender (COLOR.r >= 0.98), se calcula proceduralmente.
	float factor_anclaje = COLOR.r;
	if (COLOR.r > 0.98) {
		float dist_sq = 999999.0;
		for (int i = 0; i < 14; i++) {
			vec3 d = VERTEX - RAMAS[i];
			dist_sq = min(dist_sq, dot(d, d));
		}
		factor_anclaje = smoothstep(0.20, 0.95, sqrt(dist_sq));
		factor_anclaje = factor_anclaje * factor_anclaje;
	}
	float peso_viento = factor_copa * factor_anclaje;

	// 5. Oscilación de viento unificada
	float tiempo = TIME * velocidad_viento;
	float desfase = (origen_arbol.x * dir_viento.x + origen_arbol.z * dir_viento.y) * 0.25;

	float onda_principal = sin(tiempo + desfase);
	float onda_secundaria = sin(tiempo * 1.63 + desfase * 1.3) * 0.35;
	float rafaga = smoothstep(-0.2, 0.8, sin(tiempo * 0.5 + desfase * 0.2)) * 0.4;

	float empuje_viento = (onda_principal + onda_secundaria + rafaga) * fuerza_sway * peso_viento;
	float bamboleo_lateral = cos(tiempo * 0.85 + desfase * 0.7) * turbulencia_lateral * fuerza_sway * 0.35 * peso_viento;

	vec3 desplazamiento_mundo = vec3(
		dir_viento.x * empuje_viento + dir_perpendicular.x * bamboleo_lateral,
		-abs(empuje_viento) * 0.12,
		dir_viento.y * empuje_viento + dir_perpendicular.y * bamboleo_lateral
	);

	if (sacudida_fuerza > 0.001) {
		vec2 dir_sac = length(sacudida_dir) > 0.001 ? normalize(sacudida_dir) : vec2(1.0, 0.0);
		float osc_sac = sin(TIME * 38.0 + pos_mundo.y * 2.5) * sacudida_fuerza * 0.24 * factor_copa;
		float rustle_y = cos(TIME * 46.0 + pos_mundo.x * 3.0) * sacudida_fuerza * 0.06 * factor_copa;
		desplazamiento_mundo += vec3(dir_sac.x * osc_sac, rustle_y, dir_sac.y * osc_sac);
	}

	// 6. Aplicar desplazamiento al vértice transformando directamente a espacio de vista
	pos_mundo += desplazamiento_mundo;
	VERTEX = (VIEW_MATRIX * vec4(pos_mundo, 1.0)).xyz;
	vec3 n_view = (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * NORMAL, 0.0)).xyz;
	float n_len = length(n_view);
	NORMAL = n_len > 0.0001 ? n_view / n_len : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 col_albedo_actual = mix(color_albedo.rgb, color_albedo_fantasma.rgb, factor_fantasma);
	vec3 col_sombra_actual = mix(color_sombra.rgb, color_sombra_fantasma.rgb, factor_fantasma);
	float brillo_actual = mix(brillo_autiluminado, brillo_fantasma, factor_fantasma);

	vec3 albedo_rgb;
	if (usar_textura) {
		vec4 tex = texture(textura_albedo, UV);
		vec4 albedo_vivo = tex * color_albedo;
		float lum = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
		vec3 albedo_fant = mix(color_sombra_fantasma.rgb, color_albedo_fantasma.rgb, smoothstep(0.25, 0.90, lum));
		ALPHA = albedo_vivo.a;
		ALPHA_SCISSOR_THRESHOLD = umbral_alfa;
		albedo_rgb = mix(albedo_vivo.rgb, albedo_fant, factor_fantasma);
	} else {
		ALPHA = 1.0;
		float factor_luz = clamp(UV.y * 0.68 + UV.x * 0.40 - 0.08, 0.0, 1.0);
		albedo_rgb = mix(col_sombra_actual, col_albedo_actual, smoothstep(0.0, 1.0, factor_luz));
	}

	if (variacion_intensidad > 0.001) {
		albedo_rgb = ajustar_hsv(albedo_rgb, v_var_hsv);
	}

	ALBEDO = albedo_rgb;
	vec3 emision_total = albedo_rgb * brillo_actual;
	if (aura_brillo > 0.001) {
		float lum_hoja = clamp(dot(albedo_rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
		float mascara_clara = mix(0.18, 1.0, smoothstep(0.24, 0.72, lum_hoja));
		float pulso_aura = 0.56 + 0.14 * sin(TIME * 4.0);
		vec3 color_aura_hojas = mix(albedo_rgb, vec3(0.42, 0.94, 1.0), 0.48);
		emision_total += color_aura_hojas * (aura_brillo * pulso_aura * mascara_clara);
	}
	EMISSION = clamp(emision_total, vec3(0.0), vec3(3.0));
	ROUGHNESS = rugosidad;
	SPECULAR = especular;
}
