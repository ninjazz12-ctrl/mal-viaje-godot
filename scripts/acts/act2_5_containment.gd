extends Node3D
## Escena intermedia tras Acto 2: choque contra el tendedero, contención por dos figuras,
## llegada de la policía (3 cambiaformas) y descenso a las escaleras inferiores sin luz (23:00).

enum ContainmentStage { WALK_TENDEDERO, RESTRAINED_TWO, POLICE_ARRIVAL, STAIRS_DESCENT, DONE }

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var patio_light: OmniLight3D = $PatioLight
@onready var siren_red: OmniLight3D = $SirenLightRed
@onready var siren_blue: OmniLight3D = $SirenLightBlue
@onready var tendedero_node: Node3D = $Tendedero
@onready var tendedero_area: Area3D = $Tendedero/TendederoArea
@onready var figures_node: Node3D = $ContainmentFigures
@onready var ss1: Node3D = $ContainmentFigures/Shapeshifter1
@onready var ss2: Node3D = $ContainmentFigures/Shapeshifter2
@onready var ss_police: Node3D = $ContainmentFigures/ShapeshifterPolice

var _stage: ContainmentStage = ContainmentStage.WALK_TENDEDERO
var _elapsed: float = 0.0
var _struggle_pct: float = 20.0
var _police_pct: float = 0.0
var _descent_t: float = 0.0
var _descent_step_mark: int = 0
var _transitioning: bool = false


func _ready() -> void:
	GameState.current_act = 2
	GameState.trip_intensity = 0.45

	player.set_static_mode(false)
	player.head_bob_enabled = true
	player.move_speed = 6.2
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)

	tendedero_area.body_entered.connect(_on_tendedero_entered)
	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_horror_drone(0.52)

	hud.set_hands_mode("walk")
	hud.set_screen_cracks(0.25)
	hud.set_objective(
		"ACTO 2B: Corre hacia la salida del patio... algo te persigue.",
		"WASD / Flechas: Avanzar hacia el fondo | Ratón: Mirar"
	)
	hud.set_subtitle("Patrick", "\"No recuerdo nada de la pelea... ¿por qué estoy yendo hacia el tendedero?\"", true)
	await hud.fade_from_black(0.45)


func _process(delta: float) -> void:
	_elapsed += delta
	patio_light.light_energy = 0.9 + sin(_elapsed * 19.0) * 0.28

	if _stage == ContainmentStage.WALK_TENDEDERO:
		ss1.position.x = -1.0 + sin(_elapsed * 4.5) * 0.1
		ss2.position.x = 1.0 - sin(_elapsed * 4.5) * 0.1
		return

	if _stage == ContainmentStage.RESTRAINED_TWO:
		_struggle_pct = maxf(6.0, _struggle_pct - delta * 14.0)
		_police_pct = minf(100.0, _police_pct + delta * 34.0)
		hud.update_qte_meter(_struggle_pct, _police_pct)
		hud.qte_police_label.text = "23:00 — LLEGANDO MÁS CAMBIAFORMAS: %d%%" % int(_police_pct)
		for fig: Node3D in [ss1, ss2]:
			fig.rotation.z = sin(_elapsed * 14.0) * 0.08
		if _police_pct >= 100.0:
			_trigger_police_arrival()
		return

	if _stage == ContainmentStage.POLICE_ARRIVAL:
		_update_siren_lights()
		return

	if _stage == ContainmentStage.STAIRS_DESCENT:
		_update_stairs_descent(delta)


func _physics_process(_delta: float) -> void:
	if _stage == ContainmentStage.WALK_TENDEDERO:
		var walk_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 6.2, 0.0, 1.0)
		hud.set_hands_motion(walk_norm, 0.0, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if _stage == ContainmentStage.RESTRAINED_TWO:
		if event.is_action_pressed("interact") or event.is_action_pressed("shove_dash"):
			_on_contextual_action()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_on_contextual_action()


func _on_contextual_action() -> void:
	if _stage == ContainmentStage.RESTRAINED_TWO:
		_struggle_pct = minf(100.0, _struggle_pct + 13.0)
		hud.update_qte_meter(_struggle_pct, _police_pct)
		hud.qte_police_label.text = "23:00 — LLEGANDO MÁS CAMBIAFORMAS: %d%%" % int(_police_pct)
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_beep(340.0, 520.0)


func _on_player_stepped() -> void:
	if _stage != ContainmentStage.WALK_TENDEDERO:
		return
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _on_tendedero_entered(body: Node3D) -> void:
	if body != player or _stage != ContainmentStage.WALK_TENDEDERO:
		return
	call_deferred("_trigger_tendedero_crash")


func _trigger_tendedero_crash() -> void:
	if _stage != ContainmentStage.WALK_TENDEDERO:
		return
	_stage = ContainmentStage.RESTRAINED_TWO
	tendedero_area.set_deferred("monitoring", false)
	player.global_position = Vector3(0.0, 0.1, -1.7)
	player.set_static_mode(true, true)
	GameState.trip_intensity = 0.65

	if GameState.body != null:
		GameState.body.apply_trauma(BodySystem.Limb.TORSO, 8.0, 0.0, 0.0, 12.0)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_hurt()
		sm.start_demon_voice_loop(DEMON_VOICE_STREAM, -4.5)

	# Sacudir la ropa del tendedero al estamparse.
	var cloth_tw: Tween = create_tween()
	cloth_tw.set_parallel(true)
	for child: Node in tendedero_node.get_children():
		if child.name.begins_with("Sheet"):
			cloth_tw.tween_property(child, "rotation:x", deg_to_rad(-34.0), 0.18)
			cloth_tw.chain().tween_property(child, "rotation:x", deg_to_rad(14.0), 0.25)

	# Acercar a los dos cambiaformas apresando a Patrick.
	var grab_tw: Tween = create_tween()
	grab_tw.set_parallel(true)
	grab_tw.tween_property(ss1, "position", Vector3(-0.78, 0.0, -3.05), 0.35)
	grab_tw.tween_property(ss2, "position", Vector3(0.78, 0.0, -3.05), 0.35)

	hud.flash_damage()
	hud.set_hands_mode("alucinando")
	hud.set_hands_motion(0.0, 0.0, 0.7)
	hud.spawn_glitch_text("NO SON REALES", Color("#ff4d5a"))
	hud.spawn_glitch_text("CAMBIAFORMAS", Color("#ff4d5a"))
	hud.set_subtitle("Patrick", "\"¡Me estampé contra el tendedero! ¡Me están apresando entre los dos! ¡Me quieren arrastrar al infierno!\"", true)
	hud.show_qte_meter("¡TE ESTÁN APRESANDO — SON CAMBIAFORMAS!", true)
	hud.qte_police_label.text = "23:00 — LLEGANDO MÁS CAMBIAFORMAS: 0%"
	hud.show_action_prompt("[CLIC / E] FORCEJEAR CONTRA ELLOS", true)


func _trigger_police_arrival() -> void:
	if _stage != ContainmentStage.RESTRAINED_TWO:
		return
	_stage = ContainmentStage.POLICE_ARRIVAL
	hud.hide_center_meter()
	hud.hide_action_prompt()

	ss_police.visible = true
	ss_police.global_position = Vector3(0.0, 0.0, -0.2)
	var approach_tw: Tween = create_tween()
	approach_tw.tween_property(ss_police, "position", Vector3(0.0, 0.0, -3.15), 0.65)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.start_police_siren()
		sm.play_demon_burst(DEMON_VOICE_STREAM, 1.5)

	hud.spawn_glitch_text("OTRO CAMBIAFORMA", Color("#ff4d5a"))
	hud.spawn_glitch_text("ESSEL ES EL DEMIURGO", Color("#00ff47"))
	hud.set_subtitle("Patrick", "\"Llegaron los policías... ¡pero les veo como otros cambiaformas! ¡Me levantan entre los tres!\"", true)

	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree() or _stage != ContainmentStage.POLICE_ARRIVAL:
		return
	_start_stairs_descent()


func _start_stairs_descent() -> void:
	if _stage == ContainmentStage.STAIRS_DESCENT or _stage == ContainmentStage.DONE:
		return
	_stage = ContainmentStage.STAIRS_DESCENT
	_descent_t = 0.0
	_descent_step_mark = 0
	GameState.trip_intensity = 0.9
	hud.set_hands_mode("none")
	hud.hide_center_meter()
	hud.hide_action_prompt()

	# Las escaleras inferiores a las 11 PM no tienen luz.
	var fade_light: Tween = create_tween()
	fade_light.tween_property(patio_light, "light_energy", 0.05, 0.9)
	siren_red.light_energy = 0.0
	siren_blue.light_energy = 0.0

	if world_env.environment != null:
		world_env.environment.ambient_light_energy = 0.14
		world_env.environment.fog_density = 0.14

	hud.set_subtitle("Patrick", "\"Son las once de la noche y las escaleras inferiores no tienen luz... parece que caigo al purgatorio...\"", true)
	hud.spawn_glitch_text("ESCALERAS DEL ABISMO", Color("#ff4d5a"))


func _update_siren_lights() -> void:
	var pulse: float = sin(_elapsed * 14.0)
	siren_red.light_energy = 2.0 if pulse > 0.0 else 0.1
	siren_blue.light_energy = 2.0 if pulse <= 0.0 else 0.1


func _update_stairs_descent(delta: float) -> void:
	_descent_t += delta
	var frac: float = clampf(_descent_t / 4.6, 0.0, 1.0)
	var target_z: float = lerpf(-3.2, -17.8, frac)
	var target_y: float = lerpf(0.25, -5.2, frac)
	var step_bump: float = absf(sin(_descent_t * 7.5)) * 0.11

	player.global_position = Vector3(sin(_descent_t * 4.5) * 0.14, target_y + step_bump, target_z)
	player.camera.rotation.z = sin(_descent_t * 6.0) * 0.09
	player.set_camera_fov(lerpf(72.0, 92.0, frac))

	# Flanquean los 3 cambiaformas descendiendo por el hueco oscuro.
	ss1.global_position = Vector3(-0.72, target_y - 0.1, target_z - 1.2)
	ss2.global_position = Vector3(0.72, target_y - 0.1, target_z - 1.2)
	ss_police.global_position = Vector3(0.0, target_y + 0.15, target_z - 1.65)

	var step_idx: int = int(_descent_t * 2.4)
	if step_idx > _descent_step_mark:
		_descent_step_mark = step_idx
		var sm: Node = get_node_or_null("/root/SoundManager")
		if sm != null:
			sm.play_step()

	if _descent_step_mark == 4 and not _transitioning:
		hud.set_subtitle("ESSEL", "\"¿VISTE QUE ANGELA ERA ESSEL, EL DEMIURGO? BAJAS POR LAS ESCALERAS DEL ABISMO...\"", true)
		hud.spawn_glitch_text("PURGATORIO", Color("#ff4d5a"))
	elif _descent_step_mark == 8 and not _transitioning:
		hud.set_subtitle("Patrick", "\"¡Al fin... mierda! ¡GAME OVER!\"", true)
		hud.spawn_glitch_text("¡GAME OVER!", Color("#ff4d5a"))

	if frac >= 1.0 and not _transitioning:
		_finish_to_act3()


func _finish_to_act3() -> void:
	if _transitioning:
		return
	_transitioning = true
	_stage = ContainmentStage.DONE
	player.camera.rotation.z = 0.0
	player.set_camera_fov(68.0)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.play_hurt()

	await hud.fade_to_black(0.35)
	if not is_inside_tree():
		return
	GameState.trip_intensity = 0.22 if GameState.permanent_glitch_loop else 0.1
	GameState.go_to_scene(GameState.ACT3_ROOM_SCENE, 3)


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.go_to_menu()
