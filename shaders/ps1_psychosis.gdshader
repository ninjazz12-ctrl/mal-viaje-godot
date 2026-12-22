shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float trip_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float crt_strength : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered);
	float edge_mask = smoothstep(0.18, 0.78, dist);

	// Ondulación psicótica concentrada en la periferia para mantener legibles nombres y UI central.
	float wobble = sin(uv.y * 24.0 + TIME * 4.2) * 0.003 * trip_intensity * (0.22 + 0.78 * edge_mask);
	float jitter = sin(TIME * 19.0) * 0.0012 * trip_intensity * edge_mask;
	vec2 dist_uv = clamp(vec2(uv.x + wobble + jitter, uv.y), vec2(0.001), vec2(0.999));

	// Separación cromática RGB moderada y suave en el centro para no borrar nametags 3D.
	float ca = 0.0005 + 0.004 * trip_intensity * (0.2 + 0.8 * edge_mask);
	float r = texture(screen_texture, clamp(dist_uv + vec2(ca, 0.0), vec2(0.001), vec2(0.999))).r;
	float g = texture(screen_texture, dist_uv).g;
	float b = texture(screen_texture, clamp(dist_uv - vec2(ca, 0.0), vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(r, g, b);

	// Líneas CRT horizontales y viñeta retro.
	float scan = sin(uv.y * 360.0) * 0.5 + 0.5;
	col *= 1.0 - crt_strength * 0.16 * scan;

	float vignette = smoothstep(0.4, 0.88, dist);
	col *= 1.0 - vignette * (0.32 + 0.22 * crt_strength);

	// Tinte pulsante carmesí/verde IA durante la psicosis (principalmente en bordes).
	if (trip_intensity > 0.001) {
		float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
		vec3 tint = mix(vec3(0.95, 0.05, 0.2), vec3(0.0, 1.0, 0.5), pulse * 0.35);
		col = mix(col, col + tint * 0.42, trip_intensity * (0.12 + 0.58 * edge_mask));
	}

	COLOR = vec4(col, 1.0);
}
