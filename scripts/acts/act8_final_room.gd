extends Node3D
## Acto Final (Cuarto Vacío): Regreso a las 4 paredes con el demonio de los Backrooms completamente quieto en la esquina.

enum FinalRoomStage { ACTIVE, ESCAPED }

const DEMON_VOICE_STREAM: AudioStream = preload("res://assets/audio/demon voice/demon_voice.wav")
const LOOK_DOT_THRESHOLD: float = 0.48
const ESCAPE_UNLOCK_SEC: float = 20.0

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var room_light: OmniLight3D = $RoomLight
@onready var corner_light: OmniLight3D = $CornerLight
@onready var room_shell: Node3D = $RoomShell
@onready var entity_node: Node3D = $CornerEntity
@onready var demon_model: Node3D = $CornerEntity/DemonModel
@onready var shauna_face_sticker: Sprite3D = $CornerEntity/ShaunaFaceSticker
@onready var entity_nametag: Node3D = $CornerEntity/Nametag3D
@onready var exit_door: Node3D = $ExitDoor
@onready var exit_area: Area3D = $ExitArea

var _stage: FinalRoomStage = FinalRoomStage.ACTIVE
var _elapsed: float = 0.0
var _active_sec: float = 0.0
var _is_observed: bool = true
var _away_sec: float = 0.0
var _stare_scares: int = 0
var _flash_timer: float = 0.0
var _exit_opened: bool = false
var _in_exit_zone: bool = false
var _transitioning: bool = false
var _credits_layer: CanvasLayer
var _credits_label: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	GameState.current_act = 8
	GameState.trip_intensity = 0.14

	player.set_static_mode(false)
	player.jump_enabled = false
	player.head_bob_enabled = true
	player.move_speed = 3.8
	player.set_mouse_captured(true)
	player.stepped.connect(_on_player_stepped)
	# Mira inicialmente hacia la esquina donde está la criatura inmóvil.
	player.rotation.y = deg_to_rad(32.0)

	_freeze_corner_demon_pose()
	exit_door.visible = false
	exit_area.monitoring = false
	exit_area.body_entered.connect(_on_exit_entered)
	exit_area.body_exited.connect(_on_exit_exited)

	hud.menu_requested.connect(_return_to_menu)
	hud.action_pressed.connect(_on_contextual_action)
	hud.set_hands_mode("walk")
	hud.set_anatomy_visible(false)
	hud.set_boss_hud(false)
	hud.auto_glitch_text_enabled = false
	hud.clear_subtitle()
	hud.set_screen_cracks(0.15)

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.start_horror_drone(0.18)

	await hud.fade_from_black(0.7)


func _freeze_corner_demon_pose() -> void:
	# Aplica el primer frame de la animación para mostrar escala real 2.3m y lo deja completamente quieto en la esquina.
	var ap := demon_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or ap.get_animation_list().is_empty():
		return
	var anim_name: StringName = ap.get_animation_list()[0]
	ap.play(anim_name)
	ap.advance(0.18)
	ap.pause()


func _process(delta: float) -> void:
	_elapsed += delta
	room_light.light_energy = 0.92 + sin(_elapsed * 18.0) * 0.14 + (_rng.randf_range(-0.2, 0.04) if _rng.randf() < 0.07 else 0.0)
	if _flash_timer > 0.0:
		_flash_timer -= delta
		corner_light.light_energy = 2.1
	else:
		corner_light.light_energy = 0.55 + sin(_elapsed * 3.5) * 0.15

	if _stage != FinalRoomStage.ACTIVE or _transitioning:
		return

	_active_sec += delta
	var speed_norm: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 3.8, 0.0, 1.0)
	hud.set_hands_motion(speed_norm, 0.0, 0.12)

	if not _exit_opened and _active_sec >= ESCAPE_UNLOCK_SEC:
		_open_exit_slit()

	var was_observed: bool = _is_observed
	_is_observed = _is_player_looking_at_entity()
	if not _is_observed:
		_away_sec += delta
		return

	# Completamente inmóvil en la esquina: solo provoca tensión visual y susurros al volver a mirarla.
	if not was_observed and _away_sec >= 0.45:
		_away_sec = 0.0
		_trigger_corner_stare_scare()
	else:
		_away_sec = 0.0


func _is_player_looking_at_entity() -> bool:
	var cam: Camera3D = player.camera
	if cam == null:
		return true
	var forward: Vector3 = (-cam.global_transform.basis.z).normalized()
	var entity_chest: Vector3 = entity_node.global_position + Vector3(0.0, 1.3, 0.0)
	var to_entity: Vector3 = entity_chest - cam.global_position
	if to_entity.length_squared() < 0.001:
		return true
	return forward.dot(to_entity.normalized()) >= LOOK_DOT_THRESHOLD


func _trigger_corner_stare_scare() -> void:
	_stare_scares += 1
	_flash_timer = 0.28
	GameState.trip_intensity = clampf(0.18 + float(_stare_scares) * 0.08, 0.18, 0.65)
	hud.set_screen_cracks(clampf(0.18 + float(_stare_scares) * 0.09, 0.18, 0.72))
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_demon_burst(DEMON_VOICE_STREAM, -5.5)


func _open_exit_slit() -> void:
	_exit_opened = true
	exit_door.visible = true
	exit_area.monitoring = true
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_beep(420.0, 680.0)


func _on_player_stepped() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.play_step()


func _on_exit_entered(body: Node3D) -> void:
	if body != player or _stage != FinalRoomStage.ACTIVE or not _exit_opened:
		return
	_in_exit_zone = true
	hud.show_action_prompt("[E]", true)


func _on_exit_exited(body: Node3D) -> void:
	if body != player:
		return
	_in_exit_zone = false
	hud.hide_action_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if _stage == FinalRoomStage.ESCAPED and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		_return_to_menu()
	elif _stage == FinalRoomStage.ACTIVE and _in_exit_zone and event.is_action_pressed("interact"):
		_trigger_escaped()


func _on_contextual_action() -> void:
	if _transitioning:
		return
	if _stage == FinalRoomStage.ESCAPED:
		_return_to_menu()
	elif _stage == FinalRoomStage.ACTIVE and _in_exit_zone:
		_trigger_escaped()


func _trigger_escaped() -> void:
	if _stage != FinalRoomStage.ACTIVE or _transitioning:
		return
	_stage = FinalRoomStage.ESCAPED
	_transitioning = true
	player.set_static_mode(true, true)
	player.set_mouse_captured(false)
	hud.set_hands_mode("none")
	hud.hide_action_prompt()

	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
		sm.play_heal()

	GameState.unlock_ending(3)
	hud.clear_subtitle()
	await hud.fade_to_black(0.75)
	if not is_inside_tree():
		return
	GameState.trip_intensity = 0.0
	room_shell.visible = false
	entity_node.visible = false
	exit_door.visible = false
	room_light.visible = false
	corner_light.visible = false
	if world_env.environment != null:
		world_env.environment.background_color = Color.BLACK
		world_env.environment.ambient_light_energy = 0.0
		world_env.environment.fog_enabled = false
	hud.fade_overlay.modulate.a = 0.0
	hud.clear_subtitle()
	_show_final_credits()
	hud.show_action_prompt("[E] VOLVER AL MENÚ PRINCIPAL", true)
	_transitioning = false


func _show_final_credits() -> void:
	if _credits_layer != null and is_instance_valid(_credits_layer):
		_credits_layer.queue_free()
	_credits_layer = CanvasLayer.new()
	_credits_layer.name = "CreditsLayer"
	_credits_layer.layer = 9

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	_credits_layer.add_child(bg)

	_credits_label = Label.new()
	_credits_label.name = "CreditsText"
	_credits_label.text = "Basado en hechos reales"
	_credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_credits_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_label.anchor_left = 0.0
	_credits_label.anchor_right = 1.0
	_credits_label.anchor_top = 0.5
	_credits_label.anchor_bottom = 0.5
	_credits_label.offset_top = 130.0
	_credits_label.offset_bottom = 210.0
	_credits_label.add_theme_font_size_override("font_size", 34)
	_credits_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 1.0))
	_credits_label.modulate.a = 0.0
	_credits_layer.add_child(_credits_label)
	add_child(_credits_layer)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(_credits_label, "modulate:a", 1.0, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_credits_label, "offset_top", -40.0, 3.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_credits_label, "offset_bottom", 40.0, 3.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _return_to_menu() -> void:
	var sm: Node = get_node_or_null("/root/SoundManager")
	if sm != null:
		sm.stop_loops()
	GameState.go_to_menu()
