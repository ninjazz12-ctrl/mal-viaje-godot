extends Node3D
## Acto 3: El semi-demonio persigue a Patrick (Game Over si lo atrapa) -> correr a la puerta -> cuarto vacío de 4 paredes.

enum RoomStage { SEMI_DEMON_ESCAPE, EMPTY_FOUR_WALLS, GAME_OVER }

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const DEMON_CHASE_SPEED: float = 2.35
const DEMON_CATCH_DISTANCE: float = 0.95
const DEMON_START_DELAY: float = 1.45

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var room_light: OmniLight3D = $RoomLight
@onready var room_props: Node3D = $RoomProps
@onready var door_node: Node3D = $DoorNode
@onready var door_area: Area3D = $DoorArea
@onready var semi_demon: Node3D = $SemiDemon
@onready var floor_box: CSGBox3D = $RoomShell/Floor
@onready var room_shell: Node3D = $RoomShell
@onready var ceiling_box: CSGBox3D = $RoomShell/Ceiling
@onready var wall_north: CSGBox3D = $RoomShell/WallNorth
@onready var wall_south: CSGBox3D = $RoomShell/WallSouth
@onready var wall_west: CSGBox3D = $RoomShell/WallWest
@onready var wall_east: CSGBox3D = $RoomShell/WallEast

var _stage: RoomStage = RoomStage.SEMI_DEMON_ESCAPE
var _elapsed: float = 0.0
var _chase_delay_left: float = DEMON_START_DELAY
var _demon_stun_timer: float = 0.0
var _shove_cooldown: float = 0.0
var _transitioning: bool = false
var _can_exit_empty_room: bool = false


func _ready() -> void:
	GameState.current_act = 3
	GameState.room_loop_count = 1
	GameState.trip_intensity = 0.22 if GameState.permanent_glitch_loop else 0.1

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 6.6
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	door_area.body_entered.connect(_on_door_entered)
	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	if GameState.body != null:
		GameState.body.collapsed.connect(_on_body_collapsed)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_voice()
		sm.start_horror_drone(0.48)
		sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -1.5)

	hud.set_hands_mode("walk")
	hud.set_objective(
		"ACTO 3: ¡Corre hacia la puerta! No dejes que te atrape.",
		"WASD / Flechas: Correr | Ratón: Mirar | Esc: Liberar ratón"
	)
	hud.set_subtitle("Patrick", "\"¿Dónde estoy...? ¡Me está persiguiendo! ¡Tengo que llegar a la puerta!\"", true)
	_start_looping_animation(semi_demon)
	await hud.fade_from_black(0.65)


func _process(delta: float) -> void:
	_elapsed += delta
	if _shove_cooldown > 0.0:
		_shove_cooldown -= delta
	if _stage != RoomStage.SEMI_DEMON_ESCAPE or not semi_demon.visible or _transitioning:
		return

	if _demon_stun_timer > 0.0:
		_demon_stun_timer -= delta
		semi_demon.rotation.z = sin(_elapsed * 28.0) * 0.14
		return

	var target_xz := Vector3(player.global_position.x, semi_demon.global_position.y, player.global_position.z)
	var dist: float = semi_demon.global_position.distance_to(target_xz)
	if dist > 0.05:
		semi_demon.look_at(target_xz, Vector3.UP)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		var proximity: float = clampf(1.0 - (dist - 1.0) / 6.0, 0.0, 1.0)
		sm.set_demon_voice_proximity(proximity)

	if _chase_delay_left > 0.0:
		_chase_delay_left -= delta
		semi_demon.rotation.z = sin(_elapsed * 18.0) * 0.06
		return

	if dist <= DEMON_CATCH_DISTANCE:
		_trigger_caught_game_over()
		return

	var dir: Vector3 = (target_xz - semi_demon.global_position).normalized()
	semi_demon.global_position += dir * (DEMON_CHASE_SPEED * delta)
	semi_demon.position.y = absf(sin(_elapsed * 12.0)) * 0.08
	semi_demon.rotation.z = sin(_elapsed * 16.0) * 0.07


func _physics_process(_delta: float) -> void:
	if _stage == RoomStage.SEMI_DEMON_ESCAPE and not _transitioning:
		var walk_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 6.6, 0.0, 1.0)
		var arm_tremor: float = 0.2 + (GameState.body.get_arm_tremor() * 0.55 if GameState.body != null else 0.0)
		hud.set_hands_motion(walk_norm, 0.0, arm_tremor)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_on_contextual_action()
	elif _stage == RoomStage.SEMI_DEMON_ESCAPE and not _transitioning:
		if event.is_action_pressed("shove_dash"):
			_shove_or_dash()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_shove_or_dash()


func _on_contextual_action() -> void:
	if _stage == RoomStage.GAME_OVER:
		_retry_act3()
	elif _can_exit_empty_room:
		_enter_backrooms()


func _on_player_stepped() -> void:
	if _stage != RoomStage.SEMI_DEMON_ESCAPE:
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _on_door_entered(body: Node3D) -> void:
	if body != player or _stage != RoomStage.SEMI_DEMON_ESCAPE or _transitioning:
		return
	_enter_empty_room()


func _trigger_caught_game_over() -> void:
	if _stage != RoomStage.SEMI_DEMON_ESCAPE or _transitioning:
		return
	_stage = RoomStage.GAME_OVER
	_transitioning = true

	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	GameState.trip_intensity = 0.95
	hud.spawn_glitch_text("TE ATRAPÓ", Color("#ff4d5a"))
	hud.spawn_glitch_text("ES COMÚN", Color("#ff4d5a"))

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
		sm.play_demon_burst(DEMON_VOICE_STREAM, 3.0)

	hud.set_subtitle("ESSEL", "\"NO ESCAPASTE...\"", true)
	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return

	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.0
	room_shell.visible = false
	room_props.visible = false
	_disable_collisions_recursive(room_props)
	semi_demon.visible = false
	door_node.visible = false
	room_light.visible = false
	if world_env.environment != null:
		world_env.environment.background_color = Color.BLACK
		world_env.environment.ambient_light_energy = 0.0
		world_env.environment.fog_enabled = false

	hud.fade_overlay.modulate.a = 0.0
	_transitioning = false
	hud.set_objective(
		"FIN DEL JUEGO — EL DEMONIO TE ATRAPÓ",
		"[E] / [Espacio]: Reintentar | MENÚ: Salir"
	)
	hud.set_subtitle("SISTEMA", "Fin del juego. El semi-demonio te alcanzó.", true)
	hud.show_action_prompt("[E] REINTENTAR ACTO 3", true)


func _enter_empty_room() -> void:
	_transitioning = true
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()
		sm.stop_demon_voice()

	await hud.fade_to_black(0.25)
	if not is_inside_tree():
		return

	_stage = RoomStage.EMPTY_FOUR_WALLS
	GameState.room_loop_count = 2
	GameState.trip_intensity = 0.0

	# Silencio absoluto: sin voces, sin drone, sin nada.
	if sm != null:
		sm.stop_loops()

	room_props.visible = false
	_disable_collisions_recursive(room_props)
	semi_demon.visible = false
	door_node.visible = false
	door_area.set_deferred("monitoring", false)
	hud.set_hands_mode("none")

	var bare_wall_mat := StandardMaterial3D.new()
	bare_wall_mat.albedo_color = Color(0.24, 0.24, 0.23, 1.0)
	var bare_floor_mat := StandardMaterial3D.new()
	bare_floor_mat.albedo_color = Color(0.14, 0.14, 0.14, 1.0)
	for wall: CSGBox3D in [wall_north, wall_south, wall_west, wall_east, ceiling_box]:
		wall.material = bare_wall_mat
	floor_box.material = bare_floor_mat

	room_light.light_color = Color(0.75, 0.78, 0.8, 1.0)
	room_light.light_energy = 0.85
	if world_env.environment != null:
		world_env.environment.background_color = Color(0.06, 0.06, 0.06, 1.0)
		world_env.environment.fog_light_color = Color(0.06, 0.06, 0.06, 1.0)
		world_env.environment.fog_density = 0.03

	player.global_position = Vector3(0.0, 0.1, 2.5)
	player.rotation = Vector3.ZERO
	hud.clear_subtitle()
	hud.set_objective(
		"ACTO 3: El mismo cuarto...",
		"No hay puerta. No hay voces. Solo cuatro paredes."
	)

	await hud.fade_from_black(0.45)
	_transitioning = false
	if not is_inside_tree():
		return

	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree() or _stage != RoomStage.EMPTY_FOUR_WALLS:
		return
	hud.set_subtitle("Patrick", "\"¿Qué...? Es el mismo cuarto... pero no hay puerta. No hay nada.\"")

	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree() or _stage != RoomStage.EMPTY_FOUR_WALLS:
		return
	_can_exit_empty_room = true
	hud.show_action_prompt("[E] CAER HACIA LOS BACKROOMS →")


func _enter_backrooms() -> void:
	_can_exit_empty_room = false
	hud.hide_action_prompt()
	await hud.fade_to_black(0.45)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT4_BACKROOMS_SCENE, 4)


func _start_looping_animation(root: Node) -> void:
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var anims := ap.get_animation_list()
	if anims.size() > 0:
		var anim := ap.get_animation(anims[0])
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
		ap.play(anims[0])


func _disable_collisions_recursive(node: Node) -> void:
	for c: Node in node.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
		_disable_collisions_recursive(c)


func _retry_act3() -> void:
	if GameState.body != null:
		GameState.body.recover_for_retry()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_scene(GameState.ACT3_ROOM_SCENE, 3)


func _shove_or_dash() -> void:
	if _shove_cooldown > 0.0:
		return
	var dist: float = semi_demon.global_position.distance_to(player.global_position)
	if dist <= 3.2:
		if GameState.body == null or GameState.body.spend_stamina(20.0):
			_shove_cooldown = 1.1
			_demon_stun_timer = 1.25
			var push: Vector3 = semi_demon.global_position - player.global_position
			push.y = 0.0
			if push.length_squared() > 0.01:
				semi_demon.global_position += push.normalized() * 1.5
				semi_demon.global_position.x = clampf(semi_demon.global_position.x, -3.6, 3.6)
				semi_demon.global_position.z = clampf(semi_demon.global_position.z, -3.6, 3.6)
			hud.trigger_punch(true)
			hud.show_body_toast("¡EMPUJÓN! Demonio aturdido", Color("#00ff47"))
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				sm.play_hurt()
	else:
		if player.perform_dash():
			_shove_cooldown = 0.7


func _on_body_collapsed(_cause: String) -> void:
	_trigger_caught_game_over()


func _exit_tree() -> void:
	if GameState.body != null and GameState.body.collapsed.is_connected(_on_body_collapsed):
		GameState.body.collapsed.disconnect(_on_body_collapsed)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()


func _return_to_menu() -> void:
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
