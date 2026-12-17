shader_type canvas_item;

uniform float time_speed : hint_range(0.0, 3.0) = 1.0;
uniform bool flip_y = false;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

uniform vec4 sea_color_dark : source_color = vec4(0.04, 0.32, 0.55, 1.0);
uniform vec4 sea_color_light : source_color = vec4(0.06, 0.47, 0.60, 1.0);
uniform vec4 refraction_color : source_color = vec4(0.96, 0.98, 0.86, 1.0);
uniform vec4 light_shaft_color : source_color = vec4(0.88, 0.90, 0.78, 1.0);

group_uniforms perspective;
uniform vec3 camera_position = vec3(0.0, 0.0, 2.0);
uniform float camera_pitch : hint_range(-85.0, 85.0) = 0.0;
uniform float camera_yaw : hint_range(-180.0, 180.0) = 0.0;
uniform float camera_roll : hint_range(-180.0, 180.0) = 0.0;
uniform float fov_zoom : hint_range(0.2, 3.0) = 1.0;
uniform vec2 view_scale = vec2(0.45, 0.5);
uniform vec2 view_offset = vec2(0.0, 0.0);

group_uniforms bubbles;
uniform float bubble_amount : hint_range(0.0, 1.0) = 1.0;
uniform float bubble_density : hint_range(2.0, 40.0) = 12.0;
uniform float bubble_size : hint_range(0.0, 4.0) = 1.0;
uniform float bubble_distortion : hint_range(0.0, 3.0) = 1.0;
uniform float bubble_highlight : hint_range(0.0, 2.0) = 0.0;
uniform float bubble_speed : hint_range(0.0, 8.0) = 1.0;
uniform float bubble_max_height : hint_range(-1.0, 1.0) = 0.2;
uniform float bubble_time_override = -1.0;

group_uniforms waves;
uniform float wave_height : hint_range(0.0, 2.0) = 0.6;
uniform float wave_scale : hint_range(0.1, 5.0) = 1.0;
uniform float wave_speed : hint_range(0.0, 4.0) = 1.0;
uniform float surface_height : hint_range(0.5, 8.0) = 3.0;

group_uniforms lighting;
uniform vec3 light_position = vec3(8.0, 3.0, -3.0);
uniform float refraction_intensity : hint_range(0.0, 2.0) = 0.6;
uniform float light_shaft_intensity : hint_range(0.0, 3.0) = 1.0;
uniform float light_shaft_angle : hint_range(-1.5, 1.5) = -0.2;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.3;

group_uniforms transparency;
uniform float deep_water_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float surface_feature_boost : hint_range(0.0, 2.0) = 1.0;

group_uniforms transition;
uniform float dive_splash : hint_range(0.0, 1.0) = 0.0;
uniform float rise_edge_wave : hint_range(0.0, 1.0) = 0.0;
uniform float edge_hardness : hint_range(0.0, 1.0) = 0.6;
uniform float dive_bubble_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dive_bubble_stop_time = -1.0;
uniform float dive_bubble_density : hint_range(1.0, 12.0) = 3.5;
uniform float dive_bubble_size : hint_range(0.2, 4.0) = 1.35;
uniform float dive_bubble_speed : hint_range(0.2, 8.0) = 2.4;
uniform float dive_bubble_intensity : hint_range(0.0, 2.0) = 1.25;

group_uniforms quality;
uniform int raymarch_steps : hint_range(4, 16, 1) = 11;
uniform int raymarch_octaves : hint_range(1, 3, 1) = 2;
uniform int normal_octaves : hint_range(1, 3, 1) = 3;
uniform float normal_sample_offset : hint_range(0.0002, 0.01, 0.0001) = 0.0008;
uniform int light_shaft_octaves : hint_range(1, 5, 1) = 3;
uniform int dive_bubble_layers : hint_range(1, 6, 1) = 4;

group_uniforms anti_aliasing;
uniform float aa_strength : hint_range(0.0, 2.0, 0.05) = 1.0;
uniform float surface_noise_reduction : hint_range(0.0, 1.0, 0.05) = 0.65;
uniform float bubble_aa : hint_range(0.0, 2.0, 0.05) = 1.0;

group_uniforms;

struct RaymarchResult {
	vec3 hit_pos;
	float hit_t;
	float dist;
};

varying vec3 v_cam_right;
varying vec3 v_cam_up;
varying vec3 v_cam_fwd;
varying vec2 v_shaft_cs;

float hash(vec2 p) {
	return 0.5 * (sin(dot(p, vec2(271.319, 413.975)) + 1217.13 * p.x * p.y)) + 0.5;
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float noise(vec2 p) {
	vec2 w = fract(p);
	w = w * w * (3.0 - 2.0 * w);
	p = floor(p);
	return mix(mix(hash(p), hash(p + vec2(1.0, 0.0)), w.x),
			   mix(hash(p + vec2(0.0, 1.0)), hash(p + vec2(1.0, 1.0)), w.x), w.y);
}

mat2 rot2d(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

vec3 _rotCamVec(vec3 dir) {
	dir.xy = rot2d(radians(camera_roll)) * dir.xy;
	dir.yz = rot2d(radians(camera_pitch)) * dir.yz;
	dir.xz = rot2d(radians(camera_yaw)) * dir.xz;
	return dir;
}

void vertex() {
	v_cam_right = _rotCamVec(vec3(1.0, 0.0, 0.0));
	v_cam_up = _rotCamVec(vec3(0.0, 1.0, 0.0));
	v_cam_fwd = _rotCamVec(vec3(0.0, 0.0, 1.0));
	v_shaft_cs = vec2(cos(light_shaft_angle), sin(light_shaft_angle));
}

float map_octave(vec2 uv) {
	uv = (uv + noise(uv)) * 0.4;
	uv = vec2(uv.x * 0.6 - uv.y * 0.8, uv.x * 0.8 + uv.y * 0.6);
	vec2 uvsin = 1.0 - abs(sin(uv));
	vec2 uvcos = abs(cos(uv));
	uv = mix(uvsin, uvcos, uvsin);
	return 1.0 - pow(uv.x * uv.y, 0.65);
}

float map_octaves(vec3 p, int octave_count) {
	float t = (TIME * time_speed * wave_speed) * 0.5;
	vec2 base_xz = p.xz * wave_scale;

	vec2 uv = base_xz + t;
	float amp = wave_height;
	float val = 0.0;
	for (int i = 0; i < octave_count; ++i) {
		val += map_octave(uv) * amp;
		amp *= 0.3;
		uv *= 2.0;
	}

	uv = base_xz - 1000.0 - t;
	amp = wave_height;
	for (int i = 0; i < octave_count; ++i) {
		val += map_octave(uv) * amp;
		amp *= 0.3;
		uv *= 2.0;
	}
	return val + surface_height - p.y;
}

vec3 getNormal(vec3 p, float eps) {
	int octs = clamp(normal_octaves, 1, 3);
	float h0 = map_octaves(p, octs);
	float hx = map_octaves(p + vec3(eps, 0.0, 0.0), octs) - h0;
	float hz = map_octaves(p + vec3(0.0, 0.0, eps), octs) - h0;
	return normalize(vec3(hx, eps, hz));
}

RaymarchResult raymarch(vec3 ro, vec3 rd) {
	RaymarchResult result;
	float max_r = max(26.0, abs(surface_height - ro.y) * 5.0);
	float wh = max(wave_height, 0.0);
	float h_min = surface_height;
	float h_max = surface_height + 2.78 * wh;

	// Analytical wave-slab early-out for pixels that cannot approach the ceiling
	if (ro.y < h_min) {
		if (rd.y <= 0.0 || (ro.y + rd.y * max_r) <= (h_min - 1.0)) {
			result.hit_pos = ro + rd * max_r;
			result.hit_t = max_r;
			result.dist = 1.0;
			return result;
		}
	} else if (ro.y > h_max && rd.y >= 0.0) {
		result.hit_pos = ro + rd * max_r;
		result.hit_t = max_r;
		result.dist = 1.0;
		return result;
	}

	float l = 0.0;
	float r = max_r;
	if (ro.y < h_min && rd.y > 0.0001) {
		l = clamp((h_min - ro.y) / rd.y, 0.0, max_r);
		r = clamp((h_max - ro.y) / rd.y, 0.0, max_r);
	}

	int rm_octs = clamp(raymarch_octaves, 1, 3);
	if (r - l < 0.0005) {
		vec3 p_end = ro + rd * r;
		result.hit_pos = p_end;
		result.hit_t = r;
		result.dist = abs(map_octaves(p_end, rm_octs));
		return result;
	}

	float dist = 1000000.0;
	int steps = clamp(raymarch_steps, 4, 16);
	for (int i = 0; i < steps; ++i) {
		float mid = (r + l) * 0.5;
		float mapmid = map_octaves(ro + rd * mid, rm_octs);
		dist = min(dist, abs(mapmid));
		if (mapmid > 0.0) {
			l = mid;
		} else {
			r = mid;
		}
		if (r - l < 0.0008) break;
	}
	result.hit_pos = ro + rd * l;
	result.hit_t = l;
	result.dist = dist;
	return result;
}

float fbm(vec2 n, int octaves) {
	float total = 0.0, amplitude = 1.0;
	for (int i = 0; i < octaves; i++) {
		total += noise(n) * amplitude;
		n += n;
		amplitude *= 0.4;
	}
	return total;
}

float lightShafts(vec2 st) {
	if (light_shaft_intensity <= 0.001) return 0.0;
	vec2 _st = st;
	float t = (TIME * time_speed) * 0.0625;
	st = vec2(st.x * v_shaft_cs.x - st.y * v_shaft_cs.y,
			  st.x * v_shaft_cs.y + st.y * v_shaft_cs.x);
	int octs = clamp(light_shaft_octaves, 1, 5);
	float val = fbm(vec2(st.x * 2.0 + 200.0 + t, st.y * 0.25), octs);
	val += fbm(vec2(st.x * 2.0 + 200.0 - t, st.y * 0.25), octs);
	float fbm_energy = (1.0 - pow(0.4, float(octs))) / 0.6;
	val *= 0.549867 / max(fbm_energy, 0.001); // Match 5-octave FBM energy across any octave count
	float mask_y = clamp(1.0 - abs(_st.y - 0.15), 0.0, 1.0) * 0.49 + 0.5;
	float mask_x = clamp(1.0 - abs(_st.x + 0.2), 0.0, 1.0) * 0.49 + 0.5;
	float mask = (mask_y * mask_y) * mask_x;
	return pow(val * mask, 2.0) * light_shaft_intensity;
}

// Volumetric underwater bubbles (exact 2x2 quadrant neighborhood + squared-dist early-out)
vec3 bubble_layer(vec2 uv, float scale, float amount, float size_mult, float speed_mult, float max_h, float seed, float min_base, float stop_time, float uv_px) {
	float top_mask = smoothstep(max_h + 0.05, max_h - 0.14, uv.y);
	if (top_mask <= 0.001 || amount <= 0.001 || size_mult <= 0.001) {
		return vec3(0.0);
	}
	float dir_sign = flip_y ? 1.0 : -1.0;
	float b_time = (bubble_time_override >= 0.0) ? bubble_time_override : TIME;
	float rise_speed = time_speed * speed_mult * 0.22 * dir_sign;
	float rise_uv = b_time * rise_speed;
	float stop_rise_uv = stop_time * rise_speed;

	vec2 st = (uv + vec2(seed * 0.37, seed * 0.73 - rise_uv)) * scale;
	vec2 base_cell = floor(st);
	vec2 local_st = fract(st);
	float cell_px = clamp(uv_px * scale, 0.004, 0.04);
	float aa_w = cell_px * clamp(bubble_aa, 0.0, 2.0);
	float aa_pad = min(aa_w * 0.35, 0.025);

	vec2 total_disp = vec2(0.0);
	float max_glint = 0.0;
	float spawn_limit = amount * 0.42;
	int step_x = (local_st.x < 0.5) ? -1 : 1;
	int step_y = (local_st.y < 0.5) ? -1 : 1;

	for (int j = 0; j < 2; ++j) {
		float iy = float(j * step_y);
		for (int i = 0; i < 2; ++i) {
			vec2 offset = vec2(float(i * step_x), iy);
			vec2 cell = base_cell + offset;
			vec2 r1 = hash22(cell + vec2(seed * 13.7, seed * 29.3));
			if (r1.x > spawn_limit) {
				continue;
			}
			vec2 r2 = hash22(cell * 1.73 + vec2(seed * 5.1 + 41.0, seed * 17.9 + 83.0));
			float pos_y = mix(0.10, 0.90, r2.y);

			if (stop_time >= 0.0) {
				float bubble_y_at_stop = (cell.y + pos_y) / scale - seed * 0.73 + stop_rise_uv;
				if (bubble_y_at_stop * dir_sign < -0.62) {
					continue;
				}
			}

			float wobble = sin(b_time * time_speed * speed_mult * 1.35 + r1.y * 6.2831853) * 0.16;
			vec2 pos = offset + vec2(mix(0.12, 0.88, r2.x) + wobble, pos_y);
			float radius = min((r1.y * 0.07 + min_base) * size_mult, 0.42);
			vec2 diff = local_st - pos;
			float d2 = dot(diff, diff);
			float r_outer = radius + aa_pad;
			if (d2 < r_outer * r_outer) {
				float d = sqrt(d2);
				vec2 n = diff / max(radius, 0.0001);
				float rim = smoothstep(0.32, 0.94, d / max(radius, 0.0001));
				float edge_aa = (aa_w > 0.0001) ? (1.0 - smoothstep(radius - aa_w * 0.65, r_outer, d)) : 1.0;
				total_disp += n * (radius * 0.09) * bubble_distortion * top_mask * edge_aa;
				max_glint = max(max_glint, mix(0.35, 1.0, rim) * top_mask * edge_aa);
			}
		}
	}
	return vec3(total_disp, max_glint);
}

void fragment() {
	vec3 ro = camera_position;
	vec3 lightPos = light_position;
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 screen_p = (-res + 2.0 * FRAGCOORD.xy) / res.y;
	if (flip_y) {
		screen_p.y *= -1.0;
	}

	vec2 uv = (screen_p - view_offset) / max(fov_zoom, 0.05);
	uv.y *= view_scale.y;
	uv.x *= view_scale.x;
	float uv_px = 2.0 * SCREEN_PIXEL_SIZE.y * max(view_scale.x, view_scale.y) / max(fov_zoom, 0.05);

	// Dive-in radial surface breach ripple
	vec2 centered = UV - vec2(0.5);
	float rad = length(centered);
	if (dive_splash > 0.001) {
		vec2 rad_dir = centered / max(rad, 0.0001);
		float splash_ripple = sin(rad * 18.0 - TIME * 12.0) * 0.032 * dive_splash;
		uv += rad_dir * splash_ripple;
	}

	// Extra volumetric bubble layers during dive-in (decoupled from dive_splash so bubbles stay & fade naturally)
	float dive_glow = 0.0;
	if (dive_bubble_amount > 0.001) {
		float ref_scale = max(bubble_density, 2.0);
		float base_swarm_size = max(bubble_size, 0.55) * dive_bubble_size * 1.65;
		int layers = clamp(dive_bubble_layers, 1, 6);
		float swarm_amt = min(dive_bubble_amount * mix(1.5, 1.0, float(layers - 1) / 5.0), 1.0);
		vec2 swarm_disp = vec2(0.0);
		for (int i = 0; i < layers; ++i) {
			float u = (layers <= 1) ? 0.5 : float(i) / float(layers - 1);
			float l_scale = dive_bubble_density * mix(0.55, 1.68, u);
			float comp_size = base_swarm_size * (l_scale / ref_scale) * mix(1.15, 0.74, u);
			float l_speed = dive_bubble_speed * mix(0.90, 1.40, u);
			vec3 db = bubble_layer(uv, l_scale, swarm_amt, comp_size, l_speed, 1.0, 17.0 + float(i) * 19.0, 0.035, dive_bubble_stop_time, uv_px);
			swarm_disp += db.xy;
			dive_glow = max(dive_glow, db.z);
		}
		float swarm_gain = dive_bubble_amount * dive_bubble_intensity;
		uv += swarm_disp * (0.75 * swarm_gain);
		dive_glow *= swarm_gain;
	}

	vec3 b1 = bubble_layer(uv, bubble_density, bubble_amount, bubble_size, bubble_speed, bubble_max_height, 1.0, 0.01, -1.0, uv_px);
	vec3 b2 = bubble_layer(uv, bubble_density * 2.0, bubble_amount, bubble_size, bubble_speed, bubble_max_height, 5.0, 0.01, -1.0, uv_px);
	uv += b1.xy + b2.xy;
	float normal_glow = max(b1.z, b2.z);
	float bubble_glow = max(normal_glow, dive_glow);

	vec3 rd = normalize(v_cam_right * uv.x + v_cam_up * uv.y - v_cam_fwd);
	RaymarchResult result = raymarch(ro, rd);
	float dist_fade = pow(clamp(result.dist, 0.0, 1.0), 0.2);
	float surface_presence = 1.0 - dist_fade;

	vec3 col = sea_color_dark.rgb;
	if (surface_presence > 0.001) {
		float base_eps = max(normal_sample_offset, 0.0001);
		float dist_factor = result.hit_t * (0.04 + 0.08 * surface_noise_reduction);
		float adaptive_eps = base_eps * (1.0 + dist_factor * max(aa_strength, 0.0));
		vec3 normal = getNormal(result.hit_pos, adaptive_eps);
		float horizon_fade = mix(1.0, smoothstep(26.0, 5.0, result.hit_t), surface_noise_reduction);
		normal = normalize(mix(vec3(0.0, 1.0, 0.0), normal, horizon_fade));

		float diffuse = dot(normal, rd) * 0.5 + 0.5;
		vec3 color = mix(sea_color_dark.rgb, sea_color_light.rgb, diffuse);
		float spec_damp = mix(1.0, horizon_fade, 0.75);
		color += pow(diffuse, 12.0) * spec_damp;

		vec3 ref = normalize(refract(result.hit_pos - lightPos, normal, 0.05));
		float refraction = clamp(dot(ref, rd), 0.0, 1.0);
		color += refraction_color.rgb * refraction_intensity * pow(refraction, 1.5) * spec_damp;
		col = mix(color, sea_color_dark.rgb, dist_fade);
	}

	float shaft_val = lightShafts(uv);
	col += light_shaft_color.rgb * shaft_val;
	col += refraction_color.rgb * max(normal_glow * 0.35 * bubble_highlight, dive_glow * 0.42 * max(bubble_highlight, 0.75));
	if (dive_splash > 0.001) {
		float splash_foam = smoothstep(0.7, 0.05, rad) * dive_splash * 0.22;
		col += refraction_color.rgb * splash_foam;
	}
	col = (col * col + sin(col)) / vec3(1.8, 1.8, 1.9);

	vec2 q = UV;
	float vig = 1.0 - vignette_strength + vignette_strength * pow(16.0 * q.x * q.y * (1.0 - q.x) * (1.0 - q.y), 0.2);
	col *= vig;

	// Selective transparency: keep wave ceiling, god rays, and bubbles vivid while deep water reveals gameplay
	float feature_mask = clamp((surface_presence * 0.85 + shaft_val * 0.75 + bubble_glow * 0.9) * surface_feature_boost, 0.0, 1.0);
	float water_alpha = mix(deep_water_alpha, 1.0, feature_mask) * opacity;

	if (rise_edge_wave > 0.001) {
		float feather = max(mix(0.055, 0.0015, edge_hardness), SCREEN_PIXEL_SIZE.y * 1.35 * max(aa_strength, 0.0));
		float crest = (0.038 + feather * 0.65 + 0.022 * sin(UV.x * 8.5 + TIME * 4.2) + 0.012 * cos(UV.x * 17.0 - TIME * 3.1)) * rise_edge_wave;
		float edge_alpha = smoothstep(crest - feather * 0.4, crest + feather * 0.6, UV.y);
		float foam_w = mix(0.050, 0.008, edge_hardness);
		float crest_foam = smoothstep(foam_w, 0.0, abs(UV.y - crest)) * rise_edge_wave * opacity;
		col = mix(col, refraction_color.rgb, clamp(crest_foam * 0.75, 0.0, 1.0));
		water_alpha = max(water_alpha, crest_foam * 0.85) * edge_alpha;
	}

	// Subtle static gradient dithering to suppress 8-bit banding without shimmering
	float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	col = clamp(col + (ign - 0.5) / 255.0, vec3(0.0), vec3(1.0));

	COLOR = vec4(col, water_alpha);
}
