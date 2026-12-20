shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// ==========================================
// PARTÍCULAS FLOTANTES AMBIENTALES (POLEN / POLVO MÁGICO)
// Proyecto Limbo - Desvanecimiento suave por vida y distancia
// ==========================================

group_uniforms Apariencia;
uniform vec4 color_vivo : source_color = vec4(1.0, 0.92, 0.64, 1.0);
uniform vec4 color_fantasma : source_color = vec4(0.36, 0.90, 1.0, 1.0);
uniform float factor_fantasma : hint_range(0.0, 1.0) = 0.0;
uniform float intensidad : hint_range(0.0, 2.5) = 1.35;
uniform float velocidad_pulso : hint_range(0.2, 5.0) = 1.4;

varying float v_fase;
varying float v_alpha_vida;
varying float v_fade_dist;

void vertex() {
	v_fase = fract(float(INSTANCE_ID) * 0.61803398875) * 6.2831853;
	v_alpha_vida = clamp(COLOR.a, 0.0, 1.0);

	vec3 pos_mundo = MODEL_MATRIX[3].xyz;
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	float dist_cam = distance(pos_mundo, cam_pos);
	v_fade_dist = smoothstep(0.5, 2.2, dist_cam) * smoothstep(26.0, 16.0, dist_cam);

	// Billboard suave preservando la escala del emisor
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
	float glow = pow(max(1.0 - r, 0.0), 2.1);
	float core = smoothstep(0.45, 0.0, r) * 0.65;
	float pulso = 0.65 + 0.35 * sin(TIME * velocidad_pulso + v_fase);
	float vida_suave = v_alpha_vida * v_alpha_vida * v_fade_dist;

	vec3 col = mix(color_vivo.rgb, color_fantasma.rgb, factor_fantasma);
	float alpha = (glow + core) * pulso * vida_suave;
	ALBEDO = col * (intensidad * vida_suave);
	ALPHA = clamp(alpha, 0.0, 1.0);
}
