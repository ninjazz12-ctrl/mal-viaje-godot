extends Node3D
## Acto 1 (Parte 1): Bus nocturno. Suena el timbre del móvil, [E] para sacarlo, leer 3 mensajes y bajar a la calle.

const LAMP_SPEED: float = 12.5
const LAMP_WRAP_Z: float = 10.0
const LAMP_LOOP_SPAN: float = 84.0
const OUTSIDE_WRAP_Z: float = 82.0
const OUTSIDE_LOOP_SPAN: float = 220.8
const RING_INTERVAL: float = 3.1
const WALK_SPEED: float = 3.5

enum BusPhase { RINGING, READING, READY_TO_EXIT, TRANSITIONING }

const BUS_MESSAGES: Array[Dictionary] = [
	{
		"sender": "Hermanos",
		"text": "Ya te pagamos el hostal por hoy, no te metas en líos."
	},
	{
		"sender": "Novia ♥",
		"text": "Avísame apenas llegues con Angela, te amo mucho."
	},
	{
		"sender": "Angela",
		"text": "Recoge el Gatorade y las pizzas de camino, te espero en mi casa."
	}
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var street_lamps: Node3D = $StreetLamps
@onready var outside_streets: Node3D = $OutsideStreets
@onready var bus_door_leaf: CSGBox3D = $BusGeometry/BusDoorLeaf
@onready var bus_exit_area: Area3D = $BusExitArea
@onready var exit_nametag: Node3D = $BusExitArea/Nametag3D

var _phase: BusPhase = BusPhase.RINGING
var _ring_timer: float = 0.25
var _bus_speed: float = LAMP_SPEED
var _in_exit_zone: bool = false


func _ready() -> void:
	GameState.current_act = 1
	player.set_static_mode(true, true)
	player.bus_vibration_amplitude = 0.018
	player.bus_vibration_frequency = 8.0

	hud.menu_requested.connect(func() -> void: GameState.go_to_menu())
	hud.phone_message_read.connect(_on_phone_message_read)
	hud.all_phone_messages_read.connect(_on_all_phone_messages_read)
	hud.action_pressed.connect(_on_contextual_action)
	bus_exit_area.body_entered.connect(_on_bus_exit_entered)
	bus_exit_area.body_exited.connect(_on_bus_exit_exited)
	player.stepped.connect(_on_player_stepped)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_bus_engine()

	hud.hide_phone()
	hud.set_objective(
		"ACTO 1 (Bus): Alguien te escribe... saca tu teléfono.",
		"Ratón: Mirar alrededor | [E]: Sacar teléfono"
	)
	hud.set_subtitle("Bus nocturno", "Vas en camino antes de pasar donde Angela... Suena tu teléfono.")
	hud.show_action_prompt("[E] SACAR TELÉFONO", true)

	await hud.fade_from_black(0.6)


func _process(delta: float) -> void:
	if _phase == BusPhase.READY_TO_EXIT or _phase == BusPhase.TRANSITIONING:
		_bus_speed = move_toward(_bus_speed, 0.0, delta * 22.0)

	if _bus_speed > 0.01:
		for lamp: Node in street_lamps.get_children():
			var lamp_node := lamp as Node3D
			if lamp_node == null:
				continue
			lamp_node.position.z += delta * _bus_speed
			if lamp_node.position.z > LAMP_WRAP_Z:
				lamp_node.position.z -= LAMP_LOOP_SPAN

		for block: Node in outside_streets.get_children():
			var block_node := block as Node3D
			if block_node == null:
				continue
			block_node.position.z += delta * _bus_speed
			if block_node.position.z > OUTSIDE_WRAP_Z:
				block_node.position.z -= OUTSIDE_LOOP_SPAN

	if _phase == BusPhase.RINGING:
		_ring_timer -= delta
		if _ring_timer <= 0.0:
			_ring_timer = RING_INTERVAL
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				sm.play_phone_ring()


func _physics_process(_delta: float) -> void:
	if _phase != BusPhase.READY_TO_EXIT:
		return
	var walk_speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / WALK_SPEED, 0.0, 1.0)
	hud.set_hands_motion(walk_speed_norm, 0.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_on_contextual_action()


func _on_contextual_action() -> void:
	if _phase == BusPhase.RINGING:
		_pull_out_phone()
	elif _phase == BusPhase.READY_TO_EXIT and _in_exit_zone:
		_exit_to_streets()


func _pull_out_phone() -> void:
	if _phase != BusPhase.RINGING:
		return
	_phase = BusPhase.READING
	hud.hide_action_prompt()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(760.0, 1040.0)

	hud.set_objective(
		"ACTO 1 (Bus): Lee los 3 mensajes en tu teléfono.",
		"Ratón: Mirar alrededor | Clic en los mensajes"
	)
	hud.show_phone(BUS_MESSAGES, "22:14", "BAT 24%", true)

	if GameState.permanent_glitch_loop:
		hud.set_subtitle("SISTEMA", "SEGUNDA OPORTUNIDAD... ES COMÚN...", true)
	else:
		hud.set_subtitle("Bus nocturno", "Revisa tus 3 mensajes.")


func _on_phone_message_read(_index: int, message: Dictionary) -> void:
	hud.set_subtitle(str(message.get("sender", "Móvil")), "\"%s\"" % str(message.get("text", "")))


func _on_all_phone_messages_read() -> void:
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree():
		return
	_activate_bus_exit()


func _activate_bus_exit() -> void:
	if _phase == BusPhase.READY_TO_EXIT or _phase == BusPhase.TRANSITIONING:
		return
	hud.hide_phone()
	hud.set_subtitle("Patrick", "\"No tengo muy buen presentimiento de esto...\"")
	_phase = BusPhase.READY_TO_EXIT
	player.bus_vibration_amplitude = 0.0
	player.global_position = Vector3(0.0, 0.12, 1.5)
	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = WALK_SPEED
	player.strafe_enabled = true
	player.set_mouse_captured(true)
	bus_exit_area.monitoring = true
	exit_nametag.visible = true
	hud.set_hands_mode("walk")
	hud.set_objective(
		"ACTO 1 (Bus): El autobús paró en la calle. Camina hasta la puerta delantera.",
		"WASD / Flechas: Caminar por el pasillo | [E] en la puerta: Bajar a la calle"
	)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(620.0, 460.0)

	var door_tw: Tween = create_tween()
	door_tw.set_parallel(true)
	door_tw.tween_property(bus_door_leaf, "position:x", 1.78, 0.18)
	door_tw.tween_property(bus_door_leaf, "position:z", -4.55, 0.55)


func _on_player_stepped() -> void:
	if _phase != BusPhase.READY_TO_EXIT:
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _on_bus_exit_entered(body: Node3D) -> void:
	if body != player or _phase != BusPhase.READY_TO_EXIT:
		return
	_in_exit_zone = true
	hud.show_action_prompt("[E] BAJAR DEL AUTOBÚS →", true)


func _on_bus_exit_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_exit_zone = false
	hud.hide_action_prompt()


func _exit_to_streets() -> void:
	if _phase != BusPhase.READY_TO_EXIT:
		return
	_phase = BusPhase.TRANSITIONING
	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	hud.hide_action_prompt()
	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT1_STREETS_SCENE, 1)
