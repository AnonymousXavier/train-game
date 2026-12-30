shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform bool has_albedo_tex = true;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D grain_tex : filter_nearest, repeat_enable;
uniform float grain_scale = 3.2;
uniform float grain_strength = 0.28;
uniform float ink_outline_strength = 0.55;

varying vec3 v_local_pos;
varying vec3 v_local_normal;

void vertex() {
	v_local_pos = VERTEX;
	v_local_normal = normalize(NORMAL);
}

float sample_triplanar_grain(vec3 p, vec3 n, float scale) {
	vec3 an = abs(n);
	vec2 uv;
	if (an.y >= an.x && an.y >= an.z) {
		uv = p.xz * scale;
	} else if (an.x >= an.z) {
		uv = vec2(p.z, -p.y) * scale;
	} else {
		uv = vec2(p.x, -p.y) * scale;
	}
	return texture(grain_tex, uv).r;
}

void fragment() {
	vec4 src = has_albedo_tex ? texture(albedo_tex, UV) * base_color : base_color;
	vec3 c = src.rgb;

	// Pull harsh raw palette colors gently into our warm vintage mahogany-noir palette
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(luma), c, 0.88);
	// Warm paper-cream white point & lifted indigo-charcoal blacks so dark clothes show detail!
	c = c * vec3(0.98, 0.94, 0.88) + vec3(0.025, 0.020, 0.028);

	// Crisp pixel-art tweed/cloth grain mapped cleanly in object space (moves with character!)
	float grain = sample_triplanar_grain(v_local_pos, normalize(v_local_normal), grain_scale);
	float grain_mod = mix(1.0, 0.72 + grain * 0.42, grain_strength);
	c *= grain_mod;

	// Subtle comic-ink Fresnel silhouette rim tying 3D models to Dan's 2D portraits!
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float ink_rim = smoothstep(0.42, 0.12, ndotv);
	c = mix(c, c * vec3(0.18, 0.14, 0.16), ink_rim * ink_outline_strength);

	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 0.92;
	METALLIC = 0.02;
}

void light() {
	// Retro stepped 3-band painter/pixel shading (eliminates smooth plastic Blender shine!)
	float ndotl = dot(NORMAL, LIGHT);
	float band;
	if (ndotl > 0.42) {
		band = 1.0;
	} else if (ndotl > 0.05) {
		band = 0.68;
	} else {
		band = 0.30;
	}
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * band * 0.82;
}
