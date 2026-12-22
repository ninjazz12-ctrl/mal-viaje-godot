extends Node3D
## Acto 2: Casa de "Aioria Mujer" (LSD + psicosis + tirar teléfono + pelea física con acercamiento, sangre y caída definitiva).

enum Act2Phase { TALKING, FIRST_DOSE, WAIT_SECOND_DOSE, PSYCHOSIS, THROWING, FIGHT_NPCS, KNOCKDOWN_REALIZATION, DONE }

const REQUIRED_PUNCHES: int = 5
const PUNCH_COOLDOWN_SEC: float = 0.28
const PUNCH_RANGE: float = 2.65
const NPC_GRAVITY: float = 18.0
const NPC_STOP_DISTANCE: float = 1.18

const FIRST_LSD_VOICES: Array[AudioStream] = [
	preload("res://assets/audio/voces/primer_lsd/dos.mp3"),
	preload("res://assets/audio/voces/primer_lsd/tres.mp3"),
	preload("res://assets/audio/voces/primer_lsd/Es comun.mp3"),
	preload("res://assets/audio/voces/primer_lsd/segunda oportunidad.mp3")
]

const SECOND_LSD_VOICE: AudioStream = preload("res://assets/audio/voces/segundo_lsd/segundo_lsd.mp3")

const FIRST_LSD_WHISPERS: PackedStringArray = [
	"2, 2, 2, 2...",
	"3, 3, 3, 3...",
	"ES COMÚN...",
	"SEGUNDA OPORTUNIDAD..."
]

const CORRUPTED_MESSAGES: Array[Dictionary] = [
	{
		"sender": "SYSTEM_AI",
		"text": "TODO ES IA. NADA ES REAL.",
		"urgent": true
	},
	{
		"sender": "2, 2, 2, 2",
		"text": "3, 3, 3, 3, 3, 3, 3 — ES COMÚN",
		"urgent": true
	}
]

const APPROACH_LINES: Array[Dictionary] = [
	{"speaker": "Angela", "text": "\"¡Patrick, cálmate! ¡Déjame abrazarte, somos nosotras!\""},
	{"speaker": "Aioria Mujer", "text": "\"¡No te vamos a hacer daño, ven acá, respira!\""},
	{"speaker": "Angela", "text": "\"¡Por favor para! ¡Estás teniendo un mal viaje!\""},
	{"speaker": "Aioria Mujer", "text": "\"¡Auch! ¡Patrick, nos estás lastimando!\""}
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var ceiling_fan: Node3D = $RoomGeometry/CeilingFan
@onready var tv_screen: MeshInstance3D = $RoomGeometry/TV/TVScreen
@onready var phone_3d: MeshInstance3D = $Phone3D
@onready var table_gatorade: Node3D = $RoomGeometry/TableProps/GatoradeProp
@onready var table_pizzas: Node3D = $RoomGeometry/TableProps/PizzasProp
@onready var table_pizza_3: Node3D = $RoomGeometry/TableProps/PizzasProp/Pizza3
@onready var lsd_tab_1: MeshInstance3D = $RoomGeometry/TableProps/LsdTab1
@onready var lsd_tab_2: MeshInstance3D = $RoomGeometry/TableProps/LsdTab2
@onready var effects_container: Node3D = $EffectsContainer
@onready var angela_visual: CharacterBody3D = $AngelaVisual
@onready var aioria_visual: CharacterBody3D = $AioriaVisual

var _phase: Act2Phase = Act2Phase.TALKING
var _elapsed: float = 0.0
var _trip: float = 0.0
var _phone_vel: Vector3 = Vector3.ZERO
var _phone_flying: bool = false
var _phone_grounded: bool = false
var _second_voice_elapsed: float = 0.0
var _fight_hits: int = 0
var _punch_cooldown: float = 0.0
var _camera_shake: float = 0.0
var _blood_bursts_spawned: int = 0
var _voice_clip_cb: Callable
var _npcs: Array[Dictionary] = []
var _fallen_npc: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 2

	player.set_static_mode(true, true)
	player.head_bob_enabled = false

	table_gatorade.visible = GameState.has_gatorade
	table_pizzas.visible = GameState.pizzas_carried > 0
	table_pizza_3.visible = GameState.pizzas_carried >= 3
	phone_3d.visible = false

	_init_npcs()

	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_horror_drone(0.12)

	hud.set_objective(
		"ACTO 2: Casa de Aioria Mujer — Con Angela y Aioria Mujer.",
		"Ratón: Mirar la sala | [E] / Clic: Interactuar"
	)
	var intro_line: String = "\"¡¿Trajiste las 3 pizzas enteras?! Qué locura. Aquí tenemos los cuadros de LSD.\"" if GameState.pizzas_carried >= 3 else "\"Qué bueno que llegaron. Aquí tenemos los cuadros de LSD.\""
	hud.set_subtitle("Aioria Mujer", intro_line)
	hud.show_action_prompt("[E] TOMAR 1RA DOSIS DE LSD")

	await hud.fade_from_black(0.4)


func _init_npcs() -> void:
	_npcs = [
		_make_npc_state(angela_visual, "Angela", 1.85, -1.0),
		_make_npc_state(aioria_visual, "Aioria Mujer", 1.68, 1.0)
	]


func _make_npc_state(body: CharacterBody3D, npc_name: String, speed: float, flank_sign: float) -> Dictionary:
	var rig: Node3D = body.get_node("BodyRig") as Node3D
	var col: CollisionShape3D = body.get_node("CollisionShape3D") as CollisionShape3D
	var tag: Node3D = body.get_node_or_null("Nametag3D") as Node3D
	var head: CSGBox3D = rig.get_node_or_null("Head") as CSGBox3D
	var head_mat: StandardMaterial3D = null
	if head != null and head.material is StandardMaterial3D:
		head_mat = (head.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		head.material = head_mat
	return {
		"body": body,
		"rig": rig,
		"col": col,
		"tag": tag,
		"head_mat": head_mat,
		"base_head_color": head_mat.albedo_color if head_mat != null else Color(0.96, 0.88, 0.83, 1.0),
		"name": npc_name,
		"speed": speed,
		"flank_sign": flank_sign,
		"hit_stun": 0.0,
		"flash_timer": 0.0,
		"stagger_pitch": 0.0,
		"walk_phase": _rng.randf_range(0.0, TAU),
		"knocked_down": false,
		"fall_angle": 0.0,
		"fall_vel": 0.0,
		"hit_floor": false,
		"wall_thud_cd": 0.0
	}


func _process(delta: float) -> void:
	_elapsed += delta
	if _punch_cooldown > 0.0:
		_punch_cooldown = maxf(0.0, _punch_cooldown - delta)

	var fan_speed: float = 7.5 if (_phase >= Act2Phase.PSYCHOSIS and _phase < Act2Phase.KNOCKDOWN_REALIZATION) else 2.2
	ceiling_fan.rotation.y += delta * fan_speed

	var tv_mat := tv_screen.get_surface_override_material(0) as StandardMaterial3D
	if tv_mat != null:
		var flicker: float = _rng.randf_range(0.35, 0.72)
		tv_mat.emission_energy_multiplier = flicker + (0.6 if (_phase >= Act2Phase.PSYCHOSIS and _phase < Act2Phase.KNOCKDOWN_REALIZATION) else 0.0)

	if _phase >= Act2Phase.PSYCHOSIS and _phase < Act2Phase.KNOCKDOWN_REALIZATION:
		_trip = minf(0.88, _trip + delta * 0.32)
		GameState.trip_intensity = _trip
		player.set_camera_fov(68.0 + sin(_elapsed * 4.0) * 10.0 * _trip)

		_second_voice_elapsed += delta
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			var voice_len: float = maxf(SECOND_LSD_VOICE.get_length(), 1.0)
			var distort_prog: float = clampf(_second_voice_elapsed / voice_len, 0.0, 1.0)
			sm.set_voice_distortion(distort_prog, _elapsed * 14.0)
	elif _phase == Act2Phase.KNOCKDOWN_REALIZATION:
		_trip = lerpf(_trip, 0.14, clampf(delta * 3.5, 0.0, 1.0))
		GameState.trip_intensity = _trip
		player.set_camera_fov(lerpf(player.camera.fov, 68.0, clampf(delta * 5.0, 0.0, 1.0)))

	if _camera_shake > 0.0:
		_camera_shake = maxf(0.0, _camera_shake - delta * 3.4)
		player.camera.h_offset = _rng.randf_range(-0.08, 0.08) * _camera_shake
		player.camera.v_offset = _rng.randf_range(-0.06, 0.06) * _camera_shake
	elif not is_zero_approx(player.camera.h_offset) or not is_zero_approx(player.camera.v_offset):
		player.camera.h_offset = 0.0
		player.camera.v_offset = 0.0

	_update_npc_visuals(delta)


func _physics_process(delta: float) -> void:
	if _phone_flying and not _phone_grounded:
		_step_phone_physics(delta)

	if _phase == Act2Phase.FIGHT_NPCS or _phase == Act2Phase.KNOCKDOWN_REALIZATION:
		_step_npcs_physics(delta)

	if _phase == Act2Phase.FIGHT_NPCS:
		var closest_dist: float = 99.0
		for npc: Dictionary in _npcs:
			if bool(npc["knocked_down"]):
				continue
			var body: CharacterBody3D = npc["body"]
			closest_dist = minf(closest_dist, body.global_position.distance_to(player.global_position))
		var speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 3.8, 0.0, 1.0)
		var proximity_panic: float = clampf((2.4 - closest_dist) / 1.2, 0.0, 1.0)
		hud.set_hands_motion(speed_norm, 0.0, 0.28 + proximity_panic * 0.45)
		if closest_dist <= PUNCH_RANGE:
			hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (%d/%d)" % [_fight_hits, REQUIRED_PUNCHES], true)
		else:
			hud.show_action_prompt("SE ACERCAN... [WASD] / [CLIC] (%d/%d)" % [_fight_hits, REQUIRED_PUNCHES], false)


func _step_phone_physics(delta: float) -> void:
	_phone_vel.y -= 18.0 * delta
	var from_pos: Vector3 = phone_3d.global_position
	var to_pos: Vector3 = from_pos + _phone_vel * delta

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var normal: Vector3 = hit["normal"]
		phone_3d.global_position = (hit["position"] as Vector3) + normal * 0.06
		_phone_vel = _phone_vel.bounce(normal) * 0.42
		if normal.y > 0.7 and absf(_phone_vel.y) < 0.75:
			_phone_vel = Vector3.ZERO
			_phone_grounded = true
			phone_3d.rotation = Vector3(PI * 0.5, phone_3d.rotation.y, 0.0)
	else:
		phone_3d.global_position = to_pos
		phone_3d.rotation.x += delta * 16.0
		phone_3d.rotation.z += delta * 12.0


func _step_npcs_physics(delta: float) -> void:
	var p_pos: Vector3 = player.global_position
	for i: int in _npcs.size():
		var npc: Dictionary = _npcs[i]
		var body: CharacterBody3D = npc["body"]
		var rig: Node3D = npc["rig"]

		if float(npc["wall_thud_cd"]) > 0.0:
			npc["wall_thud_cd"] = maxf(0.0, float(npc["wall_thud_cd"]) - delta)

		if not body.is_on_floor():
			body.velocity.y -= NPC_GRAVITY * delta
		elif body.velocity.y < 0.0:
			body.velocity.y = 0.0

		if bool(npc["knocked_down"]):
			# Cuerpo caído: frena por fricción del suelo, nunca se vuelve a levantar.
			body.velocity.x = lerpf(body.velocity.x, 0.0, clampf(delta * 5.2, 0.0, 1.0))
			body.velocity.z = lerpf(body.velocity.z, 0.0, clampf(delta * 5.2, 0.0, 1.0))
			body.move_and_slide()
			_check_wall_collision_impact(npc, body)

			var fall_angle: float = float(npc["fall_angle"])
			var target_angle: float = -deg_to_rad(88.0)
			if fall_angle > target_angle:
				var fall_vel: float = float(npc["fall_vel"]) - 14.5 * delta
				fall_angle += fall_vel * delta
				if fall_angle <= target_angle:
					fall_angle = target_angle
					if not bool(npc["hit_floor"]):
						npc["hit_floor"] = true
						fall_vel = 0.0
						_camera_shake = maxf(_camera_shake, 0.35)
						var sm: Node = get_node_or_null("/root/SoundManager")
						if sm != null:
							sm.play_step()
				npc["fall_angle"] = fall_angle
				npc["fall_vel"] = fall_vel
			rig.rotation.x = float(npc["fall_angle"])
			var t_down: float = clampf(absf(float(npc["fall_angle"])) / deg_to_rad(88.0), 0.0, 1.0)
			rig.position.y = lerpf(0.0, 0.24, t_down)
			var tag: Node3D = npc["tag"]
			if tag != null:
				tag.position.y = lerpf(1.9, 0.72, t_down)
			continue

		if _phase == Act2Phase.KNOCKDOWN_REALIZATION:
			# La otra chica retrocede levemente en shock y mira a su amiga caída.
			body.velocity.x = lerpf(body.velocity.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			body.velocity.z = lerpf(body.velocity.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
			body.move_and_slide()
			if not _fallen_npc.is_empty():
				var fallen_body: CharacterBody3D = _fallen_npc["body"]
				_turn_body_towards(body, fallen_body.global_position, delta * 5.0)
			continue

		if float(npc["hit_stun"]) > 0.0:
			npc["hit_stun"] = maxf(0.0, float(npc["hit_stun"]) - delta)
			body.velocity.x = lerpf(body.velocity.x, 0.0, clampf(delta * 4.5, 0.0, 1.0))
			body.velocity.z = lerpf(body.velocity.z, 0.0, clampf(delta * 4.5, 0.0, 1.0))
			body.move_and_slide()
			_check_wall_collision_impact(npc, body)
			continue

		# Acercamiento hacia Patrick (intentando abrazarlo / calmarlo) con colisiones y rodeo de la mesa.
		var to_player := Vector3(p_pos.x - body.global_position.x, 0.0, p_pos.z - body.global_position.z)
		var dist: float = to_player.length()
		_turn_body_towards(body, p_pos, delta * 6.5)

		if dist > NPC_STOP_DISTANCE:
			var move_dir: Vector3 = to_player / maxf(dist, 0.001)
			# Si la mesa de centro bloquea la línea directa, rodearla por su lado asignado.
			if body.global_position.z < -0.9 and p_pos.z > -1.2 and absf(body.global_position.x + 0.2) < 1.15:
				move_dir = (move_dir + Vector3(float(npc["flank_sign"]) * 0.95, 0.0, 0.2)).normalized()
			elif body.is_on_wall():
				move_dir = (move_dir + Vector3(float(npc["flank_sign"]) * 0.85, 0.0, 0.0)).normalized()

			# Separación suave entre ambas chicas para que no se monten una sobre otra.
			for j: int in _npcs.size():
				if i == j or bool(_npcs[j]["knocked_down"]):
					continue
				var other_body: CharacterBody3D = _npcs[j]["body"]
				var away := Vector3(body.global_position.x - other_body.global_position.x, 0.0, body.global_position.z - other_body.global_position.z)
				var sep_d: float = away.length()
				if sep_d > 0.01 and sep_d < 1.05:
					move_dir = (move_dir + (away / sep_d) * 0.65).normalized()

			var speed: float = float(npc["speed"])
			body.velocity.x = lerpf(body.velocity.x, move_dir.x * speed, clampf(delta * 7.0, 0.0, 1.0))
			body.velocity.z = lerpf(body.velocity.z, move_dir.z * speed, clampf(delta * 7.0, 0.0, 1.0))
			npc["walk_phase"] = float(npc["walk_phase"]) + delta * 8.0
		else:
			# Cerca de Patrick: intenta quedarse pegada intentando calmarlo/abrazarlo.
			body.velocity.x = lerpf(body.velocity.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			body.velocity.z = lerpf(body.velocity.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			npc["walk_phase"] = float(npc["walk_phase"]) + delta * 3.2

		body.move_and_slide()


func _check_wall_collision_impact(npc: Dictionary, body: CharacterBody3D) -> void:
	if float(npc["wall_thud_cd"]) > 0.0:
		return
	var col_count: int = body.get_slide_collision_count()
	for idx: int in col_count:
		var kcol: KinematicCollision3D = body.get_slide_collision(idx)
		if kcol == null:
			continue
		var n: Vector3 = kcol.get_normal()
		if absf(n.y) < 0.5 and kcol.get_collider() != player:
			npc["wall_thud_cd"] = 0.35
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				sm.play_step()
			break


func _turn_body_towards(body: CharacterBody3D, target_pos: Vector3, weight: float) -> void:
	var dx: float = target_pos.x - body.global_position.x
	var dz: float = target_pos.z - body.global_position.z
	if dx * dx + dz * dz < 0.001:
		return
	# Los modelos del Acto 2 tienen el rostro hacia +Z local.
	var target_yaw: float = atan2(dx, dz)
	body.rotation.y = lerp_angle(body.rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func _update_npc_visuals(delta: float) -> void:
	for npc: Dictionary in _npcs:
		var rig: Node3D = npc["rig"]
		var flash_t: float = float(npc["flash_timer"])
		if flash_t > 0.0:
			flash_t = maxf(0.0, flash_t - delta)
			npc["flash_timer"] = flash_t
			var h_mat: StandardMaterial3D = npc["head_mat"]
			if h_mat != null:
				h_mat.albedo_color = (npc["base_head_color"] as Color).lerp(Color(1.0, 0.22, 0.22, 1.0), clampf(flash_t / 0.16, 0.0, 1.0))

		if bool(npc["knocked_down"]):
			continue

		var stagger: float = float(npc["stagger_pitch"])
		stagger = lerpf(stagger, 0.0, clampf(delta * 9.0, 0.0, 1.0))
		npc["stagger_pitch"] = stagger

		var body: CharacterBody3D = npc["body"]
		var horiz_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
		var walk_amp: float = clampf(horiz_speed / 1.4, 0.0, 1.0)
		var phase: float = float(npc["walk_phase"])
		rig.position.y = absf(sin(phase)) * 0.055 * walk_amp
		rig.rotation.z = sin(phase) * 0.06 * walk_amp
		rig.rotation.x = stagger + (0.08 * walk_amp if _phase == Act2Phase.FIGHT_NPCS else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Act2Phase.FIGHT_NPCS:
		if event.is_action_pressed("interact") or event.is_action_pressed("shove_dash"):
			_try_punch_input()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					player.set_mouse_captured(true)
				_try_punch_input()
		return

	if _phase == Act2Phase.KNOCKDOWN_REALIZATION or _phase == Act2Phase.DONE:
		return

	if event.is_action_pressed("interact"):
		_on_contextual_action()


func _on_contextual_action() -> void:
	match _phase:
		Act2Phase.TALKING:
			_take_first_dose()
		Act2Phase.WAIT_SECOND_DOSE:
			_start_psychosis_phone()
		Act2Phase.PSYCHOSIS:
			_throw_phone_at_wall()
		Act2Phase.FIGHT_NPCS:
			_try_punch_input()


func _try_punch_input() -> void:
	if _punch_cooldown > 0.0:
		return
	_punch_cooldown = PUNCH_COOLDOWN_SEC
	_punch_npc()


func _take_first_dose() -> void:
	_phase = Act2Phase.FIRST_DOSE
	hud.hide_action_prompt()
	lsd_tab_1.visible = false
	hud.show_lsd_dose_popup(1)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(440.0, 660.0)

	_trip = 0.14
	GameState.trip_intensity = _trip
	hud.set_subtitle("Angela", "\"Solo espera unos minutos a que pegue...\"")

	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree() or _phase != Act2Phase.FIRST_DOSE:
		return

	if sm != null:
		_voice_clip_cb = func(idx: int) -> void:
			if not is_inside_tree() or _phase != Act2Phase.FIRST_DOSE:
				return
			if idx >= 0 and idx < FIRST_LSD_WHISPERS.size():
				hud.spawn_glitch_text(FIRST_LSD_WHISPERS[idx], Color("#00ff47"))
				_trip = minf(0.28, _trip + 0.035)
				GameState.trip_intensity = _trip
		sm.voice_clip_started.connect(_voice_clip_cb)
		sm.play_voice_queue(FIRST_LSD_VOICES, 0.25)
		await sm.voice_queue_finished
		if is_instance_valid(sm) and sm.voice_clip_started.is_connected(_voice_clip_cb):
			sm.voice_clip_started.disconnect(_voice_clip_cb)
	else:
		await get_tree().create_timer(2.4).timeout

	if not is_inside_tree() or _phase != Act2Phase.FIRST_DOSE:
		return

	_phase = Act2Phase.WAIT_SECOND_DOSE
	hud.set_subtitle("Patrick", "\"Esto no hace efecto... me voy a tomar otro cuadro.\"")
	hud.show_action_prompt("[E] TOMAR 2DA DOSIS (OBLIGATORIO)", true)


func _start_psychosis_phone() -> void:
	_phase = Act2Phase.PSYCHOSIS
	_second_voice_elapsed = 0.0
	hud.hide_action_prompt()
	lsd_tab_2.visible = false
	hud.show_lsd_dose_popup(2)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_horror_drone(0.58)
		sm.play_phone_ring()
		sm.set_voice_distortion(0.0)
		sm.play_voice(SECOND_LSD_VOICE, 2.0, 1.0)

	hud.set_objective(
		"¡PSICOSIS! Tu teléfono está corrupto — Lánzalo contra la pared.",
		"[E] / Espacio / Clic: ¡Tirar teléfono contra la pared!"
	)
	hud.set_subtitle("Patrick", "\"¿Qué... qué está pasando con mi teléfono?! ¡TODO ES IA!\"", true)

	hud.show_phone(CORRUPTED_MESSAGES, "??:??", "ERR%", true)
	hud.set_phone_corrupted(true)
	hud.spawn_glitch_text("TODO ES IA", Color("#00ff47"))
	hud.show_action_prompt("[E] ¡TIRAR TELÉFONO CONTRA LA PARED!", true)


func _throw_phone_at_wall() -> void:
	if _phone_flying:
		return
	_phase = Act2Phase.THROWING
	_phone_flying = true
	_phone_grounded = false
	hud.hide_action_prompt()
	hud.hide_phone()

	phone_3d.visible = true
	phone_3d.position = Vector3(0.28, 1.35, 0.85)
	_phone_vel = Vector3(-0.35, 2.2, -14.5)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(320.0, 180.0)

	await get_tree().create_timer(0.38).timeout
	if not is_inside_tree():
		return

	if sm != null:
		sm.play_glass_shatter()
	GameState.phone_broken = true
	if GameState.body != null:
		GameState.body.apply_trauma(BodySystem.Limb.RIGHT_ARM, 14.0, 2.2, 0.0, 14.0)
	hud.set_screen_cracks(0.88)
	hud.set_hands_mode("alucinando")
	hud.set_hands_motion(0.0, 0.0, 0.85)
	hud.spawn_glitch_text("TODO ES IA", Color("#ff4d5a"))
	hud.spawn_glitch_text("NADA ES REAL", Color("#00ff47"))
	hud.set_subtitle("Angela", "\"¡Patrick! ¿Por qué rompiste tu teléfono?! ¡Cálmate!\"", true)

	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree() or _phase != Act2Phase.THROWING:
		return

	_start_npc_fight()


func _start_npc_fight() -> void:
	_phase = Act2Phase.FIGHT_NPCS
	_fight_hits = 0
	_punch_cooldown = 0.0

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 3.8
	player.set_mouse_captured(true)

	hud.set_hands_mode("pelea_1")
	hud.set_hands_motion(0.0, 0.0, 0.35)
	hud.set_objective(
		"¡PELEA! Se acercan a abrazarte — apunta y golpea.",
		"WASD: Moverse | Ratón: Apuntar | Clic / [E]: Golpear"
	)
	hud.set_subtitle("Patrick", "\"¡NO SON REALES! ¡ALÉJENSE DE MÍ!\"", true)
	hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (0/%d)" % REQUIRED_PUNCHES, true)


func _find_punch_target() -> Dictionary:
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var forward: Vector3 = (-cam.global_transform.basis.z).normalized()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	# 1) Raycast físico real desde la cámara de Patrick.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * PUNCH_RANGE, 3)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		for npc: Dictionary in _npcs:
			if npc["body"] == col and not bool(npc["knocked_down"]):
				return {
					"npc": npc,
					"point": hit["position"],
					"normal": hit["normal"],
					"dir": forward
				}

	# 2) Cono cuerpo a cuerpo amplio (para impactos cercanos al moverse o mirar ligeramente de lado).
	var best_npc: Dictionary = {}
	var best_score: float = -1.0
	for npc: Dictionary in _npcs:
		if bool(npc["knocked_down"]):
			continue
		var body: CharacterBody3D = npc["body"]
		var chest: Vector3 = body.global_position + Vector3(0.0, 1.12, 0.0)
		var to_npc: Vector3 = chest - origin
		var dist: float = to_npc.length()
		if dist > PUNCH_RANGE or dist < 0.01:
			continue
		var dir_to_npc: Vector3 = to_npc / dist
		var facing: float = forward.dot(dir_to_npc)
		if facing < 0.42:
			continue
		var score: float = facing * 2.0 - (dist / PUNCH_RANGE)
		if score > best_score:
			best_score = score
			best_npc = npc

	if not best_npc.is_empty():
		var body: CharacterBody3D = best_npc["body"]
		var hit_dir: Vector3 = (body.global_position - player.global_position)
		hit_dir.y = 0.0
		hit_dir = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else forward
		var point: Vector3 = body.global_position + Vector3(0.0, 1.15, 0.0) - hit_dir * 0.32
		return {
			"npc": best_npc,
			"point": point,
			"normal": -hit_dir,
			"dir": hit_dir
		}

	# 3) Si golpeó un mueble o pared cercana.
	if not hit.is_empty() and origin.distance_to(hit["position"]) <= 2.3:
		return {"world_hit": true, "point": hit["position"], "normal": hit["normal"]}

	return {}


func _punch_npc() -> void:
	if _phase != Act2Phase.FIGHT_NPCS:
		return

	hud.trigger_punch((_fight_hits + 1) % 2 == 1)
	var sm: Node = get_node_or_null("/root/SoundManager")

	var hit_info: Dictionary = _find_punch_target()
	if not hit_info.has("npc"):
		if sm != null:
			sm.play_step()
		if bool(hit_info.get("world_hit", false)):
			_camera_shake = maxf(_camera_shake, 0.2)
		return

	_fight_hits += 1
	var target_npc: Dictionary = hit_info["npc"]
	var target_body: CharacterBody3D = target_npc["body"]
	var hit_pos: Vector3 = hit_info["point"]
	var hit_normal: Vector3 = hit_info["normal"]
	var punch_dir: Vector3 = hit_info["dir"]
	var punch_dir_xz := Vector3(punch_dir.x, 0.0, punch_dir.z).normalized()
	if punch_dir_xz.length_squared() < 0.001:
		punch_dir_xz = Vector3(0.0, 0.0, -1.0)

	var is_final_hit: bool = _fight_hits >= REQUIRED_PUNCHES

	if sm != null:
		sm.play_hurt()

	_camera_shake = 0.55 if is_final_hit else 0.3
	target_npc["flash_timer"] = 0.22 if is_final_hit else 0.16
	target_npc["stagger_pitch"] = -0.45

	# Partículas de sangre en el punto exacto de colisión + gotas en el suelo.
	_spawn_blood_particles(hit_pos, hit_normal, punch_dir_xz, 22 if is_final_hit else 13)
	_spawn_floor_blood_spot(target_body.global_position + punch_dir_xz * 0.35, 0.28 if is_final_hit else 0.13)

	# Impulso físico real en el CharacterBody3D (colisiona con mesa, sofá y paredes).
	var knock_speed: float = 7.4 if is_final_hit else 5.8
	target_body.velocity.x = punch_dir_xz.x * knock_speed
	target_body.velocity.z = punch_dir_xz.z * knock_speed
	target_body.velocity.y = 1.65 if is_final_hit else 1.15
	target_npc["hit_stun"] = 0.52

	var zone_tag: String = GameState.body.get_target_zone_name() if GameState.body != null else "TORSO"
	if GameState.body != null and _fight_hits == 2:
		GameState.body.apply_trauma(BodySystem.Limb.LEFT_ARM, 10.0, 0.0, 0.0, 10.0)

	if is_final_hit:
		_trigger_final_knockdown(target_npc)
		return

	hud.spawn_glitch_text("GOLPE A %s" % zone_tag if _fight_hits % 2 == 1 else "ES COMÚN", Color("#ff4d5a"))
	hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (%d/%d)" % [_fight_hits, REQUIRED_PUNCHES], true)
	var line_idx: int = mini(_fight_hits - 1, APPROACH_LINES.size() - 1)
	var line_data: Dictionary = APPROACH_LINES[line_idx]
	hud.set_subtitle(str(line_data["speaker"]), str(line_data["text"]), true)


func _trigger_final_knockdown(fallen_npc: Dictionary) -> void:
	_phase = Act2Phase.KNOCKDOWN_REALIZATION
	_fallen_npc = fallen_npc
	fallen_npc["knocked_down"] = true
	fallen_npc["fall_angle"] = -0.18
	fallen_npc["fall_vel"] = -2.8
	fallen_npc["hit_floor"] = false

	# Reacomoda la cápsula de colisión al suelo para el cuerpo caído.
	var col: CollisionShape3D = fallen_npc["col"]
	if col != null:
		col.rotation.x = deg_to_rad(90.0)
		col.position = Vector3(0.0, 0.34, -0.55)

	hud.hide_action_prompt()
	hud.set_hands_mode("none")
	hud.set_screen_cracks(0.35)
	hud.auto_glitch_text_enabled = false
	player.move_speed = 1.4

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_voice()
		sm.set_voice_distortion(0.0)
		sm.start_horror_drone(0.08)

	# Patrick reacciona al verla caer y no levantarse.
	hud.set_subtitle("Patrick", "\"Oh no...\"", false)

	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree() or _phase != Act2Phase.KNOCKDOWN_REALIZATION:
		return

	_finish_act2_blackout()


func _spawn_blood_particles(world_pos: Vector3, surface_normal: Vector3, punch_dir: Vector3, amount: int) -> void:
	_blood_bursts_spawned += 1
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = 0.72
	particles.explosiveness = 0.92
	particles.randomness = 0.45

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.045, 0.045, 0.045)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.02, 0.04, 1.0)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(0.28, 0.0, 0.01, 1.0)
	mat.emission_energy_multiplier = 0.45
	mesh.material = mat
	particles.mesh = mesh

	var spray_dir: Vector3 = (surface_normal * 0.65 + punch_dir * 0.75 + Vector3(0.0, 0.55, 0.0)).normalized()
	particles.direction = spray_dir
	particles.spread = 42.0
	particles.initial_velocity_min = 1.9
	particles.initial_velocity_max = 4.6
	particles.gravity = Vector3(0.0, -11.5, 0.0)
	particles.scale_amount_min = 0.55
	particles.scale_amount_max = 1.35

	effects_container.add_child(particles)
	particles.global_position = world_pos
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


func _spawn_floor_blood_spot(world_xz: Vector3, radius: float) -> void:
	var spot := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.15
	cyl.height = 0.008
	cyl.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.015, 0.025, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.2
	cyl.material = mat
	spot.mesh = cyl
	effects_container.add_child(spot)
	spot.global_position = Vector3(
		clampf(world_xz.x, -4.1, 4.1),
		0.006,
		clampf(world_xz.z, -4.1, 4.1)
	)


func _finish_act2_blackout() -> void:
	_phase = Act2Phase.DONE
	hud.hide_action_prompt()
	hud.set_hands_mode("none")
	hud.set_screen_cracks(0.0)
	hud.clear_subtitle()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()

	await hud.fade_to_black(0.35)
	if not is_inside_tree():
		return
	player.set_camera_fov(68.0)
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0

	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT3_ROOM_SCENE, 3)


func _exit_tree() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		if _voice_clip_cb.is_valid() and sm.voice_clip_started.is_connected(_voice_clip_cb):
			sm.voice_clip_started.disconnect(_voice_clip_cb)
		sm.set_voice_distortion(0.0)


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_voice()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
