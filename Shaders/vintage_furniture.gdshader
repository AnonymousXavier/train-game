shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_velvet : filter_nearest, repeat_enable;
uniform sampler2D tex_wood : filter_nearest, repeat_enable;
uniform vec3 velvet_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 wood_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform bool is_crate_mode = false;
uniform float tex_scale = 0.85;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar_sample(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 an = abs(n);
	vec2 uv;
	if (an.y >= an.x && an.y >= an.z) {
		uv = p.xz * scale;
	} else if (an.x >= an.z) {
		uv = vec2(p.z, -p.y) * scale;
	} else {
		uv = vec2(p.x, -p.y) * scale;
	}
	return texture(tex, uv).rgb;
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	if (is_crate_mode) {
		ALBEDO = triplanar_sample(tex_wood, v_world_pos, n, tex_scale * 0.75) * wood_tint;
		ROUGHNESS = 0.9;
		METALLIC = 0.05;
	} else {
		// Seat cushions (top & forward/back faces) get plush velvet; side frames get polished mahogany
		float is_cushion = step(0.45, abs(n.y)) + step(0.55, abs(n.x)) * step(-1.65, v_world_pos.y);
		is_cushion = clamp(is_cushion, 0.0, 1.0);
		vec3 velvet = triplanar_sample(tex_velvet, v_world_pos, n, tex_scale) * velvet_tint;
		vec3 wood = triplanar_sample(tex_wood, v_world_pos, n, tex_scale) * wood_tint;
		ALBEDO = mix(wood, velvet, is_cushion);
		ROUGHNESS = mix(0.68, 0.94, is_cushion);
		METALLIC = 0.04;
	}
}
