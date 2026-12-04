shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_disabled;

group_uniforms Apariencia;
uniform sampler2D textura_hoja : source_color, filter_linear;

group_uniforms ReinoFantasma;
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_albedo_fantasma : source_color = vec4(0.22, 0.82, 1.0, 1.0);
uniform vec4 color_sombra_fantasma : source_color = vec4(0.05, 0.28, 0.68, 1.0);
uniform float brillo_fantasma : hint_range(0.0, 0.5) = 0.12;

void vertex() {
	float ca = cos(INSTANCE_CUSTOM.x);
	float sa = sin(INSTANCE_CUSTOM.x);
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 cam_fwd = normalize(INV_VIEW_MATRIX[2].xyz);

	mat4 mat_world = mat4(
		vec4(cam_right * ca - cam_up * sa, 0.0),
		vec4(cam_right * sa + cam_up * ca, 0.0),
		vec4(cam_fwd, 0.0),
		MODEL_MATRIX[3]
	);
	mat_world = mat_world * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
}

void fragment() {
	vec4 tex = texture(textura_hoja, UV);
	float lum = clamp(dot(tex.rgb, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
	vec3 col_fant = mix(color_sombra_fantasma.rgb, color_albedo_fantasma.rgb, smoothstep(0.35, 0.92, lum));
	vec3 col = mix(tex.rgb, col_fant, factor_fantasma) * COLOR.rgb;

	ALBEDO = col;
	EMISSION = col_fant * COLOR.rgb * brillo_fantasma * factor_fantasma;
	ALPHA = tex.a * COLOR.a;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
}
