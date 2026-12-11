shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

group_uniforms Apariencia;
uniform sampler2D textura_hoja : source_color, filter_linear;

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_albedo_fantasma : source_color = vec4(0.22, 0.82, 1.0, 1.0);
uniform vec4 color_sombra_fantasma : source_color = vec4(0.05, 0.28, 0.68, 1.0);
uniform float brillo_fantasma : hint_range(0.0, 0.5) = 0.12;

void vertex() {
	float raw_sx = length(MODEL_MATRIX[0].xyz);
	if (raw_sx < 0.001 || isnan(raw_sx) || isinf(raw_sx)) {
		VERTEX = vec3(0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * MODEL_MATRIX;
		MODELVIEW_NORMAL_MATRIX = mat3(1.0);
		NORMAL = vec3(0.0, 0.0, 1.0);
	} else {
		float fase = fract(float(INSTANCE_ID) * 0.61803398875);
		float ang = fase * 6.2831853 + sin(TIME * 1.5 + fase * 12.56637) * 0.55;
		float ca = cos(ang);
		float sa = sin(ang);
		vec3 cam_r_raw = INV_VIEW_MATRIX[0].xyz;
		vec3 cam_u_raw = INV_VIEW_MATRIX[1].xyz;
		vec3 cam_f_raw = INV_VIEW_MATRIX[2].xyz;
		vec3 cam_right = length(cam_r_raw) > 0.0001 ? normalize(cam_r_raw) : vec3(1.0, 0.0, 0.0);
		vec3 cam_up = length(cam_u_raw) > 0.0001 ? normalize(cam_u_raw) : vec3(0.0, 1.0, 0.0);
		vec3 cam_fwd = length(cam_f_raw) > 0.0001 ? normalize(cam_f_raw) : vec3(0.0, 0.0, 1.0);

		float sx = clamp(raw_sx, 0.0, 2.0);
		mat4 mat_world = mat4(
			vec4((cam_right * ca - cam_up * sa) * sx, 0.0),
			vec4((cam_right * sa + cam_up * ca) * sx, 0.0),
			vec4(cam_fwd * sx, 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
		NORMAL = vec3(0.0, 0.0, 1.0);
	}
}

void fragment() {
	vec4 tex = texture(textura_hoja, UV);
	if (any(isnan(tex)) || any(isinf(tex))) {
		discard;
	}
	float raw_a = (isnan(COLOR.a) || isinf(COLOR.a)) ? 0.0 : COLOR.a;
	float vcol_a = clamp(raw_a, 0.0, 1.0);
	float alpha_final = tex.a * vcol_a;
	if (alpha_final < 0.25) {
		discard;
	}

	float lum = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
	vec3 col_fant = mix(color_sombra_fantasma.rgb, color_albedo_fantasma.rgb, smoothstep(0.35, 0.92, lum));
	vec3 col = mix(tex.rgb, col_fant, factor_fantasma);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	EMISSION = clamp(col_fant * brillo_fantasma * factor_fantasma, vec3(0.0), vec3(0.6));
	ALPHA = alpha_final;
	ALPHA_SCISSOR_THRESHOLD = 0.25;
}
