shader_type canvas_item;

uniform float target_vertical_res : hint_range(80.0, 720.0, 1.0) = 200.0;
uniform float color_depth : hint_range(4.0, 256.0, 1.0) = 32.0;
uniform bool enabled = true;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	if (!enabled) {
		COLOR = texture(TEXTURE, UV) * v_modulate;
	} else {
		vec2 tex_size = vec2(textureSize(TEXTURE, 0));
		float aspect = tex_size.x / max(tex_size.y, 1.0);
		vec2 grid = vec2(max(1.0, round(target_vertical_res * aspect)), target_vertical_res);
		vec2 snapped_uv = (floor(UV * grid) + 0.5) / grid;
		vec4 col = texture(TEXTURE, clamp(snapped_uv, vec2(0.0005), vec2(0.9995)));
		col.rgb = floor(col.rgb * color_depth + 0.5) / color_depth;
		COLOR = vec4(col.rgb, col.a) * v_modulate;
	}
}
