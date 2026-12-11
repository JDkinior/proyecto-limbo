shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_radius : hint_range(0.0, 8.0) = 3.2;
uniform vec4 tint_color : source_color = vec4(0.10, 0.13, 0.20, 0.34);
uniform float corner_radius : hint_range(0.0, 64.0) = 28.0;
uniform vec2 panel_size = vec2(340.0, 360.0);

float sd_rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void fragment() {
	vec2 px_pos = (UV - 0.5) * panel_size;
	float d = sd_rounded_box(px_pos, panel_size * 0.5, corner_radius);
	float alpha_shape = 1.0 - smoothstep(-1.0, 1.0, d);

	if (alpha_shape <= 0.001) {
		discard;
	}

	vec2 px = SCREEN_PIXEL_SIZE * blur_radius;
	vec3 blur_col = texture(screen_tex, SCREEN_UV).rgb * 0.24;
	blur_col += texture(screen_tex, SCREEN_UV + vec2( px.x,  0.0)).rgb * 0.12;
	blur_col += texture(screen_tex, SCREEN_UV + vec2(-px.x,  0.0)).rgb * 0.12;
	blur_col += texture(screen_tex, SCREEN_UV + vec2( 0.0,  px.y)).rgb * 0.12;
	blur_col += texture(screen_tex, SCREEN_UV + vec2( 0.0, -px.y)).rgb * 0.12;
	blur_col += texture(screen_tex, SCREEN_UV + vec2( px.x,  px.y)).rgb * 0.07;
	blur_col += texture(screen_tex, SCREEN_UV + vec2(-px.x,  px.y)).rgb * 0.07;
	blur_col += texture(screen_tex, SCREEN_UV + vec2( px.x, -px.y)).rgb * 0.07;
	blur_col += texture(screen_tex, SCREEN_UV + vec2(-px.x, -px.y)).rgb * 0.07;

	vec3 tinted = mix(blur_col, tint_color.rgb, tint_color.a);

	// Brillo especular sutil en el borde superior
	float top_sheen = (1.0 - smoothstep(0.0, 0.28, UV.y)) * 0.08;
	tinted += vec3(1.0) * top_sheen;

	COLOR = vec4(tinted, alpha_shape * 0.96);
}
