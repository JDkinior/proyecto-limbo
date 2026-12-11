// ══════════════════════════════════════════════════════════════════════════════
// SHADER DE SILUETA DE OCLUSIÓN (X-RAY)
// ══════════════════════════════════════════════════════════════════════════════
// Este shader se encarga de renderizar la silueta estilizada de un personaje
// cuando este se encuentra oculto detrás de obstáculos u objetos del escenario.
//
// Gracias al modo `depth_test_inverted`, el rasterizador solo dibuja los
// fragmentos cuya profundidad es mayor a la geometría previamente renderizada
// (es decir, cuando hay un muro u obstáculo en la línea de visión de la cámara).
// ══════════════════════════════════════════════════════════════════════════════

shader_type spatial;
render_mode depth_test_inverted, depth_draw_never, unshaded, cull_back, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

group_uniforms ColorYBrillo;
// Color base de la silueta y nivel de transparencia (Alpha).
uniform vec4 color_silueta : source_color = vec4(1.0, 0.55, 0.12, 0.85);
// Multiplicador de luminosidad para hacer resaltar la silueta en entornos oscuros o con Glow.
uniform float intensidad_brillo : hint_range(0.5, 3.0, 0.05) = 1.15;
// Separación mínima en metros entre el oclusor y el personaje (descarta auto-oclusión y pasto cercano).
uniform float distancia_minima_oclusion : hint_range(0.0, 3.0, 0.05) = 0.85;
// Suavizado en metros de la transición de aparición de la silueta.
uniform float suavizado_oclusion : hint_range(0.05, 1.5, 0.05) = 0.35;

group_uniforms ContornoFresnel;
// Si está activo, ilumina más los bordes del personaje para resaltar su silueta tridimensional.
uniform bool usar_borde_fresnel = true;
// Controla la concentración del brillo en los bordes (valores más altos = borde más fino).
uniform float potencia_fresnel : hint_range(0.2, 6.0, 0.1) = 2.2;
// Intensidad añadida al efecto Fresnel en los bordes.
uniform float factor_fresnel : hint_range(0.0, 1.0, 0.05) = 0.45;

group_uniforms EfectoMistico;
// Activa una suave oscilación rítmica (pulsación) en la luminosidad de la silueta.
uniform bool pulso_activo = false;
// Frecuencia de la pulsación de la silueta.
uniform float velocidad_pulso : hint_range(0.2, 5.0, 0.1) = 2.0;

void fragment() {
	float alpha_base = clamp(color_silueta.a, 0.0, 1.0);
	if (alpha_base < 0.01) {
		discard;
	}

	// Medir distancia en metros entre el oclusor en el Z-buffer y el fragmento del personaje.
	float depth_raw = texture(depth_texture, SCREEN_UV).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw * 2.0 - 1.0);
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float z_oclusor = -(view_pos.z / (abs(view_pos.w) > 0.00001 ? view_pos.w : 1.0));
	float z_personaje = -VERTEX.z;
	float separacion = z_personaje - z_oclusor;
	float factor_oclusion = smoothstep(
		distancia_minima_oclusion,
		distancia_minima_oclusion + max(suavizado_oclusion, 0.01),
		separacion
	);
	alpha_base *= factor_oclusion;
	if (alpha_base < 0.01) {
		discard;
	}

	vec3 color_final = color_silueta.rgb * intensidad_brillo;
	float alpha_final = alpha_base;

	// Efecto de halo en el contorno (Fresnel) manteniendo la saturación del color
	if (usar_borde_fresnel) {
		vec3 n_frag = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
		vec3 v_frag = length(VIEW) > 0.0001 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
		float fresnel = pow(max(1.0 - clamp(dot(n_frag, v_frag), 0.0, 1.0), 0.0001), potencia_fresnel);
		float borde = fresnel * factor_fresnel;
		color_final *= (1.0 + borde * 0.45);
		alpha_final = mix(alpha_base * 0.90, min(alpha_base * 1.15, 1.0), borde);
	}

	// Pulsación sutil opcional
	if (pulso_activo) {
		float pulso = 0.5 + 0.5 * sin(TIME * velocidad_pulso);
		color_final *= (0.85 + 0.3 * pulso);
		alpha_final *= (0.9 + 0.1 * pulso);
	}

	float final_a = clamp(alpha_final, 0.0, 1.0);
	if (final_a < 0.01) {
		discard;
	}
	ALBEDO = color_final;
	ALPHA = final_a;
}
