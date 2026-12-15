shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, cull_disabled;

// Shader billboard seguro para partículas de polvo en Mobile/Vulkan.
// Protege contra buffers sin inicializar, NaN/Inf y escalas extremas.

uniform sampler2D textura_polvo : source_color, filter_linear;
uniform vec4 color_albedo : source_color = vec4(0.96, 0.9, 0.76, 0.72);

varying float v_invalido;
varying vec4 v_color_seguro;

void vertex() {
	float raw_sx = length(MODEL_MATRIX[0].xyz);
	float raw_sy = length(MODEL_MATRIX[1].xyz);
	bool pos_bad = any(isnan(MODEL_MATRIX[3].xyz)) || any(isinf(MODEL_MATRIX[3].xyz));
	bool scale_bad = isnan(raw_sx) || isinf(raw_sx) || isnan(raw_sy) || isinf(raw_sy) || raw_sx < 0.001 || raw_sy < 0.001 || raw_sx > 8.0 || raw_sy > 8.0;

	if (pos_bad || scale_bad) {
		v_invalido = 1.0;
		v_color_seguro = vec4(0.0);
		VERTEX = vec3(0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * MODEL_MATRIX;
		MODELVIEW_NORMAL_MATRIX = mat3(1.0);
		NORMAL = vec3(0.0, 0.0, 1.0);
	} else {
		if (any(isnan(COLOR)) || any(isinf(COLOR))) {
			v_invalido = 1.0;
			v_color_seguro = vec4(0.0);
			VERTEX = vec3(0.0);
			MODELVIEW_MATRIX = VIEW_MATRIX * MODEL_MATRIX;
			MODELVIEW_NORMAL_MATRIX = mat3(1.0);
			NORMAL = vec3(0.0, 0.0, 1.0);
		} else {
			v_invalido = 0.0;
			v_color_seguro = clamp(COLOR, vec4(0.0), vec4(1.0));

			vec3 cam_r_raw = INV_VIEW_MATRIX[0].xyz;
			vec3 cam_u_raw = INV_VIEW_MATRIX[1].xyz;
			vec3 cam_f_raw = INV_VIEW_MATRIX[2].xyz;
			vec3 cam_right = length(cam_r_raw) > 0.0001 ? normalize(cam_r_raw) : vec3(1.0, 0.0, 0.0);
			vec3 cam_up = length(cam_u_raw) > 0.0001 ? normalize(cam_u_raw) : vec3(0.0, 1.0, 0.0);
			vec3 cam_fwd = length(cam_f_raw) > 0.0001 ? normalize(cam_f_raw) : vec3(0.0, 0.0, 1.0);

			float sx = clamp(raw_sx, 0.0, 4.0);
			float sy = clamp(raw_sy, 0.0, 4.0);
			float ang = atan(MODEL_MATRIX[0].y, MODEL_MATRIX[0].x);
			float ca = cos(ang);
			float sa = sin(ang);

			mat4 mat_world = mat4(
				vec4((cam_right * ca - cam_up * sa) * sx, 0.0),
				vec4((cam_right * sa + cam_up * ca) * sy, 0.0),
				vec4(cam_fwd * sx, 0.0),
				MODEL_MATRIX[3]
			);
			MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
			MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
			NORMAL = vec3(0.0, 0.0, 1.0);
		}
	}
}

void fragment() {
	if (v_invalido > 0.5) {
		discard;
	}
	vec4 tex = texture(textura_polvo, UV);
	if (any(isnan(tex)) || any(isinf(tex))) {
		discard;
	}
	float a = clamp(tex.a * color_albedo.a * v_color_seguro.a, 0.0, 1.0);
	if (a < 0.004) {
		discard;
	}
	ALBEDO = clamp(tex.rgb * color_albedo.rgb * v_color_seguro.rgb, vec3(0.0), vec3(1.0));
	ALPHA = a;
}
