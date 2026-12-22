extends Node3D
## Acto 2: Casa de "Aioria Mujer" (LSD + psicosis + tirar teléfono + pelear contra los NPCs y corte a negro).

enum Act2Phase { TALKING, FIRST_DOSE, WAIT_SECOND_DOSE, PSYCHOSIS, THROWING, FIGHT_NPCS, DONE }

const REQUIRED_PUNCHES: int = 5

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
		"sender": "Novia ♥",
		"text": "¡Patrick! ¿Por qué te encerraste en la esquina? ¡Contéstame!",
		"urgent": true
	},
	{
		"sender": "ESSEL",
		"text": "¿Pero qué pasa? ¿Por qué me miras así?",
		"urgent": true
	},
	{
		"sender": "SYSTEM_AI",
		"text": "TODO ES IA. NO CONFÍES EN NINGUNO. 2, 2, 2 — 3, 3, 3",
		"urgent": true
	}
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var ceiling_fan: Node3D = $RoomGeometry/CeilingFan
@onready var tv_screen: MeshInstance3D = $RoomGeometry/TV/TVScreen
@onready var phone_3d: MeshInstance3D = $Phone3D
@onready var table_gatorade: Node3D = $RoomGeometry/TableProps/GatoradeProp
@onready var table_pizzas: Node3D = $RoomGeometry/TableProps/PizzasProp
@onready var lsd_tab_1: MeshInstance3D = $RoomGeometry/TableProps/LsdTab1
@onready var lsd_tab_2: MeshInstance3D = $RoomGeometry/TableProps/LsdTab2
@onready var angela_visual: Node3D = $AngelaVisual
@onready var angela_dark_aura: Node3D = $AngelaVisual/DarkAura
@onready var angela_distorted_face: Node3D = $AngelaVisual/DistortedFace
@onready var angela_halo: Node3D = $AngelaVisual/Halo
@onready var angela_nametag: Node3D = $AngelaVisual/Nametag3D
@onready var aioria_visual: Node3D = $AioriaVisual
@onready var justin_visual: Node3D = $JustinVisual
@onready var justin_blood_face: Node3D = $JustinVisual/BloodFace

var _phase: Act2Phase = Act2Phase.TALKING
var _elapsed: float = 0.0
var _trip: float = 0.0
var _phone_vel: Vector3 = Vector3.ZERO
var _phone_flying: bool = false
var _second_voice_elapsed: float = 0.0
var _fight_hits: int = 0
var _voice_clip_cb: Callable
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 2

	player.set_static_mode(true, true)
	player.head_bob_enabled = false

	table_gatorade.visible = GameState.has_gatorade
	table_pizzas.visible = GameState.pizzas_carried > 0
	phone_3d.visible = false

	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_horror_drone(0.12)

	hud.set_objective(
		"ACTO 2: Casa de Aioria Mujer — Con Angela, Aioria Mujer y Justin.",
		"Ratón: Mirar la sala | [E] / Clic: Interactuar"
	)
	hud.set_subtitle("Angela", "\"Tranquilo Patrick, te ayudamos con el bolso. Aquí con Aioria Mujer y Justin te cuidamos.\"")
	hud.show_action_prompt("[E] TOMAR 1RA DOSIS DE LSD")

	await hud.fade_from_black(0.4)


func _process(delta: float) -> void:
	_elapsed += delta
	var fan_speed: float = 7.5 if _phase >= Act2Phase.PSYCHOSIS else 2.2
	ceiling_fan.rotation.y += delta * fan_speed

	var tv_mat := tv_screen.get_surface_override_material(0) as StandardMaterial3D
	if tv_mat != null:
		var flicker: float = _rng.randf_range(0.35, 0.72)
		tv_mat.emission_energy_multiplier = flicker + (0.6 if _phase >= Act2Phase.PSYCHOSIS else 0.0)

	if _phase >= Act2Phase.PSYCHOSIS and _phase < Act2Phase.DONE:
		_trip = minf(0.88, _trip + delta * 0.32)
		GameState.trip_intensity = _trip
		player.set_camera_fov(68.0 + sin(_elapsed * 4.0) * 10.0 * _trip)
		if angela_dark_aura.visible:
			angela_dark_aura.rotation.y += delta * 2.4
			var pulse: float = 1.0 + sin(_elapsed * 7.5) * 0.12
			angela_dark_aura.scale = Vector3(pulse, 1.0 + absf(cos(_elapsed * 5.0)) * 0.15, pulse)
			angela_halo.rotation.z = sin(_elapsed * 9.0) * 0.32
		if justin_blood_face.visible:
			justin_blood_face.position.y = -absf(sin(_elapsed * 3.2)) * 0.04

		_second_voice_elapsed += delta
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			var voice_len: float = maxf(SECOND_LSD_VOICE.get_length(), 1.0)
			var distort_prog: float = clampf(_second_voice_elapsed / voice_len, 0.0, 1.0)
			sm.set_voice_distortion(distort_prog, _elapsed * 14.0)

	if _phone_flying:
		phone_3d.position += _phone_vel * delta
		phone_3d.rotation.x += delta * 18.0
		phone_3d.rotation.z += delta * 14.0
		if phone_3d.position.z < -4.2:
			_phone_vel = Vector3(0.0, -3.5, 1.6)


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Act2Phase.FIGHT_NPCS:
		if event.is_action_pressed("interact") or event.is_action_pressed("shove_dash"):
			_punch_npc()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
				_punch_npc()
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
	angela_dark_aura.visible = true
	angela_distorted_face.visible = true
	angela_nametag.name_color = Color(1.0, 0.25, 0.32, 1.0)
	angela_nametag.display_name = "ANGELA → ESSEL"

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_horror_drone(0.58)
		sm.play_phone_ring()
		sm.set_voice_distortion(0.0)
		sm.play_voice(SECOND_LSD_VOICE, 2.0, 1.0)

	hud.set_objective(
		"¡PSICOSIS! Te apartaste a una esquina en llamada con tu novia — Lanza el teléfono.",
		"[E] / Espacio / Clic: ¡Tirar teléfono contra la pared!"
	)
	hud.set_subtitle("Patrick", "\"¿Por qué veo auras oscuras alrededor de Angela?! ¡Se transformó en ESSEL! ¡Justin, quédate conmigo!\"", true)

	hud.show_phone(CORRUPTED_MESSAGES, "22:48", "LLAMADA", true)
	hud.set_phone_corrupted(true)
	hud.spawn_glitch_text("ANGELA = ESSEL", Color("#ff4d5a"))
	hud.spawn_glitch_text("TODO ES IA", Color("#00ff47"))
	hud.show_action_prompt("[E] ¡TIRAR TELÉFONO CONTRA LA PARED!", true)

	# Retroceder a la esquina hablando con su novia y desatar la alucinación en el rostro de Justin y Angela/Essel.
	var corner_tw: Tween = create_tween()
	corner_tw.set_ease(Tween.EASE_OUT)
	corner_tw.tween_property(player, "position", Vector3(-2.55, 0.1, 2.15), 0.85)
	_trigger_blood_face_escalation()


func _trigger_blood_face_escalation() -> void:
	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree() or _phase != Act2Phase.PSYCHOSIS:
		return
	justin_blood_face.visible = true
	hud.spawn_glitch_text("ROSTRO CON SANGRE", Color("#ff4d5a"))
	hud.set_subtitle("ANGELA / ESSEL", "\"¿Pero qué pasa, Patrick? ¿Por qué me miras así?\"  [Su cara se deforma en demonio y ves sangre en Justin]", true, "#ff4d5a")


func _throw_phone_at_wall() -> void:
	if _phone_flying:
		return
	_phase = Act2Phase.THROWING
	_phone_flying = true
	hud.hide_action_prompt()
	hud.hide_phone()

	phone_3d.visible = true
	phone_3d.position = Vector3(0.28, 1.35, 0.85)
	_phone_vel = Vector3(-0.35, 1.4, -14.5)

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
	hud.set_hands_mode("pelea_1")
	hud.set_hands_motion(0.0, 0.0, 0.35)
	hud.set_objective(
		"¡PELEA! Golpea a los NPCs antes de perder el control.",
		"Clic izquierdo / [E] / [Espacio]: Golpear"
	)
	hud.set_subtitle("Patrick", "\"¡NO SON REALES! ¡ALÉJENSE DE MÍ!\"", true)
	hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (0/%d)" % REQUIRED_PUNCHES, true)


func _punch_npc() -> void:
	if _phase != Act2Phase.FIGHT_NPCS:
		return
	_fight_hits += 1
	hud.trigger_punch(_fight_hits % 2 == 1)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()

	var targets: Array[Node3D] = [angela_visual, aioria_visual, justin_visual, angela_visual, aioria_visual]
	var target: Node3D = targets[(_fight_hits - 1) % targets.size()]
	var base_pos: Vector3 = target.position
	var knock_tw: Tween = create_tween()
	knock_tw.tween_property(target, "position:z", base_pos.z - 0.25, 0.08)
	knock_tw.tween_property(target, "position:z", base_pos.z - 0.06, 0.14)

	var zone_tag: String = GameState.body.get_target_zone_name() if GameState.body != null else "TORSO"
	if GameState.body != null and _fight_hits == 2:
		GameState.body.apply_trauma(BodySystem.Limb.LEFT_ARM, 10.0, 0.0, 0.0, 10.0)
	hud.spawn_glitch_text("GOLPE A %s" % zone_tag if _fight_hits % 2 == 1 else "ES COMÚN", Color("#ff4d5a"))
	hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (%d/%d)" % [_fight_hits, REQUIRED_PUNCHES], true)

	if _fight_hits >= REQUIRED_PUNCHES:
		_finish_act2_blackout()


func _finish_act2_blackout() -> void:
	_phase = Act2Phase.DONE
	hud.hide_action_prompt()
	hud.set_hands_mode("none")
	hud.set_screen_cracks(0.0)
	hud.clear_subtitle()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.play_glass_shatter()

	await hud.fade_to_black(0.14)
	if not is_inside_tree():
		return
	player.set_camera_fov(68.0)
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0

	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT2B_CONTAINMENT_SCENE, 2)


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
