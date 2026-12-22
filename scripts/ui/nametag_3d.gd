extends Node3D
## Cartel flotante estilo Minecraft sobre personajes 3D con fondo oscuro translúcido.

@export var display_name: String = "NPC":
	set(value):
		display_name = value
		if is_node_ready():
			_sync_nametag()
@export var name_color: Color = Color.WHITE:
	set(value):
		name_color = value
		if is_node_ready():
			_sync_nametag()

@onready var label_3d: Label3D = $Label3D
@onready var backdrop: MeshInstance3D = $Backdrop


func _ready() -> void:
	if backdrop != null and backdrop.mesh != null:
		backdrop.mesh = backdrop.mesh.duplicate()
	_sync_nametag()


func set_tag_color(color: Color) -> void:
	if label_3d != null:
		label_3d.modulate = color


func _sync_nametag() -> void:
	label_3d.text = display_name
	label_3d.modulate = name_color
	var quad := backdrop.mesh as QuadMesh
	if quad != null:
		var width: float = maxf(0.45, float(display_name.length()) * 0.11 + 0.18)
		quad.size = Vector2(width, 0.24)
