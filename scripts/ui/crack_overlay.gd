extends Control
## Dibuja grietas vectoriales retro cuando se estrella el teléfono o la pantalla.


func _draw() -> void:
	var s: Vector2 = size
	if s.x <= 0.0 or s.y <= 0.0:
		return
	var origin := Vector2(s.x * 0.68, s.y * 0.44)
	var line_col := Color(0.92, 0.98, 1.0, 0.82)
	var count: int = 14
	for i: int in count:
		var ang: float = (float(i) / float(count)) * TAU + sin(float(i) * 3.7) * 0.14
		var ray_len: float = s.length() * (0.45 + 0.15 * cos(float(i) * 2.3))
		var mid := origin + Vector2(cos(ang), sin(ang)) * (ray_len * 0.38)
		var bend := mid + Vector2(cos(ang + 0.09), sin(ang + 0.09)) * (ray_len * 0.62)
		draw_line(origin, mid, line_col, 2.0)
		draw_line(mid, bend, line_col, 1.5)
