shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// ==========================================
// LUCIÉRNAGAS MÁGICAS CON PARPADEO Y DESVANECIMIENTO SUAVE
// Proyecto Limbo - Compatible PC y Mobile
// ==========================================

group_uniforms Apariencia;
uniform vec4 color_nucleo_vivo : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform vec4 color_halo_vivo : source_color = vec4(1.0, 0.74, 0.22, 1.0);
uniform vec4 color_nucleo_fantasma : source_color = vec4(0.84, 1.0, 1.0, 1.0);
uniform vec4 color_halo_fantasma : source_color = vec4(0.18, 0.82, 1.0, 1.0);
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform float intensidad_emision : hint_range(0.2, 3.5) = 2.35;
uniform float velocidad_parpadeo : hint_range(0.3, 6.0) = 1.85;

varying float v_fase;
varying float v_vel_mult;
varying float v_alpha_vida;
varying float v_fade_dist;

void vertex() {
	float h = fract(float(INSTANCE_ID) * 0.75487766625);
	v_fase = h * 6.2831853 * 3.0;
	v_vel_mult = mix(0.65, 1.45, fract(float(INSTANCE_ID) * 0.314159265));
	v_alpha_vida = clamp(COLOR.a, 0.0, 1.0);

	vec3 pos_mundo = MODEL_MATRIX[3].xyz;
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	float dist_cam = distance(pos_mundo, cam_pos);
	v_fade_dist = smoothstep(0.5, 2.2, dist_cam) * smoothstep(24.0, 14.0, dist_cam);

	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sx, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float core = smoothstep(0.28, 0.0, r);
	float halo = pow(max(1.0 - r, 0.0), 3.0);

	float parpadeo = pow(max(0.5 + 0.5 * sin(TIME * velocidad_parpadeo * v_vel_mult + v_fase), 0.0), 2.2);
	float vida_suave = v_alpha_vida * v_alpha_vida * v_fade_dist;
	float visibilidad = mix(0.18, 1.0, parpadeo) * vida_suave;

	vec3 c_nucleo = mix(color_nucleo_vivo.rgb, color_nucleo_fantasma.rgb, factor_fantasma);
	vec3 c_halo = mix(color_halo_vivo.rgb, color_halo_fantasma.rgb, factor_fantasma);
	vec3 col = mix(c_halo, c_nucleo, core);

	ALBEDO = col * (intensidad_emision * visibilidad);
	ALPHA = clamp((halo * 0.85 + core * 1.1) * visibilidad, 0.0, 1.0);
}
