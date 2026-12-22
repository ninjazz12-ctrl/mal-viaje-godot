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
	_sync_nametag()


func _sync_nametag() -> void:
	label_3d.text = display_name
	label_3d.modulate = name_color
	var quad := backdrop.mesh as QuadMesh
	if quad != null:
		var width: float = maxf(0.45, float(display_name.length()) * 0.105 + 0.16)
		quad.size = Vector2(width, 0.23)
