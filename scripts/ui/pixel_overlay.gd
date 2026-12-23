extends CanvasLayer
## Autoload de post-procesado global que aplica el shader de pixelado sin afectar la capa UI superior.

@onready var pixel_rect: ColorRect = $PixelRect


func apply_pixel_settings(pixel_enabled: bool, vertical_res: float) -> void:
	if pixel_rect == null:
		return
	pixel_rect.visible = pixel_enabled
	var mat := pixel_rect.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("enabled", pixel_enabled)
	mat.set_shader_parameter("target_vertical_res", clampf(vertical_res, 120.0, 720.0))
