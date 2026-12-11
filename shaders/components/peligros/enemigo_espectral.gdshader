shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_toon, specular_toon;

// ===================================================================
// SHADER DE ENEMIGO ESPECTRAL (PROYECTO LIMBO)
// Silueta oscura, morada/grisácea con resalte Fresnel violeta eléctrico,
// ondulación etérea en las colas y ojos carmesí brillantes.
// ===================================================================

group_uniforms Colores;
uniform vec4 color_cuerpo : source_color = vec4(0.28, 0.30, 0.34, 0.96);
uniform vec4 color_fresnel : source_color = vec4(0.88, 0.92, 0.96, 1.0);
uniform vec4 color_nucleo_oscuro : source_color = vec4(0.08, 0.09, 0.11, 1.0);

group_uniforms Emision;
uniform float fuerza_emision : hint_range(0.0, 5.0) = 1.15;
uniform float exponente_fresnel : hint_range(0.5, 6.0) = 2.0;
uniform float velocidad_pulso : hint_range(0.1, 5.0) = 2.0;

group_uniforms DeformacionOndulante;
uniform float ondulacion_colas : hint_range(0.0, 0.2) = 0.04;
uniform float velocidad_colas : hint_range(0.5, 8.0) = 3.5;

group_uniforms Fade;
uniform float fade : hint_range(0.0, 1.0) = 0.0;

group_uniforms Tangibilidad;
uniform float factor_tangible : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_tangible_destello : source_color = vec4(0.3, 0.85, 1.0, 1.0);

group_uniforms PropiedadesSuperficie;
uniform float rugosidad : hint_range(0.0, 1.0) = 0.40;
uniform float metalico : hint_range(0.0, 1.0) = 0.0;
uniform float especular : hint_range(0.0, 1.0) = 0.5;

group_uniforms ExpresionCejas;
uniform float ceja_activa = 0.0;
uniform float ceja_angulo_izq = 0.0;
uniform float ceja_angulo_der = 0.0;
uniform float ceja_altura_izq = 0.0;
uniform float ceja_altura_der = 0.0;
uniform vec3 ceja_centro_der = vec3(0.24, 0.14, 0.82);

group_uniforms ExpresionBoca;
uniform float boca_activa = 0.0;
uniform vec3 centro_boca = vec3(0.0, -0.445, 0.872);
uniform float apertura_boca : hint_range(0.5, 1.8) = 1.0;
uniform float ancho_boca : hint_range(0.6, 1.4) = 1.0;
uniform float curvatura_boca : hint_range(-0.15, 0.15) = 0.0;
uniform float desplazamiento_y_boca : hint_range(-0.08, 0.08) = 0.0;

varying float pos_y_local;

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
	pos_y_local = VERTEX.y;

	if (ceja_activa > 0.5) {
		bool es_der = VERTEX.x >= 0.0;
		vec3 centro = vec3(es_der ? ceja_centro_der.x : -ceja_centro_der.x, ceja_centro_der.y, ceja_centro_der.z);
		float ang = es_der ? ceja_angulo_der : ceja_angulo_izq;
		float dy = es_der ? ceja_altura_der : ceja_altura_izq;
		vec2 rel = VERTEX.xy - centro.xy;
		float c = cos(ang);
		float s = sin(ang);
		VERTEX.x = centro.x + (rel.x * c - rel.y * s);
		VERTEX.y = centro.y + (rel.x * s + rel.y * c) + dy;
		VERTEX.z += 0.025;
	} else {
		if (boca_activa > 0.5) {
			VERTEX = aplicar_deformacion_boca(VERTEX);
		}
		// Ondulación etérea más pronunciada en la parte inferior (colas, debajo de la boca)
		float factor_altura = clamp(-VERTEX.y - 0.62, 0.0, 1.5);
		float onda_x = sin(TIME * velocidad_colas + VERTEX.y * 3.0) * ondulacion_colas * factor_altura;
		float onda_z = cos(TIME * velocidad_colas * 0.8 + VERTEX.y * 2.5) * ondulacion_colas * factor_altura;

		VERTEX.x += onda_x;
		VERTEX.z += onda_z;
	}
}

void fragment() {
	vec3 n_frag = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_frag = length(VIEW) > 0.0001 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float dot_nv = clamp(dot(n_frag, v_frag), 0.0, 1.0);
	float fresnel = pow(max(1.0 - dot_nv, 0.0001), exponente_fresnel);
	
	// Pulso de respiración espectral
	float pulso = sin(TIME * velocidad_pulso) * 0.5 + 0.5;
	
	// Mezcla entre cuerpo gris-ahumado y borde plateado brillante
	vec3 albedo_base = mix(color_fresnel.rgb * 0.85, mix(color_nucleo_oscuro.rgb, color_cuerpo.rgb, pow(max(dot_nv, 0.0001), 0.65)), dot_nv);
	
	// Si se vuelve tangible por el aura, adquiere un resalte cian/blanco eléctrico
	vec3 albedo_final = mix(albedo_base, color_tangible_destello.rgb * 0.65, factor_tangible * 0.45);
	
	// Emisión compuesta por fresnel plateado + destello de aura
	vec3 emision_fresnel = color_fresnel.rgb * fresnel * fuerza_emision * (0.85 + pulso * 0.3);
	vec3 emision_tangible = color_tangible_destello.rgb * factor_tangible * 1.5;
	
	ALBEDO = albedo_final;
	EMISSION = emision_fresnel + emision_tangible;
	ROUGHNESS = rugosidad;
	METALLIC = metalico;
	SPECULAR = especular;
	ALPHA = color_cuerpo.a * (1.0 - fade);
}
