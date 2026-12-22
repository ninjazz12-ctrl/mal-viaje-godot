shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float trip_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float crt_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 uv = SCREEN_UV;

	// Ondulación leve cuando aumenta la psicosis.
	float wobble = sin(uv.y * 26.0 + TIME * 4.5) * 0.008 * trip_intensity;
	float jitter = (sin(TIME * 21.0) * 0.003) * trip_intensity;
	vec2 dist_uv = clamp(vec2(uv.x + wobble + jitter, uv.y), vec2(0.001), vec2(0.999));

	// Separación cromática RGB proporcional a trip_intensity.
	float ca = 0.001 + 0.012 * trip_intensity;
	float r = texture(screen_texture, clamp(dist_uv + vec2(ca, 0.0), vec2(0.001), vec2(0.999))).r;
	float g = texture(screen_texture, dist_uv).g;
	float b = texture(screen_texture, clamp(dist_uv - vec2(ca, 0.0), vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(r, g, b);

	// Líneas CRT horizontales y viñeta retro.
	float scan = sin(uv.y * 360.0) * 0.5 + 0.5;
	col *= 1.0 - crt_strength * 0.18 * scan;

	vec2 centered = uv - vec2(0.5);
	float dist = length(centered);
	float vignette = smoothstep(0.38, 0.85, dist);
	col *= 1.0 - vignette * (0.35 + 0.25 * crt_strength);

	// Tinte pulsante carmesí/verde IA durante la psicosis.
	if (trip_intensity > 0.001) {
		float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
		vec3 tint = mix(vec3(0.95, 0.05, 0.2), vec3(0.0, 1.0, 0.5), pulse * 0.35);
		float edge_mask = smoothstep(0.22, 0.78, dist);
		col = mix(col, col + tint * 0.45, trip_intensity * (0.2 + 0.55 * edge_mask));
	}

	COLOR = vec4(col, 1.0);
}
