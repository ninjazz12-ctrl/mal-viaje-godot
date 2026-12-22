extends Node3D
## Zonas oníricas estilo Yume Nikki tras Backrooms: Cuarto de Ojos (Nexo), Muelle Negro (Oeste) y Pasillo de TVs (Este).

const EYEBALL_SCENE: PackedScene = preload("res://assets/3d/EYES/eyeball.glb")
const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const WOLF_CHASE_SPEED: float = 4.65
const WOLF_HIT_DISTANCE: float = 1.45
const MAX_MULTIPLIED_EYES: int = 72

# [posición, escala, amplitud_flotación, velocidad_seguimiento]
const EYE_PLACEMENTS: Array[Array] = [
	[Vector3(0.0, 4.1, -1.5), 4.6, 0.22, 2.4],
	[Vector3(-6.2, 2.2, 9.5), 1.8, 0.16, 4.2],
	[Vector3(6.2, 2.2, 9.5), 1.8, 0.16, 4.2],
	[Vector3(-7.0, 2.6, 3.0), 2.2, 0.2, 3.8],
	[Vector3(7.0, 2.6, 3.0), 2.2, 0.2, 3.8],
	[Vector3(-7.2, 2.8, -4.5), 2.4, 0.18, 3.6],
	[Vector3(7.2, 2.8, -4.5), 2.4, 0.18, 3.6],
	[Vector3(-6.0, 2.3, -11.5), 1.9, 0.15, 4.4],
	[Vector3(6.0, 2.3, -11.5), 1.9, 0.15, 4.4],
	[Vector3(-12.8, 4.4, -12.0), 3.4, 0.25, 2.8],
	[Vector3(12.8, 4.4, -12.0), 3.4, 0.25, 2.8],
	[Vector3(-12.8, 4.2, 11.5), 3.2, 0.24, 3.0],
	[Vector3(12.8, 4.2, 11.5), 3.2, 0.24, 3.0],
	[Vector3(-18.2, 5.4, -8.5), 2.7, 0.06, 5.0],
	[Vector3(-18.2, 5.4, 6.5), 2.7, 0.06, 5.0],
	[Vector3(18.2, 5.4, -8.5), 2.7, 0.06, 5.0],
	[Vector3(18.2, 5.4, 6.5), 2.7, 0.06, 5.0],
	[Vector3(-8.5, 5.6, -18.2), 2.9, 0.06, 4.8],
	[Vector3(8.5, 5.6, -18.2), 2.9, 0.06, 4.8],
	[Vector3(-8.5, 5.2, 18.2), 2.8, 0.06, 4.8],
	[Vector3(8.5, 5.2, 18.2), 2.8, 0.06, 4.8],
	[Vector3(-11.0, 0.95, 2.0), 1.35, 0.05, 6.2],
	[Vector3(11.0, 0.95, -5.0), 1.35, 0.05, 6.2],
	[Vector3(-3.8, 1.0, -14.8), 1.45, 0.05, 5.8],
	[Vector3(3.8, 1.0, -14.8), 1.45, 0.05, 5.8]
]

const SEA_EYE_PLACEMENTS: Array[Array] = [
	[Vector3(-125.0, 0.65, -6.0), 1.3, 0.12, 3.5],
	[Vector3(-115.0, 0.85, -10.0), 1.5, 0.14, 3.2],
	[Vector3(-125.5, 1.05, -18.0), 1.8, 0.16, 2.8],
	[Vector3(-114.5, 1.2, -23.0), 2.0, 0.18, 2.6]
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var eyes_container: Node3D = $EyesContainer
@onready var north_door_area: Area3D = $Doors/NorthDoor/NorthDoorArea
@onready var west_door_area: Area3D = $Doors/WestDoor/WestDoorArea
@onready var east_door_area: Area3D = $Doors/EastDoor/EastDoorArea
@onready var seal_green: CSGSphere3D = $Doors/NorthDoor/SealGreen
@onready var seal_violet: CSGSphere3D = $Doors/NorthDoor/SealViolet
@onready var pier_return_area: Area3D = $ZonePier/PierReturnDoor/PierReturnArea
@onready var green_relic_area: Area3D = $ZonePier/GreenRelicArea
@onready var relic_green_mesh: CSGSphere3D = $ZonePier/RelicGreen
@onready var hall_return_area: Area3D = $ZoneTVHall/HallReturnDoor/HallReturnArea
@onready var violet_relic_area: Area3D = $ZoneTVHall/VioletRelicArea
@onready var relic_violet_mesh: CSGSphere3D = $ZoneTVHall/RelicViolet
@onready var tv_screens: Node3D = $ZoneTVHall/TVs
@onready var wolf_demon: Node3D = $ZoneTVHall/CryWolfDemon

var _eyes: Array[Dictionary] = []
var _sea_eyes: Array[Dictionary] = []
var _hall_eyes: Array[Dictionary] = []
var _elapsed: float = 0.0
var _current_zone: String = "nexus"
var _near_tag: String = ""
var _got_green_seal: bool = false
var _got_violet_seal: bool = false
var _triggered_center_whisper: bool = false
var _wolf_aggro: bool = false
var _wolf_attack_cooldown: float = 0.0
var _wolf_stun_timer: float = 0.0
var _shove_cooldown: float = 0.0
var _eyes_chasing: bool = false
var _eye_multiply_timer: float = 1.1
var _transitioning: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 4
	GameState.trip_intensity = 0.16

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 6.2
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	_connect_trigger(north_door_area, "north")
	_connect_trigger(west_door_area, "west")
	_connect_trigger(east_door_area, "east")
	_connect_trigger(pier_return_area, "pier_back")
	_connect_trigger(green_relic_area, "green_relic")
	_connect_trigger(hall_return_area, "tv_back")
	_connect_trigger(violet_relic_area, "violet_relic")

	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	if GameState.body != null:
		GameState.body.collapsed.connect(_on_body_collapsed)

	_spawn_eye_list(EYE_PLACEMENTS, _eyes)
	_spawn_eye_list(SEA_EYE_PLACEMENTS, _sea_eyes)
	_start_creature_animations()
	_apply_zone_atmosphere("nexus")
	_sync_north_seals()

	hud.set_boss_hud(false)
	hud.set_hands_mode("walk")
	hud.set_subtitle("Patrick", "\"¿Dónde caí...? Puros ojos... y tres puertas en la oscuridad.\"")
	await hud.fade_from_black(0.75)


func _connect_trigger(area: Area3D, tag: String) -> void:
	area.body_entered.connect(func(b: Node3D) -> void: _on_trigger_zone(b, tag, true))
	area.body_exited.connect(func(b: Node3D) -> void: _on_trigger_zone(b, tag, false))


func _process(delta: float) -> void:
	_elapsed += delta
	if _shove_cooldown > 0.0:
		_shove_cooldown -= delta
	if _transitioning:
		return

	var target: Vector3 = player.global_position + Vector3(0.0, 1.5, 0.0)
	if _eyes_chasing:
		_update_eye_multiplication(delta)

	if _current_zone == "nexus":
		_update_eye_list(_eyes, target, delta, _eyes_chasing)
		if not _triggered_center_whisper:
			var dist_center: float = Vector2(player.global_position.x, player.global_position.z + 1.5).length()
			if dist_center < 6.0:
				_triggered_center_whisper = true
				hud.spawn_glitch_text("TE MIRAN", Color("#00ff47"))
				hud.set_subtitle("ESSEL", "\"2, 2, 2... TODOS SON TESTIGOS.\"", true)
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.play_demon_burst(DEMON_VOICE_STREAM, -6.0)
	elif _current_zone == "west":
		_update_eye_list(_sea_eyes, target, delta, _eyes_chasing)
		if relic_green_mesh.visible:
			relic_green_mesh.position.y = 1.15 + sin(_elapsed * 2.4) * 0.14
	elif _current_zone == "east":
		if _eyes_chasing:
			_update_eye_list(_hall_eyes, target, delta, true)
		if relic_violet_mesh.visible:
			relic_violet_mesh.position.y = 1.05 + sin(_elapsed * 2.6) * 0.14
		if _wolf_aggro:
			_update_wolf_chase(delta)
		for tv: Node in tv_screens.get_children():
			var scr := tv.get_node_or_null("Scr") as CSGBox3D
			if scr != null:
				scr.visible = _rng.randf() > 0.06


func _physics_process(_delta: float) -> void:
	if not _transitioning:
		var speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 6.2, 0.0, 1.0)
		var tremor: float = 0.06 + (GameState.body.get_arm_tremor() * 0.45 if GameState.body != null else 0.0)
		hud.set_hands_motion(speed_norm, 0.0, tremor)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _near_tag.is_empty():
		_on_contextual_action()
	elif not _transitioning:
		if event.is_action_pressed("shove_dash"):
			_handle_shove_or_dash()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_handle_shove_or_dash()


func _spawn_eye_list(placements: Array[Array], out_list: Array[Dictionary]) -> void:
	for entry: Array in placements:
		var pos: Vector3 = entry[0]
		var s: float = float(entry[1])
		var bob: float = float(entry[2])
		var spd: float = float(entry[3])

		var eye := EYEBALL_SCENE.instantiate() as Node3D
		if eye == null:
			continue
		eyes_container.add_child(eye)
		eye.position = pos
		eye.scale = Vector3(s, s, s)
		eye.look_at(player.global_position + Vector3(0.0, 1.5, 0.0), Vector3.UP)
		out_list.append({
			"node": eye,
			"base_pos": pos,
			"bob": bob,
			"speed": spd,
			"phase": _rng.randf_range(0.0, TAU)
		})


func _update_eye_list(list: Array[Dictionary], target: Vector3, delta: float, chase_player: bool = false) -> void:
	for eye_data: Dictionary in list:
		var node: Node3D = eye_data["node"]
		var base_pos: Vector3 = eye_data["base_pos"]
		var bob_amp: float = float(eye_data["bob"])
		var speed: float = float(eye_data["speed"])
		var phase: float = float(eye_data["phase"])

		if chase_player:
			var chase_spd: float = float(eye_data.get("chase_speed", 1.75))
			var orbit_angle: float = phase + _elapsed * 0.45
			var desired_goal := target + Vector3(cos(orbit_angle) * 1.35, sin(phase * 2.0) * 0.35, sin(orbit_angle) * 1.35)
			var to_goal: Vector3 = desired_goal - base_pos
			var dist_p: float = base_pos.distance_to(target)
			if dist_p > 1.2:
				base_pos += to_goal.normalized() * chase_spd * delta
				base_pos.y = clampf(base_pos.y, 0.75, 6.2)
				eye_data["base_pos"] = base_pos

		var target_scale: float = float(eye_data.get("target_scale", -1.0))
		if target_scale > 0.0 and not is_equal_approx(node.scale.x, target_scale):
			var ns: float = lerpf(node.scale.x, target_scale, clampf(delta * 5.5, 0.0, 1.0))
			node.scale = Vector3(ns, ns, ns)

		node.position.y = base_pos.y + sin(_elapsed * 1.6 + phase) * bob_amp
		node.position.x = base_pos.x
		node.position.z = base_pos.z

		var to_player: Vector3 = target - node.global_position
		if to_player.length_squared() > 0.02:
			var dir: Vector3 = to_player.normalized()
			var up_vec: Vector3 = Vector3.BACK if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
			var desired_basis := Basis.looking_at(dir, up_vec)
			var cur_quat := node.global_transform.basis.orthonormalized().get_rotation_quaternion()
			var dst_quat := desired_basis.get_rotation_quaternion()
			var next_quat := cur_quat.slerp(dst_quat, clampf(delta * speed, 0.0, 1.0))
			var sc: Vector3 = node.scale
			node.global_transform = Transform3D(Basis(next_quat).scaled(sc), node.global_position)


func _on_trigger_zone(body: Node3D, tag: String, entered: bool) -> void:
	if body != player or _transitioning:
		return
	if entered:
		_near_tag = tag
		match tag:
			"north":
				var seals: int = int(_got_green_seal) + int(_got_violet_seal)
				if seals >= 2:
					hud.show_action_prompt("[E] ABRIR LA PUERTA CARMESÍ →", true)
				else:
					hud.show_action_prompt("[E] PUERTA SELLADA (%d/2)" % seals)
			"west":
				hud.show_action_prompt("[E] CRUZAR PUERTA VERDE")
			"east":
				hud.show_action_prompt("[E] CRUZAR PUERTA VIOLETA")
			"pier_back", "tv_back":
				hud.show_action_prompt("[E] VOLVER AL CUARTO DE OJOS")
			"green_relic":
				if not _got_green_seal:
					hud.show_action_prompt("[E] TOCAR SELLO VERDE", true)
			"violet_relic":
				if not _got_violet_seal:
					hud.show_action_prompt("[E] TOCAR TELEVISOR CENTRAL", true)
	elif _near_tag == tag:
		_near_tag = ""
		hud.hide_action_prompt()


func _on_contextual_action() -> void:
	if _transitioning or _near_tag.is_empty():
		return
	match _near_tag:
		"north":
			if _got_green_seal and _got_violet_seal:
				_enter_boss_act()
			else:
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.play_beep(220.0, 170.0)
				hud.set_subtitle("Patrick", "\"Está sellada... faltan los sellos de la puerta verde y la violeta.\"")
		"west":
			_switch_zone("west", Vector3(-120.0, 0.1, 0.4), 0.0)
		"east":
			_switch_zone("east", Vector3(120.0, 0.1, 0.4), 0.0)
		"pier_back":
			_switch_zone("nexus", Vector3(-15.5, 0.1, -1.0), -PI * 0.5)
		"tv_back":
			_switch_zone("nexus", Vector3(15.5, 0.1, -1.0), PI * 0.5)
		"green_relic":
			_collect_zone_relic("west")
		"violet_relic":
			_collect_zone_relic("east")


func _switch_zone(zone_id: String, dest_pos: Vector3, dest_yaw: float) -> void:
	if _transitioning:
		return
	_transitioning = true
	_near_tag = ""
	hud.hide_action_prompt()
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(340.0, 260.0)
	await hud.fade_to_black(0.32)
	if not is_inside_tree():
		return

	_current_zone = zone_id
	player.global_position = dest_pos
	player.rotation.y = dest_yaw
	_apply_zone_atmosphere(zone_id)
	await hud.fade_from_black(0.4)
	_transitioning = false


func _collect_zone_relic(zone_tag: String) -> void:
	if zone_tag == "west" and not _got_green_seal:
		_got_green_seal = true
		relic_green_mesh.visible = false
		green_relic_area.set_deferred("monitoring", false)
		hud.hide_action_prompt()
		if GameState.body != null:
			GameState.body.add_supplies(1, 0, 0)
		hud.spawn_glitch_text("SELLO VERDE", Color("#00ff47"))
		hud.set_subtitle("Patrick", "\"La figura en el muelle no tenía rostro... algo se abrió en el otro cuarto.\"")
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_heal()
		_sync_north_seals()
	elif zone_tag == "east" and not _got_violet_seal:
		_got_violet_seal = true
		_wolf_aggro = true
		_eyes_chasing = true
		_eye_multiply_timer = 0.85
		relic_violet_mesh.visible = false
		violet_relic_area.set_deferred("monitoring", false)
		hud.hide_action_prompt()
		if GameState.body != null:
			GameState.body.add_supplies(0, 0, 1)
		GameState.trip_intensity = 0.48
		hud.spawn_glitch_text("NO CORRAS", Color("#ff2a40"))
		hud.spawn_glitch_text("2, 2, 2 — 3, 3, 3", Color("#c084fc"))
		hud.set_subtitle("ESSEL?", "\"¡ES MÍO! ¡CORRE ENTRE TODOS MIS OJOS!\"", true)
		_play_wolf_anim("walk", true)
		_spawn_hall_eye_wave(4)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_demon_burst(DEMON_VOICE_STREAM, -2.5)
			sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -2.0)
		_sync_north_seals()


func _apply_zone_atmosphere(zone_id: String) -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if world_env.environment == null:
		return
	var env: Environment = world_env.environment
	if zone_id == "west":
		env.background_color = Color(0.008, 0.025, 0.016, 1.0)
		env.fog_light_color = Color(0.012, 0.04, 0.024, 1.0)
		env.fog_density = 0.052
		GameState.trip_intensity = 0.14
		if sm != null:
			sm.start_street_ambient()
		hud.set_subtitle("Patrick", "\"Lluvia negra... un muelle interminable sobre el mar oscuro.\"")
	elif zone_id == "east":
		env.background_color = Color(0.035, 0.012, 0.05, 1.0)
		env.fog_light_color = Color(0.045, 0.015, 0.065, 1.0)
		env.fog_density = 0.046
		GameState.trip_intensity = 0.24
		if sm != null:
			sm.start_horror_drone(0.32)
		hud.set_subtitle("Patrick", "\"Televisores viejos... todos zumban al mismo ritmo.\"")
	else:
		env.background_color = Color(0.02, 0.015, 0.03, 1.0)
		env.fog_light_color = Color(0.03, 0.02, 0.04, 1.0)
		env.fog_density = 0.022
		GameState.trip_intensity = 0.42 if _eyes_chasing else 0.16
		if sm != null:
			sm.start_horror_drone(0.45 if _eyes_chasing else 0.18)
		if _eyes_chasing:
			hud.spawn_glitch_text("LOS OJOS TE PERSIGUEN", Color("#c084fc"))
			hud.set_subtitle("Patrick", "\"¡Los ojos me están persiguiendo y se multiplican! ¡No me alcanzan pero no paran!\"", true)


func _sync_north_seals() -> void:
	var mat_locked := StandardMaterial3D.new()
	mat_locked.albedo_color = Color(0.16, 0.16, 0.18, 1.0)
	var mat_green := StandardMaterial3D.new()
	mat_green.albedo_color = Color(0.0, 1.0, 0.35, 1.0)
	mat_green.emission_enabled = true
	mat_green.emission = Color(0.0, 1.0, 0.35, 1.0)
	mat_green.emission_energy_multiplier = 1.6
	var mat_violet := StandardMaterial3D.new()
	mat_violet.albedo_color = Color(0.65, 0.3, 1.0, 1.0)
	mat_violet.emission_enabled = true
	mat_violet.emission = Color(0.65, 0.3, 1.0, 1.0)
	mat_violet.emission_energy_multiplier = 1.6
	seal_green.material = mat_green if _got_green_seal else mat_locked
	seal_violet.material = mat_violet if _got_violet_seal else mat_locked


func _enter_boss_act() -> void:
	if _transitioning:
		return
	_transitioning = true
	hud.hide_action_prompt()
	player.set_static_mode(true, false)
	hud.set_hands_mode("none")

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_glass_shatter()

	await hud.fade_to_black(0.55)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT5_BOSS_SCENE, 5)


func _update_wolf_chase(delta: float) -> void:
	if wolf_demon == null or not is_instance_valid(wolf_demon):
		return
	if _wolf_attack_cooldown > 0.0:
		_wolf_attack_cooldown -= delta
	if _wolf_stun_timer > 0.0:
		_wolf_stun_timer -= delta
		wolf_demon.rotation.z = sin(_elapsed * 26.0) * 0.12
		return
	wolf_demon.rotation.z = lerpf(wolf_demon.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	var target_xz := Vector3(player.global_position.x, wolf_demon.global_position.y, player.global_position.z)
	var to_p: Vector3 = target_xz - wolf_demon.global_position
	var dist: float = to_p.length()
	if dist > 0.08:
		wolf_demon.look_at(target_xz, Vector3.UP)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.set_demon_voice_proximity(clampf(1.0 - (dist - 1.5) / 14.0, 0.0, 1.0))

	if dist <= WOLF_HIT_DISTANCE:
		if _wolf_attack_cooldown <= 0.0:
			_wolf_attack_cooldown = 1.25
			_trigger_wolf_roar()
			if sm != null:
				sm.play_hurt()
			hud.flash_damage()
			if GameState.body != null and not player.is_dashing_invuln():
				GameState.body.apply_trauma(BodySystem.Limb.TORSO, 24.0, 2.2, 0.0, 20.0)
			if to_p.length_squared() > 0.001:
				player.move_and_collide(to_p.normalized() * 0.55)
		return

	var next_pos: Vector3 = wolf_demon.global_position + to_p.normalized() * (WOLF_CHASE_SPEED * delta)
	next_pos.x = clampf(next_pos.x, 117.6, 122.4)
	next_pos.z = clampf(next_pos.z, -26.8, 3.2)
	wolf_demon.global_position = next_pos


func _spawn_hall_eye_wave(count: int) -> void:
	for _i: int in count:
		if _hall_eyes.size() >= 18:
			break
		var pos := Vector3(
			_rng.randf_range(117.6, 122.4),
			_rng.randf_range(1.1, 3.6),
			clampf(player.global_position.z + _rng.randf_range(-10.0, 8.0), -26.0, 2.5)
		)
		_spawn_extra_eye(_hall_eyes, pos, _rng.randf_range(0.65, 1.35))


func _update_eye_multiplication(delta: float) -> void:
	_eye_multiply_timer -= delta
	if _eye_multiply_timer > 0.0:
		return
	_eye_multiply_timer = 1.05 if _current_zone == "nexus" else 1.5
	if _current_zone == "nexus":
		for _n: int in 2:
			if _eyes.size() >= MAX_MULTIPLIED_EYES:
				return
			var src: Dictionary = _eyes[_rng.randi_range(0, _eyes.size() - 1)]
			var sp: Vector3 = src["base_pos"]
			var new_pos := Vector3(
				clampf(sp.x + _rng.randf_range(-3.5, 3.5), -16.5, 16.5),
				clampf(sp.y + _rng.randf_range(-0.9, 1.2), 0.9, 5.8),
				clampf(sp.z + _rng.randf_range(-3.5, 3.5), -16.5, 16.5)
			)
			_spawn_extra_eye(_eyes, new_pos, _rng.randf_range(0.75, 2.15))
	elif _current_zone == "east":
		_spawn_hall_eye_wave(1)
	elif _current_zone == "west" and _sea_eyes.size() < 20:
		var sp2: Vector3 = Vector3(_rng.randf_range(-126.0, -114.0), _rng.randf_range(0.8, 2.2), _rng.randf_range(-24.0, -4.0))
		_spawn_extra_eye(_sea_eyes, sp2, _rng.randf_range(0.9, 1.7))


func _spawn_extra_eye(out_list: Array[Dictionary], pos: Vector3, target_scale: float) -> void:
	var eye := EYEBALL_SCENE.instantiate() as Node3D
	if eye == null:
		return
	eyes_container.add_child(eye)
	eye.position = pos
	eye.scale = Vector3(0.08, 0.08, 0.08)
	eye.look_at(player.global_position + Vector3(0.0, 1.5, 0.0), Vector3.UP)
	out_list.append({
		"node": eye,
		"base_pos": pos,
		"bob": _rng.randf_range(0.08, 0.22),
		"speed": _rng.randf_range(3.6, 6.2),
		"phase": _rng.randf_range(0.0, TAU),
		"chase_speed": _rng.randf_range(1.45, 2.45),
		"target_scale": target_scale
	})


func _handle_shove_or_dash() -> void:
	if _shove_cooldown > 0.0:
		return
	if _current_zone == "east" and _wolf_aggro and wolf_demon != null:
		var dist: float = wolf_demon.global_position.distance_to(player.global_position)
		if dist <= 3.1:
			if GameState.body == null or GameState.body.spend_stamina(18.0):
				_shove_cooldown = 1.1
				_wolf_stun_timer = 1.05
				var push: Vector3 = wolf_demon.global_position - player.global_position
				push.y = 0.0
				if push.length_squared() > 0.01:
					wolf_demon.global_position += push.normalized() * 1.45
				hud.trigger_punch(true)
				var sm: Node = get_node_or_null("/root/SoundManager")
				if sm != null:
					sm.play_hurt()
				return
	if player.perform_dash():
		_shove_cooldown = 0.7


func _play_wolf_anim(anim_name: String, force_loop: bool) -> void:
	if wolf_demon == null:
		return
	var wolf_ap := wolf_demon.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if wolf_ap != null and wolf_ap.has_animation(anim_name):
		var anim := wolf_ap.get_animation(anim_name)
		if anim != null and force_loop:
			anim.loop_mode = Animation.LOOP_LINEAR
		wolf_ap.play(anim_name)


func _start_creature_animations() -> void:
	var spider_ap := $ZonePier/FacelessFigure.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if spider_ap != null and spider_ap.get_animation_list().size() > 0:
		var anim_name: StringName = spider_ap.get_animation_list()[0]
		var a := spider_ap.get_animation(anim_name)
		if a != null:
			a.loop_mode = Animation.LOOP_LINEAR
		spider_ap.play(anim_name)
	_play_wolf_anim("idle", true)


func _trigger_wolf_roar() -> void:
	_play_wolf_anim("attack", false)
	await get_tree().create_timer(0.85).timeout
	if is_inside_tree():
		_play_wolf_anim("walk" if _wolf_aggro else "idle", true)


func _on_player_stepped() -> void:
	if _transitioning:
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _on_body_collapsed(_cause: String) -> void:
	if GameState.body != null:
		GameState.body.recover_for_retry()
	GameState.go_to_scene(GameState.ACT4_EYES_SCENE, 4)


func _exit_tree() -> void:
	if GameState.body != null and GameState.body.collapsed.is_connected(_on_body_collapsed):
		GameState.body.collapsed.disconnect(_on_body_collapsed)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
