shader_type spatial;
render_mode blend_add, unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled;

// ===================================================================
// SHADER DE DESTELLO SOLAR Y LUNAR (SOLAR FLARE / LUNAR FLARE)
// Proyecto Limbo - Optimizado para PC y Mobile
// Blend aditivo + oclusión exacta por GPU depth_texture (oculta tras
// hojas, troncos, rocas, islas y personajes con transición suave).
// ===================================================================

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec2 posicion_astro = vec2(0.5, 0.3);
uniform float intensidad : hint_range(0.0, 2.0) = 0.0;
uniform float factor_luna : hint_range(0.0, 1.0) = 0.0; // 0.0 = Solar, 1.0 = Lunar
uniform float relacion_aspecto = 1.7778;
uniform float escala_global : hint_range(0.4, 2.0) = 1.0;

group_uniforms ColoresSolar;
uniform vec4 color_solar_nucleo : source_color = vec4(1.0, 0.97, 0.82, 1.0);
uniform vec4 color_solar_halo : source_color = vec4(1.0, 0.82, 0.38, 1.0);
uniform vec4 color_solar_fantasma : source_color = vec4(1.0, 0.68, 0.32, 1.0);

group_uniforms ColoresLunar;
uniform vec4 color_lunar_nucleo : source_color = vec4(0.90, 0.97, 1.0, 1.0);
uniform vec4 color_lunar_halo : source_color = vec4(0.28, 0.78, 1.0, 1.0);
uniform vec4 color_lunar_fantasma : source_color = vec4(0.42, 0.56, 0.98, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

float es_cielo(vec2 uv_s) {
	vec2 uvc = clamp(uv_s, vec2(0.002), vec2(0.998));
	float d_raw = texture(depth_texture, uvc).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return step(0.9999, d_raw);
#else
	return step(d_raw, 0.0001);
#endif
}

float calcular_visibilidad_astro(vec2 uv_astro, float aspecto) {
	vec2 off = vec2(0.016 / max(aspecto, 0.5), 0.016);
	float v = es_cielo(uv_astro) * 2.0;
	v += es_cielo(uv_astro + vec2( off.x,  off.y));
	v += es_cielo(uv_astro + vec2(-off.x,  off.y));
	v += es_cielo(uv_astro + vec2( off.x, -off.y));
	v += es_cielo(uv_astro + vec2(-off.x, -off.y));
	return v / 6.0;
}

float disco_suave(vec2 p, vec2 centro, float radio, float suavidad) {
	float d = length(p - centro);
	return 1.0 - smoothstep(max(radio - suavidad, 0.0), radio + suavidad, d);
}

float anillo_suave(vec2 p, vec2 centro, float radio, float grosor) {
	float d = abs(length(p - centro) - radio);
	return 1.0 - smoothstep(0.0, max(grosor, 0.0005), d);
}

float hexagono_suave(vec2 p, vec2 centro, float radio, float suavidad) {
	vec2 q = abs(p - centro);
	float d = max(q.x * 0.866025 + q.y * 0.5, q.y) - radio;
	return 1.0 - smoothstep(-suavidad, suavidad, d);
}

void fragment() {
	float int_ef = intensidad * calcular_visibilidad_astro(posicion_astro, relacion_aspecto);
	if (int_ef <= 0.001) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		vec2 escala_vp = vec2(relacion_aspecto, 1.0);
		vec2 p = (SCREEN_UV - 0.5) * escala_vp;
		vec2 s = (posicion_astro - 0.5) * escala_vp;
		vec2 diff = (p - s) / max(escala_global, 0.2);
		float d = length(diff);
		float ang = atan(diff.y, diff.x);

		vec3 c_nucleo = mix(color_solar_nucleo.rgb, color_lunar_nucleo.rgb, factor_luna);
		vec3 c_halo = mix(color_solar_halo.rgb, color_lunar_halo.rgb, factor_luna);
		vec3 c_fant = mix(color_solar_fantasma.rgb, color_lunar_fantasma.rgb, factor_luna);

		// 1. Bloom atmosférico suave en dos capas alrededor del astro
		float bloom_ancho = exp(-d * 5.5) * 0.14;
		float bloom_nucleo = exp(-d * 18.0) * 0.28;
		vec3 col = c_halo * bloom_ancho + c_nucleo * bloom_nucleo;

		// 2. Rayos / Starburst estilizado
		float rot_sol = TIME * 0.06;
		float rayos_6 = pow(max(abs(cos((ang + rot_sol) * 3.0)), 0.0), 18.0);
		float rayos_12 = pow(max(abs(cos((ang - rot_sol * 0.7) * 6.0)), 0.0), 28.0) * 0.45;
		float perfil_rayos_sol = (rayos_6 + rayos_12) * exp(-d * 6.2) * 0.26;

		float rot_luna = TIME * 0.04;
		float cruz_4 = pow(max(abs(cos((ang + rot_luna) * 2.0)), 0.0), 42.0);
		float diag_4 = pow(max(abs(sin((ang + rot_luna) * 2.0)), 0.0), 56.0) * 0.48;
		float perfil_rayos_luna = (cruz_4 + diag_4) * exp(-d * 7.8) * 0.30;

		float rayos = mix(perfil_rayos_sol, perfil_rayos_luna, factor_luna);
		col += mix(c_halo, c_nucleo, 0.55) * rayos;

		// 3. Haz anamórfico horizontal sutil
		float ancho_haz = mix(34.0, 48.0, factor_luna);
		float dec_haz = mix(2.4, 3.1, factor_luna);
		float haz_h = exp(-abs(diff.y) * ancho_haz) * exp(-abs(diff.x) * dec_haz);
		float fuerza_haz = mix(0.18, 0.15, factor_luna);
		col += mix(c_halo, c_nucleo, 0.45) * haz_h * fuerza_haz;

		// 4. Corona / Iris sutil con franja cromática delicada
		float radio_iris = mix(0.145, 0.125, factor_luna);
		float iris_r = anillo_suave(diff, vec2(0.0), radio_iris + 0.008, 0.022);
		float iris_g = anillo_suave(diff, vec2(0.0), radio_iris, 0.020);
		float iris_b = anillo_suave(diff, vec2(0.0), radio_iris - 0.008, 0.022);
		vec3 tinte_iris_sol = vec3(1.0, 0.78, 0.48);
		vec3 tinte_iris_luna = vec3(0.55, 0.85, 1.0);
		vec3 tinte_iris = mix(tinte_iris_sol, tinte_iris_luna, factor_luna);
		col += vec3(iris_r, iris_g, iris_b) * tinte_iris * 0.065;

		// 5. Fantasmas ópticos (lens ghosts) a lo largo del eje óptico
		float inv_esc = 1.0 / max(escala_global, 0.2);
		vec2 p_g = p * inv_esc;
		vec2 s_g = s * inv_esc;

		// Ghost 1 (0.45): bokeh hexagonal suave cálido/cian
		col += c_fant * hexagono_suave(p_g, s_g * 0.45, 0.055, 0.028) * 0.085;

		// Ghost 2 (-0.25): pequeño punto brillante de acento
		col += c_nucleo * disco_suave(p_g, s_g * -0.25, 0.022, 0.016) * 0.12;

		// Ghost 3 (-0.55): anillo grande muy tenue exterior
		col += mix(c_halo, c_fant, 0.4) * anillo_suave(p_g, s_g * -0.55, 0.115, 0.026) * 0.055;

		// Ghost 4 (-0.90): bokeh hexagonal mediano con leve separación cromática
		vec2 g4 = s_g * -0.90;
		vec2 eje = length(s_g) > 0.001 ? normalize(s_g) : vec2(1.0, 0.0);
		float h4_r = hexagono_suave(p_g, g4 + eje * 0.006, 0.044, 0.020);
		float h4_g = hexagono_suave(p_g, g4, 0.044, 0.020);
		float h4_b = hexagono_suave(p_g, g4 - eje * 0.006, 0.044, 0.020);
		vec3 tinte_g4 = mix(vec3(1.0, 0.80, 0.50), vec3(0.50, 0.72, 1.0), factor_luna);
		col += vec3(h4_r, h4_g, h4_b) * tinte_g4 * 0.095;

		// Ghost 5 (-1.25): pequeño anillo final
		col += c_halo * anillo_suave(p_g, s_g * -1.25, 0.042, 0.014) * 0.07;

		ALBEDO = clamp(col * int_ef, vec3(0.0), vec3(1.15));
		ALPHA = 1.0;
	}
}
