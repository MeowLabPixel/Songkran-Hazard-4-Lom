shader_type canvas_item;

// Godot 4 CanvasItem adaptation of "Underwater Camera effect" (godotshaders.com/shader/underwater-camera-effect/)
// Combined with single-pass mipmap blur for the paused gameplay backdrop.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec4 tint : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.45;
uniform float wave_speed : hint_range(0.0, 10.0) = 3.0;
uniform float wave_freq : hint_range(0.0, 50.0) = 10.0;
uniform float wave_width : hint_range(0.0, 5.0) = 1.0;
uniform float lod : hint_range(0.0, 5.0) = 1.5;
uniform float effect_strength : hint_range(0.0, 1.0) = 1.0;
uniform float rise_edge_wave : hint_range(0.0, 1.0) = 0.0;
uniform float edge_hardness : hint_range(0.0, 1.0) = 0.6;

void fragment() {
	float edge_alpha = 1.0;
	if (rise_edge_wave > 0.001) {
		float feather = max(mix(0.055, 0.0015, edge_hardness), SCREEN_PIXEL_SIZE.y * 1.35);
		float crest = (0.038 + feather * 0.65 + 0.022 * sin(UV.x * 8.5 + TIME * 4.2) + 0.012 * cos(UV.x * 17.0 - TIME * 3.1)) * rise_edge_wave;
		edge_alpha = smoothstep(crest - feather * 0.4, crest + feather * 0.6, UV.y);
	}

	float phase = (TIME * wave_speed) + SCREEN_UV.x + SCREEN_UV.y * wave_freq * 2.0;
	vec2 wave_uv_offset;
	wave_uv_offset.x = cos(phase) * wave_width * 0.01 * effect_strength;
	wave_uv_offset.y = sin(phase) * wave_width * 0.01 * effect_strength;

	vec2 sampled_uv = clamp(SCREEN_UV + wave_uv_offset, vec2(0.001), vec2(0.999));
	vec4 screen_color = textureLod(screen_texture, sampled_uv, lod * effect_strength);
	screen_color.rgb = mix(screen_color.rgb, screen_color.rgb * tint.rgb, tint_strength * effect_strength);

	COLOR = vec4(screen_color.rgb, edge_alpha);
}
