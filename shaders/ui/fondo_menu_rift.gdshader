shader_type canvas_item;

uniform sampler2D tex_vivo : source_color, filter_linear;
uniform sampler2D tex_fantasma : source_color, filter_linear;

uniform float rift_pos : hint_range(0.0, 1.0) = 0.63;
uniform float rift_wave_amp : hint_range(0.0, 0.12) = 0.032;
uniform float rift_wave_freq : hint_range(1.0, 12.0) = 4.6;
uniform float rift_speed : hint_range(0.0, 3.0) = 0.85;
uniform float rift_width : hint_range(0.001, 0.04) = 0.0055;
uniform float glow_width : hint_range(0.005, 0.15) = 0.030;
uniform float dim_amount : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float sparkle_layer(vec2 uv, float rift_x, float t) {
	float total = 0.0;
	for (int i = 0; i < 14; i++) {
		float fi = float(i);
		float seed = hash21(vec2(fi * 3.17, fi * 7.41));
		float y_cycle = fract(seed + t * (0.04 + 0.03 * hash21(vec2(fi, 1.0))));
		float y = 1.0 - y_cycle;
		float wave = sin(y * rift_wave_freq + t * rift_speed) * rift_wave_amp
				   + sin(y * rift_wave_freq * 2.1 - t * rift_speed * 0.7) * (rift_wave_amp * 0.35);
		float x_base = rift_x + wave;
		float x_jitter = (hash21(vec2(fi, floor(t * 0.15 + seed))) - 0.5) * 0.055;
		vec2 p = vec2(x_base + x_jitter, y);
		vec2 d = (uv - p) * vec2(1.77, 1.0);
		float dist = length(d);
		float twinkle = 0.5 + 0.5 * sin(t * (3.0 + seed * 4.0) + fi * 2.3);
		float size = 0.0045 + 0.004 * seed;
		float s = smoothstep(size, 0.0, dist) * twinkle;
		total += s;
	}
	return total;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// S-curve orgánica en la grieta dimensional
	float wave = sin(uv.y * rift_wave_freq + t * rift_speed) * rift_wave_amp
			   + sin(uv.y * rift_wave_freq * 2.1 - t * rift_speed * 0.7) * (rift_wave_amp * 0.35);
	float seam_x = rift_pos + wave;
	float dist_signed = uv.x - seam_x;
	float dist = abs(dist_signed);

	vec4 col_vivo = texture(tex_vivo, uv);
	vec4 col_fant = texture(tex_fantasma, uv);

	// Mezcla suave en el borde de la grieta
	float blend_mask = smoothstep(-rift_width * 1.4, rift_width * 1.4, dist_signed);
	vec3 base_col = mix(col_vivo.rgb, col_fant.rgb, blend_mask);

	// Aura dorada hacia la izquierda y cian hacia la derecha
	float aura = exp(-dist / glow_width);
	vec3 aura_vivo = vec3(1.0, 0.84, 0.42);
	vec3 aura_fant = vec3(0.45, 0.84, 1.0);
	vec3 aura_col = mix(aura_vivo, aura_fant, smoothstep(-glow_width * 0.6, glow_width * 0.6, dist_signed));
	base_col += aura_col * aura * 0.28;

	// Núcleo brillante blanco-dorado en el centro de la grieta
	float core = 1.0 - smoothstep(0.0, max(rift_width * 1.30, 0.0001), dist);
	base_col = mix(base_col, vec3(1.0, 0.98, 0.92), core * 0.92);

	// Destellos ascendentes sutiles cerca de la grieta (solo se evalúan cerca de la grieta)
	if (dist < 0.105) {
		float sp = sparkle_layer(uv, rift_pos, t);
		float near_seam = 1.0 - smoothstep(0.0, 0.10, dist);
		base_col += vec3(1.0, 0.95, 0.75) * sp * near_seam * 0.95;
	}

	// Oscurecimiento suave cuando hay un submenú modal abierto
	vec3 dimmed = mix(base_col, base_col * vec3(0.38, 0.40, 0.48), dim_amount);

	COLOR = vec4(dimmed, 1.0);
}
