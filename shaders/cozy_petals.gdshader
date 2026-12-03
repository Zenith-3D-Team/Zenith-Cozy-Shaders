shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

// Daytime drifting cherry blossom petals / dandelion pollen for the Stylized Shaders Pastel look.
// All particles are simulated on the GPU from INSTANCE_CUSTOM (4 deterministic randoms in 0..1)
// inside a wrapping box centred on the world focus.

uniform vec3 volume_center = vec3(0.0);
uniform vec3 box_size = vec3(44.0, 18.0, 44.0);
uniform float ground_y = 0.0;
uniform float intensity : hint_range(0.0, 1.5) = 1.0;
uniform float day_factor : hint_range(0.0, 1.0) = 1.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec3 petal_color : source_color = vec3(1.0, 0.96, 0.82);

varying float v_fade;
varying vec2 v_uv;
varying float v_shade;

void vertex() {
	vec4 rnd = INSTANCE_CUSTOM;
	float speed = mix(1.0, 1.8, fract(rnd.w * 7.31 + rnd.x * 3.17));
	float phase = rnd.w * 6.2831853;
	float freq = mix(1.4, 2.6, fract(rnd.w * 11.3));

	vec3 start = vec3(rnd.x * box_size.x, rnd.y * box_size.y, rnd.z * box_size.z);
	vec3 p = start + vec3(TIME * 0.48, -speed * TIME, TIME * 0.22);
	vec2 rel_xz = mod(p.xz - volume_center.xz + box_size.xz * 0.5, box_size.xz);
	float y_rel = mod(p.y, box_size.y);

	float flutter_x = sin(TIME * freq + phase) * 0.55 + cos(TIME * freq * 0.63 + phase * 1.7) * 0.25;
	float flutter_z = cos(TIME * freq * 0.85 + phase * 1.3) * 0.45;
	vec3 pos = vec3(
		volume_center.x - box_size.x * 0.5 + rel_xz.x + flutter_x,
		ground_y + y_rel,
		volume_center.z - box_size.z * 0.5 + rel_xz.y + flutter_z
	);

	// Camera-facing billboarded quad with gentle per-petal tumble.
	vec3 cam_right = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 cam_up = normalize(INV_VIEW_MATRIX[1].xyz);
	float spin = TIME * mix(0.8, 1.9, fract(rnd.w * 5.7)) + phase;
	float c = cos(spin);
	float s = sin(spin);
	vec2 local_xy = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	local_xy.y *= 0.65 + 0.35 * sin(TIME * 2.1 + phase);
	float size_var = mix(0.75, 1.25, fract(rnd.w * 19.1));
	vec3 world = pos + (cam_right * local_xy.x + cam_up * local_xy.y) * size_var;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));

	float cam_dist = length(CAMERA_POSITION_WORLD - pos);
	float near_fade = smoothstep(2.0, 5.0, cam_dist);
	vec2 edge2 = abs(rel_xz / box_size.xz - 0.5) * 2.0;
	float edge_fade = 1.0 - smoothstep(0.62, 0.96, max(edge2.x, edge2.y));
	float top_fade = 1.0 - smoothstep(0.78, 1.0, y_rel / box_size.y);
	float ground_fade = smoothstep(0.0, 0.85, y_rel);
	float night_fade = 1.0 - clamp(night_factor, 0.0, 1.0) * 0.85;
	float int_fade = clamp(intensity, 0.0, 1.5);
	float weight = mix(0.65, 1.0, fract(rnd.w * 13.7));

	v_fade = near_fade * edge_fade * top_fade * ground_fade * night_fade * int_fade * weight;
	v_uv = UV * 2.0 - 1.0;
	v_shade = mix(0.86, 1.08, fract(rnd.w * 29.3));
}

void fragment() {
	float pinch = mix(1.15, 0.72, clamp(v_uv.y * 0.5 + 0.5, 0.0, 1.0));
	vec2 ep = vec2(v_uv.x * pinch, v_uv.y * 1.15);
	float r = length(ep);
	if (r > 1.0) {
		discard;
	}
	float shape = 1.0 - smoothstep(0.55, 0.98, r);
	vec3 col = petal_color * v_shade * mix(0.92, 1.06, 1.0 - r) * mix(0.45, 1.0, day_factor);
	ALBEDO = col;
	ALPHA = clamp(shape * v_fade * 0.85, 0.0, 1.0);
}
