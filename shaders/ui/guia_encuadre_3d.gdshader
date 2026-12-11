shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;

uniform bool es_lado_fantasma = false;
uniform float rift_pos : hint_range(0.0, 1.0) = 0.63;

float box_border(vec2 uv, vec2 b_min, vec2 b_max, float thickness) {
	vec2 inside = step(b_min, uv) * step(uv, b_max);
	float in_box = inside.x * inside.y;
	vec2 inner = step(b_min + vec2(thickness), uv) * step(uv, b_max - vec2(thickness));
	float in_inner = inner.x * inner.y;
	return in_box * (1.0 - in_inner);
}

float box_fill(vec2 uv, vec2 b_min, vec2 b_max) {
	vec2 inside = step(b_min, uv) * step(uv, b_max);
	return inside.x * inside.y;
}

void fragment() {
	vec2 uv = UV;
	vec3 col = vec3(0.0);
	float alpha = 0.0;

	// Curva de la grieta (coincide con fondo_menu_rift.gdshader)
	float wave = sin(uv.y * 4.6) * 0.032 + sin(uv.y * 9.66) * 0.0112;
	float seam_x = rift_pos + wave;
	float dist_seam = abs(uv.x - seam_x);

	// Zona oculta por el otro plano
	bool oculto = es_lado_fantasma ? (uv.x < seam_x) : (uv.x > seam_x);
	if (oculto) {
		float hatch = step(0.5, fract((uv.x + uv.y) * 28.0));
		col = vec3(0.05, 0.04, 0.08);
		alpha = 0.42 + hatch * 0.14;
	}

	// Línea brillante de la grieta
	if (dist_seam < 0.0045) {
		col = es_lado_fantasma ? vec3(0.45, 0.88, 1.0) : vec3(1.0, 0.86, 0.32);
		alpha = max(alpha, 0.92);
	}

	// Cajas guía de la UI según el lado
	if (!es_lado_fantasma) {
		// Título superior izquierdo (PROYECTO LIMBO)
		float t_fill = box_fill(uv, vec2(0.035, 0.035), vec2(0.36, 0.27));
		float t_bord = box_border(uv, vec2(0.035, 0.035), vec2(0.36, 0.27), 0.0035);
		if (t_fill > 0.5) {
			col = mix(col, vec3(1.0, 0.85, 0.30), 0.14);
			alpha = max(alpha, 0.16);
		}
		if (t_bord > 0.5) {
			col = vec3(1.0, 0.88, 0.35);
			alpha = max(alpha, 0.78);
		}

		// Dock del menú principal izquierdo
		float m_fill = box_fill(uv, vec2(0.035, 0.365), vec2(0.32, 0.85));
		float m_bord = box_border(uv, vec2(0.035, 0.365), vec2(0.32, 0.85), 0.0035);
		if (m_fill > 0.5) {
			col = mix(col, vec3(1.0, 1.0, 1.0), 0.12);
			alpha = max(alpha, 0.18);
		}
		if (m_bord > 0.5) {
			col = vec3(1.0, 0.95, 0.80);
			alpha = max(alpha, 0.82);
		}

		// Hint inferior izquierdo
		float h_bord = box_border(uv, vec2(0.035, 0.945), vec2(0.34, 0.985), 0.0025);
		if (h_bord > 0.5) {
			col = vec3(0.85, 0.90, 1.0);
			alpha = max(alpha, 0.55);
		}
	} else {
		// Barra HUD superior derecha
		float hud_fill = box_fill(uv, vec2(0.68, 0.03), vec2(0.975, 0.18));
		float hud_bord = box_border(uv, vec2(0.68, 0.03), vec2(0.975, 0.18), 0.0035);
		if (hud_fill > 0.5) {
			col = mix(col, vec3(0.45, 0.85, 1.0), 0.14);
			alpha = max(alpha, 0.18);
		}
		if (hud_bord > 0.5) {
			col = vec3(0.55, 0.90, 1.0);
			alpha = max(alpha, 0.82);
		}
	}

	// Borde exterior de pantalla 16:9
	float frame_b = box_border(uv, vec2(0.0, 0.0), vec2(1.0, 1.0), 0.004);
	if (frame_b > 0.5) {
		col = vec3(1.0, 1.0, 1.0);
		alpha = max(alpha, 0.85);
	}

	ALBEDO = col;
	ALPHA = alpha;
}
