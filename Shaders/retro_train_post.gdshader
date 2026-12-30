shader_type canvas_item;

uniform bool enable_dither = true;
uniform float color_steps : hint_range(6.0, 64.0) = 26.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.42;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.32;
uniform float warm_tint : hint_range(0.0, 1.0) = 0.16;
uniform float contrast : hint_range(0.8, 1.4) = 1.08;
uniform float saturation : hint_range(0.5, 1.5) = 1.06;

float bayer4(vec2 pos) {
	int x = int(mod(pos.x, 4.0));
	int y = int(mod(pos.y, 4.0));
	int idx = y * 4 + x;
	const float m[16] = float[16](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	vec3 c = col.rgb;

	// Contrast & saturation
	c = (c - 0.5) * contrast + 0.5;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(luma), c, saturation);

	// Split-tone grade: warm brass/amber highlights, cool indigo-slate shadows
	vec3 warm_hi = vec3(1.06, 0.96, 0.84);
	vec3 cool_sh = vec3(0.86, 0.90, 1.05);
	vec3 grade = mix(cool_sh, warm_hi, smoothstep(0.18, 0.78, luma));
	c = mix(c, c * grade, warm_tint * 2.2);

	// Subtle theater/cutaway vignette
	vec2 centered = UV * 2.0 - 1.0;
	float vig = 1.0 - dot(centered * vec2(0.85, 1.05), centered * vec2(0.85, 1.05)) * vignette_strength;
	c *= clamp(vig, 0.45, 1.0);

	// Ordered Bayer 4x4 dithering + color quantization
	if (enable_dither) {
		vec2 pixel_pos = floor(UV / TEXTURE_PIXEL_SIZE);
		float d = bayer4(pixel_pos) * dither_strength / color_steps;
		c = floor((c + d) * color_steps + 0.5) / color_steps;
	}

	COLOR = vec4(clamp(c, 0.0, 1.0), col.a);
}
