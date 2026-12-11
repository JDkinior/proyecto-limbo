shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// ==============================================================================
// SHADER DE PARTÍCULA DE CORAZÓN (PROYECTO LIMBO)
// Billboard con escala preservada de CPUParticles3D, vaivén orgánico al flotar,
// balanceo tipo péndulo, latido squash & stretch y emisión cálida suave.
// ==============================================================================

uniform sampler2D textura_corazon : source_color, filter_linear_mipmap;
uniform float intensidad_brillo : hint_range(0.0, 2.0) = 0.32;
uniform float amplitud_vaiven : hint_range(0.0, 0.3) = 0.085;
uniform float velocidad_vaiven : hint_range(0.2, 8.0) = 3.1;
uniform float amplitud_inclinacion : hint_range(0.0, 0.6) = 0.20;

void vertex() {
	vec3 pos_mundo = MODEL_MATRIX[3].xyz;
	float escala_x = length(MODEL_MATRIX[0].xyz);
	float escala_y = length(MODEL_MATRIX[1].xyz);
	if (escala_x < 0.001 || escala_y < 0.001 || isnan(escala_x) || isinf(escala_x)) {
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos_mundo, 1.0);
	} else {
		float escala_prom = max(0.0001, (escala_x + escala_y) * 0.5);

		float fase = dot(pos_mundo.xz, vec2(1.9, 2.3)) + pos_mundo.y * 2.2;
		float t = TIME * velocidad_vaiven + fase;

		// Latido sutil squash & stretch y balanceo tipo péndulo
		float latido = sin(t * 2.0) * 0.05;
		float angulo = sin(t) * amplitud_inclinacion;
		float c = cos(angulo);
		float s = sin(angulo);

		vec2 v_local = vec2(
			VERTEX.x * escala_x * (1.0 - latido),
			VERTEX.y * escala_y * (1.0 + latido)
		);
		vec2 v_rot = vec2(
			v_local.x * c - v_local.y * s,
			v_local.x * s + v_local.y * c
		);

		// Vaivén lateral suave en espacio de vista, proporcional a la escala para brotar centrado
		float vaiven_x = cos(t * 0.85 + 0.7) * amplitud_vaiven * clamp(escala_prom, 0.0, 1.0);

		vec3 cam_right = INV_VIEW_MATRIX[0].xyz;
		vec3 cam_up = INV_VIEW_MATRIX[1].xyz;
		vec3 mundo_vert = pos_mundo + cam_right * (v_rot.x + vaiven_x) + cam_up * v_rot.y;

		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(mundo_vert, 1.0);
	}
}

void fragment() {
	vec4 tex = texture(textura_corazon, UV);
	if (any(isnan(tex)) || any(isinf(tex))) {
		discard;
	}
	vec4 vcol = clamp(COLOR, vec4(0.0), vec4(1.0));
	float alpha = tex.a * vcol.a;
	if (alpha < 0.005) {
		discard;
	}
	vec3 col = clamp(tex.rgb * vcol.rgb, vec3(0.0), vec3(1.0));
	ALBEDO = col;
	EMISSION = clamp(col * intensidad_brillo, vec3(0.0), vec3(2.0));
	ALPHA = alpha;
}
