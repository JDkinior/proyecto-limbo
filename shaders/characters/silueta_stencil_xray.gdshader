shader_type spatial;
render_mode blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, unshaded, fog_disabled;
stencil_mode read, compare_not_equal, 1;

// ==============================================================================
// SILUETA X-RAY CON STENCIL Y FILTRO DE PROFUNDIDAD (PROYECTO LIMBO)
// Filtra el contacto cercano con el suelo (sentarse, caer, desniveles) para
// evitar el borde brillante en la base de los personajes, manteniendo el X-Ray
// nítido detrás de obstáculos reales (árboles, muros, rocas).
// ==============================================================================

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec4 color_silueta : source_color = vec4(1.0, 0.55, 0.12, 0.85);
uniform float distancia_minima_oclusion : hint_range(0.0, 2.5, 0.05) = 0.52;
uniform float suavizado_oclusion : hint_range(0.05, 1.0, 0.05) = 0.22;

void fragment() {
	float alpha_base = clamp(color_silueta.a, 0.0, 1.0);
	if (alpha_base < 0.01) {
		discard;
	}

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
	if (factor_oclusion < 0.01) {
		discard;
	}

	ALBEDO = color_silueta.rgb;
	ALPHA = clamp(alpha_base * factor_oclusion, 0.0, 1.0);
}
