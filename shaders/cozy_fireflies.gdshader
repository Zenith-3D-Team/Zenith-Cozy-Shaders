shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

// Nighttime glowing golden fireflies for the Stylized Shaders Pastel look.
// All particles are simulated on the GPU from INSTANCE_CUSTOM (4 deterministic randoms in 0..1)
// hovering slowly above ground_y inside a wrapping box centred on the world focus.

uniform vec3 volume_center = vec3(0.0);
uniform vec3 box_size = vec3(44.0, 18.0, 44.0);
uniform float ground_y = 0.0;
uniform float intensity : hint_range(0.0, 1.5) = 1.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;

varying float v_fade;
varying vec2 v_uv;
varying float v_tint;

void vertex() {
	vec4 rnd = INSTANCE_CUSTOM;
	float phase = rnd.w * 6.2831853;
	float base_h = mix(0.25, 2.65, rnd.y);
	float bob_freq = mix(0.9, 1.8, fract(rnd.w * 7.13));
	float h = clamp(base_h + sin(TIME * bob_freq + phase) * 0.18, 0.2, 2.8);

	float wander_ang = rnd.w * 19.3;
	vec2 drift_dir = vec2(cos(wander_ang), sin(wander_ang));
	float drift_speed = mix(0.22, 0.62, fract(rnd.w * 5.17));
	vec2 p_xz = vec2(rnd.x * box_size.x, rnd.z * box_size.z) + drift_dir * (TIME * drift_speed);
	p_xz.x += sin(TIME * mix(0.5, 1.1, fract(rnd.w * 3.7)) + phase) * 0.7;
	p_xz.y += cos(TIME * mix(0.45, 0.95, fract(rnd.w * 9.1)) + phase * 1.4) * 0.7;

	vec2 rel_xz = mod(p_xz - volume_center.xz + box_size.xz * 0.5, box_size.xz);
	vec3 pos = vec3(
		volume_center.x - box_size.x * 0.5 + rel_xz.x,
		ground_y + h,
		volume_center.z - box_size.z * 0.5 + rel_xz.y
	);

	float pulse_freq = mix(1.4, 3.1, fract(rnd.w * 13.37));
	float pulse_raw = 0.5 + 0.5 * sin(TIME * pulse_freq + rnd.w * 37.0);
	float pulse = mix(0.20, 1.0, pulse_raw * pulse_raw);

	float night_vis = smoothstep(0.25, 0.60, night_factor);
	float cam_dist = length(CAMERA_POSITION_WORLD - pos);
	float near_fade = smoothstep(1.5, 4.0, cam_dist);
	vec2 edge2 = abs(rel_xz / box_size.xz - 0.5) * 2.0;
	float edge_fade = 1.0 - smoothstep(0.62, 0.96, max(edge2.x, edge2.y));

	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	float size_var = mix(0.8, 1.35, fract(rnd.w * 17.9)) * mix(0.85, 1.15, pulse);
	vec3 world = pos + (cam_right * VERTEX.x + cam_up * VERTEX.y) * size_var;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));

	v_fade = near_fade * edge_fade * night_vis * pulse * clamp(intensity, 0.0, 1.5);
	v_uv = UV * 2.0 - 1.0;
	v_tint = fract(rnd.w * 23.1);
}

void fragment() {
	float r2 = dot(v_uv, v_uv);
	if (r2 >= 1.0) {
		discard;
	}
	float edge = 1.0 - r2;
	float halo = exp(-r2 * 5.0) * 0.72;
	float core = exp(-r2 * 16.0) * 0.90;
	vec3 warm_gold = mix(vec3(1.0, 0.66, 0.10), vec3(0.88, 0.96, 0.24), v_tint);
	vec3 col = mix(warm_gold, vec3(1.0, 0.95, 0.68), clamp(core, 0.0, 1.0) * 0.6);
	float glow = (halo + core) * edge * v_fade;
	ALBEDO = col;
	ALPHA = clamp(glow, 0.0, 1.0);
}
