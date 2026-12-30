shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_mahogany : filter_nearest, repeat_enable;
uniform sampler2D tex_wallpaper : filter_nearest, repeat_enable;
uniform sampler2D tex_floor : filter_nearest, repeat_enable;
uniform sampler2D tex_carpet : filter_nearest, repeat_enable;

uniform vec3 wallpaper_tint : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 wood_tint : source_color = vec3(1.0, 0.95, 0.90);
uniform float wainscot_height = -0.55;
uniform float roof_height = 1.65;
uniform float tex_scale = 0.55;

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
	vec3 col;
	float rough = 0.85;

	// 1. Exterior dark iron roof
	if (n.y > 0.55 && v_world_pos.y > roof_height) {
		col = vec3(0.11, 0.10, 0.13);
		rough = 0.65;
	}
	// 2. Interior ceiling (warm cream panels with dark wood beams)
	else if (n.y < -0.55) {
		float beam = step(0.88, fract(v_world_pos.x * 0.25));
		vec3 cream = vec3(0.76, 0.63, 0.46);
		vec3 beam_col = vec3(0.24, 0.12, 0.07);
		col = mix(cream, beam_col, beam);
		rough = 0.9;
	}
	// 3. Interior floor (polished oak planks + burgundy aisle runner down center)
	else if (n.y > 0.55) {
		vec3 planks = triplanar_sample(tex_floor, v_world_pos, n, tex_scale * 0.9) * wood_tint;
		vec3 carpet = triplanar_sample(tex_carpet, v_world_pos, n, tex_scale * 0.85);
		float in_runner = step(abs(v_world_pos.z + 0.15), 1.15);
		float gold_edge = step(abs(abs(v_world_pos.z + 0.15) - 1.12), 0.06);
		col = mix(planks, carpet, in_runner);
		col = mix(col, vec3(0.84, 0.64, 0.28), gold_edge);
		rough = mix(0.65, 0.95, in_runner);
	}
	// 4. Walls: dark mahogany wainscoting below, vintage floral wallpaper above
	else {
		if (v_world_pos.y < wainscot_height) {
			col = triplanar_sample(tex_mahogany, v_world_pos, n, tex_scale) * wood_tint;
			rough = 0.72;
		} else if (v_world_pos.y < wainscot_height + 0.08) {
			// Brass/mahogany chair rail moulding
			col = vec3(0.62, 0.44, 0.20);
			rough = 0.5;
		} else {
			col = triplanar_sample(tex_wallpaper, v_world_pos, n, tex_scale * 0.85) * wallpaper_tint;
			rough = 0.92;
		}
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.05;
}
