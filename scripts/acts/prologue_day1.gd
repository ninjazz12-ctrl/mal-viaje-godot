extends Node3D
## Prólogo / Acto 1 (Día 1): Casa de Angela — agua, comida, cargar teléfono, charla tranquila y salida con los hermanos.

enum Day1Stage { PREP_TASKS, TALK_ANGELA, READY_TO_LEAVE, LEAVING }

const TALK_BEATS: Array[Dictionary] = [
	{
		"speaker": "Patrick",
		"text": "\"Se siente bien estar tranquilo aquí contigo a media mañana, lejos de tanto ruido.\""
	},
	{
		"speaker": "Angela",
		"text": "\"Mañana vamos al centro comercial con Aioria Mujer y Justin, jugamos en el arcade y luego vemos qué hacemos.\""
	},
	{
		"speaker": "Angela",
		"text": "\"Todo va a salir bien, Patrick. Te lo prometo... nos vamos a divertir.\""
	}
]

const PHONE_CHARGED_MSG: Array[Dictionary] = [
	{
		"sender": "Hermanos",
		"text": "Pásala tranquilo con Angela hoy. Te esperamos en casa en un rato."
	}
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var angela_npc: Node3D = $AngelaNpc
@onready var water_area: Area3D = $WaterArea
@onready var food_area: Area3D = $FoodArea
@onready var charger_area: Area3D = $ChargerArea
@onready var talk_area: Area3D = $AngelaNpc/TalkArea
@onready var exit_door_area: Area3D = $ExitDoorArea
@onready var exit_nametag: Node3D = $ExitDoorArea/Nametag3D
@onready var door_mesh: CSGBox3D = $RoomGeometry/DoorMesh

var _stage: Day1Stage = Day1Stage.PREP_TASKS
var _has_water: bool = false
var _has_food: bool = false
var _has_charged: bool = false
var _talk_idx: int = -1
var _zones: Array[String] = []
var _transitioning: bool = false


func _ready() -> void:
	GameState.current_act = 1
	GameState.trip_intensity = 0.0

	player.set_static_mode(false)
	player.jump_enabled = false
	player.head_bob_enabled = true
	player.move_speed = 3.5
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	_connect_zone(water_area, "water")
	_connect_zone(food_area, "food")
	_connect_zone(charger_area, "charger")
	_connect_zone(talk_area, "talk")
	_connect_zone(exit_door_area, "exit")

	hud.menu_requested.connect(func() -> void: GameState.go_to_menu())
	hud.action_pressed.connect(_on_contextual_action)
	hud.all_phone_messages_read.connect(_on_phone_read_day1)
	hud.set_anatomy_visible(false)
	hud.set_boss_hud(false)
	hud.set_hands_mode("walk")
	hud.auto_glitch_text_enabled = false

	_play_idle_anim(angela_npc, "Excited_Idle")
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()

	hud.set_subtitle("Angela", "\"¡Hola Patrick! Toma agua, come algo y pon a cargar tu teléfono antes de hablar.\"")
	await hud.fade_from_black(0.6)


func _process(delta: float) -> void:
	if _stage != Day1Stage.LEAVING:
		var look_target := Vector3(player.global_position.x, angela_npc.global_position.y, player.global_position.z)
		if look_target.distance_squared_to(angela_npc.global_position) > 0.04:
			var yaw: float = atan2(look_target.x - angela_npc.global_position.x, look_target.z - angela_npc.global_position.z)
			angela_npc.rotation.y = lerp_angle(angela_npc.rotation.y, yaw, clampf(delta * 4.0, 0.0, 1.0))


func _physics_process(_delta: float) -> void:
	var walk_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 3.5, 0.0, 1.0)
	hud.set_hands_motion(walk_norm, 0.0, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _transitioning and event.is_action_pressed("interact"):
		_on_contextual_action()


func _connect_zone(area: Area3D, tag: String) -> void:
	area.body_entered.connect(func(b: Node3D) -> void:
		if b == player and not _zones.has(tag):
			_zones.append(tag)
			_refresh_prompt()
	)
	area.body_exited.connect(func(b: Node3D) -> void:
		if b == player:
			_zones.erase(tag)
			if tag == "charger" and hud.phone_panel.visible:
				hud.hide_phone()
				player.set_mouse_captured(true)
			_refresh_prompt()
	)


func _active_zone() -> String:
	for i: int in range(_zones.size() - 1, -1, -1):
		var z: String = _zones[i]
		if z == "water" and _has_water:
			continue
		if z == "food" and _has_food:
			continue
		if z == "charger" and _has_charged:
			continue
		return z
	return ""


func _on_phone_read_day1() -> void:
	hud.hide_phone()
	player.set_mouse_captured(true)
	if _stage == Day1Stage.TALK_ANGELA:
		hud.set_subtitle("Patrick", "\"Teléfono al 100%. Ahora hablo con Angela.\"")
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _transitioning:
		hud.hide_action_prompt()
		return
	var zone: String = _active_zone()
	if _stage == Day1Stage.PREP_TASKS:
		if zone == "water" and not _has_water:
			hud.show_action_prompt("[E] TOMAR AGUA")
		elif zone == "food" and not _has_food:
			hud.show_action_prompt("[E] COMER")
		elif zone == "charger" and not _has_charged:
			hud.show_action_prompt("[E] CARGAR TELÉFONO")
		elif zone == "talk":
			hud.show_action_prompt("PRIMERO: AGUA, COMIDA Y CARGAR TELÉFONO")
		else:
			hud.hide_action_prompt()
	elif _stage == Day1Stage.TALK_ANGELA:
		if zone == "talk" or _talk_idx >= 0:
			var label: String = "[E] SEGUIR HABLANDO (%d/%d)" % [maxi(_talk_idx + 1, 1), TALK_BEATS.size()] if _talk_idx >= 0 else "[E] HABLAR CON ANGELA"
			hud.show_action_prompt(label, true)
		else:
			hud.hide_action_prompt()
	elif _stage == Day1Stage.READY_TO_LEAVE and zone == "exit":
		hud.show_action_prompt("[E] IRTE CON TUS HERMANOS", true)
	else:
		hud.hide_action_prompt()


func _on_contextual_action() -> void:
	if _transitioning:
		return
	var zone: String = _active_zone()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if _stage == Day1Stage.PREP_TASKS:
		if zone == "water" and not _has_water:
			_has_water = true
			water_area.visible = false
			water_area.set_deferred("monitoring", false)
			_zones.erase("water")
			if sm != null:
				sm.play_heal()
			hud.set_subtitle("Patrick", "\"El agua me cayó súper bien.\"")
			_check_tasks_complete()
		elif zone == "food" and not _has_food:
			_has_food = true
			food_area.visible = false
			food_area.set_deferred("monitoring", false)
			_zones.erase("food")
			if sm != null:
				sm.play_beep(480.0, 720.0)
			hud.set_subtitle("Patrick", "\"Comida casera... hacía falta desayunar tranquilo.\"")
			_check_tasks_complete()
		elif zone == "charger" and not _has_charged:
			_has_charged = true
			charger_area.visible = false
			charger_area.set_deferred("monitoring", false)
			_zones.erase("charger")
			if sm != null:
				sm.play_beep(620.0, 920.0)
			player.set_mouse_captured(false)
			hud.show_phone(PHONE_CHARGED_MSG, "10:42", "BAT 100%", true)
			hud.set_subtitle("Patrick", "\"Teléfono al 100%. Lee el mensaje o muévete para guardar.\"")
			_check_tasks_complete()
		_refresh_prompt()
		return

	if _stage == Day1Stage.TALK_ANGELA and (zone == "talk" or _talk_idx >= 0):
		hud.hide_phone()
		player.set_mouse_captured(true)
		_talk_idx += 1
		if _talk_idx < TALK_BEATS.size():
			var beat: Dictionary = TALK_BEATS[_talk_idx]
			hud.set_subtitle(str(beat["speaker"]), str(beat["text"]))
			if sm != null:
				sm.play_beep(420.0, 560.0)
			_refresh_prompt()
		else:
			_unlock_exit_door()
		return

	if _stage == Day1Stage.READY_TO_LEAVE and zone == "exit":
		_leave_with_brothers()


func _check_tasks_complete() -> void:
	if _has_water and _has_food and _has_charged:
		_stage = Day1Stage.TALK_ANGELA
		hud.set_subtitle("Angela", "\"Ya estás listo, Patrick. Ven aquí y hablemos un rato antes de que lleguen tus hermanos.\"")
		_refresh_prompt()


func _unlock_exit_door() -> void:
	_stage = Day1Stage.READY_TO_LEAVE
	exit_nametag.visible = true
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.72, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.65, 0.28)
	mat.emission_energy_multiplier = 0.7
	door_mesh.material = mat
	hud.set_subtitle("Patrick", "\"Ahí están mis hermanos afuera. Me despido y mañana quedamos en el centro comercial.\"")
	_refresh_prompt()


func _leave_with_brothers() -> void:
	if _transitioning:
		return
	_transitioning = true
	_stage = Day1Stage.LEAVING
	hud.hide_phone()
	hud.hide_action_prompt()
	hud.set_hands_mode("none")
	player.set_static_mode(true, false)
	hud.set_subtitle("Día 1", "Pasaste la mañana tranquilo y te fuiste con tus hermanos... Al día siguiente:")
	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree():
		return
	await hud.fade_to_black(0.75)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.PROLOGUE_DAY2_SCENE, 1)


func _on_player_stepped() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _play_idle_anim(root_node: Node, preferred: String) -> void:
	var ap := root_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or ap.get_animation_list().is_empty():
		return
	var anim_name: String = preferred if ap.has_animation(preferred) else str(ap.get_animation_list()[0])
	var anim := ap.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(anim_name)
