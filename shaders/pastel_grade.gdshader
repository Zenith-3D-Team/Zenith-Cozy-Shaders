// Stylized shaders — unified stylized look (Pastel, Sakura, Storybook, Vibrant Cartoon) full-screen pass.
// Keeps ground crisp and unblurred by default, preserves distinct model/building/item colours,
// and supports adjustable thin contours, grazing sky rim-lighting, midtone contrast, warm/cool toning,
// model-preserving environment tints, and a stylized skybox.
shader_type spatial;
#define LOOK_PASS_NORMALS
#include "res://shaders/look_pass.gdshaderinc"

uniform float strength = 1.0;
uniform float smooth_amount = 0.0;
uniform float contour_strength = 0.40;
uniform float rim_strength = 0.0;
uniform vec3 rim_color : source_color = vec3(0.68, 0.90, 1.0);
uniform float brightness = 1.04;
uniform float contrast = 1.0;
uniform float saturation = 1.12;
uniform float vibrance = 0.22;
uniform float warm_sun = 0.0;
uniform float cool_shadow = 0.0;
uniform vec3 env_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float env_tint_strength = 0.0;
uniform vec3 night_tint : source_color = vec3(0.56, 0.68, 0.96);
uniform float skybox = 1.0;
uniform vec3 sky_horizon_tint : source_color = vec3(0.84, 0.96, 1.0);

float sky_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sky_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = sky_hash(i);
	float b = sky_hash(i + vec2(1.0, 0.0));
	float c = sky_hash(i + vec2(0.0, 1.0));
	float d = sky_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float sky_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * sky_noise(p);
		p = rot * p * 2.03 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
}

vec3 render_pastel_sky(vec3 dir, float night, float twilight, vec3 sun_dir_in) {
	float h = clamp(dir.y, 0.0, 1.0);
	vec3 hor_srgb = to_srgb(max(sky_horizon_tint, vec3(0.0)));

	// Daytime gradient tuned for visible horizon camera (dir.y 0.0..0.30).
	vec3 day_hor = mix(hor_srgb, vec3(0.58, 0.90, 1.0), 0.40);
	vec3 day_mid = vec3(0.28, 0.72, 0.98);
	vec3 day_zenith = vec3(0.14, 0.48, 0.92);
	vec3 day_col = mix(day_hor, day_mid, smoothstep(0.0, 0.11, h));
	day_col = mix(day_col, day_zenith, smoothstep(0.09, 0.28, h));

	// Dusk/dawn pastel peach-lavender ONLY during twilight transition or active twilight weight.
	float night_dusk = smoothstep(0.05, 0.35, night) * (1.0 - smoothstep(0.50, 0.80, night));
	float dusk_w = clamp(max(night_dusk, twilight * (1.0 - smoothstep(0.50, 0.85, night))), 0.0, 1.0);
	if (dusk_w > 0.001) {
		vec3 dusk_sky = mix(vec3(1.0, 0.74, 0.68), vec3(0.52, 0.56, 0.92), smoothstep(0.02, 0.24, h));
		day_col = mix(day_col, dusk_sky, dusk_w * 0.76);
	}

	// Scenic sun glow.
	vec3 sun_dir = normalize(length(sun_dir_in) > 0.001 ? sun_dir_in : vec3(-0.42, 0.28, -0.86));
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	float sun_halo = pow(sun_dot, 14.0) * 0.16 + pow(sun_dot, 64.0) * 0.25;
	float sun_disc = smoothstep(0.9975, 0.9993, sun_dot);
	day_col += vec3(1.0, 0.97, 0.86) * (sun_halo + sun_disc * 0.70) * (1.0 - smoothstep(0.30, 0.70, night));

	// Fluffy two-tone painterly cumulus clouds.
	float cloud_vis = smoothstep(0.01, 0.07, dir.y) * (1.0 - smoothstep(0.55, 0.90, night));
	if (cloud_vis > 0.001) {
		vec2 cuv = dir.xz / (max(dir.y, 0.0) + 0.22);
		vec2 drift = vec2(TIME * 0.010, TIME * 0.004);
		float n_base = sky_fbm(cuv * 0.95 + drift);
		float n_billow = sky_fbm(cuv * 2.10 - drift * 0.5 + vec2(4.2, 9.1));
		float shape = n_base * 0.72 + n_billow * 0.28;
		float cloud_mask = smoothstep(0.44, 0.56, shape);

		vec2 sun_xz = length(sun_dir.xz) > 0.01 ? normalize(sun_dir.xz) : vec2(-0.5, -0.86);
		vec2 sun_off = sun_xz * 0.12;
		float n_lit = sky_fbm((cuv + sun_off) * 0.95 + drift) * 0.72 + sky_fbm((cuv + sun_off) * 2.10 - drift * 0.5 + vec2(4.2, 9.1)) * 0.28;
		float shade_w = smoothstep(-0.10, 0.10, shape - n_lit + 0.04);
		vec3 cloud_shadow = mix(vec3(0.68, 0.84, 0.98), vec3(0.82, 0.74, 0.92), dusk_w * 0.5);
		vec3 cloud_lit = mix(vec3(1.0, 1.0, 0.99), vec3(1.0, 0.92, 0.88), dusk_w * 0.5);
		vec3 cloud_col = mix(cloud_shadow, cloud_lit, shade_w);
		day_col = mix(day_col, cloud_col, cloud_mask * cloud_vis * 0.95);
	}

	// Night sky (deep sapphire-indigo zenith -> anime teal mid -> luminous cyan-teal horizon).
	vec3 night_zenith = vec3(0.03, 0.13, 0.27);
	vec3 night_mid = vec3(0.07, 0.25, 0.43);
	vec3 night_hor = vec3(0.15, 0.45, 0.62);
	vec3 night_col = mix(night_hor, night_mid, smoothstep(0.0, 0.14, h));
	night_col = mix(night_col, night_zenith, smoothstep(0.12, 0.34, h));

	float night_w = smoothstep(0.35, 0.75, night);
	if (night_w > 0.001) {
		float star_fade = smoothstep(0.015, 0.08, dir.y);
		vec2 suv = vec2(atan(dir.z, dir.x), asin(clamp(dir.y, -1.0, 1.0)));

		vec2 g1 = suv * vec2(44.0, 36.0);
		vec2 id1 = floor(g1);
		vec2 f1 = fract(g1) - 0.5;
		float r1 = sky_hash(id1);
		if (r1 > 0.80) {
			vec2 off1 = vec2(sky_hash(id1 + 11.3), sky_hash(id1 + 27.9)) - 0.5;
			float d1 = length(f1 - off1 * 0.65);
			float tw1 = 0.68 + 0.32 * sin(TIME * (1.8 + r1 * 3.0) + r1 * 40.0);
			float s1 = smoothstep(0.15, 0.02, d1) * tw1;
			vec3 sc1 = mix(vec3(0.84, 0.96, 1.0), vec3(1.0, 0.94, 0.80), fract(r1 * 17.3));
			night_col += sc1 * s1 * 0.90 * star_fade;
		}

		vec2 g2 = suv * vec2(16.0, 13.0);
		vec2 id2 = floor(g2);
		vec2 f2 = fract(g2) - 0.5;
		float r2 = sky_hash(id2 + 71.1);
		if (r2 > 0.84) {
			vec2 off2 = vec2(sky_hash(id2 + 43.7), sky_hash(id2 + 91.2)) - 0.5;
			vec2 p2 = f2 - off2 * 0.55;
			float d2 = length(p2);
			float tw2 = 0.75 + 0.25 * sin(TIME * 2.4 + r2 * 25.0);
			float core = smoothstep(0.17, 0.02, d2);
			float cross_s = exp(-abs(p2.x) * 28.0) * exp(-abs(p2.y) * 5.0) + exp(-abs(p2.y) * 28.0) * exp(-abs(p2.x) * 5.0);
			vec3 sc2 = mix(vec3(0.80, 0.96, 1.0), vec3(1.0, 0.92, 0.72), fract(r2 * 13.7));
			night_col += sc2 * (core + cross_s * 0.60) * tw2 * 1.20 * star_fade;
		}

		float cycle = fract(TIME * 0.12 + 0.35);
		float active = smoothstep(0.0, 0.08, cycle) * (1.0 - smoothstep(0.65, 0.92, cycle));
		vec2 head = mix(vec2(-0.55, 0.26), vec2(0.18, 0.08), cycle);
		vec2 tail_dir = normalize(vec2(-0.75, 0.28));
		vec2 rel_m = vec2(atan(dir.x, -dir.z), dir.y) - head;
		float along = dot(rel_m, tail_dir);
		float perp = length(rel_m - tail_dir * along);
		float trail = smoothstep(0.0, 0.02, along) * (1.0 - smoothstep(0.02, 0.48, along));
		float beam = exp(-perp * 185.0) * trail;
		float head_glow = exp(-length(rel_m) * 95.0);
		float meteor_vis = active * smoothstep(0.45, 0.75, night) * star_fade;
		night_col += (vec3(0.45, 0.85, 1.0) * beam * 1.35 + vec3(0.92, 0.99, 1.0) * head_glow * 1.9) * meteor_vis;
	}

	vec3 srgb_sky = mix(day_col, night_col, night_w);
	return to_linear(clamp(srgb_sky, vec3(0.0), vec3(2.0)));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float raw = scene_depth_raw(uv);
	vec3 c0 = scene_color(uv);
	vec3 c = c0;

	float is_sky = step(raw, 1e-6);
	float space_sky = look_space * is_sky;
	float world_w = 1.0 - space_sky;

	if (is_sky > 0.5 && look_space < 0.5 && skybox > 0.5) {
		vec3 ndc = vec3(uv * 2.0 - 1.0, 1.0);
		vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view.xyz /= view.w;
		vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
		vec3 dir = normalize(world - CAMERA_POSITION_WORLD);
		vec3 sky_lin = render_pastel_sky(dir, look_night, look_twilight, look_sun_dir);
		ALBEDO = max(mix(c0, sky_lin, clamp(strength, 0.0, 1.35)), vec3(0.0));
	} else {
		vec2 texel = 1.0 / max(VIEWPORT_SIZE, vec2(1.0));
		float d = 1e6;
		vec4 nr = vec4(0.0, 1.0, 0.0, 0.9);
		float is_ground = 0.0;

		if (is_sky < 0.5) {
			d = scene_distance(uv, INV_PROJECTION_MATRIX);
			nr = scene_normal_roughness(uv);
			vec3 world_n = normalize(mat3(INV_VIEW_MATRIX) * nr.xyz);
			is_ground = smoothstep(0.78, 0.94, world_n.y);

			// Optional tight 1px edge-preserving 5-tap smoothing (off by default at 0.0).
			if (smooth_amount > 0.001) {
				vec2 uv_min = texel * 0.5;
				vec2 uv_max = vec2(1.0) - texel * 0.5;
				vec2 taps[4] = vec2[4](
					clamp(uv + vec2(texel.x, 0.0), uv_min, uv_max),
					clamp(uv - vec2(texel.x, 0.0), uv_min, uv_max),
					clamp(uv + vec2(0.0, texel.y), uv_min, uv_max),
					clamp(uv - vec2(0.0, texel.y), uv_min, uv_max)
				);
				float l_c = luma(c);
				float d_sigma = max(d * 0.025, 0.06);
				float l_sigma = max(l_c * 0.16 + 0.04, 0.04);
				vec3 acc = c;
				float w_sum = 1.0;
				for (int i = 0; i < 4; i++) {
					vec2 tuv = taps[i];
					if (scene_depth_raw(tuv) > 1e-6) {
						float d_i = scene_distance(tuv, INV_PROJECTION_MATRIX);
						vec3 n_i = scene_normal_roughness(tuv).xyz;
						vec3 c_i = scene_color_fast(tuv);
						float l_i = luma(c_i);
						float w_d = exp(-abs(d - d_i) / d_sigma);
						float w_n = pow(max(dot(nr.xyz, n_i), 0.0), 14.0);
						float dl = (l_i - l_c) / l_sigma;
						float w = w_d * w_n * exp(-(dl * dl));
						acc += c_i * w;
						w_sum += w;
					}
				}
				vec3 smooth_c = acc / max(w_sum, 1e-4);
				c = mix(c, smooth_c, clamp(smooth_amount, 0.0, 1.0) * (1.0 - look_fsr2 * 0.35));
			}

			// Optional soft sky grazing rim-light (Vibrant Cartoon look).
			if (rim_strength > 0.001) {
				vec4 vp = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw, 1.0);
				vec3 view_dir = normalize(-(vp.xyz / vp.w));
				float fresnel = pow(1.0 - clamp(abs(dot(nr.xyz, view_dir)), 0.0, 1.0), 3.0);
				float non_ground = 1.0 - smoothstep(0.84, 0.97, world_n.y);
				float up_grazing = smoothstep(-0.25, 0.45, world_n.y);
				vec3 sun_dir = normalize(length(look_sun_dir) > 0.001 ? look_sun_dir : vec3(0.25, 0.87, 0.43));
				float sun_grazing = mix(0.50, 1.0, clamp(dot(world_n, sun_dir) * 0.5 + 0.5, 0.0, 1.0));
				float rim_mask = non_ground * mix(0.35, 1.0, up_grazing) * sun_grazing;
				float dist_fade = 1.0 - smoothstep(50.0, 130.0, d);
				c += rim_color * fresnel * rim_mask * rim_strength * 0.28 * (1.0 - look_night * 0.7) * dist_fade * look_scene_light.x;
			}
		}

		// Clean sRGB brightness lift, optional HDR-preserving midtone contrast, and warm/cool split-tone.
		vec3 s = to_srgb(max(c, vec3(0.0)));
		s = pow(max(s, vec3(0.0)), vec3(mix(1.0, 0.95, world_w))) * mix(1.0, brightness, world_w);

		float sl = dot(s, vec3(0.2126, 0.7152, 0.0722));
		float hdr_keep = 1.0 - smoothstep(0.95, 1.65, sl);
		if (abs(contrast - 1.0) > 0.001) {
			vec3 s01 = clamp(s, vec3(0.0), vec3(1.0));
			vec3 s_scurve = s01 * s01 * (3.0 - 2.0 * s01);
			float c_delta = (contrast - 1.0) * 2.0 * world_w;
			vec3 s_contrasted = c_delta >= 0.0
				? mix(s01, s_scurve, clamp(c_delta, 0.0, 1.0))
				: mix(vec3(0.5), s01, max(1.0 + c_delta, 0.15));
			s = mix(s, s_contrasted + max(s - 1.0, vec3(0.0)), hdr_keep);
			sl = dot(s, vec3(0.2126, 0.7152, 0.0722));
		}

		if (warm_sun > 0.001 || cool_shadow > 0.001) {
			float day_w = (1.0 - smoothstep(0.35, 0.85, look_night)) * world_w;
			float shadow_w = (1.0 - smoothstep(0.06, 0.46, sl)) * step(1e-6, raw);
			float hi_w = smoothstep(0.36, 0.90, sl) * hdr_keep;
			vec3 cool_tint = mix(vec3(1.0), vec3(0.64, 0.82, 1.08), clamp(cool_shadow, 0.0, 1.0) * shadow_w * day_w);
			vec3 warm_tint = mix(vec3(1.0), vec3(1.10, 0.98, 0.82), clamp(warm_sun, 0.0, 1.0) * hi_w * day_w);
			s *= cool_tint * warm_tint;
			s += vec3(0.012, 0.032, 0.080) * clamp(cool_shadow, 0.0, 1.0) * shadow_w * day_w * smoothstep(0.01, 0.08, sl);
			sl = dot(s, vec3(0.2126, 0.7152, 0.0722));
		}

		// Clean saturation & vibrance preserving distinct model colours.
		float smx = max(s.r, max(s.g, s.b));
		float smn = min(s.r, min(s.g, s.b));
		float ssat = (smx - smn) / max(smx, 1e-4);
		s = mix(vec3(sl), s, mix(1.0, saturation + vibrance * (1.0 - ssat), world_w));

		// Model-preserving subtle environment tint (ground & low-chroma areas; buildings/items stay distinct).
		if (env_tint_strength > 0.001 && is_sky < 0.5) {
			vec3 env_srgb = to_srgb(max(env_tint, vec3(0.0)));
			float obj_protect = clamp((1.0 - is_ground) * 0.82 + smoothstep(0.22, 0.52, ssat) * 0.32, 0.0, 0.90);
			float tint_w = env_tint_strength * (1.0 - obj_protect) * world_w;
			s *= mix(vec3(1.0), env_srgb, tint_w);
			float shadow_keep = smoothstep(0.10, 0.32, sl);
			s = mix(s, mix(s, env_srgb * max(sl, 0.16), 0.38), tint_w * shadow_keep);
		}

		// Cozy night tinting preserving self-lit emitters.
		float night_w = smoothstep(0.55, 0.95, look_night) * step(1e-6, raw);
		float emissive_keep = 1.0 - smoothstep(0.40, 1.05, sl);
		vec3 night_srgb = to_srgb(max(night_tint, vec3(0.0)));
		s = mix(s, vec3(sl) * night_srgb, night_w * 0.35 * emissive_keep);

		// Thin, clean depth-only silhouette contour so every machine, belt, and item reads clearly.
		if (contour_strength > 0.001 && is_sky < 0.5) {
			vec2 step_o = 0.85 * texel;
			vec2 uv_min = texel * 0.5;
			vec2 uv_max = vec2(1.0) - texel * 0.5;
			vec2 otaps[4] = vec2[4](
				clamp(uv + vec2(step_o.x, 0.0), uv_min, uv_max),
				clamp(uv - vec2(step_o.x, 0.0), uv_min, uv_max),
				clamp(uv + vec2(0.0, step_o.y), uv_min, uv_max),
				clamp(uv - vec2(0.0, step_o.y), uv_min, uv_max)
			);
			float max_d_diff = 0.0;
			for (int i = 0; i < 4; i++) {
				float raw_i = scene_depth_raw(otaps[i]);
				float d_i = raw_i > 1e-6 ? scene_distance(otaps[i], INV_PROJECTION_MATRIX) : 1e6;
				max_d_diff = max(max_d_diff, abs(d - d_i));
			}
			float depth_rel = max_d_diff / max(d, 1.0);
			float sil = smoothstep(0.055, 0.14, depth_rel) * (1.0 - smoothstep(65.0, 145.0, d));
			vec3 line_col = s * 0.48 + vec3(0.04);
			s = mix(s, line_col, clamp(sil * contour_strength, 0.0, 1.0));
		}

		vec3 out_lin = to_linear(clamp(s, vec3(0.0), vec3(8.0)));
		out_lin = mix(c0, max(out_lin, vec3(0.0)), clamp(strength, 0.0, 1.35));
		ALBEDO = max(out_lin, vec3(0.0));
	}
}
