shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_disabled;

group_uniforms Colores;
uniform vec4 color_base : source_color = vec4(0.54, 0.45, 0.36, 1.0);
uniform vec4 color_sombra : source_color = vec4(0.38, 0.31, 0.24, 1.0);
uniform vec4 color_cielo : source_color = vec4(0.64, 0.55, 0.45, 1.0);

group_uniforms VolumenMate;
uniform vec3 direccion_relleno = vec3(-0.65, 0.35, -0.65);
uniform float fuerza_relleno : hint_range(0.0, 1.0) = 0.28;
uniform float fuerza_hemisferio : hint_range(0.0, 1.0) = 0.42;
uniform float intensidad_vetas : hint_range(0.0, 0.3) = 0.06;
uniform float rugosidad : hint_range(0.0, 1.0) = 0.98;

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_base_fantasma : source_color = vec4(0.16, 0.27, 0.46, 1.0);
uniform vec4 color_sombra_fantasma : source_color = vec4(0.07, 0.12, 0.26, 1.0);
uniform vec4 color_cielo_fantasma : source_color = vec4(0.28, 0.48, 0.74, 1.0);
uniform vec4 color_rim_fantasma : source_color = vec4(0.24, 0.78, 1.0, 1.0);
uniform float rim_fantasma_intensidad : hint_range(0.0, 1.0) = 0.20;
uniform float rim_fantasma_potencia : hint_range(1.0, 6.0) = 3.0;

varying vec3 v_pos_local;
varying vec3 v_normal_mundo;

void vertex() {
	v_pos_local = VERTEX;
	vec3 n_raw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_normal_mundo = length(n_raw) > 0.0001 ? normalize(n_raw) : vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 n_mundo = length(v_normal_mundo) > 0.0001 ? normalize(v_normal_mundo) : vec3(0.0, 1.0, 0.0);

	// Vetas procedurales mate sin costuras basadas en posicion local 3D + azimut
	float azimut = (abs(v_pos_local.x) + abs(v_pos_local.z)) > 0.0001 ? atan(v_pos_local.z, v_pos_local.x) : 0.0;
	float onda_radial = sin(azimut * 6.0 + v_pos_local.y * 1.4 + sin(v_pos_local.y * 2.5) * 0.6);
	float onda_ramas = sin((v_pos_local.x + v_pos_local.z) * 7.5 + v_pos_local.y * 1.8);
	float vetas = mix(onda_ramas, onda_radial, clamp(1.0 - length(v_pos_local.xz) * 0.55, 0.0, 1.0));

	vec3 c_base = mix(color_base.rgb, color_base_fantasma.rgb, factor_fantasma);
	vec3 c_sombra = mix(color_sombra.rgb, color_sombra_fantasma.rgb, factor_fantasma);
	vec3 c_cielo = mix(color_cielo.rgb, color_cielo_fantasma.rgb, factor_fantasma);

	// Sombreado hemisferico mate (parte superior de ramas vs axilas e inferiores)
	float hemi = clamp(n_mundo.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col_hemi = hemi < 0.5
		? mix(c_sombra, c_base, hemi * 2.0)
		: mix(c_base, c_cielo, (hemi - 0.5) * 2.0);
	vec3 col = mix(c_base, col_hemi, fuerza_hemisferio);

	// Gradiente direccional mate suave para marcar la curvatura cilindrica en contraluz
	vec3 dir_fill = length(direccion_relleno) > 0.001 ? normalize(direccion_relleno) : vec3(-0.65, 0.35, -0.65);
	float wrap_relleno = clamp(dot(n_mundo, dir_fill) * 0.5 + 0.5, 0.0, 1.0);
	col = mix(col * 0.86, col * 1.12, smoothstep(0.0, 1.0, wrap_relleno) * fuerza_relleno + (1.0 - fuerza_relleno) * 0.5);

	// Sutil oclusion mate en el contacto con el suelo/pasto
	float ao_suelo = smoothstep(0.0, 0.45, v_pos_local.y);
	col = mix(c_sombra * 0.92, col, mix(0.75, 1.0, ao_suelo));

	// Aplicar vetas suaves de madera
	col *= 1.0 + vetas * intensidad_vetas;

	// Rim light lunar azulado activo unicamente en la vista del fantasma (0 en modo vivo)
	vec3 n_frag = length(NORMAL) > 0.0001 ? normalize(NORMAL) : vec3(0.0, 0.0, 1.0);
	vec3 v_frag = length(VIEW) > 0.0001 ? normalize(VIEW) : vec3(0.0, 0.0, 1.0);
	float ndotv = clamp(dot(n_frag, v_frag), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), rim_fantasma_potencia);

	ALBEDO = col;
	EMISSION = clamp(color_rim_fantasma.rgb * fresnel * rim_fantasma_intensidad * factor_fantasma, vec3(0.0), vec3(3.0));
	ROUGHNESS = rugosidad;
	SPECULAR = 0.0;
}
