shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.95, 0.92, 0.85, 0.95);
uniform float outline_width : hint_range(0.0, 8.0) = 3.0;
uniform float dim_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * outline_width;

	float max_a = 0.0;
	max_a = max(max_a, texture(TEXTURE, UV + vec2( px.x,  0.0)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(-px.x,  0.0)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2( 0.0,  px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2( 0.0, -px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2( px.x,  px.y) * 0.72).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(-px.x,  px.y) * 0.72).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2( px.x, -px.y) * 0.72).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(-px.x, -px.y) * 0.72).a);

	vec4 out_col = col;
	if (col.a < 0.25 && max_a > 0.35) {
		out_col = vec4(outline_color.rgb, outline_color.a * smoothstep(0.35, 0.85, max_a));
	}

	// Dim inactive listener cleanly without losing silhouette
	vec3 dimmed = mix(out_col.rgb, out_col.rgb * vec3(0.42, 0.40, 0.48), dim_amount);
	COLOR = vec4(dimmed, out_col.a);
}
