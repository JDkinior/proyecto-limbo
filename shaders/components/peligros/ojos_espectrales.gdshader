shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;

// ==============================================================================
// SHADER DE OJOS ESPECTRALES (PROYECTO LIMBO)
// Anima escala vertical, parpadeo y mirada en espacio de modelo, recortando
// estrictamente el borde superior de cada ojo debajo de la línea de su ceja.
// ==============================================================================

uniform vec4 color_ojo : source_color = vec4(0.95, 0.02, 0.05, 1.0);
uniform vec4 color_emision : source_color = vec4(1.0, 0.06, 0.08, 1.0);
uniform float energia_emision = 3.8;
uniform float fade : hint_range(0.0, 1.0) = 0.0;

uniform mat4 ojos_a_modelo;
uniform mat4 modelo_a_ojos;

uniform float ojo_centro_y = -0.015;
uniform float ojo_escala_y = 1.0;
uniform float factor_parpadeo : hint_range(0.0, 1.0) = 0.0;
uniform float ojo_offset_x = 0.0;

uniform vec3 ceja_centro_der = vec3(0.25, 0.19, 0.81);
uniform float ceja_angulo_base = 0.536;
uniform float ceja_grosor_inf = 0.036;
uniform float ceja_margen_ojo = 0.012;
uniform float ceja_angulo_izq = 0.0;
uniform float ceja_angulo_der = 0.0;
uniform float ceja_altura_izq = 0.0;
uniform float ceja_altura_der = 0.0;

void vertex() {
	vec3 p = (ojos_a_modelo * vec4(VERTEX, 1.0)).xyz;

	float esc_y = ojo_escala_y * mix(1.0, 0.08, factor_parpadeo);
	p.y = ojo_centro_y + (p.y - ojo_centro_y) * esc_y;
	p.x += ojo_offset_x;

	bool es_der = p.x >= 0.0;
	vec2 c = vec2(es_der ? ceja_centro_der.x : -ceja_centro_der.x, ceja_centro_der.y);
	float ang = es_der ? ceja_angulo_der : ceja_angulo_izq;
	float dy = es_der ? ceja_altura_der : ceja_altura_izq;

	vec2 off_inf = vec2(0.0, -ceja_grosor_inf);
	float ca = cos(ang);
	float sa = sin(ang);
	vec2 p_rot = c + vec2(off_inf.x * ca - off_inf.y * sa, off_inf.x * sa + off_inf.y * ca) + vec2(0.0, dy);
	float a_tot = clamp((es_der ? ceja_angulo_base : -ceja_angulo_base) + ang, -1.05, 1.05);
	float y_lim = p_rot.y + tan(a_tot) * (p.x - p_rot.x) - ceja_margen_ojo;

	p.y = min(p.y, y_lim);

	VERTEX = (modelo_a_ojos * vec4(p, 1.0)).xyz;
}

void fragment() {
	ALBEDO = color_ojo.rgb;
	EMISSION = color_emision.rgb * energia_emision * (1.0 - fade);
	ROUGHNESS = 0.35;
	METALLIC = 0.0;
	ALPHA = color_ojo.a * (1.0 - fade);
}
