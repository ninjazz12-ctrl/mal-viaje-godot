extends Node3D
## Acto 6: Desenlace — Patrick despierta amarrado en el hospital, lee su teléfono roto y cae en la locura.

enum HospitalStage { WAKE_UP, PHONE_PROMPT, READING_PHONE, MADNESS, FINALE_CARD }

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const HOSPITAL_MESSAGES: Array[Dictionary] = [
	{"sender": "Hermanos", "text": "Todos en casa ya saben lo que hiciste, Patrick. Por favor quédate en el hospital."},
	{"sender": "Novia ♥", "text": "Me diste demasiado miedo esa noche... Se acabó, no me vuelvas a buscar."},
	{"sender": "ESSEL", "text": "2, 2, 2... 3, 3, 3... El doctor también es un prompt. Nunca saliste de los Backrooms."}
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var hospital_light: OmniLight3D = $HospitalLight
@onready var ekg_screen: CSGBox3D = $Props/EkgStand/EkgScreen
@onready var doctor_visual: Node3D = $DoctorVisual
@onready var finale_layer: CanvasLayer = $FinaleLayer
@onready var finale_title: Label = $FinaleLayer/CenterBox/Margin/VBox/TitleLabel
@onready var finale_desc: Label = $FinaleLayer/CenterBox/Margin/VBox/DescLabel
@onready var finale_stats: Label = $FinaleLayer/CenterBox/Margin/VBox/StatsLabel
@onready var btn_doom: Button = $FinaleLayer/CenterBox/Margin/VBox/ButtonsRow/DoomEscapeButton
@onready var btn_replay: Button = $FinaleLayer/CenterBox/Margin/VBox/ButtonsRow/ReplayButton
@onready var btn_menu: Button = $FinaleLayer/CenterBox/Margin/VBox/ButtonsRow/MenuButton

var _stage: HospitalStage = HospitalStage.WAKE_UP
var _elapsed: float = 0.0
var _transitioning: bool = false


func _ready() -> void:
	GameState.current_act = 6
	GameState.trip_intensity = 0.08
	if GameState.body != null:
		GameState.body.stabilize_in_hospital()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	player.set_static_mode(true, true)
	player.set_camera_fov(68.0)
	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	hud.all_phone_messages_read.connect(_on_all_hospital_messages_read)
	btn_doom.pressed.connect(_start_doom_escape)
	btn_replay.pressed.connect(func() -> void: GameState.start_new_story(false))
	btn_menu.pressed.connect(_return_to_menu)
	finale_layer.visible = false

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_hospital_ekg()

	hud.set_boss_hud(false)
	hud.set_screen_cracks(0.32)
	hud.set_hands_mode("none")
	hud.set_objective(
		"ACTO 6 (HOSPITAL): ¿Despertaste... o sigues atrapado?",
		"Ratón: Mirar el cuarto"
	)
	hud.set_subtitle("Médico", "\"Despertó. Mantengan las correas; llegó tras un brote psicótico por dosis de LSD.\"")
	await hud.fade_from_black(0.85)
	if not is_inside_tree():
		return

	await get_tree().create_timer(3.5).timeout
	if not is_inside_tree() or _stage != HospitalStage.WAKE_UP:
		return
	hud.set_subtitle("Patrick", "\"¿Hospital...? No... yo vencí a Essel... ¡mi teléfono está roto en la mesa!\"")

	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree() or _stage != HospitalStage.WAKE_UP:
		return
	_stage = HospitalStage.PHONE_PROMPT
	hud.set_objective(
		"ACTO 6 (HOSPITAL): Revisa tu teléfono roto en la mesa.",
		"[E] / [Espacio] o botón en pantalla: Leer mensajes"
	)
	hud.show_action_prompt("[E] REVISAR TELÉFONO ROTO", true)


func _process(delta: float) -> void:
	_elapsed += delta
	var ekg_pulse: float = 1.0 if fmod(_elapsed, 1.28) < 0.14 else 0.35
	ekg_screen.visible = ekg_pulse > 0.5 or _stage != HospitalStage.MADNESS
	if _stage == HospitalStage.MADNESS:
		hospital_light.light_energy = 1.0 + 0.45 * sin(_elapsed * 18.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if _stage == HospitalStage.PHONE_PROMPT:
			_open_hospital_phone()
		elif _stage == HospitalStage.FINALE_CARD:
			_start_doom_escape()


func _on_contextual_action() -> void:
	if _stage == HospitalStage.PHONE_PROMPT:
		_open_hospital_phone()


func _open_hospital_phone() -> void:
	if _stage != HospitalStage.PHONE_PROMPT:
		return
	_stage = HospitalStage.READING_PHONE
	hud.hide_action_prompt()
	hud.set_screen_cracks(0.72)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(520.0, 390.0)

	hud.set_objective(
		"ACTO 6 (HOSPITAL): Lee todos los mensajes en tu teléfono.",
		"Haz clic en los 3 mensajes para leerlos"
	)
	hud.show_phone(HOSPITAL_MESSAGES, "04:17", "BAT 1%", true)


func _on_all_hospital_messages_read() -> void:
	if _stage != HospitalStage.READING_PHONE:
		return
	_stage = HospitalStage.MADNESS
	hud.set_phone_corrupted(true)
	hud.set_subtitle("ESSEL", "\"NUNCA SALISTE DEL CUARTO. EL HOSPITAL TAMBIÉN ES PARTE DEL VIAJE.\"", true)

	await get_tree().create_timer(2.6).timeout
	if not is_inside_tree() or _stage != HospitalStage.MADNESS:
		return

	hud.hide_phone()
	hud.set_hands_mode("alucinando")
	hud.set_hands_motion(0.0, 0.0, 0.92)
	hud.set_screen_cracks(0.92)
	GameState.trip_intensity = 0.82
	player.set_camera_fov(84.0)
	doctor_visual.visible = false

	hud.spawn_glitch_text("TODO ES IA", Color("#ff4d5a"))
	hud.spawn_glitch_text("2, 2, 2, 3, 3, 3", Color("#00ff47"))
	hud.spawn_glitch_text("NO HAY SALIDA", Color("#ff4d5a"))

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_glass_shatter()
		sm.play_demon_burst(DEMON_VOICE_STREAM, -1.0)

	hud.set_objective(
		"ACTO 6: La realidad termina de romperse...",
		"Nada volvió a ser igual."
	)
	hud.set_subtitle("Patrick", "\"Jajaja... claro... correas blancas, el monitor... ¡TODO ES CÓDIGO! ¡ES COMÚN!\"", true)

	await get_tree().create_timer(4.6).timeout
	if not is_inside_tree():
		return
	_show_finale_card()


func _show_finale_card() -> void:
	_stage = HospitalStage.FINALE_CARD
	GameState.unlock_ending(2)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()
	GameState.trip_intensity = 0.25
	hud.set_hands_mode("none")
	hud.set_anatomy_visible(false)

	var meta: Dictionary = GameState.get_ending_meta(2)
	finale_title.text = "FINAL: " + str(meta.get("name", "2. EL HOSPITAL (Canónico)"))
	finale_desc.text = str(meta.get("desc", "Patrick terminó internado en el hospital, atrapado para siempre en su delirio.")) + "\n\n...Pero algo en tu cabeza hace clic: ¡puedes arrancarte las correas ahora mismo y abrirte paso a tiros hasta la casa de Aioria Mujer! ([E] o botón)"
	finale_stats.text = "Finales desbloqueados: %d / 6" % GameState.get_unlocked_count()
	finale_layer.visible = true
	btn_doom.grab_focus()


func _start_doom_escape() -> void:
	if _transitioning:
		return
	_transitioning = true
	finale_layer.visible = false
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.play_glass_shatter()
	await hud.fade_to_black(0.35)
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT7_DOOM_SCENE, 7)


func _exit_tree() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_demon_voice()


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
