shader_type canvas_item;
render_mode blend_premul_alpha;

// Lightweight single-pass directional Edge Anti-Aliasing (FXAA/MLAA-style)
// and neighbor-envelope despeckling for premultiplied-alpha SubViewport water compositing.
uniform float edge_aa_strength : hint_range(0.0, 1.0) = 0.8;
uniform float despeckle_strength : hint_range(0.0, 1.0) = 0.5;
uniform float edge_threshold : hint_range(0.005, 0.25) = 0.025;

float edge_metric(vec4 c) {
	return dot(c.rgb, vec3(0.299, 0.587, 0.114)) + c.a * 0.35;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV);

	if (edge_aa_strength <= 0.001 && despeckle_strength <= 0.001) {
		COLOR = c;
	} else {
		vec4 nw = texture(TEXTURE, UV + vec2(-0.75, -0.75) * px);
		vec4 ne = texture(TEXTURE, UV + vec2(0.75, -0.75) * px);
		vec4 sw = texture(TEXTURE, UV + vec2(-0.75, 0.75) * px);
		vec4 se = texture(TEXTURE, UV + vec2(0.75, 0.75) * px);

		// 1. Firefly / isolated pixel noise clamp (zero blur on clean edges)
		if (despeckle_strength > 0.001) {
			vec4 nbr_min = min(min(nw, ne), min(sw, se));
			vec4 nbr_max = max(max(nw, ne), max(sw, se));
			vec4 clamped = clamp(c, nbr_min, nbr_max);
			c = mix(c, clamped, despeckle_strength);
		}

		// 2. Directional edge anti-aliasing along detected wave/bubble contours
		float lM = edge_metric(c);
		float lNW = edge_metric(nw);
		float lNE = edge_metric(ne);
		float lSW = edge_metric(sw);
		float lSE = edge_metric(se);

		float lMin = min(lM, min(min(lNW, lNE), min(lSW, lSE)));
		float lMax = max(lM, max(max(lNW, lNE), max(lSW, lSE)));
		float lRange = lMax - lMin;

		if (edge_aa_strength > 0.001 && lRange > edge_threshold) {
			vec2 dir;
			dir.x = -((lNW + lNE) - (lSW + lSE));
			dir.y = ((lNW + lSW) - (lNE + lSE));
			float dir_reduce = max((lNW + lNE + lSW + lSE) * 0.03125, 0.0078125);
			float rcp_dir_min = 1.0 / (min(abs(dir.x), abs(dir.y)) + dir_reduce);
			dir = clamp(dir * rcp_dir_min, vec2(-2.5), vec2(2.5)) * px;

			vec4 rgbA = 0.5 * (
				texture(TEXTURE, UV + dir * (1.0 / 3.0 - 0.5)) +
				texture(TEXTURE, UV + dir * (2.0 / 3.0 - 0.5))
			);
			vec4 rgbB = rgbA * 0.5 + 0.25 * (
				texture(TEXTURE, UV + dir * -0.5) +
				texture(TEXTURE, UV + dir * 0.5)
			);

			float lB = edge_metric(rgbB);
			vec4 edge_col = (lB < lMin || lB > lMax) ? rgbA : rgbB;
			float blend_w = edge_aa_strength * smoothstep(edge_threshold, edge_threshold + 0.10, lRange);
			c = mix(c, edge_col, blend_w);
		}

		COLOR = c;
	}
}
