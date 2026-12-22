extends Node3D
## Acto 3: Viaje Astral (Inconsciente) — Pelea real contra ESSELYN con salto sobre la camilla,
## animación en primera persona de agarre/ahorcamiento + Ring-Timing QTE y contraataques estilo Genshin/Silver Palace.

enum RoomStage { SEMI_DEMON_ESCAPE, CHOKE_QTE, EMPTY_FOUR_WALLS, GAME_OVER }

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const DEMON_CHASE_SPEED: float = 2.65
const DEMON_LUNGE_SPEED: float = 6.2
const DEMON_GRAB_DISTANCE: float = 1.38
const DEMON_START_DELAY: float = 1.5
const REQUIRED_QTE_BREAKS: int = 2
const QTE_KEY_POOL: PackedStringArray = ["E", "Q", "A", "D"]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var room_light: OmniLight3D = $RoomLight
@onready var room_props: Node3D = $RoomProps
@onready var cuarto_oscuro_props: Node3D = $RoomProps/CuartoOscuroProps
@onready var furniture_colliders: Node3D = $RoomProps/FurnitureColliders
@onready var door_node: Node3D = $DoorNode
@onready var door_seal: CSGBox3D = $DoorNode/DoorSeal
@onready var door_knob: CSGBox3D = $DoorNode/Knob
@onready var door_area: Area3D = $DoorArea
@onready var effects_container: Node3D = $EffectsContainer
@onready var semi_demon: CharacterBody3D = $SemiDemon
@onready var demon_halo: CSGTorus3D = $SemiDemon/BrokenHalo
@onready var demon_nametag: Node3D = $SemiDemon/Nametag3D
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
var _grab_immunity_timer: float = 0.0
var _shove_cooldown: float = 0.0
var _transitioning: bool = false
var _can_exit_empty_room: bool = false

# Combate dinámico: telegrafiado de zarpazo + contraataque + agarre/ahorcamiento QTE
var _qte_breaks: int = 0
var _door_unlocked: bool = false
var _choke_hp: int = 3
var _choke_step: int = 0
var _choke_last_key: String = ""
var _choke_squeeze_t: float = 0.0
var _parry_cooldown: float = 3.8
var _parry_windup_timer: float = 0.0
var _lunge_timer: float = 0.0
var _lunge_dir: Vector3 = Vector3.ZERO
var _camera_shake: float = 0.0

var _choke_arms_rig: Node3D
var _choke_arm_left: Node3D
var _choke_arm_right: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	Engine.time_scale = 1.0
	GameState.current_act = 3
	GameState.room_loop_count = 1
	GameState.trip_intensity = 0.24 if GameState.permanent_glitch_loop else 0.14

	player.set_static_mode(false)
	player.jump_enabled = true
	player.jump_velocity = 6.6
	player.head_bob_enabled = true
	player.move_speed = 6.6
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	# Desactiva la malla cóncava enredosa del GLB y usa las cajas limpias saltables de FurnitureColliders.
	_disable_collisions_recursive(cuarto_oscuro_props)

	demon_nametag.display_name = "ESSELYN"
	demon_nametag.set_tag_color(Color("#ff3b4a"))
	_build_choke_arms_rig()

	door_area.body_entered.connect(_on_door_entered)
	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	hud.ring_qte_resolved.connect(_on_ring_qte_resolved)
	if GameState.body != null:
		GameState.body.collapsed.connect(_on_body_collapsed)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_voice()
		sm.start_horror_drone(0.48)
		sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -1.5)

	hud.set_hands_mode("walk")
	hud.set_objective(
		"ACTO 3 (VIAJE ASTRAL): ¡Es ESSELYN! Contraataca [Q] o rompe su agarre para abrir la puerta.",
		"WASD: Mover | [Espacio]: Saltar camilla | [Q]/Clic Der: Contraataque | Esc: Ratón"
	)
	hud.set_subtitle("Patrick", "\"¿Dónde estoy...? ¡Angela... ESSELYN! ¡La puerta está sellada! [Espacio] para saltar la camilla.\"", true)
	_start_looping_animation(semi_demon)
	_sync_door_seal_visual()
	await hud.fade_from_black(0.65)


func _build_choke_arms_rig() -> void:
	# Brazos demoníacos montados en cámara para la animación en primera persona de ahorcamiento.
	_choke_arms_rig = Node3D.new()
	_choke_arms_rig.name = "ChokeArmsRig"
	_choke_arms_rig.visible = false
	player.camera.add_child(_choke_arms_rig)

	var arm_mat := StandardMaterial3D.new()
	arm_mat.albedo_color = Color(0.24, 0.08, 0.1, 1.0)
	arm_mat.roughness = 0.55
	arm_mat.emission_enabled = true
	arm_mat.emission = Color(0.22, 0.01, 0.03, 1.0)
	arm_mat.emission_energy_multiplier = 0.45

	var claw_mat := StandardMaterial3D.new()
	claw_mat.albedo_color = Color(0.06, 0.01, 0.02, 1.0)
	claw_mat.emission_enabled = true
	claw_mat.emission = Color(0.7, 0.05, 0.1, 1.0)
	claw_mat.emission_energy_multiplier = 0.5

	_choke_arm_left = _create_choke_arm_side(-1.0, arm_mat, claw_mat)
	_choke_arm_right = _create_choke_arm_side(1.0, arm_mat, claw_mat)
	_choke_arms_rig.add_child(_choke_arm_left)
	_choke_arms_rig.add_child(_choke_arm_right)


func _create_choke_arm_side(side: float, arm_mat: StandardMaterial3D, claw_mat: StandardMaterial3D) -> Node3D:
	var root_arm := Node3D.new()
	root_arm.position = Vector3(side * 0.42, -0.26, -0.52)

	var forearm := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.11, 0.11, 0.62)
	arm_mesh.material = arm_mat
	forearm.mesh = arm_mesh
	forearm.position = Vector3(0.0, 0.0, -0.25)
	root_arm.add_child(forearm)

	var palm := MeshInstance3D.new()
	var palm_mesh := BoxMesh.new()
	palm_mesh.size = Vector3(0.15, 0.14, 0.16)
	palm_mesh.material = arm_mat
	palm.mesh = palm_mesh
	palm.position = Vector3(-side * 0.05, 0.03, 0.06)
	root_arm.add_child(palm)

	for f_idx: int in 4:
		var finger := MeshInstance3D.new()
		var f_mesh := BoxMesh.new()
		f_mesh.size = Vector3(0.03, 0.028, 0.14)
		f_mesh.material = claw_mat
		finger.mesh = f_mesh
		finger.position = Vector3(-side * 0.1, 0.08 - float(f_idx) * 0.035, 0.12)
		finger.rotation.y = side * 0.55
		root_arm.add_child(finger)

	return root_arm


func _process(delta: float) -> void:
	_elapsed += delta
	if _shove_cooldown > 0.0:
		_shove_cooldown = maxf(0.0, _shove_cooldown - delta)
	if _grab_immunity_timer > 0.0:
		_grab_immunity_timer = maxf(0.0, _grab_immunity_timer - delta)

	if demon_halo != null and semi_demon.visible:
		demon_halo.rotate_y(delta * 2.2)

	if _camera_shake > 0.0:
		_camera_shake = maxf(0.0, _camera_shake - delta * 3.5)
		player.camera.h_offset = _rng.randf_range(-0.07, 0.07) * _camera_shake
		player.camera.v_offset = _rng.randf_range(-0.05, 0.05) * _camera_shake
	elif not is_zero_approx(player.camera.h_offset) or not is_zero_approx(player.camera.v_offset):
		player.camera.h_offset = 0.0
		player.camera.v_offset = 0.0

	if _stage == RoomStage.CHOKE_QTE:
		_update_choke_animation(delta)
		return


func _physics_process(delta: float) -> void:
	if _stage != RoomStage.SEMI_DEMON_ESCAPE or not semi_demon.visible or _transitioning:
		return

	var walk_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 6.6, 0.0, 1.0)
	var arm_tremor: float = 0.2 + (GameState.body.get_arm_tremor() * 0.55 if GameState.body != null else 0.0)
	hud.set_hands_motion(walk_norm, 0.0, arm_tremor)

	if not semi_demon.is_on_floor():
		semi_demon.velocity.y -= 18.0 * delta
	elif semi_demon.velocity.y < 0.0:
		semi_demon.velocity.y = 0.0

	if _demon_stun_timer > 0.0:
		_demon_stun_timer = maxf(0.0, _demon_stun_timer - delta)
		semi_demon.velocity.x = lerpf(semi_demon.velocity.x, 0.0, clampf(delta * 5.0, 0.0, 1.0))
		semi_demon.velocity.z = lerpf(semi_demon.velocity.z, 0.0, clampf(delta * 5.0, 0.0, 1.0))
		semi_demon.move_and_slide()
		semi_demon.rotation.z = sin(_elapsed * 28.0) * 0.14
		return

	var p_pos: Vector3 = player.global_position
	var target_xz := Vector3(p_pos.x, semi_demon.global_position.y, p_pos.z)
	var to_player: Vector3 = target_xz - semi_demon.global_position
	var dist: float = to_player.length()
	if dist > 0.05:
		semi_demon.look_at(target_xz, Vector3.UP)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		var proximity: float = clampf(1.0 - (dist - 1.0) / 7.5, 0.0, 1.0)
		sm.set_demon_voice_proximity(proximity)

	if _chase_delay_left > 0.0:
		_chase_delay_left -= delta
		semi_demon.rotation.z = sin(_elapsed * 18.0) * 0.06
		return

	# Fase de telegrafiado de zarpazo (ventana de Contraataque Perfecto estilo Silver Palace).
	if _parry_windup_timer > 0.0:
		_parry_windup_timer -= delta
		semi_demon.velocity.x = lerpf(semi_demon.velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		semi_demon.velocity.z = lerpf(semi_demon.velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		semi_demon.move_and_slide()
		semi_demon.rotation.z = sin(_elapsed * 42.0) * 0.12
		room_light.light_color = Color(1.0, 0.25, 0.25)
		room_light.light_energy = 1.9
		if _parry_windup_timer <= 0.0:
			hud.hide_action_prompt()
			room_light.light_color = Color(1.0, 0.65, 0.52)
			room_light.light_energy = 1.35
			_lunge_timer = 0.42
			_lunge_dir = to_player.normalized() if dist > 0.01 else Vector3.FORWARD
		return

	if _lunge_timer > 0.0:
		_lunge_timer -= delta
		semi_demon.velocity.x = _lunge_dir.x * DEMON_LUNGE_SPEED
		semi_demon.velocity.z = _lunge_dir.z * DEMON_LUNGE_SPEED
		semi_demon.move_and_slide()
		if dist <= DEMON_GRAB_DISTANCE + 0.25 and _grab_immunity_timer <= 0.0 and not player.is_dashing_invuln():
			_lunge_timer = 0.0
			_start_choke_qte()
		return

	# Al alcanzar a Patrick -> dispara la animación de agarre/ahorcamiento + Ring-Timing QTE (NO muerte instantánea injusta).
	if dist <= DEMON_GRAB_DISTANCE and _grab_immunity_timer <= 0.0 and not player.is_dashing_invuln():
		_start_choke_qte()
		return

	# Telegrafiar ataque especial cuando está a distancia media.
	_parry_cooldown -= delta
	if _parry_cooldown <= 0.0 and dist > 2.0 and dist < 6.8:
		_begin_parry_telegraph()
		return

	# Persecución física con rodeo de obstáculos (camilla).
	var dir: Vector3 = to_player / maxf(dist, 0.001)
	if semi_demon.is_on_wall():
		var side_vec := Vector3(-dir.z, 0.0, dir.x)
		dir = (dir + side_vec * 1.15).normalized()
	semi_demon.velocity.x = lerpf(semi_demon.velocity.x, dir.x * DEMON_CHASE_SPEED, clampf(delta * 6.5, 0.0, 1.0))
	semi_demon.velocity.z = lerpf(semi_demon.velocity.z, dir.z * DEMON_CHASE_SPEED, clampf(delta * 6.5, 0.0, 1.0))
	semi_demon.move_and_slide()
	semi_demon.rotation.z = sin(_elapsed * 14.0) * 0.06


func _begin_parry_telegraph() -> void:
	_parry_windup_timer = 0.78
	_parry_cooldown = _rng.randf_range(4.2, 5.8)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(820.0, 440.0)
	hud.show_action_prompt("[Q / CLIC DER.] ¡CONTRAATAQUE PERFECTO!", true)
	hud.spawn_glitch_text("¡CONTRAATACA [Q]!", Color("#ffd84d"))


func _execute_perfect_parry() -> void:
	_parry_windup_timer = 0.0
	_lunge_timer = 0.0
	_shove_cooldown = 1.0
	_demon_stun_timer = 2.6
	_camera_shake = 0.5
	room_light.light_color = Color(1.0, 0.65, 0.52)
	room_light.light_energy = 1.35
	hud.hide_action_prompt()

	var away: Vector3 = semi_demon.global_position - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD
	semi_demon.velocity = away * 8.6 + Vector3(0.0, 1.8, 0.0)
	_spawn_impact_sparks(semi_demon.global_position + Vector3(0.0, 1.25, 0.0), Color("#00ff47"))

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
		sm.play_beep(680.0, 1080.0)

	hud.trigger_punch(true)
	hud.spawn_glitch_text("¡CONTRAATAQUE PERFECTO!", Color("#00ff47"))
	_register_qte_break(1)

	# Hit-stop cinematográfico breve (en tiempo real para que no se congele).
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = 0.28
		await get_tree().create_timer(0.18, true, false, true).timeout
		Engine.time_scale = 1.0


func _start_choke_qte() -> void:
	if _stage != RoomStage.SEMI_DEMON_ESCAPE or _transitioning:
		return
	_stage = RoomStage.CHOKE_QTE
	_choke_step = 1
	_choke_squeeze_t = 0.0
	_parry_windup_timer = 0.0
	_lunge_timer = 0.0

	# Congela movimiento y encara a ESSELYN frente a la cara de Patrick.
	player.velocity = Vector3.ZERO
	player.set_static_mode(true, false)
	hud.hide_action_prompt()
	hud.set_hands_mode("none")

	var forward_xz := Vector3(-player.global_transform.basis.z.x, 0.0, -player.global_transform.basis.z.z).normalized()
	if forward_xz.length_squared() < 0.001:
		forward_xz = Vector3(0.0, 0.0, -1.0)
	semi_demon.global_position = Vector3(
		clampf(player.global_position.x + forward_xz.x * 1.05, -4.6, 4.6),
		0.0,
		clampf(player.global_position.z + forward_xz.z * 1.05, -4.6, 4.6)
	)
	semi_demon.look_at(Vector3(player.global_position.x, semi_demon.global_position.y, player.global_position.z), Vector3.UP)
	player.camera.look_at(semi_demon.global_position + Vector3(0.0, 1.52, 0.0), Vector3.UP)

	_choke_arms_rig.visible = true
	GameState.trip_intensity = 0.68
	hud.flash_damage(Color(1.0, 0.05, 0.1, 0.35))

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
		sm.play_demon_burst(DEMON_VOICE_STREAM, 1.4)

	hud.set_subtitle("ESSELYN", "\"¡NO VAS A DESPERTAR, PATRICK! ¡QUÉDATE EN EL ABISMO!\"", true)
	_launch_choke_ring_step(1)


func _launch_choke_ring_step(step_num: int) -> void:
	_choke_step = step_num
	var next_key: String = _pick_qte_key()
	var prompt: String = "¡ESSELYN TE AHORCA! PULSA [%s] EN LA ZONA VERDE" % next_key if step_num == 1 else "¡EMPUJA A ESSELYN! PULSA [%s] EN LA ZONA VERDE" % next_key
	var duration: float = 1.45 if step_num == 1 else 1.28
	hud.start_ring_qte(next_key, prompt, duration)


func _pick_qte_key() -> String:
	var candidates: Array[String] = []
	for k: String in QTE_KEY_POOL:
		if k != _choke_last_key:
			candidates.append(k)
	var chosen: String = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_choke_last_key = chosen
	return chosen


func _update_choke_animation(delta: float) -> void:
	_choke_squeeze_t += delta
	var pulse: float = 0.5 + 0.5 * sin(_choke_squeeze_t * 11.0)
	var squeeze: float = clampf(_choke_squeeze_t * 1.4, 0.0, 1.0)
	var spread_x: float = lerpf(0.40, 0.17, squeeze) - pulse * 0.025
	var arm_y: float = lerpf(-0.34, -0.14, squeeze) + pulse * 0.015
	_choke_arm_left.position = Vector3(-spread_x, arm_y, -0.46)
	_choke_arm_right.position = Vector3(spread_x, arm_y, -0.46)
	_choke_arm_left.rotation.z = lerpf(0.25, -0.12, squeeze)
	_choke_arm_right.rotation.z = lerpf(-0.25, 0.12, squeeze)

	player.camera.fov = lerpf(player.camera.fov, 54.0, clampf(delta * 6.0, 0.0, 1.0))
	_camera_shake = maxf(_camera_shake, 0.25 + pulse * 0.22)


func _on_ring_qte_resolved(success: bool, perfect: bool) -> void:
	if _stage != RoomStage.CHOKE_QTE:
		return

	var sm: Node = get_node_or_null("/root/SoundManager")
	if success:
		if sm != null:
			sm.play_beep(720.0, 1140.0)
		_camera_shake = 0.45
		if _choke_step == 1:
			# Paso 1 superado: Patrick aparta un brazo y pasa al remate de empuje.
			_choke_arm_left.position.x = -0.58
			hud.set_subtitle("Patrick", "\"¡Suéltame el cuello! ¡Un empujón más!\"", false)
			await get_tree().create_timer(0.28).timeout
			if not is_inside_tree() or _stage != RoomStage.CHOKE_QTE:
				return
			_launch_choke_ring_step(2)
			return

		# Paso 2 superado: ¡Se libera y estampa a ESSELYN hacia atrás!
		_end_choke_and_resume(true, perfect)
	else:
		# Falló el timing: recibe daño real por ahogo y si llega a 0 HP muere.
		if sm != null:
			sm.play_hurt()
		hud.flash_damage(Color(1.0, 0.04, 0.08, 0.6))
		_choke_hp -= 1
		if GameState.body != null:
			GameState.body.apply_trauma(BodySystem.Limb.TORSO, 24.0, 2.2, 0.0, 24.0)
		if _choke_hp <= 0:
			_choke_arms_rig.visible = false
			player.camera.fov = 68.0
			_stage = RoomStage.SEMI_DEMON_ESCAPE
			_trigger_caught_game_over()
			return
		_end_choke_and_resume(false, false)


func _end_choke_and_resume(escaped_cleanly: bool, perfect: bool) -> void:
	_choke_arms_rig.visible = false
	_stage = RoomStage.SEMI_DEMON_ESCAPE
	_grab_immunity_timer = 2.4
	GameState.trip_intensity = 0.24 if GameState.permanent_glitch_loop else 0.16

	player.camera.fov = 68.0
	player.camera.rotation = Vector3.ZERO
	player.set_static_mode(false)
	player.jump_enabled = true
	player.set_mouse_captured(true)
	hud.set_hands_mode("walk")

	var away: Vector3 = semi_demon.global_position - player.global_position
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD

	if escaped_cleanly:
		_demon_stun_timer = 3.2
		semi_demon.velocity = away * 9.5 + Vector3(0.0, 2.0, 0.0)
		_spawn_impact_sparks(semi_demon.global_position + Vector3(0.0, 1.3, 0.0), Color("#00ff47"))
		hud.trigger_punch(true)
		_register_qte_break(2 if perfect else 1)
		if not _door_unlocked:
			hud.set_subtitle("Patrick", "\"¡Te aparté! ¡Un contraataque más para romper el sello de la puerta!\"", false)
	else:
		_demon_stun_timer = 1.2
		semi_demon.velocity = away * 4.2
		hud.set_subtitle("Patrick", "\"¡Cof, cof...! Casi me ahorca... ¡[F] para curar y [Espacio] para saltar la camilla!\"", true)


func _register_qte_break(points: int) -> void:
	_qte_breaks += points
	if not _door_unlocked and _qte_breaks >= REQUIRED_QTE_BREAKS:
		_door_unlocked = true
		_sync_door_seal_visual()
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_heal()
		hud.show_body_toast("¡SELLO ROTO! Corre hacia la puerta", Color("#00ff47"))
		hud.set_subtitle("Patrick", "\"¡El sello de la puerta se rompió! ¡Salta la camilla y sal de aquí!\"", false)
	elif not _door_unlocked:
		hud.show_body_toast("Sello de puerta: %d/%d contraataques" % [_qte_breaks, REQUIRED_QTE_BREAKS], Color("#ffd84d"))


func _sync_door_seal_visual() -> void:
	if door_seal != null:
		door_seal.visible = not _door_unlocked
	if door_knob != null and door_knob.material is StandardMaterial3D:
		var mat := (door_knob.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.emission = Color(0.0, 1.0, 0.35) if _door_unlocked else Color(0.75, 0.62, 0.25)
		mat.emission_energy_multiplier = 2.0 if _door_unlocked else 0.8
		door_knob.material = mat


func _spawn_impact_sparks(world_pos: Vector3, tint: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 18
	p.lifetime = 0.5
	p.explosiveness = 0.95
	p.spread = 65.0
	p.initial_velocity_min = 2.4
	p.initial_velocity_max = 5.4
	p.gravity = Vector3(0.0, -9.0, 0.0)
	var m := BoxMesh.new()
	m.size = Vector3(0.055, 0.055, 0.055)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.4
	m.material = mat
	p.mesh = m
	effects_container.add_child(p)
	p.global_position = world_pos
	p.finished.connect(p.queue_free)
	p.emitting = true


func _unhandled_input(event: InputEvent) -> void:
	if _stage == RoomStage.CHOKE_QTE:
		return

	if event.is_action_pressed("interact"):
		_on_contextual_action()
	elif _stage == RoomStage.SEMI_DEMON_ESCAPE and not _transitioning:
		if event.is_action_pressed("shove_dash"):
			_handle_counter_or_dash()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_handle_counter_or_dash()


func _handle_counter_or_dash() -> void:
	if _parry_windup_timer > 0.0:
		_execute_perfect_parry()
		return
	_shove_or_dash()


func _on_contextual_action() -> void:
	if _stage == RoomStage.GAME_OVER:
		_retry_act3()
	elif _stage == RoomStage.SEMI_DEMON_ESCAPE and _parry_windup_timer > 0.0:
		_execute_perfect_parry()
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
	if not _door_unlocked:
		hud.show_body_toast("Puerta sellada — contraataca [Q] o rompe el agarre (%d/%d)" % [_qte_breaks, REQUIRED_QTE_BREAKS], Color("#ff4d5a"))
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_beep(220.0, 160.0)
		return
	_enter_empty_room()


func _trigger_caught_game_over() -> void:
	if _stage == RoomStage.GAME_OVER or _transitioning:
		return
	_stage = RoomStage.GAME_OVER
	_transitioning = true
	Engine.time_scale = 1.0
	hud.cancel_ring_qte()
	if _choke_arms_rig != null:
		_choke_arms_rig.visible = false

	player.set_static_mode(true, false)
	hud.set_hands_mode("none")
	GameState.trip_intensity = 0.95
	hud.spawn_glitch_text("TE ATRAPÓ", Color("#ff4d5a"))
	hud.spawn_glitch_text("ESSELYN", Color("#ff4d5a"))

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
		sm.play_demon_burst(DEMON_VOICE_STREAM, 3.0)

	hud.set_subtitle("ESSELYN", "\"NO ESCAPASTE...\"", true)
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
		"FIN DEL JUEGO — ESSELYN TE CONSUMIÓ",
		"[E] / [Espacio]: Reintentar | MENÚ: Salir"
	)
	hud.set_subtitle("SISTEMA", "Fin del juego. ESSELYN te venció en el viaje astral.", true)
	hud.show_action_prompt("[E] REINTENTAR ACTO 3", true)


func _enter_empty_room() -> void:
	_transitioning = true
	Engine.time_scale = 1.0
	hud.cancel_ring_qte()
	if _choke_arms_rig != null:
		_choke_arms_rig.visible = false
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
	var anims: PackedStringArray = ap.get_animation_list()
	if anims.is_empty():
		return
	var anim_name: String = str(anims[0])
	var anim := ap.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(anim_name)


func _disable_collisions_recursive(node: Node) -> void:
	if node is CSGShape3D:
		(node as CSGShape3D).use_collision = false
	elif node is CollisionShape3D:
		(node as CollisionShape3D).set_deferred("disabled", true)
	elif node is CollisionPolygon3D:
		(node as CollisionPolygon3D).set_deferred("disabled", true)
	for child: Node in node.get_children():
		_disable_collisions_recursive(child)


func _retry_act3() -> void:
	if _transitioning:
		return
	_transitioning = true
	Engine.time_scale = 1.0
	if GameState.body != null:
		GameState.body.recover_for_retry()
	GameState.go_to_scene(GameState.ACT3_ROOM_SCENE, 3)


func _shove_or_dash() -> void:
	if _shove_cooldown > 0.0:
		return
	var p_pos: Vector3 = player.global_position
	var d_pos: Vector3 = semi_demon.global_position
	var dist: float = Vector2(p_pos.x - d_pos.x, p_pos.z - d_pos.z).length()
	if dist <= 2.9:
		if GameState.body != null and not GameState.body.spend_stamina(20.0):
			hud.show_body_toast("Sin estamina para empujar", Color("#ff4d5a"))
			return
		_shove_cooldown = 1.5
		_demon_stun_timer = 1.65
		var push_dir := Vector3(d_pos.x - p_pos.x, 0.0, d_pos.z - p_pos.z)
		if push_dir.length_squared() > 0.001:
			semi_demon.velocity = push_dir.normalized() * 7.2 + Vector3(0.0, 1.4, 0.0)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_hurt()
		hud.trigger_punch(true)
		hud.show_body_toast("¡EMPUJÓN! ESSELYN aturdida", Color("#00ff47"))
	elif player.perform_dash():
		_shove_cooldown = 0.85
		var sm2: Node = get_node_or_null("/root/SoundManager")
		if sm2 != null:
			sm2.play_step()
		hud.show_body_toast("Esquive rápido", Color("#7de2ff"))
	else:
		hud.show_body_toast("Sin estamina", Color("#ff4d5a"))


func _on_body_collapsed(_cause: String) -> void:
	_trigger_caught_game_over()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if GameState.body != null and GameState.body.collapsed.is_connected(_on_body_collapsed):
		GameState.body.collapsed.disconnect(_on_body_collapsed)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()


func _return_to_menu() -> void:
	Engine.time_scale = 1.0
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
