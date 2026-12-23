extends Node3D
## Acto 2: Casa de Aioria Mujer — LSD, Justin, llamadas a la policía y transformación progresiva Angela -> Angela? -> ESSELYN.

enum Act2Phase { TALKING, FIRST_DOSE, WAIT_SECOND_DOSE, PSYCHOSIS, THROWING, FIGHT_NPCS, KNOCKDOWN_REALIZATION, GAME_OVER, DONE }

const REQUIRED_ANGELA_HITS: int = 5
const JUSTIN_KNOCKDOWN_HITS: int = 4
const AIORIA_KNOCKDOWN_HITS: int = 3
const PUNCH_COOLDOWN_SEC: float = 0.34
const PUNCH_RANGE: float = 2.65
const NPC_ATTACK_RANGE: float = 1.65
const NPC_ATTACK_COOLDOWN: float = 1.45
const AIORIA_LEAVE_DELAY: float = 5.5
const NPC_GRAVITY: float = 18.0
const NPC_STOP_DISTANCE: float = 1.18

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")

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
		"text": "3, 3, 3, 3, 3, 3, 3 — SON CAMBIAFORMAS",
		"urgent": true
	}
]

const ANGELA_APPROACH_LINES: PackedStringArray = [
	"\"¡Patrick, por favor cálmate! ¡Déjame abrazarte, somos nosotras!\"",
	"\"¿Pero qué pasa? ¿Por qué me miras así?!\"",
	"\"¡Auch! ¡Patrick, soy yo! ¡Estás teniendo un mal viaje!\"",
	"\"¡NO TE ALEJES... NO PUEDES ESCAPAR DE MÍ...!\""
]

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var ceiling_light: OmniLight3D = $CeilingLight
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
@onready var angela_human_form: Node3D = $AngelaVisual/BodyRig/HumanForm
@onready var angela_demon_form: Node3D = $AngelaVisual/BodyRig/DemonForm
@onready var angela_halo: CSGTorus3D = $AngelaVisual/BodyRig/Halo
@onready var angela_nametag: Node3D = $AngelaVisual/Nametag3D
@onready var aioria_visual: CharacterBody3D = $AioriaVisual
@onready var aioria_human_form: Node3D = $AioriaVisual/BodyRig/HumanForm
@onready var aioria_demon_form: Node3D = $AioriaVisual/BodyRig/DemonForm
@onready var aioria_blood_overlay: Node3D = $AioriaVisual/BodyRig/HumanForm/BloodFaceOverlay
@onready var aioria_phone_prop: MeshInstance3D = $AioriaVisual/BodyRig/HumanForm/CallPhone
@onready var aioria_nametag: Node3D = $AioriaVisual/Nametag3D
@onready var justin_visual: CharacterBody3D = $JustinVisual
@onready var justin_human_form: Node3D = $JustinVisual/BodyRig/HumanForm
@onready var justin_demon_form: Node3D = $JustinVisual/BodyRig/DemonForm
@onready var justin_phone_prop: MeshInstance3D = $JustinVisual/BodyRig/HumanForm/CallPhone
@onready var justin_nametag: Node3D = $JustinVisual/Nametag3D

var _phase: Act2Phase = Act2Phase.TALKING
var _elapsed: float = 0.0
var _trip: float = 0.0
var _phone_vel: Vector3 = Vector3.ZERO
var _phone_flying: bool = false
var _phone_grounded: bool = false
var _second_voice_elapsed: float = 0.0
var _fight_hits: int = 0
var _angela_hits: int = 0
var _justin_hits: int = 0
var _aioria_hits: int = 0
var _punch_cooldown: float = 0.0
var _camera_shake: float = 0.0
var _blood_bursts_spawned: int = 0
var _voice_clip_cb: Callable

# Transformación progresiva Angela -> Angela? -> ESSELYN
var _morph_level: float = 0.0
var _demon_flash_timer: float = 0.0
var _demon_flash_cooldown: float = 1.6
var _showing_demon: bool = false
var _angela_aura_particles: CPUParticles3D
var _aioria_blood_particles: CPUParticles3D
var _saw_aioria_blood: bool = false
var _shared_blood_mesh: BoxMesh
var _shared_spot_mat: StandardMaterial3D
var _blood_spots: Array[MeshInstance3D] = []
var _voice_distort_timer: float = 0.0

# Llamadas a la policía y salida de Aioria tras la 2da dosis
var _aioria_vanished: bool = false
var _aioria_leave_timer: float = AIORIA_LEAVE_DELAY
var _aioria_calling: bool = false
var _aioria_call_timer: float = 8.0
var _aioria_call_cancelled: bool = false
var _justin_calling: bool = false
var _justin_call_timer: float = 10.5
var _police_called_by_justin: bool = false
var _police_called: bool = false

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
	angela_demon_form.visible = false
	aioria_demon_form.visible = false
	justin_demon_form.visible = false
	aioria_blood_overlay.visible = false
	aioria_phone_prop.visible = false
	justin_phone_prop.visible = false

	_init_npcs()
	_setup_morph_and_hallucination_fx()
	_start_loop_anim(angela_human_form, "Excited_Idle")
	_start_loop_anim(angela_demon_form)
	_start_loop_anim(aioria_demon_form)
	_start_loop_anim(justin_human_form, "Idle")
	_start_loop_anim(justin_demon_form, "idle")
	_set_branch_anims_active(angela_demon_form, false)
	_set_branch_anims_active(aioria_demon_form, false)
	_set_branch_anims_active(justin_demon_form, false)

	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	if GameState.body != null:
		GameState.body.collapsed.connect(_on_body_collapsed)
	hud.auto_glitch_text_enabled = false
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()

	hud.set_objective(
		"ACTO 2: Casa de Aioria Mujer — Con Angela, Aioria Mujer y Justin.",
		"Ratón: Mirar la sala | [E] / Clic: Interactuar"
	)
	var intro_line: String = "\"¡¿Trajiste las 3 pizzas enteras?! Qué locura. Pasen, estuvimos un buen rato hablando aquí. Tenemos los cuadros de LSD.\"" if GameState.pizzas_carried >= 3 else "\"Estuvieron aquí un rato ya... tengan, los cuadros de LSD.\""
	hud.set_subtitle("Aioria Mujer", intro_line)
	hud.show_action_prompt("[E] TOMAR 1RA DOSIS DE LSD")

	if DisplayServer.get_name() != "headless":
		await _prewarm_hidden_assets()
		if not is_inside_tree():
			return

	await hud.fade_from_black(0.65)


func _init_npcs() -> void:
	_npcs = [
		_make_npc_state(angela_visual, "Angela", "angela", 1.48, -1.0, $AngelaVisual/BodyRig),
		_make_npc_state(aioria_visual, "Aioria Mujer", "aioria", 1.32, 1.0, $AioriaVisual/BodyRig),
		_make_npc_state(justin_visual, "Justin", "justin", 1.42, 0.7, $JustinVisual/BodyRig)
	]


func _collect_flash_materials(root_node: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if root_node == null:
		return out
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh == null or cur.name == "CallPhone":
				continue
			for s_idx: int in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s_idx) as StandardMaterial3D
				if mat != null:
					var dup := mat.duplicate() as StandardMaterial3D
					mi.set_surface_override_material(s_idx, dup)
					out.append({"mat": dup, "base": dup.albedo_color})
	return out


func _make_npc_state(body: CharacterBody3D, npc_name: String, role: String, speed: float, flank_sign: float, flash_root: Node3D) -> Dictionary:
	var rig: Node3D = body.get_node("BodyRig") as Node3D
	var col: CollisionShape3D = body.get_node("CollisionShape3D") as CollisionShape3D
	var tag: Node3D = body.get_node_or_null("Nametag3D") as Node3D
	return {
		"body": body,
		"rig": rig,
		"col": col,
		"tag": tag,
		"flash_mats": _collect_flash_materials(flash_root),
		"name": npc_name,
		"role": role,
		"speed": speed,
		"flank_sign": flank_sign,
		"active": true,
		"atk_cooldown": _rng.randf_range(0.7, 1.3),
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


func _setup_morph_and_hallucination_fx() -> void:
	var low_spec: bool = GameState.low_spec_mode
	# Materiales/mallas compartidas para sangre al golpear (evita compilar shaders nuevos en mitad de la pelea).
	_shared_blood_mesh = BoxMesh.new()
	_shared_blood_mesh.size = Vector3(0.045, 0.045, 0.045)
	var shared_blood_mat := StandardMaterial3D.new()
	shared_blood_mat.albedo_color = Color(0.76, 0.02, 0.04, 1.0)
	shared_blood_mat.roughness = 0.25
	shared_blood_mat.emission_enabled = true
	shared_blood_mat.emission = Color(0.28, 0.0, 0.01, 1.0)
	shared_blood_mat.emission_energy_multiplier = 0.45
	_shared_blood_mesh.material = shared_blood_mat

	_shared_spot_mat = StandardMaterial3D.new()
	_shared_spot_mat.albedo_color = Color(0.45, 0.015, 0.025, 0.92)
	_shared_spot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_spot_mat.roughness = 0.2

	# Auras oscuras alrededor de Angela al empezar a verla maliciosa/cambiaformas.
	_angela_aura_particles = CPUParticles3D.new()
	_angela_aura_particles.name = "DarkAuraFX"
	_angela_aura_particles.emitting = false
	_angela_aura_particles.amount = 12 if low_spec else 24
	_angela_aura_particles.lifetime = 1.25
	_angela_aura_particles.randomness = 0.5
	_angela_aura_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_angela_aura_particles.emission_box_extents = Vector3(0.45, 0.65, 0.45)
	_angela_aura_particles.direction = Vector3(0.0, 1.0, 0.0)
	_angela_aura_particles.spread = 28.0
	_angela_aura_particles.initial_velocity_min = 0.45
	_angela_aura_particles.initial_velocity_max = 1.25
	_angela_aura_particles.gravity = Vector3(0.0, 0.25, 0.0)
	var aura_mesh := BoxMesh.new()
	aura_mesh.size = Vector3(0.09, 0.14, 0.09)
	var aura_mat := StandardMaterial3D.new()
	aura_mat.albedo_color = Color(0.08, 0.01, 0.06, 0.85)
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.emission_enabled = true
	aura_mat.emission = Color(0.42, 0.02, 0.12, 1.0)
	aura_mat.emission_energy_multiplier = 0.75
	aura_mesh.material = aura_mat
	_angela_aura_particles.mesh = aura_mesh
	_angela_aura_particles.position = Vector3(0.0, 0.95, 0.0)
	angela_visual.add_child(_angela_aura_particles)

	# Alucinación de sangre chorreando por toda la cara de Aioria Mujer (Justin se ve normal).
	_aioria_blood_particles = CPUParticles3D.new()
	_aioria_blood_particles.name = "AioriaBloodDrips"
	_aioria_blood_particles.emitting = false
	_aioria_blood_particles.amount = 10 if low_spec else 20
	_aioria_blood_particles.lifetime = 0.85
	_aioria_blood_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_aioria_blood_particles.emission_box_extents = Vector3(0.085, 0.035, 0.015)
	_aioria_blood_particles.direction = Vector3(0.0, -1.0, 0.08)
	_aioria_blood_particles.spread = 10.0
	_aioria_blood_particles.initial_velocity_min = 0.2
	_aioria_blood_particles.initial_velocity_max = 0.55
	_aioria_blood_particles.gravity = Vector3(0.0, -4.5, 0.0)
	var drip_mesh := BoxMesh.new()
	drip_mesh.size = Vector3(0.018, 0.045, 0.018)
	var drip_mat := StandardMaterial3D.new()
	drip_mat.albedo_color = Color(0.72, 0.02, 0.03, 0.95)
	drip_mat.emission_enabled = true
	drip_mat.emission = Color(0.26, 0.0, 0.01, 1.0)
	drip_mat.emission_energy_multiplier = 0.4
	drip_mesh.material = drip_mat
	_aioria_blood_particles.mesh = drip_mesh
	_aioria_blood_particles.position = Vector3(0.0, 1.48, 0.108)
	aioria_human_form.add_child(_aioria_blood_particles)


func _prewarm_hidden_assets() -> void:
	# Pre-calienta los 3 modelos demoníacos, overlays y partículas detrás del telón negro/carga
	# para evitar congelamientos por compilación de shaders en PCs sin GPU al tomar el 2do LSD.
	hud.fade_overlay.modulate.a = 1.0
	angela_demon_form.visible = true
	aioria_demon_form.visible = true
	justin_demon_form.visible = true
	aioria_blood_overlay.visible = true
	aioria_phone_prop.visible = true
	justin_phone_prop.visible = true
	phone_3d.visible = true
	if _angela_aura_particles != null:
		_angela_aura_particles.emitting = true
	if _aioria_blood_particles != null:
		_aioria_blood_particles.emitting = true
	await get_tree().process_frame
	if not is_inside_tree():
		return
	angela_demon_form.visible = false
	aioria_demon_form.visible = false
	justin_demon_form.visible = false
	aioria_blood_overlay.visible = false
	aioria_phone_prop.visible = false
	justin_phone_prop.visible = false
	phone_3d.visible = false
	if _angela_aura_particles != null:
		_angela_aura_particles.emitting = false
	if _aioria_blood_particles != null:
		_aioria_blood_particles.emitting = false


func _set_branch_anims_active(root_node: Node, active: bool) -> void:
	if root_node == null:
		return
	var ap := root_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	ap.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func _start_loop_anim(root_node: Node, preferred_anim: String = "") -> void:
	if root_node == null:
		return
	var ap := root_node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or ap.get_animation_list().is_empty():
		return
	var anim_name: String = preferred_anim if (not preferred_anim.is_empty() and ap.has_animation(preferred_anim)) else str(ap.get_animation_list()[0])
	var anim := ap.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(anim_name)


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
		_trip = minf(0.84, _trip + delta * 0.28)
		GameState.trip_intensity = _trip
		player.set_camera_fov(68.0 + sin(_elapsed * 3.8) * 7.5 * _trip)

		_second_voice_elapsed += delta
		_voice_distort_timer -= delta
		if _voice_distort_timer <= 0.0:
			_voice_distort_timer = 0.06
			var sm: Node = get_node_or_null("/root/SoundManager")
			if sm != null:
				var voice_len: float = maxf(SECOND_LSD_VOICE.get_length() + 12.0, 14.0)
				var distort_prog: float = clampf(_second_voice_elapsed / voice_len, 0.0, 1.0)
				sm.set_voice_distortion(distort_prog, _elapsed * 14.0)

		_update_progressive_transformation(delta)
		_check_aioria_gaze()
		_update_police_calls(delta)
	elif _phase == Act2Phase.KNOCKDOWN_REALIZATION:
		_trip = lerpf(_trip, 0.16, clampf(delta * 3.5, 0.0, 1.0))
		GameState.trip_intensity = _trip
		player.set_camera_fov(lerpf(player.camera.fov, 68.0, clampf(delta * 5.0, 0.0, 1.0)))

	if _camera_shake > 0.0:
		_camera_shake = maxf(0.0, _camera_shake - delta * 3.4)
		player.camera.h_offset = _rng.randf_range(-0.075, 0.075) * _camera_shake
		player.camera.v_offset = _rng.randf_range(-0.055, 0.055) * _camera_shake
	elif not is_zero_approx(player.camera.h_offset) or not is_zero_approx(player.camera.v_offset):
		player.camera.h_offset = 0.0
		player.camera.v_offset = 0.0

	_update_npc_visuals(delta)


func _update_progressive_transformation(delta: float) -> void:
	if _morph_level <= 0.01:
		return

	# Halo vibra y se vuelve más agresivo a medida que Angela se transforma en ESSELYN.
	angela_halo.rotation.z = sin(_elapsed * lerpf(3.0, 14.0, _morph_level)) * 0.16 * _morph_level
	var halo_base_y: float = 2.58 if _showing_demon else 1.78
	angela_halo.position.y = halo_base_y + sin(_elapsed * 5.0) * 0.04 * _morph_level

	# Iluminación de la sala se oscurece y tiñe progresivamente hacia rojo demoníaco.
	var target_light_col: Color = Color(1.0, 0.94, 0.8).lerp(Color(1.0, 0.38, 0.35), clampf(_morph_level * 0.85, 0.0, 1.0))
	ceiling_light.light_color = ceiling_light.light_color.lerp(target_light_col, clampf(delta * 3.0, 0.0, 1.0))
	var base_energy: float = lerpf(1.35, 0.72, _morph_level)
	ceiling_light.light_energy = base_energy * (_rng.randf_range(0.35, 1.05) if _showing_demon else 1.0)

	if _demon_flash_timer > 0.0:
		_demon_flash_timer -= delta
		if _demon_flash_timer <= 0.0:
			_set_angela_demon_visible(false)
			_demon_flash_cooldown = lerpf(2.2, 0.22, _morph_level) * _rng.randf_range(0.7, 1.25)
	else:
		_demon_flash_cooldown -= delta
		if _demon_flash_cooldown <= 0.0:
			_set_angela_demon_visible(true)
			_demon_flash_timer = lerpf(0.09, 0.78, _morph_level) * _rng.randf_range(0.8, 1.25)


func _set_angela_demon_visible(show_demon: bool) -> void:
	_showing_demon = show_demon
	angela_halo.position.y = 2.58 if show_demon else 1.78
	var angela_mid: String = "ESSELYN" if show_demon else "Angela?"
	var angela_tag_col: Color = Color("#ff3b4a") if _morph_level >= 0.75 else (Color("#ff4d5a") if show_demon else (Color("#ffd84d") if _morph_level > 0.05 else Color.WHITE))
	_apply_shapeshift_form(angela_human_form, angela_demon_form, angela_nametag, show_demon, "Angela", angela_mid, "ESSELYN", angela_tag_col)

	var aioria_is_demon: bool = show_demon and _morph_level >= 0.28
	var aioria_tag_col: Color = Color("#ff4d5a") if aioria_is_demon else (Color("#ffd84d") if _morph_level > 0.28 else Color.WHITE)
	_apply_shapeshift_form(aioria_human_form, aioria_demon_form, aioria_nametag, aioria_is_demon, "Aioria Mujer", "Aioria? (Cambiaforma)" if aioria_is_demon else "Aioria Mujer", "CAMBIAFORMA", aioria_tag_col)

	var justin_is_demon: bool = show_demon and _morph_level >= 0.32
	var justin_tag_col: Color = Color("#ff4d5a") if justin_is_demon else (Color("#ffd84d") if _morph_level > 0.32 else Color.WHITE)
	_apply_shapeshift_form(justin_human_form, justin_demon_form, justin_nametag, justin_is_demon, "Justin", "Justin? (Cambiaforma)" if justin_is_demon else "Justin", "CAMBIAFORMA", justin_tag_col)


func _apply_shapeshift_form(human_n: Node3D, demon_n: Node3D, tag_n: Node3D, show_demon: bool, base_name: String, mid_name: String, full_name: String, tag_col: Color) -> void:
	human_n.visible = not show_demon
	demon_n.visible = show_demon
	_set_branch_anims_active(human_n, not show_demon)
	_set_branch_anims_active(demon_n, show_demon)
	if tag_n == null:
		return
	if _morph_level >= 0.75:
		tag_n.display_name = full_name if show_demon else mid_name
	elif _morph_level >= 0.35:
		tag_n.display_name = mid_name
	else:
		tag_n.display_name = base_name
	tag_n.set_tag_color(tag_col)


func _check_aioria_gaze() -> void:
	if _saw_aioria_blood or not aioria_blood_overlay.visible:
		return
	var cam: Camera3D = player.camera
	var to_aioria: Vector3 = (aioria_visual.global_position + Vector3(0.0, 1.2, 0.0) - cam.global_position).normalized()
	var forward: Vector3 = (-cam.global_transform.basis.z).normalized()
	if forward.dot(to_aioria) >= 0.86:
		_saw_aioria_blood = true
		hud.spawn_glitch_text("SANGRE EN SU CARA", Color("#ff3b4a"))
		if _phase == Act2Phase.PSYCHOSIS or _phase == Act2Phase.FIGHT_NPCS:
			hud.set_subtitle("Patrick", "\"¡AIORIA!! ¡Toda tu cara está chorreando sangre! ¿Qué te pasó?!\"", true)


func _update_police_calls(delta: float) -> void:
	if _phase != Act2Phase.FIGHT_NPCS:
		return

	if not _aioria_vanished:
		_aioria_leave_timer -= delta
		if _aioria_leave_timer <= 0.0:
			_vanish_aioria_for_food()

	if _aioria_calling and not _aioria_call_cancelled and not _aioria_vanished:
		_aioria_call_timer -= delta
		if _aioria_call_timer <= 0.0:
			_aioria_calling = false
			_police_called = true
			hud.show_body_toast("Aioria Mujer llamó a la policía", Color("#7de2ff"))

	if _justin_calling and not _police_called_by_justin and not _is_role_down("justin"):
		_justin_call_timer -= delta
		if _justin_call_timer <= 0.0:
			_justin_calling = false
			_police_called_by_justin = true
			_police_called = true
			hud.show_body_toast("Justin llamó a la policía", Color("#7de2ff"))
			hud.set_subtitle("Justin", "\"¡Emergencia! ¡Manden una patrulla rápido, nuestro amigo está muy mal!\"", false, "#7de2ff")


func _physics_process(delta: float) -> void:
	if _phone_flying and not _phone_grounded:
		_step_phone_physics(delta)

	if _phase == Act2Phase.FIGHT_NPCS or _phase == Act2Phase.KNOCKDOWN_REALIZATION:
		_step_npcs_physics(delta)

	if _phase == Act2Phase.FIGHT_NPCS:
		var closest_dist: float = 99.0
		for npc: Dictionary in _npcs:
			if not bool(npc["active"]) or bool(npc["knocked_down"]):
				continue
			var body: CharacterBody3D = npc["body"]
			closest_dist = minf(closest_dist, body.global_position.distance_to(player.global_position))
		var speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 3.8, 0.0, 1.0)
		var proximity_panic: float = clampf((2.4 - closest_dist) / 1.2, 0.0, 1.0)
		hud.set_hands_motion(speed_norm, 0.0, 0.28 + proximity_panic * 0.45)
		if closest_dist <= PUNCH_RANGE:
			hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (%d/%d)" % [_angela_hits, REQUIRED_ANGELA_HITS], true)
		else:
			hud.show_action_prompt("SE ACERCAN... [WASD] / [CLIC] (%d/%d)" % [_angela_hits, REQUIRED_ANGELA_HITS], false)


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
		if not bool(npc["active"]):
			continue
		var body: CharacterBody3D = npc["body"]
		var rig: Node3D = npc["rig"]

		if float(npc["wall_thud_cd"]) > 0.0:
			npc["wall_thud_cd"] = maxf(0.0, float(npc["wall_thud_cd"]) - delta)

		if not body.is_on_floor():
			body.velocity.y -= NPC_GRAVITY * delta
		elif body.velocity.y < 0.0:
			body.velocity.y = 0.0

		if bool(npc["knocked_down"]):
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

		var to_player := Vector3(p_pos.x - body.global_position.x, 0.0, p_pos.z - body.global_position.z)
		var dist: float = to_player.length()
		_turn_body_towards(body, p_pos, delta * 6.5)

		if _phase == Act2Phase.FIGHT_NPCS and dist <= NPC_ATTACK_RANGE:
			var acd: float = float(npc["atk_cooldown"]) - delta
			if acd <= 0.0:
				npc["atk_cooldown"] = NPC_ATTACK_COOLDOWN
				_npc_attack_player(npc)
			else:
				npc["atk_cooldown"] = acd

		# Todos se acercan a contenerlo; Aioria se acerca un instante antes de irse a comprar comida.
		var desired_stop: float = NPC_STOP_DISTANCE
		if dist > desired_stop:
			var move_dir: Vector3 = to_player / maxf(dist, 0.001)
			if body.global_position.z < -0.9 and p_pos.z > -1.2 and absf(body.global_position.x + 0.2) < 1.15:
				move_dir = (move_dir + Vector3(float(npc["flank_sign"]) * 0.95, 0.0, 0.2)).normalized()
			elif body.is_on_wall():
				move_dir = (move_dir + Vector3(float(npc["flank_sign"]) * 0.85, 0.0, 0.0)).normalized()

			for j: int in _npcs.size():
				if i == j or not bool(_npcs[j]["active"]) or bool(_npcs[j]["knocked_down"]):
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
	var target_yaw: float = atan2(dx, dz)
	body.rotation.y = lerp_angle(body.rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func _update_npc_visuals(delta: float) -> void:
	for npc: Dictionary in _npcs:
		var rig: Node3D = npc["rig"]
		var flash_t: float = float(npc["flash_timer"])
		if flash_t > 0.0:
			flash_t = maxf(0.0, flash_t - delta)
			npc["flash_timer"] = flash_t
			var flash_alpha: float = clampf(flash_t / 0.16, 0.0, 1.0)
			for entry: Dictionary in npc["flash_mats"]:
				var mat := entry["mat"] as StandardMaterial3D
				var base_col := entry["base"] as Color
				if mat != null:
					mat.albedo_color = base_col.lerp(Color(1.0, 0.22, 0.22, base_col.a), flash_alpha)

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
					get_viewport().set_input_as_handled()
					return
				_try_punch_input()
		return

	if _phase == Act2Phase.GAME_OVER:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_retry_act2()
		return

	if _phase == Act2Phase.KNOCKDOWN_REALIZATION or _phase == Act2Phase.DONE:
		return

	if event.is_action_pressed("interact"):
		_on_contextual_action()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _phase in [Act2Phase.TALKING, Act2Phase.WAIT_SECOND_DOSE, Act2Phase.PSYCHOSIS]:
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
		Act2Phase.GAME_OVER:
			_retry_act2()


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
		sm.play_beep(440.0, 520.0)

	# Con la 1ra dosis no siente efecto ni escucha el "2, 2, 2 / 3, 3, 3". Todo empieza tras la 2da.
	_trip = 0.0
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	hud.set_subtitle("Angela", "\"Tranquilo Patrick, aquí estamos Justin, Aioria Mujer y yo... ¿Sientes algo?\"")

	await get_tree().create_timer(2.4).timeout
	if not is_inside_tree() or _phase != Act2Phase.FIRST_DOSE:
		return

	_phase = Act2Phase.WAIT_SECOND_DOSE
	hud.set_subtitle("Patrick", "\"No siento nada... esto no me pegó. Me voy a tomar el segundo cuadro.\"")
	hud.show_action_prompt("[E] TOMAR 2DA DOSIS (OBLIGATORIO)", true)


func _start_psychosis_phone() -> void:
	_phase = Act2Phase.PSYCHOSIS
	_second_voice_elapsed = 0.0
	_trip = 0.28
	GameState.trip_intensity = _trip
	_morph_level = 0.22
	_demon_flash_cooldown = 0.9
	hud.hide_action_prompt()
	lsd_tab_2.visible = false
	hud.show_lsd_dose_popup(2)
	hud.auto_glitch_text_enabled = true

	# Activa auras oscuras en Angela, cambia su nombre a "Angela?" y dispara la alucinación de sangre en Aioria Mujer.
	if _angela_aura_particles != null:
		_angela_aura_particles.emitting = true
	angela_nametag.display_name = "Angela?"
	angela_nametag.set_tag_color(Color("#ffd84d"))
	aioria_blood_overlay.visible = true
	if _aioria_blood_particles != null:
		_aioria_blood_particles.emitting = true

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_horror_drone(0.58)
		sm.play_phone_ring()
		sm.set_voice_distortion(0.0)
		var all_voices: Array[AudioStream] = []
		all_voices.append_array(FIRST_LSD_VOICES)
		all_voices.append(SECOND_LSD_VOICE)
		_voice_clip_cb = func(idx: int) -> void:
			if not is_inside_tree() or _phase < Act2Phase.PSYCHOSIS or _phase >= Act2Phase.KNOCKDOWN_REALIZATION:
				return
			if idx >= 0 and idx < FIRST_LSD_WHISPERS.size():
				hud.spawn_glitch_text(FIRST_LSD_WHISPERS[idx], Color("#00ff47"))
		if _voice_clip_cb.is_valid() and not sm.voice_clip_started.is_connected(_voice_clip_cb):
			sm.voice_clip_started.connect(_voice_clip_cb)
		sm.play_voice_queue(all_voices, 0.22)

	hud.set_objective(
		"¡PSICOSIS! Ves auras oscuras en Angela — lanza el teléfono contra la pared.",
		"[E] / Espacio / Clic: ¡Tirar teléfono contra la pared!"
	)
	hud.set_subtitle("Aioria Mujer", "\"¿Pero qué pasa, Patrick? Voy rápido a comprar comida para bajarte esto...\"", false, "#ffd84d")

	hud.show_phone(CORRUPTED_MESSAGES, "??:??", "ERR%", true)
	hud.set_phone_corrupted(true)
	hud.spawn_glitch_text("SON CAMBIAFORMAS", Color("#ff4d5a"))
	hud.show_action_prompt("[E] ¡TIRAR TELÉFONO CONTRA LA PARED!", true)


func _throw_phone_at_wall() -> void:
	if _phone_flying:
		return
	_phase = Act2Phase.THROWING
	_phone_flying = true
	_phone_grounded = false
	_morph_level = 0.38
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
	hud.set_screen_cracks(0.75)
	hud.set_hands_mode("alucinando")
	hud.set_hands_motion(0.0, 0.0, 0.85)
	hud.spawn_glitch_text("TODO ES IA", Color("#ff4d5a"))
	hud.spawn_glitch_text("ESSELYN", Color("#ff3b4a"))
	hud.set_subtitle("Angela?", "\"¡Patrick! ¿Por qué rompiste tu teléfono?! ¡Ven, cálmate!\"", true)

	await get_tree().create_timer(2.8).timeout
	if not is_inside_tree() or _phase != Act2Phase.THROWING:
		return

	_start_npc_fight()


func _start_npc_fight() -> void:
	_phase = Act2Phase.FIGHT_NPCS
	_fight_hits = 0
	_angela_hits = 0
	_justin_hits = 0
	_aioria_hits = 0
	_aioria_vanished = false
	_aioria_leave_timer = AIORIA_LEAVE_DELAY
	_punch_cooldown = 0.0
	_morph_level = maxf(_morph_level, 0.42)

	# Aioria Mujer se va tras la 2da dosis a comprar comida; Justin y Angela se quedan en la locura.
	_aioria_calling = true
	_aioria_call_timer = 8.0
	_aioria_call_cancelled = false
	aioria_phone_prop.visible = true
	_justin_calling = true
	_justin_call_timer = 10.5
	_police_called_by_justin = false
	justin_phone_prop.visible = true

	if _angela_aura_particles != null:
		_angela_aura_particles.emitting = true
	aioria_blood_overlay.visible = true
	if _aioria_blood_particles != null:
		_aioria_blood_particles.emitting = true

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 3.1
	player.set_mouse_captured(true)

	hud.set_hands_mode("pelea_1")
	hud.set_hands_motion(0.0, 0.0, 0.35)
	hud.set_objective(
		"¡PELEA! Los tres te atacan — puedes golpear a Angela, Justin o Aioria.",
		"WASD: Moverse | Ratón: Apuntar | Clic / [E]: Golpear"
	)
	hud.set_subtitle("Aioria Mujer", "\"¡Patrick, basta! ¡Salgo a comprar comida y pedir ayuda!\"", true)
	hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (0/%d)" % REQUIRED_ANGELA_HITS, true)


func _find_punch_target() -> Dictionary:
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var forward: Vector3 = (-cam.global_transform.basis.z).normalized()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * PUNCH_RANGE, 3)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		for npc: Dictionary in _npcs:
			if npc["body"] == col and bool(npc["active"]) and not bool(npc["knocked_down"]):
				return {
					"npc": npc,
					"point": hit["position"],
					"normal": hit["normal"],
					"dir": forward
				}

	var best_npc: Dictionary = {}
	var best_score: float = -1.0
	for npc: Dictionary in _npcs:
		if not bool(npc["active"]) or bool(npc["knocked_down"]):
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
	var role: String = str(target_npc["role"])
	var hit_pos: Vector3 = hit_info["point"]
	var hit_normal: Vector3 = hit_info["normal"]
	var punch_dir: Vector3 = hit_info["dir"]
	var punch_dir_xz := Vector3(punch_dir.x, 0.0, punch_dir.z).normalized()
	if punch_dir_xz.length_squared() < 0.001:
		punch_dir_xz = Vector3(0.0, 0.0, -1.0)

	if sm != null:
		sm.play_hurt()

	var is_aioria_down: bool = false
	var is_justin_down: bool = false
	var is_angela_final: bool = false

	if role == "aioria":
		_aioria_hits += 1
		is_aioria_down = _aioria_hits >= AIORIA_KNOCKDOWN_HITS
	elif role == "justin":
		_justin_hits += 1
		is_justin_down = _justin_hits >= JUSTIN_KNOCKDOWN_HITS
	else:
		_angela_hits += 1
		_morph_level = clampf(0.42 + float(_angela_hits) * 0.145, 0.42, 1.0)
		is_angela_final = _angela_hits >= REQUIRED_ANGELA_HITS

	var heavy: bool = is_aioria_down or is_justin_down or is_angela_final
	_camera_shake = 0.55 if heavy else 0.3
	target_npc["flash_timer"] = 0.22 if heavy else 0.16
	target_npc["stagger_pitch"] = -0.45

	_spawn_blood_particles(hit_pos, hit_normal, punch_dir_xz, 22 if heavy else 13)
	_spawn_floor_blood_spot(target_body.global_position + punch_dir_xz * 0.35, 0.28 if heavy else 0.13)

	var knock_speed: float = 7.4 if heavy else 5.8
	target_body.velocity.x = punch_dir_xz.x * knock_speed
	target_body.velocity.z = punch_dir_xz.z * knock_speed
	target_body.velocity.y = 1.65 if heavy else 1.15
	target_npc["hit_stun"] = 0.58

	if GameState.body != null and _fight_hits == 2:
		GameState.body.apply_trauma(BodySystem.Limb.LEFT_ARM, 10.0, 0.0, 0.0, 10.0)

	if is_aioria_down:
		_knock_down_npc_body(target_npc)
		_aioria_calling = false
		_aioria_call_cancelled = true
		aioria_phone_prop.visible = false
		_justin_call_timer = minf(_justin_call_timer, 1.8)
		hud.show_body_toast("Aioria cayó — Justin sigue llamando", Color("#ffd147"))
		hud.set_subtitle("Justin", "\"¡Aioria!! ¡Patrick la tiraste! ¡Tranquila, ya llamo a la policía!\"", false, "#7de2ff")
		return

	if is_justin_down:
		_knock_down_npc_body(target_npc)
		_justin_calling = false
		justin_phone_prop.visible = false
		_police_called = true
		hud.spawn_glitch_text("JUSTIN CAYÓ", Color("#ff4d5a"))
		hud.set_subtitle("ESSELYN", "\"¡SOLO QUEDAMOS TÚ Y YO, PATRICK!\"", true)
		return

	if role == "aioria":
		hud.spawn_glitch_text("NO LLAMES", Color("#ff4d5a"))
		hud.set_subtitle("Aioria Mujer", "\"¡Auch! ¡Suéltame! ¡Voy a salir a buscar ayuda!\"", true)
		if _aioria_hits >= 1:
			_aioria_leave_timer = minf(_aioria_leave_timer, 1.4)
		return

	if role == "justin":
		hud.spawn_glitch_text("CAMBIAFORMA", Color("#ff4d5a"))
		hud.set_subtitle("Justin", "\"¡Patrick, para! ¡Nos vas a matar, reacciona!\"", true, "#7de2ff")
		return

	# Golpes a Angela -> aceleran la transformación hacia ESSELYN.
	_set_angela_demon_visible(true)
	_demon_flash_timer = lerpf(0.24, 0.95, _morph_level)
	if sm != null and _angela_hits >= 3:
		sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -5.0 + float(_angela_hits) * 1.1)

	if is_angela_final:
		_trigger_final_knockdown(target_npc)
		return

	var line_idx: int = mini(_angela_hits - 1, ANGELA_APPROACH_LINES.size() - 1)
	var speaker_label: String = "ESSELYN" if _angela_hits >= 3 else "Angela?"
	hud.spawn_glitch_text("ESSELYN" if _angela_hits >= 3 else "CAMBIAFORMAS", Color("#ff3b4a"))
	hud.show_action_prompt("[CLIC / E] ¡GOLPEAR! (%d/%d)" % [_angela_hits, REQUIRED_ANGELA_HITS], true)
	hud.set_subtitle(speaker_label, ANGELA_APPROACH_LINES[line_idx], true)


func _knock_down_npc_body(npc: Dictionary) -> void:
	npc["knocked_down"] = true
	npc["fall_angle"] = -0.18
	npc["fall_vel"] = -2.8
	npc["hit_floor"] = false
	var rig: Node3D = npc["rig"]
	if rig != null:
		for child: Node in rig.find_children("*", "AnimationPlayer", true, false):
			if child is AnimationPlayer:
				(child as AnimationPlayer).pause()
	var col: CollisionShape3D = npc["col"]
	if col != null:
		col.rotation.x = deg_to_rad(90.0)
		col.position = Vector3(0.0, 0.34, -0.55)


func _trigger_final_knockdown(fallen_npc: Dictionary) -> void:
	_phase = Act2Phase.KNOCKDOWN_REALIZATION
	if GameState.body != null:
		GameState.body.simulation_active = false
	_fallen_npc = fallen_npc
	_morph_level = 1.0
	_knock_down_npc_body(fallen_npc)

	# Asegura que Justin complete la llamada si aún no se confirmó.
	if not _police_called:
		_police_called = true
		_police_called_by_justin = true

	# Breve instante de claridad horrible: cae al suelo y Patrick dice "Oh no..."
	_set_angela_demon_visible(false)
	angela_nametag.display_name = "ESSELYN"
	angela_nametag.set_tag_color(Color("#ff3b4a"))

	hud.hide_action_prompt()
	hud.set_hands_mode("none")
	hud.set_screen_cracks(0.32)
	hud.auto_glitch_text_enabled = false
	player.move_speed = 1.4

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_voice()
		sm.stop_demon_voice()
		sm.set_voice_distortion(0.0)
		sm.start_horror_drone(0.1)

	hud.set_subtitle("Patrick", "\"Oh no...\"", false)

	await get_tree().create_timer(3.0).timeout
	if not is_inside_tree() or _phase != Act2Phase.KNOCKDOWN_REALIZATION:
		return

	# Pérdida de conciencia -> puente directo hacia el viaje astral del Acto 3 con ESSELYN.
	_set_angela_demon_visible(true)
	hud.set_subtitle("Patrick", "\"Me estoy... desmayando... todo se vuelve oscuro...\"", true)
	if sm != null:
		sm.play_demon_burst(DEMON_VOICE_STREAM, 1.2)
	var collapse_tw: Tween = create_tween()
	collapse_tw.tween_property(player.camera, "rotation:z", deg_to_rad(22.0), 1.0)

	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree() or _phase != Act2Phase.KNOCKDOWN_REALIZATION:
		return

	_finish_act2_blackout()


func _is_role_down(role: String) -> bool:
	for npc: Dictionary in _npcs:
		if str(npc["role"]) == role:
			return (not bool(npc["active"])) or bool(npc["knocked_down"])
	return false


func _vanish_aioria_for_food() -> void:
	if _aioria_vanished:
		return
	_aioria_vanished = true
	_aioria_calling = false
	_aioria_call_cancelled = true
	aioria_phone_prop.visible = false
	aioria_blood_overlay.visible = false
	if _aioria_blood_particles != null:
		_aioria_blood_particles.emitting = false
	for npc: Dictionary in _npcs:
		if str(npc["role"]) == "aioria":
			if bool(npc["knocked_down"]):
				return
			npc["active"] = false
			var body: CharacterBody3D = npc["body"]
			var col: CollisionShape3D = npc["col"]
			body.visible = false
			if col != null:
				col.set_deferred("disabled", true)
			break
	hud.spawn_glitch_text("¿DÓNDE ESTÁ AIORIA?", Color("#ffd84d"))
	hud.set_subtitle("Patrick", "\"Aioria Mujer salió por comida... ¡y ahora solo me rodean Angela y Justin!\"", true)


func _npc_attack_player(npc: Dictionary) -> void:
	if _phase != Act2Phase.FIGHT_NPCS or player.is_dashing_invuln():
		return
	var role: String = str(npc["role"])
	var dmg: float = 12.0 if role == "angela" else (10.0 if role == "justin" else 8.0)
	var bleed: float = 0.85 if role != "aioria" else 0.45
	if GameState.body != null:
		GameState.body.apply_random_limb_trauma(dmg, bleed, 0.14, 11.0)
	hud.flash_damage()
	_camera_shake = maxf(_camera_shake, 0.42)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()


func _on_body_collapsed(_cause: String) -> void:
	if _phase != Act2Phase.FIGHT_NPCS and _phase != Act2Phase.THROWING:
		return
	_phase = Act2Phase.GAME_OVER
	_phone_flying = false
	hud.hide_phone()
	hud.set_hands_mode("none")
	player.set_static_mode(true, false)
	hud.set_subtitle("CAÍSTE", "\"Te superaron entre golpes y caos... Pulsa [E] para reintentar.\"", true)
	hud.show_action_prompt("[E] REINTENTAR ACTO 2", true)


func _retry_act2() -> void:
	if GameState.body != null:
		GameState.body.recover_for_retry()
	GameState.go_to_scene(GameState.ACT2_HOUSE_SCENE, 2)


func _spawn_blood_particles(world_pos: Vector3, surface_normal: Vector3, punch_dir: Vector3, amount: int) -> void:
	_blood_bursts_spawned += 1
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.amount = maxi(6, int(round(float(amount) * 0.55))) if GameState.low_spec_mode else amount
	particles.lifetime = 0.72
	particles.explosiveness = 0.92
	particles.randomness = 0.45
	particles.mesh = _shared_blood_mesh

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
	while _blood_spots.size() >= 10:
		var oldest: MeshInstance3D = _blood_spots.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var spot := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.15
	cyl.height = 0.008
	cyl.radial_segments = 8
	cyl.material = _shared_spot_mat
	spot.mesh = cyl
	effects_container.add_child(spot)
	_blood_spots.append(spot)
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
		sm.stop_demon_voice()

	await hud.fade_to_black(0.35)
	if not is_inside_tree():
		return
	player.camera.rotation.z = 0.0
	player.set_camera_fov(68.0)
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0

	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	GameState.go_to_scene(GameState.ACT2B_CONTAINMENT_SCENE, 2)


func _exit_tree() -> void:
	if GameState.body != null and GameState.body.collapsed.is_connected(_on_body_collapsed):
		GameState.body.collapsed.disconnect(_on_body_collapsed)
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		if _voice_clip_cb.is_valid() and sm.voice_clip_started.is_connected(_voice_clip_cb):
			sm.voice_clip_started.disconnect(_voice_clip_cb)
		sm.set_voice_distortion(0.0)
		sm.stop_demon_voice()


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_voice()
		sm.stop_demon_voice()
	GameState.trip_intensity = 0.28 if GameState.permanent_glitch_loop else 0.0
	GameState.go_to_menu()
