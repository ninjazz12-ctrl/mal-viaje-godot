shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float target_vertical_res : hint_range(120.0, 720.0, 1.0) = 240.0;
uniform float color_depth : hint_range(4.0, 256.0, 1.0) = 32.0;
uniform bool enabled = true;

void fragment() {
	if (!enabled) {
		COLOR = texture(screen_texture, SCREEN_UV);
	} else {
		float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.00001);
		vec2 grid = vec2(max(1.0, round(target_vertical_res * aspect)), target_vertical_res);
		vec2 snapped_uv = (floor(SCREEN_UV * grid) + 0.5) / grid;
		vec4 col = texture(screen_texture, clamp(snapped_uv, vec2(0.0005), vec2(0.9995)));
		col.rgb = floor(col.rgb * color_depth + 0.5) / color_depth;
		COLOR = vec4(col.rgb, 1.0);
	}
}
