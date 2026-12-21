shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
stencil_mode write, compare_always, 1;

// ==============================================================================
// SHADER DE BURBUJA DE SUEÑO (ESTILO CARICATURA)
// Burbuja translúcida con borde Fresnel celeste-blanco, sutil iridiscencia
// pastel y reflejo especular ovalado en la esquina superior izquierda.
// ==============================================================================

uniform vec4 color_interior : source_color = vec4(0.55, 0.72, 0.85, 0.22);
uniform vec4 color_borde : source_color = vec4(0.68, 0.76, 0.82, 0.78);
uniform vec4 color_iridiscencia : source_color = vec4(0.66, 0.62, 0.78, 0.35);
uniform float potencia_fresnel : hint_range(0.8, 5.0) = 2.2;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, potencia_fresnel);

	// Reflejo especular ovalado estilo caricatura (arriba-izquierda)
	vec2 spec_uv = (n.xy - vec2(-0.34, 0.36)) * vec2(1.0, 1.45);
	float spec = smoothstep(0.28, 0.14, length(spec_uv));
	// Segundo puntito de brillo pequeño
	float spec2 = smoothstep(0.11, 0.05, length(n.xy - vec2(-0.14, 0.56)));
	float brillo_caricatura = max(spec * 0.55, spec2 * 0.40);

	// Sutil tono iridiscente pastel cerca del borde
	float iri = smoothstep(0.2, 0.9, fresnel) * (0.5 + 0.5 * sin(TIME * 2.4 + n.y * 4.0 + n.x * 3.0));
	vec3 col = mix(color_interior.rgb, color_iridiscencia.rgb, iri * 0.45);
	col = mix(col, color_borde.rgb, fresnel);
	col = mix(col, vec3(0.76, 0.80, 0.84), brillo_caricatura);

	float alpha = max(color_interior.a + fresnel * (color_borde.a - color_interior.a), brillo_caricatura * 0.75);
	ALBEDO = min(col, vec3(0.78));
	ALPHA = clamp(alpha, 0.0, 1.0);
}
