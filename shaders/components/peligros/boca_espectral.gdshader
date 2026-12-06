shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

// ==============================================================================
// SHADER DE BOCA LUMINOSA ESPECTRAL (PROYECTO LIMBO)
// Deforma suavemente la boca emisiva del enemigo espectral y del jefe
// con la misma función elíptica que el cuerpo para evitar desgarres en costuras.
// ==============================================================================

uniform vec4 color_boca : source_color = vec4(0.95, 0.02, 0.05, 1.0);
uniform vec4 color_emision : source_color = vec4(1.0, 0.06, 0.08, 1.0);
uniform float energia_emision = 3.8;
uniform float fade : hint_range(0.0, 1.0) = 0.0;

uniform vec3 centro_boca = vec3(0.0, -0.445, 0.872);
uniform float apertura_boca : hint_range(0.5, 1.8) = 1.0;
uniform float ancho_boca : hint_range(0.6, 1.4) = 1.0;
uniform float curvatura_boca : hint_range(-0.15, 0.15) = 0.0;
uniform float desplazamiento_y_boca : hint_range(-0.08, 0.08) = 0.0;

vec3 aplicar_deformacion_boca(vec3 v) {
	vec2 rel_xy = v.xy - centro_boca.xy;
	float d = length(rel_xy / vec2(0.48, 0.28));
	float w = (1.0 - smoothstep(0.62, 1.0, d)) * smoothstep(0.55, 0.72, v.z);
	if (w <= 0.0001) {
		return v;
	}
	float x_norm = rel_xy.x / 0.28;
	vec3 offset = vec3(
		rel_xy.x * (ancho_boca - 1.0),
		rel_xy.y * (apertura_boca - 1.0) + curvatura_boca * (x_norm * x_norm) + desplazamiento_y_boca,
		0.0
	);
	return v + offset * w;
}

void vertex() {
	VERTEX = aplicar_deformacion_boca(VERTEX);
}

void fragment() {
	ALBEDO = color_boca.rgb;
	EMISSION = color_emision.rgb * energia_emision * (1.0 - fade);
	ROUGHNESS = 0.45;
	METALLIC = 0.0;
	ALPHA = color_boca.a * (1.0 - fade);
}
