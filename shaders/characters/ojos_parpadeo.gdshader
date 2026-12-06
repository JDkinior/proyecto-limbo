shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
stencil_mode write, compare_always, 1;

// ==============================================================================
// SHADER DE PARPADEO DE OJOS 3D (PROYECTO LIMBO)
// Comprime verticalmente los ojos ovalados en el espacio local del esqueleto
// deformado, manteniendo la silueta X-Ray compatible con CharacterBase.
// ==============================================================================

uniform vec4 color_ojo : source_color = vec4(0.012, 0.015, 0.025, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.38;
uniform float roughness : hint_range(0.0, 1.0) = 0.18;
uniform float specular : hint_range(0.0, 1.0) = 0.75;

uniform float factor_parpadeo : hint_range(0.0, 1.0) = 0.0;
uniform float escala_y_cerrado : hint_range(0.02, 0.35) = 0.10;
uniform float ensanche_x_cerrado : hint_range(0.0, 0.30) = 0.14;

uniform vec3 centro_ojos = vec3(0.0, -0.075, 0.855);
uniform vec3 eje_arriba_ojos = vec3(0.0, 1.0, 0.0);
uniform vec3 eje_derecho_ojos = vec3(1.0, 0.0, 0.0);
uniform float separacion_media_ojos = 0.307;

void vertex() {
	if (factor_parpadeo > 0.001) {
		vec3 rel_mid = VERTEX - centro_ojos;
		float lado = dot(rel_mid, eje_derecho_ojos) >= 0.0 ? 1.0 : -1.0;
		vec3 centro_este_ojo = centro_ojos + eje_derecho_ojos * (lado * separacion_media_ojos);
		vec3 rel = VERTEX - centro_este_ojo;
		float proj_y = dot(rel, eje_arriba_ojos);
		float proj_x = dot(rel, eje_derecho_ojos);
		float t = smoothstep(0.0, 1.0, factor_parpadeo);
		float escala_y = mix(1.0, escala_y_cerrado, t);
		VERTEX -= eje_arriba_ojos * (proj_y * (1.0 - escala_y));
		VERTEX += eje_derecho_ojos * (proj_x * (ensanche_x_cerrado * t));
	}
}

void fragment() {
	ALBEDO = color_ojo.rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
