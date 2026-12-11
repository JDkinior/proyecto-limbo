shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

// ===================================================================
// HOJAS ESPECTRALES DEL VÓRTICE (PROYECTO LIMBO)
// - Extrae silueta y nervaduras de Hoja.png.
// - Proyecta los tonos espectrales definidos en el gradiente de partícula.
// - Modo Billboard cilíndrico/esférico para máxima visibilidad desde la cámara.
// ===================================================================

uniform sampler2D textura_hoja : source_color, filter_linear_mipmap;
uniform float resplandor : hint_range(0.0, 3.0) = 0.9;

void vertex() {
	// Cada partícula obtiene una orientación inicial estable a partir de su ID.
	// INSTANCE_CUSTOM.x añade el giro lento controlado por CPUParticles3D.
	// Nunca usamos su posición como semilla: cambia al orbitar y produciría
	// giros bruscos como una llanta.
	float semilla = fract(float(INSTANCE_ID) * 0.61803398875);
	float angulo_hoja = semilla * 6.2831853 + INSTANCE_CUSTOM.x;
	float c = cos(angulo_hoja);
	float s = sin(angulo_hoja);
	mat2 giro_hoja = mat2(vec2(c, -s), vec2(s, c));
	VERTEX.xy = giro_hoja * VERTEX.xy;

	vec3 cam_r_raw = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_u_raw = INV_VIEW_MATRIX[1].xyz;
	vec3 cam_f_raw = INV_VIEW_MATRIX[2].xyz;
	vec3 cam_r = length(cam_r_raw) > 0.0001 ? normalize(cam_r_raw) : vec3(1.0, 0.0, 0.0);
	vec3 cam_u = length(cam_u_raw) > 0.0001 ? normalize(cam_u_raw) : vec3(0.0, 1.0, 0.0);
	vec3 cam_f = length(cam_f_raw) > 0.0001 ? normalize(cam_f_raw) : vec3(0.0, 0.0, 1.0);
	float raw_s = length(MODEL_MATRIX[0].xyz);
	if (raw_s < 0.001 || isnan(raw_s) || isinf(raw_s)) {
		VERTEX = vec3(0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * MODEL_MATRIX;
		MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	} else {
		float s_part = clamp(raw_s, 0.0, 2.0);

		// Billboard para que las hojas miren hacia la cámara manteniendo la escala y rotación de partícula
		mat4 mat_world = mat4(
			vec4(cam_r * s_part, 0.0),
			vec4(cam_u * s_part, 0.0),
			vec4(cam_f * s_part, 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec4 tex = texture(textura_hoja, UV);
	if (any(isnan(tex)) || any(isinf(tex))) {
		discard;
	}

	vec4 raw_vcol = vec4(
		(isnan(COLOR.r) || isinf(COLOR.r)) ? 0.0 : COLOR.r,
		(isnan(COLOR.g) || isinf(COLOR.g)) ? 0.0 : COLOR.g,
		(isnan(COLOR.b) || isinf(COLOR.b)) ? 0.0 : COLOR.b,
		(isnan(COLOR.a) || isinf(COLOR.a)) ? 0.0 : COLOR.a
	);
	vec4 vcol = clamp(raw_vcol, vec4(0.0), vec4(1.0));
	float alpha_final = clamp(tex.a * vcol.a, 0.0, 1.0);
	if (alpha_final < 0.01) {
		discard;
	}

	// Luminancia para conservar nervaduras y forma sin retener colores otoñales amarillos/marrones
	float luma = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)) * 1.35, 0.0, 1.0);

	// Color espectral provisto dinámicamente por la partícula (COLOR)
	vec3 color_espectral = vcol.rgb * (0.55 + 0.45 * luma);

	ALBEDO = clamp(color_espectral, vec3(0.0), vec3(1.0));
	EMISSION = clamp(color_espectral * resplandor, vec3(0.0), vec3(2.0));
	ALPHA = alpha_final;
	ROUGHNESS = 0.3;
}
