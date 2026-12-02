shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// Shader ultraligero para islas flotantes lejanas de fondo (MultiMeshInstance3D).
// Cero texturas, cero cálculo en CPU por frame: flotación por instancia vía INSTANCE_CUSTOM
// y cambio instantáneo de paleta entre Reino Vivo y Reino Fantasma.

uniform bool es_reino_fantasma = false;

group_uniforms PaletaVivo;
uniform vec3 color_roca_vivo : source_color = vec3(0.46, 0.47, 0.68);
uniform vec3 color_pasto_vivo : source_color = vec3(0.80, 0.62, 0.24);
uniform vec3 color_copa_vivo : source_color = vec3(0.84, 0.56, 0.16);
uniform vec3 color_ruina_vivo : source_color = vec3(0.76, 0.70, 0.58);

group_uniforms PaletaFantasma;
uniform vec3 color_roca_fantasma : source_color = vec3(0.14, 0.24, 0.38);
uniform vec3 color_pasto_fantasma : source_color = vec3(0.08, 0.34, 0.50);
uniform vec3 color_copa_fantasma : source_color = vec3(0.16, 0.52, 0.68);
uniform vec3 color_ruina_fantasma : source_color = vec3(0.38, 0.58, 0.72);

uniform float intensidad_flotacion : hint_range(0.0, 2.0, 0.05) = 1.0;

varying vec4 v_color;
varying float v_tint;

void vertex() {
	v_color = COLOR;
	v_tint = INSTANCE_CUSTOM.w;

	// Flotación vertical suave en GPU (x=fase, y=amplitud, z=velocidad)
	VERTEX.y += sin(TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.x) * INSTANCE_CUSTOM.y * intensidad_flotacion;
}

void fragment() {
	vec3 col_roca = es_reino_fantasma ? color_roca_fantasma : color_roca_vivo;
	vec3 col_pasto = es_reino_fantasma ? color_pasto_fantasma : color_pasto_vivo;
	vec3 col_copa = es_reino_fantasma ? color_copa_fantasma : color_copa_vivo;
	vec3 col_ruina = es_reino_fantasma ? color_ruina_fantasma : color_ruina_vivo;

	vec3 base_col;
	if (v_color.r < 0.25) {
		base_col = col_roca;
	} else if (v_color.r < 0.50) {
		base_col = col_pasto;
	} else if (v_color.r < 0.75) {
		base_col = col_copa;
	} else {
		base_col = col_ruina;
	}

	float sombra_faceta = v_color.g;
	float tinte_instancia = 1.0 + v_tint * 0.14;
	ALBEDO = clamp(base_col * sombra_faceta * tinte_instancia, 0.0, 1.0);
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
}
