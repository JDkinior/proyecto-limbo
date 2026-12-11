shader_type canvas_item;

uniform vec4 color_top : source_color = vec4(1.0, 0.97, 0.80, 1.0);
uniform vec4 color_mid : source_color = vec4(1.0, 0.82, 0.30, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.92, 0.56, 0.08, 1.0);
uniform float sheen_speed : hint_range(0.0, 2.0) = 0.45;
uniform float sheen_strength : hint_range(0.0, 0.6) = 0.18;

void fragment() {
	vec4 tex_col = texture(TEXTURE, UV);
	// Solo teñir el relleno luminoso preservando el contorno/sombra oscuros del Label
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float is_fill = smoothstep(0.35, 0.75, lum);

	float grad_t = clamp(UV.y, 0.0, 1.0);
	vec3 grad_col = mix(color_top.rgb, color_mid.rgb, smoothstep(0.0, 0.55, grad_t));
	grad_col = mix(grad_col, color_bottom.rgb, smoothstep(0.50, 1.0, grad_t));

	// Destello diagonal suave periódico
	float sweep_pos = fract(TIME * sheen_speed * 0.35) * 2.4 - 0.7;
	float diag = UV.x * 0.7 + UV.y * 0.3;
	float sheen = exp(-pow((diag - sweep_pos) * 7.5, 2.0)) * sheen_strength;
	grad_col += vec3(1.0, 0.98, 0.90) * sheen;

	vec3 final_rgb = mix(COLOR.rgb, grad_col, is_fill);
	COLOR = vec4(final_rgb, tex_col.a * COLOR.a);
}
